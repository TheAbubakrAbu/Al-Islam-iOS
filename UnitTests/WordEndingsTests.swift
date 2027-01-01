import XCTest
@testable import iPhone

/// "Why It Ends This Way" (iPhone/Quran/Words/WordEndings.swift, WordEndings.json.xz by Scripts/build_word_endings.py):
/// every word of the Quran has a reason, every reason makes a whole sentence, and the sentences Abu approved on
/// 2027-01-01 still read as approved.
final class WordEndingsTests: XCTestCase {
    private func ending(_ place: String) throws -> WordEnding {
        let n = place.split(separator: ":").compactMap { Int($0) }
        return try XCTUnwrap(WordEndingStore.shared.ending(at: WordLocation(surah: n[0], ayah: n[1], token: n[2])), place)
    }

    /// The invisible marks that keep an Arabic word in its place inside an English line.
    private func plain(_ text: String) -> String {
        text.replacingOccurrences(of: "[\u{200E}\u{2066}-\u{2069}]", with: "", options: .regularExpression)
    }

    @MainActor
    func testEveryWordHasAReasonAndAVerbIsNeverMajrur() async {
        await QuranData.shared.waitUntilLoaded()
        var words = 0
        var missing: [String] = [], wrong: [String] = [], first: [String: WordEnding] = [:]
        for surah in QuranData.shared.quran {
            for ayah in surah.ayahs {
                for (index, token) in WordTokens.tokens(in: ayah.rawArabicText(surahId: surah.id, qiraahOverride: "")).enumerated() {
                    let place = "\(surah.id):\(ayah.id):\(index)"
                    guard let ending = WordEndingStore.shared.ending(at: WordLocation(surah: surah.id, ayah: ayah.id, token: index)) else {
                        if token != "۞", token != "۩" { missing.append(place) }
                        continue
                    }
                    words += 1
                    if ending.isVerb, ending.state == .majrur { wrong.append(place) }
                    if !ending.isVerb, ending.state == .majzum { wrong.append(place) }
                    first["\(ending.state)|\(ending.job)|\(ending.sign)|\(ending.other)|\(ending.follows)|\(ending.attached.isEmpty)", default: ending] = ending
                }
            }
        }
        XCTAssertGreaterThan(words, 77_000)
        XCTAssertEqual(missing, ["37:130:3"], "a word with no reason: only the second half of إِلۡ يَاسِينَ, one name written as two words")
        XCTAssertEqual(wrong, [], "a verb is never majrūr, and only a verb is majzūm")

        // One word of every kind: a whole sentence, a meaning for its state and a lesson to open.
        XCTAssertGreaterThan(first.count, 500)
        for (kind, ending) in first {
            let sentence = plain(ending.sentence)
            XCTAssertTrue(sentence.hasSuffix(".") || sentence.hasSuffix("”"), "\(kind): \(sentence)")
            // Every explanation is a card with more behind it, so none of them may open on nothing.
            XCTAssertFalse(ending.reasonDetails.isEmpty, kind)
            XCTAssertEqual(ending.parts.joined(separator: " "), ending.sentence, kind)
            XCTAssertLessThanOrEqual(ending.parts.count, 2, kind)
            if ending.parts.count == 2, !ending.sign.hasPrefix("join") { XCTAssertFalse(ending.signDetails.isEmpty, "\(kind): nothing behind “\(ending.parts[1])”") }
            // A line that opens on an Arabic letter is laid out from the right, and its English runs back to front.
            for text in ending.parts + ending.reasonDetails + ending.signDetails + [ending.stateMeaning, ending.attachedNote ?? "A"] {
                XCTAssertTrue(text.unicodeScalars.first.map { !(0x0600...0x06FF).contains($0.value) } ?? false, "\(kind) opens on Arabic: \(text)")
                // A word set into a sentence is laid out from the side of its first letter, its meaning with it.
                for part in text.components(separatedBy: "\u{2068}").dropFirst().map({ $0.components(separatedBy: "\u{2069}")[0] })
                where part.range(of: "[A-Za-z]", options: .regularExpression) != nil {
                    XCTAssertFalse((0x0600...0x06FF).contains(part.unicodeScalars.first!.value), "\(kind) is drawn back to front: \(part)")
                }
            }
            for text in [sentence] + (ending.reasonDetails + ending.signDetails).map(plain) {
                XCTAssertFalse(text.contains("  ") || text.contains("()") || text.contains(" .") || text.contains("“”") || text.contains("\u{2014}"), "\(kind): \(text)")
            }
            XCTAssertFalse(ending.stateMeaning.isEmpty, kind)
        }
    }

    /// Abu, 2027-01-01: "if there's a hamzatul wasl after it added a tashkeel cause u can't have double sukoon".
    /// Every word of the Quran that borrows a vowel that way, and none that has the vowel for itself.
    @MainActor
    func testTheVowelThatJoinsIsExplainedWhereverItStands() async throws {
        await QuranData.shared.waitUntilLoaded()
        var count: [WordJoin.Vowel: Int] = [:], marked = 0, unexplained: [String] = [], wrong: [String] = []
        for surah in QuranData.shared.quran {
            for ayah in surah.ayahs {
                let tokens = WordTokens.tokens(in: ayah.rawArabicText(surahId: surah.id, qiraahOverride: ""))
                for index in tokens.indices {
                    let location = WordLocation(surah: surah.id, ayah: ayah.id, token: index)
                    guard let ending = WordEndingStore.shared.ending(at: location) else { continue }
                    let join = WordJoin(ending: ending, tokens: tokens, at: index)
                    if ending.sign.hasPrefix("join") {
                        marked += 1
                        if join == nil { unexplained.append("\(surah.id):\(ayah.id):\(index) \(tokens[index])") }
                    }
                    guard let join else { continue }
                    count[join.vowel, default: 0] += 1
                    if join.vowel != .nun, join.own.unicodeScalars.filter({ $0 == "\u{06E1}" }).isEmpty || join.own == join.word { wrong.append(join.word) }
                }
            }
        }
        XCTAssertEqual(unexplained, [])
        XCTAssertEqual(wrong, [])
        XCTAssertEqual(marked, 1_425)
        XCTAssertEqual(count, [.kasrah: 510, .dammah: 680, .fathah: 761, .nun: 46])

        func join(_ place: String) throws -> WordJoin? {
            let n = place.split(separator: ":").compactMap { Int($0) }
            let ayah = try XCTUnwrap(QuranData.shared.ayah(surah: n[0], ayah: n[1]))
            return WordJoin(ending: try ending(place), tokens: WordTokens.tokens(in: ayah.rawArabicText(surahId: n[0], qiraahOverride: "")), at: n[2])
        }
        let joined: [(String, WordJoin.Vowel, String, String)] = [
            ("4:176:6", .kasrah, "إِنِ", "إِنۡ"), ("2:183:4", .dammah, "عَلَيۡكُمُ", "عَلَيۡكُمۡ"),
            ("2:16:2", .dammah, "ٱشۡتَرَوُاْ", "ٱشۡتَرَوۡاْ"), ("98:1:1", .kasrah, "يَكُنِ", "يَكُنۡ"),
        ]
        for (place, vowel, word, own) in joined {
            let found = try XCTUnwrap(join(place), place)
            XCTAssertEqual(found.vowel, vowel, place)
            XCTAssertEqual(found.word, word, place)
            XCTAssertEqual(found.own, own, place)
            XCTAssertTrue(plain(found.sentence).contains("Two sukūns cannot meet"), place)
        }
        XCTAssertEqual(try join("11:42:7")?.heard ?? "", "-uni", "نُوحٌ ٱبۡنَهُۥ")
        XCTAssertNil(try join("1:5:1"), "نَعۡبُدُ has its own ḍammah")
        XCTAssertNil(try join("1:2:0"), "ٱلۡحَمۡدُ, before لِلَّهِ")
    }

    private func location(_ place: String) -> WordLocation { EndingExample(place).location }

    private func small(_ place: String) throws -> SmallWord? {
        let location = location(place)
        return SmallWord(before: location, ending: try ending(place), tokens: EndingExample.tokens(surah: location.surah, ayah: location.ayah))
    }

    /// Abu, 2027-01-01: قَدۡ بَلَغۡتَ. What the small word in front means, and that قَدۡ never gives the fatḥah.
    @MainActor
    func testTheWordBeforeItSaysWhetherItChangesTheEnding() async throws {
        await QuranData.shared.waitUntilLoaded()
        let qad = try XCTUnwrap(small("18:76:9"))
        XCTAssertEqual(qad.id, "qad-past")
        XCTAssertFalse(qad.changes)
        XCTAssertTrue(plain(qad.sentence).contains("“already” or “certainly”"))
        XCTAssertTrue(plain(qad.sentence).contains("It does not change the ending"))
        for (place, id, changes) in [("112:3:1", "lam", true), ("2:61:4", "lan", true), ("2:173:22", "inna-ان", true), ("2:11:6", "prep-في", true),
                                     ("109:2:1", "la-not", false), ("9:40:19", "la-dont", true), ("2:2:3", "la-none", true), ("30:4:8", "prep-cutoff", false),
                                     ("49:10:1", "innama", false), ("110:1:1", "idha", false), ("102:3:2", "sawfa", false), ("2:187:33", "hatta-verb", true),
                                     ("18:76:7", "la-dont", true), ("3:142:6", "lamma-not", true), ("2:110:5", "ma-whatever", true), ("2:229:19", "alla", true),
                                     ("2:34:7", "illa-except", true), ("3:144:3", "illa-only", true)] {
            let found = try XCTUnwrap(small(place), place)
            XCTAssertEqual(found.id, id, place)
            XCTAssertEqual(found.changes, changes, place)
        }

        var ids: [String: Int] = [:], wrong: [String] = []
        for surah in QuranData.shared.quran {
            for ayah in surah.ayahs {
                let tokens = EndingExample.tokens(surah: surah.id, ayah: ayah.id)
                for index in tokens.indices {
                    let location = WordLocation(surah: surah.id, ayah: ayah.id, token: index)
                    guard let ending = WordEndingStore.shared.ending(at: location), let small = SmallWord(before: location, ending: ending, tokens: tokens) else { continue }
                    let text = plain(small.sentence)
                    if (0x0600...0x06FF).contains(text.unicodeScalars.first!.value) || text.contains("\u{2014}") { wrong.append("\(small.id): \(text)") }
                    // One that changes nothing stands before a past verb, which never changes, or a verb left marfūʿ.
                    if !small.changes, !["innama", "prep-cutoff"].contains(small.id), ending.state != .marfu, ending.state != .fixed {
                        wrong.append("\(surah.id):\(ayah.id):\(index) \(small.id) before \(ending.state)")
                    }
                    ids[small.id, default: 0] += 1
                }
            }
        }
        XCTAssertEqual(wrong.prefix(20).map { $0 }, [])
        let all = ids.values.reduce(0, +)
        XCTAssertGreaterThan(all, 9_000)
        print("SMALL WORDS \(all): \(ids.sorted { $0.value > $1.value }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))")
    }

    /// The “then” part of a condition is not its “if” part, and a لَا that forbids governs by itself (both iʿrāb books).
    @MainActor
    func testTheThenPartIsNotTheIfPart() async throws {
        await QuranData.shared.waitUntilLoaded()
        for (place, job) in [("34:9:12", "cond"), ("34:9:13", "answer"), ("42:33:2", "answer"), ("17:54:9", "answer"), ("8:29:6", "answer"), ("4:31:6", "answer"),
                             ("3:142:6", "lamma"), ("18:76:7", "forbid"), ("29:8:14", "forbid"), ("33:28:11", "answer_cmd"), ("33:28:12", "joined")] {
            XCTAssertEqual(try ending(place).job, job, place)
        }
    }

    /// Each example is a place in the Quran: it is there, and its word ends so for the reason its row gives.
    @MainActor
    func testEveryExampleSaysWhatItsRowSays() async throws {
        await QuranData.shared.waitUntilLoaded()
        for mark in EndingCause.Mark.allCases {
            for isVerb in [true, false] {
                let causes = EndingCause.all(mark, isVerb: isVerb)
                XCTAssertEqual(Set(causes.map(\.id)).count, causes.count)
                for cause in causes {
                    XCTAssertNotNil(cause.example.phrase, cause.title)
                    let found = try ending(cause.example.id)
                    if cause.jobs.isEmpty { continue }
                    XCTAssertTrue(cause.covers(found), "\(plain(cause.title)): \(cause.example.id) is \(found.job) \(found.sign)")
                    let seen = try XCTUnwrap(EndingCause.mark(of: found), cause.example.id)
                    XCTAssertEqual(seen.mark, mark, cause.example.id)
                    XCTAssertEqual(seen.isVerb, isVerb, cause.example.id)
                }
            }
        }
        for place in ["18:76:9", "2:144:1", "112:3:1", "9:40:19", "93:3:1", "4:133:1", "99:7:1", "110:1:1", "28:14:1", "4:27:3", "2:187:33", "2:173:22", "2:28:7",
                      "3:144:3", "30:4:8", "59:21:1", "88:1:1", "105:1:3", "20:40:13", "1:7:2", "102:3:2"] {
            for use in try small(place)?.uses ?? [] {
                XCTAssertNotNil(use.example.phrase, "\(place): \(use.title)")
                XCTAssertFalse(use.example.phrase?.before.isEmpty ?? true, "\(place): \(use.title) shows no small word")
            }
        }
    }

    @MainActor
    func testTheEndingSaysWho() async throws {
        await QuranData.shared.waitUntilLoaded()
        func doer(_ place: String) throws -> WordDoer? {
            let location = location(place), tokens = EndingExample.tokens(surah: location.surah, ayah: location.ayah), word = tokens[location.token]
            return WordDoer(ending: try ending(place), word: word, grammar: WordGrammarStore.shared.grammar(surah: location.surah, ayah: location.ayah, token: location.token, tokenText: word))
        }
        let reached = try XCTUnwrap(doer("18:76:9"))
        XCTAssertEqual(reached.own, "2MS")
        XCTAssertEqual(reached.rows.map(\.word), ["بَلَغۡتُ", "بَلَغۡتَ", "بَلَغۡتِ", "بَلَغۡنَا", "بَلَغۡتُمۡ", "بَلَغۡنَ"])
        XCTAssertEqual(reached.short.map(\.id), ["1S", "2MS", "2FS"])

        // The word's own row is the word itself, everywhere it is shown.
        var shown = 0, wrong: [String] = []
        for place in WordEndingStore.shared.words(where: { $0.job.hasPrefix("past_") }) {
            let key = EndingExample(location: place, before: 0).id
            guard let doer = try doer(key), let own = doer.rows.first(where: { $0.id == doer.own }) else { continue }
            shown += 1
            let word = EndingExample.tokens(surah: place.surah, ayah: place.ayah)[place.token]
            if !SmallWord.bare(word).hasSuffix(SmallWord.bare(own.word)) { wrong.append("\(key) \(word) \(own.word)") }
            XCTAssertFalse(doer.rows.contains { $0.meaning.isEmpty })
        }
        XCTAssertEqual(wrong, [])
        XCTAssertGreaterThan(shown, 1_000)
        print("WHO DID IT \(shown)")
    }

    /// Abu, 2027-01-01: "like من بعدُ and بعدِ and بعدِهم".
    @MainActor
    func testTheSameWordInItsOtherEndings() async throws {
        await QuranData.shared.waitUntilLoaded()
        func rows(_ place: String) throws -> [WordOtherEndings.Row] { WordOtherEndings.rows(for: location(place), ending: try ending(place)) }
        let after = try rows("30:4:8")
        print("SAME WORD \(after.map { "\($0.title) | \($0.reason) | \($0.example.phrase?.word ?? "") \($0.example.id)" })")
        XCTAssertTrue(after.contains { $0.isOwn && $0.title == "A ḍammah" })
        for title in ["A fatḥah", "A kasrah", "A fatḥah before a pronoun", "A kasrah before a pronoun"] { XCTAssertTrue(after.contains { $0.title == title }, title) }
        XCTAssertEqual(after.filter(\.isOwn).count, 1)
        XCTAssertTrue(after.allSatisfy { SmallWord.bare($0.example.phrase?.word ?? "").contains("بعد") })

        XCTAssertFalse(try rows("2:2:1").contains { ($0.example.phrase?.word ?? "").contains("كُتُب") }, "“books” is another word than “book”")
        let knows = try rows("2:255:26")
        XCTAssertEqual(knows.map(\.title), ["A ḍammah", "A fatḥah", "A sukūn"], "يَعۡلَمُ, يَعۡلَمَ, يَعۡلَمۡ")
        let believers = try rows("23:1:2")
        XCTAssertEqual(believers.map(\.title), ["A wāw", "A yāʾ"])

        let more = EndingMoreLikeIt.examples(for: location("18:76:9"), ending: try ending("18:76:9"), small: try small("18:76:9"))
        XCTAssertEqual(more.count, EndingMoreLikeIt.shown)
        for example in more {
            XCTAssertEqual(try small(example.id)?.id, "qad-past", example.id)
            XCTAssertNotEqual(example.id, "18:76:9")
        }
    }

    /// The cards below the fold are looked up as the page opens: soon enough to be there before a reader scrolls down,
    /// for the commonest words of the Quran too.
    @MainActor
    func testTheLowerCardsAreFoundInTime() async throws {
        await QuranData.shared.waitUntilLoaded()
        for place in ["1:1:1", "1:2:2", "2:30:1", "18:76:9", "2:11:6", "112:1:0", "30:4:8", "2:255:26"] {
            let location = location(place), ending = try ending(place), small = try small(place)
            var start = Date()
            let more = EndingMoreLikeIt.examples(for: location, ending: ending, small: small)
            let first = Date().timeIntervalSince(start)
            start = Date()
            let same = WordOtherEndings.rows(for: location, ending: ending)
            let second = Date().timeIntervalSince(start)
            print("LOOKUP \(place): more \(more.count) in \(Int(first * 1000)) ms, same \(same.count) in \(Int(second * 1000)) ms: \(same.map { "\($0.title) \($0.example.phrase?.word ?? "") \($0.example.id)" }.joined(separator: "; "))")
            XCTAssertLessThan(first + second, 8, place)
        }
    }

    func testTheApprovedSentences() throws {
        let approved: [(String, String, ArabicGrammarTopic)] = [
            ("1:5:1", "Nothing before it changes it, so it keeps its own ending: a ḍammah.", .moods),
            ("2:255:8", "It keeps its ḍammah. The لَا before it only says “not”, and that لَا changes nothing.", .moods),
            ("2:3:1", "It keeps its nūn, because nothing before it changes it. After و, “they”, the nūn stands in place of a ḍammah.", .fiveVerbs),
            ("2:142:16", "Nothing before it changes it, so a ḍammah is due. It does not show, because a ḍammah is too heavy to say on a yāʾ at the end.", .weakVerbs),
            ("2:24:4", "Its nūn dropped because of the لَن before it. Without that, it is تَفۡعَلُونَ.", .fiveVerbs),
            ("112:3:1", "It ends in a sukūn because of the لَمۡ before it.", .moods),
            ("98:1:1", "The لَمۡ before it gives it a sukūn. The kasrah is only there to join it to the next word.", .moods),
            ("2:228:1", "This nūn means “they”, the women. It is the doer, not an ending, so it never drops.", .present),
            ("33:32:9", "This nūn means “you”, said to women. It is the doer, not an ending, so it never drops.", .present),
            ("96:2:0", "A past verb never changes for the word before it. For “he” it ends in a fatḥah.", .verb),
            ("96:1:0", "A command never changes for the word before it. To one man it ends in a sukūn.", .verb),
            ("113:2:1", "It ends in a kasrah because of the مِن before it.", .endings),
            ("2:2:1", "It ends in a ḍammah, and scholars explain it in two ways. Both give a ḍammah.", .nominal),
            ("112:1:1", "A pronoun never changes its ending. It is هُوَ wherever it stands.", .pronouns),
        ]
        for (place, sentence, lesson) in approved {
            let ending = try ending(place)
            XCTAssertEqual(plain(ending.sentence), sentence, place)
            XCTAssertEqual(ending.lesson, lesson, place)
        }
        XCTAssertEqual(try ending("2:2:1").reasonDetails.map(plain),
                       ["One: It names what ذَٰلِكَ points at.", "Two: It is what the sentence tells about ذَٰلِكَ."])
        XCTAssertEqual(try ending("110:1:2").state, .marfu, "نَصۡرُ, the doer of جَآءَ")
        XCTAssertTrue(plain(try ending("110:1:2").sentence).hasPrefix("It ends in a ḍammah because it is the doer of جَآءَ"))
        XCTAssertTrue(plain(try ending("29:44:2").sentence).hasSuffix("A plural in -āt never takes one: it takes a kasrah instead."))
    }

    /// The case or mood on the Grammar tab and the reason above it never contradict each other.
    @MainActor
    func testTheGrammarPackAgreesWithTheReason() async {
        await QuranData.shared.waitUntilLoaded()
        let states: [(String, WordEnding.State)] = [("NOM", .marfu), ("ACC", .mansub), ("GEN", .majrur), ("MOOD:IND", .marfu), ("MOOD:SUBJ", .mansub), ("MOOD:JUS", .majzum)]
        var compared = 0
        var apart: [String] = []
        for surah in QuranData.shared.quran {
            for ayah in surah.ayahs {
                for (index, token) in WordTokens.tokens(in: ayah.rawArabicText(surahId: surah.id, qiraahOverride: "")).enumerated() {
                    guard let ending = WordEndingStore.shared.ending(at: WordLocation(surah: surah.id, ayah: ayah.id, token: index)), ending.state != .fixed,
                          let stem = WordGrammarStore.shared.grammar(surah: surah.id, ayah: ayah.id, token: index, tokenText: token)?.stem,
                          let state = states.first(where: { stem.features.contains($0.0) })?.1 else { continue }
                    compared += 1
                    if state != ending.state { apart.append("\(surah.id):\(ayah.id):\(index)") }
                }
            }
        }
        XCTAssertGreaterThan(compared, 30_000)
        XCTAssertEqual(apart, [], "the Grammar tab names one state and the reason another")
    }

    /// أَلِيمُۢ بِمَا: the mushaf writes the tanwīn as one vowel and a small meem.
    func testTheSmallMeemIsATanwin() throws {
        let ending = try ending("2:10:8")
        XCTAssertTrue(ending.hasSmallMeem)
        XCTAssertTrue(plain(ending.sentence).contains("a ḍammah with tanwīn"), plain(ending.sentence))
    }

    /// Where the sources do not settle a reason the card says so, and does not pick one.
    func testAnUnsettledReasonIsSaid() throws {
        XCTAssertTrue(try ending("43:88:0").sentence.contains("do not settle it"))
        XCTAssertTrue(try ending("25:69:0").sentence.contains("more than one way"))
    }

    // MARK: The small letters

    private func smallLetters(_ place: String) -> [SmallLetter] {
        let at = EndingExample(place).location
        let tokens = EndingExample.tokens(surah: at.surah, ayah: at.ayah)
        guard tokens.indices.contains(at.token) else { return [] }
        let grammar = WordGrammarStore.shared.grammar(surah: at.surah, ayah: at.ayah, token: at.token, tokenText: tokens[at.token])
        return SmallLetter.all(in: tokens[at.token], grammar: grammar, next: tokens[(at.token + 1)...].first { !$0.isEmpty })
    }

    /// The same small letter for two reasons: the long vowel of “him”, or a letter of the word.
    @MainActor
    func testASmallLetterSaysWhyItIsThere() async {
        await QuranData.shared.waitUntilLoaded()
        let expected: [(String, SmallLetter.Kind, SmallLetter.Reason)] = [
            ("2:37:7", .waw, .him), ("2:251:4", .waw, .inWord), ("81:8:1", .waw, .inWord),
            ("2:22:12", .yaa, .him), ("6:138:1", .yaa, .this), ("25:69:6", .yaa, .himAfterStill), ("2:258:17", .yaa, .inWord),
            ("2:124:3", .yaa, .ibrahim), ("27:36:7", .yaa, .me), ("106:2:0", .yaa, .longI),
            ("2:2:1", .alif, .leftOut), ("2:2:0", .alif, .everyday), ("2:5:1", .alif, .onYaa), ("2:3:4", .alif, .onWaw), ("2:21:0", .alif, .calling),
            ("2:3:6", .alif, .we), ("2:72:3", .alif, .seat), ("21:88:6", .nun, .twoNuns),
            ("2:27:4", .mim, .stillNun), ("2:33:2", .mim, .nunInside), ("2:95:7", .mim, .tanween),
            ("2:245:13", .sin, .readSin), ("52:37:6", .sin, .either), ("75:27:1", .sin, .silence), ("69:28:3", .sin, .silenceOrJoin),
        ]
        for (place, kind, reason) in expected {
            XCTAssertTrue(smallLetters(place).contains { $0.kind == kind && $0.reason == reason }, "\(place): \(smallLetters(place).map(\.id))")
        }
        // هَٰٓأَنتُمۡ is not “O”, and the madd in أَتُحَٰٓجُّوٓنِّي is for a doubled letter.
        XCTAssertFalse(smallLetters("47:38:0").contains { $0.reason == .calling })
        XCTAssertEqual(smallLetters("47:38:0").first?.longer, .hamzah)
        XCTAssertTrue(smallLetters("2:2:4").isEmpty)
    }

    /// Every word of the Quran with a small letter gets a card for it, and what the card writes has none of it left.
    @MainActor
    func testEverySmallLetterOfTheQuranHasItsReason() async {
        await QuranData.shared.waitUntilLoaded()
        let kinds: [UInt32: SmallLetter.Kind] = [0x0670: .alif, 0x06E5: .waw, 0x06E6: .yaa, 0x06E7: .yaa, 0x06E8: .nun, 0x06E2: .mim, 0x06ED: .mim, 0x06DC: .sin]
        var words = 0
        for surah in 1...114 {
            autoreleasepool {
                for ayah in 1...(QuranData.shared.surah(surah)?.numberOfAyahs ?? 0) {
                    let tokens = EndingExample.tokens(surah: surah, ayah: ayah)
                    for (index, word) in tokens.enumerated() {
                        let wanted = Set(word.unicodeScalars.compactMap { kinds[$0.value] })
                        guard !wanted.isEmpty else { continue }
                        words += 1
                        let grammar = WordGrammarStore.shared.grammar(surah: surah, ayah: ayah, token: index, tokenText: word)
                        let found = SmallLetter.all(in: word, grammar: grammar, next: tokens[(index + 1)...].first { !$0.isEmpty })
                        XCTAssertEqual(Set(found.map(\.kind)), wanted, "\(surah):\(ayah):\(index) \(word)")
                        for letter in found {
                            if let full = SmallLetter.full(word, kind: letter.kind) {
                                XCTAssertFalse(full.unicodeScalars.contains { kinds[$0.value] == letter.kind }, "\(surah):\(ayah):\(index) \(word) \(full)")
                            }
                            if letter.dropsAtAStop { XCTAssertNotEqual(SmallLetter.stopped(word), word, "\(surah):\(ayah):\(index)") }
                        }
                    }
                }
            }
        }
        XCTAssertGreaterThan(words, 11_000)
    }

    @MainActor
    func testEverySmallLetterExampleSaysWhatItsRowSays() async {
        await QuranData.shared.waitUntilLoaded()
        for kind in SmallLetter.Kind.allCases {
            for use in SmallLetter.uses(kind) {
                XCTAssertNotNil(use.example.phrase, use.title)
                let reasons = Set(smallLetters(use.example.id).filter { $0.kind == kind }.map(\.reason))
                if use.reasons.isEmpty { XCTAssertTrue(reasons.isEmpty, use.title) } else { XCTAssertFalse(reasons.isDisjoint(with: use.reasons), use.title) }
            }
        }
    }
}
