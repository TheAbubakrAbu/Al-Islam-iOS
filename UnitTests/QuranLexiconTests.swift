import XCTest
@testable import iPhone

/// All Roots and Words (QuranRoots.swift) and its two packs, QuranRoots.json.xz and QuranWordList.json.xz
/// (Scripts/build_quran_roots.py).
final class QuranLexiconTests: XCTestCase {
    private func lexicon() throws -> QuranLexicon {
        try XCTUnwrap(QuranLexiconStore.shared.load(), "QuranWordList.json.xz is not bundled or does not parse")
    }

    // MARK: What the roots mean

    /// Every root the app can show has its line, short enough for a row.
    func testEveryRootSaysWhatItMeans() throws {
        let lexicon = try lexicon()
        XCTAssertEqual(lexicon.roots.count, 1_642)
        for root in lexicon.roots {
            XCTAssertFalse(root.meaning.meaning.isEmpty, root.letters)
            XCTAssertLessThanOrEqual(root.meaning.meaning.count, 95, root.letters)
            XCTAssertFalse(root.meaning.words.isEmpty, root.letters)
            XCTAssertLessThanOrEqual(root.meaning.words.count, 125, root.letters)
            XCTAssertFalse((root.meaning.meaning + root.meaning.words).contains("\u{2014}"), root.letters)
        }
    }

    /// The packs are in the morphology table's order: a line on the wrong root would be wrong for every one after it.
    func testMeaningsSitOnTheirOwnRoots() throws {
        for (letters, word) in [("ك ت ب", "write"), ("ر ح م", "mercy"), ("ع ل م", "know"), ("ص ب ر", "hold"), ("ز ل ز ل", "shak")] {
            let id = try XCTUnwrap(RootMeaningStore.shared.id(ofLetters: letters), letters)
            XCTAssertEqual(MorphologyStore.shared.root(id: id)?.letters, letters)
            let meaning = try XCTUnwrap(RootMeaningStore.shared.meaning(ofRoot: id))
            XCTAssertTrue((meaning.meaning + meaning.words).lowercased().contains(word), "\(letters): \(meaning.meaning)")
        }
        XCTAssertNil(RootMeaningStore.shared.meaning(ofRoot: 0))
        XCTAssertNil(RootMeaningStore.shared.meaning(ofRoot: 1_643))
    }

    /// A page spells a hamza as it likes and still finds the root; the names of Allah all do.
    func testRootsAreFoundByTheirLetters() {
        let store = RootMeaningStore.shared
        XCTAssertNotNil(store.id(ofLetters: "ء م ن"))
        XCTAssertEqual(store.id(ofLetters: "ء م ن"), store.id(ofLetters: "أ م ن"))
        XCTAssertEqual(store.id(ofLetters: "ء م ن"), store.id(ofLetters: "امن"))
        XCTAssertNil(store.id(ofLetters: "ك ك ك"))
        XCTAssertNil(store.id(ofLetters: ""))
    }

    /// The words whose root or form the source gave to a neighbour (WORD_ERRATA in Scripts/build_qul_packs.py).
    func testCorrectedWordsHaveTheirOwnRoot() throws {
        let store = MorphologyStore.shared
        // فَٱلۡمُغِيرَٰتِ are the horses that raid, from غ و ر, and not from غ ي ر, other than.
        XCTAssertEqual(store.root(surah: 100, ayah: 3, token: 0)?.root.letters, "غ و ر")
        XCTAssertEqual(store.root(surah: 7, ayah: 22, token: 0)?.root.letters, "د ل و")
        XCTAssertEqual(store.lemma(surah: 58, ayah: 22, token: 43)?.id, store.lemma(surah: 58, ayah: 22, token: 47)?.id)
    }

    // MARK: Words without a root

    /// فِرۡعَوۡن has no Arabic root: the card says it is a foreign name and why it has a fatha where a kasra was due.
    func testForeignNamesSayWhatTheyAre() throws {
        let store = RootMeaningStore.shared
        let pharaoh = try XCTUnwrap(store.rootlessWord(at: WordLocation(surah: 10, ayah: 83, token: 10)))
        XCTAssertEqual(pharaoh.kind, .name)
        XCTAssertEqual(pharaoh.ending, .foreign)
        XCTAssertEqual(pharaoh.examples.map(\.job), [.subject, .object, .preposition])
        XCTAssertEqual(pharaoh.examples.map(\.mark), ["damma", "fatha", "fatha"])
        // Three letters with a quiet one in the middle: Nuh is foreign too, and takes every ending.
        let nuh = try XCTUnwrap(store.rootlessWord(at: WordLocation(surah: 11, ayah: 36, token: 2)))
        XCTAssertEqual(nuh.ending, .short)
        XCTAssertEqual(nuh.examples.map(\.mark), ["dammatayn", "fathatayn", "kasratayn"])
        // A word with a root, and a particle, keep what they had.
        XCTAssertNil(store.rootlessWord(at: WordLocation(surah: 1, ayah: 2, token: 0)))
        XCTAssertNil(store.rootlessWord(at: WordLocation(surah: 1, ayah: 7, token: 3)))
    }

    /// Every example stands in its ayah at its place, the word last, and no word that refuses the kasra is shown with one.
    func testEndingsAreShownInTheirAyahs() async throws {
        await QuranData.shared.waitUntilLoaded()
        let words = try lexicon().words.compactMap { RootMeaningStore.shared.rootlessWord(key: $0.id) }
        XCTAssertEqual(words.count, 79)
        for word in words {
            XCTAssertFalse(word.note.isEmpty, word.key)
            for example in word.examples {
                let place = example.location
                let text = try XCTUnwrap(QuranData.shared.ayah(surah: place.surah, ayah: place.ayah), place.id)
                let tokens = WordTokens.tokens(in: text.textArabic(for: Settings.Riwayah.hafsTag))
                let own = try XCTUnwrap(example.phrase.split(separator: " ").last.map(String.init))
                // Scalar by scalar: a pause sign after the word is one character with its last letter.
                XCTAssertTrue(tokens.indices.contains(place.token) && tokens[place.token].unicodeScalars.starts(with: own.unicodeScalars),
                              "\(word.key) \(place.id)")
                if word.ending?.refusesKasra == true {
                    XCTAssertTrue(["damma", "fatha"].contains(example.mark), "\(word.key) \(place.id): \(example.mark)")
                }
            }
        }
    }

    // MARK: The words

    /// Quran Words' own 500 lead the full list: the same words in the same order, with the same counts and places.
    /// (One more stands among them: مُهۡتَدِي, which the corpus counts under two spellings.)
    func testQuranWordsLeadTheList() throws {
        let words = try lexicon().words
        let vocabulary = try XCTUnwrap(QuranVocabularyStore.shared.load())
        XCTAssertGreaterThan(words.count, 4_700)
        XCTAssertEqual(Set(words.map(\.id)).count, words.count, "a word is listed once")
        let known = Set(vocabulary.words.map(\.key))
        let leading = words.filter { known.contains($0.id) }
        XCTAssertEqual(leading.count, vocabulary.words.count)
        XCTAssertLessThanOrEqual(leading.last?.word.rank ?? 0, vocabulary.words.count + 1)
        for (listed, word) in zip(leading, vocabulary.words) {
            XCTAssertEqual(listed.word.key, word.key)
            XCTAssertEqual(listed.word.meaning, word.meaning, word.key)
            XCTAssertEqual(listed.word.uses, word.uses, word.key)
            XCTAssertEqual([listed.word.surah, listed.word.ayah, listed.word.token], [word.surah, word.ayah, word.token], word.key)
        }
        for (earlier, later) in zip(words, words.dropFirst()) {
            XCTAssertGreaterThanOrEqual(earlier.word.uses, later.word.uses, later.id)
        }
        XCTAssertTrue(words.allSatisfy { !$0.word.meaning.isEmpty && $0.word.uses > 0 })
    }

    /// Letters are counted as a reader spells the word out.
    func testLetterCounts() throws {
        let words = try lexicon().words
        for (arabic, letters) in [("مِن", 2), ("يَد", 2), ("رَبّ", 3), ("عَلَىٰ", 3), ("كِتَٰب", 4), ("صَلَوٰة", 4)] {
            let word = words.first { $0.word.arabic.decomposedStringWithCanonicalMapping == arabic.decomposedStringWithCanonicalMapping }
            XCTAssertEqual(word?.letters, letters, arabic)
        }
        XCTAssertEqual(words.first { $0.word.meaning == "Allah" }?.letters, 4)
        XCTAssertEqual(words.map(\.letters).min(), 2)
    }

    /// Each word opens at a real word of this app's text.
    func testEveryWordHasAPlace() async throws {
        let words = try lexicon().words
        await QuranData.shared.waitUntilLoaded()
        var tokens: [String: Int] = [:]
        for word in words.map(\.word) {
            let place = "\(word.surah):\(word.ayah)"
            if tokens[place] == nil {
                let ayah = try XCTUnwrap(QuranData.shared.ayah(surah: word.surah, ayah: word.ayah), place)
                tokens[place] = WordTokens.tokens(in: ayah.rawArabicText(surahId: word.surah, qiraahOverride: "")).count
            }
            XCTAssertTrue((0..<(tokens[place] ?? 0)).contains(word.token), "\(word.key) \(place) word \(word.token)")
        }
    }

    // MARK: What the page lists

    func testMostCommonFirstAndByLetters() throws {
        let shelf = LexiconShelf(try lexicon())
        let roots = shelf.answer(LexiconQuery(side: .roots)).roots
        XCTAssertEqual(roots.first?.letters, "ء ل ه")
        XCTAssertEqual(roots.map(\.uses), roots.map(\.uses).sorted(by: >))
        XCTAssertEqual(roots.map(\.rank), Array(1...roots.count))

        let four = shelf.answer(LexiconQuery(side: .roots, letters: 4)).roots
        XCTAssertEqual(four.count, 40)
        XCTAssertTrue(four.allSatisfy { $0.letterCount == 4 })
        XCTAssertEqual(shelf.answer(LexiconQuery(side: .roots, letters: 3)).roots.count, roots.count - four.count, "a root has three letters or four")

        var filtered = 0
        for letters in LexiconQuery.letterChoices(.words) {
            let words = shelf.answer(LexiconQuery(side: .words, letters: letters)).words
            XCTAssertFalse(words.isEmpty, "\(letters) letters")
            XCTAssertTrue(words.allSatisfy { letters == LexiconQuery.longest ? $0.letters >= letters : $0.letters == letters })
            filtered += words.count
        }
        XCTAssertEqual(filtered, shelf.answer(LexiconQuery(side: .words)).words.count, "every word is under one number")
    }

    func testOrders() throws {
        let shelf = LexiconShelf(try lexicon())
        let fewest = shelf.answer(LexiconQuery(side: .words, order: .fewest)).words
        XCTAssertEqual(fewest.first?.word.uses, 1)
        XCTAssertEqual(fewest.last?.word.rank, 1)
        let alphabet = shelf.answer(LexiconQuery(side: .roots, order: .alphabetical)).roots.map(\.letters)
        XCTAssertEqual(alphabet.first?.first, "ء", "a hamza stands with the alif, at the head of the alphabet")
        XCTAssertEqual(alphabet.first { !$0.hasPrefix("ء") }?.first, "ب")
        XCTAssertEqual(alphabet.last?.first, "ي")
    }

    /// Found in Arabic or English, with or without vowels; a root also by any of its words.
    func testSearch() throws {
        let shelf = LexiconShelf(try lexicon())
        func roots(_ text: String) -> [String] { shelf.answer(LexiconQuery(side: .roots, text: text)).roots.map(\.letters) }
        XCTAssertTrue(roots("كتب").contains("ك ت ب"))
        XCTAssertEqual(roots("ك ت ب").first, "ك ت ب")
        XCTAssertLessThan(roots("ك ت ب").count, 5, "letters typed apart are one root")
        XCTAssertTrue(roots("كتاب").contains("ك ت ب"))
        XCTAssertTrue(roots("mercy").contains("ر ح م"))
        for hamza in ["اله", "أله", "ا ل ه"] { XCTAssertTrue(roots(hamza).contains("ء ل ه"), hamza) }
        XCTAssertTrue(shelf.answer(LexiconQuery(side: .words, text: "كتاب")).words.contains { $0.word.arabic == "كِتَٰب" })
        XCTAssertTrue(shelf.answer(LexiconQuery(side: .words, text: "hoopoe")).words.contains { $0.word.meaning.contains("hoopoe") })
        XCTAssertTrue(shelf.answer(LexiconQuery(side: .words, letters: 2, text: "hand")).words.contains { $0.word.meaning == "hand" })
        let nothing = shelf.answer(LexiconQuery(side: .words, text: "zzzz"))
        XCTAssertTrue(nothing.words.isEmpty)
        XCTAssertEqual(nothing.onTheOtherSide, 0)
    }
}
