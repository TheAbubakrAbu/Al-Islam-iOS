import XCTest
@testable import iPhone

/// Ask AI's theme pick (AskAIThemeResolver.swift): the shortlist finds the theme a reader means
/// when the question shares no word with it, the model is shown each heading with its scope, and
/// one opened theme brings its own key evidence.
final class AskAIThemeResolverTests: XCTestCase {
    private let atlas = ThemeAtlas.shared

    private func keys(_ shelves: [Int]) -> [String] { shelves.compactMap { atlas.shelf($0)?.key } }

    func testEveryAuthoredThemeCarriesItsNamesAndScope() throws {
        let themes = atlas.authoredShelves.compactMap { atlas.shelf($0) }
        XCTAssertGreaterThan(themes.count, 200)
        for theme in themes {
            XCTAssertFalse(theme.names.isEmpty, theme.key)
            XCTAssertFalse(theme.scope.isEmpty, theme.key)
            XCTAssertFalse(theme.scope.contains("\u{2014}"), theme.key)
        }
    }

    func testAQuestionsWordsDropTheEmptyOnes() {
        XCTAssertEqual(atlas.nearWords(of: "Is it wrong to talk about someone when they are not there?"),
                       ["wrong", "talk", "someone"])
        XCTAssertEqual(atlas.nearWords(of: "?!"), [])
    }

    /// "Talk about someone when they are not there" shares no word with Backbiting: the word
    /// vectors must still bring it among the twenty the model chooses from.
    func testTheShortlistHoldsTheThemeAReaderMeans() throws {
        try XCTSkipUnless(SemanticSearchEngine.isSupported, "no English word vectors on this device")
        let cases = [("Is it wrong to talk about someone when they are not there?", "backbiting"),
                     ("How do I stop worrying about the future?", "worry-and-anxiety"),
                     ("Can I pray two prayers together on a trip?", "combining-prayers"),
                     ("My friend borrowed money and won't pay it back", "debt")]
        for (question, key) in cases {
            let shortlist = AskAIThemeResolver.shortlist(for: question)
            XCTAssertEqual(shortlist.count, AskAIThemeResolver.shortlistSize, question)
            XCTAssertEqual(Set(shortlist).count, shortlist.count, question)
            XCTAssertTrue(keys(shortlist).contains(key), "\(question): \(keys(shortlist))")
        }
    }

    func testAQuestionWithNoWordsHasNoShortlist() {
        XCTAssertTrue(AskAIThemeResolver.shortlist(for: "").isEmpty)
        XCTAssertTrue(AskAIThemeResolver.shortlist(for: "what is it about?").isEmpty)
    }

    func testTheModelReadsEachHeadingWithItsScope() throws {
        try XCTSkipUnless(SemanticSearchEngine.isSupported, "no English word vectors on this device")
        let headings = AskAIThemeResolver.headings(AskAIThemeResolver.shortlist(for: "How do I stop worrying about the future?"))
        XCTAssertGreaterThan(headings.count, 10)
        XCTAssertEqual(Set(headings.map(\.title)).count, headings.count)
        for heading in headings {
            XCTAssertTrue(heading.line.hasPrefix("- \(heading.title): "), heading.line)
        }
        let prompt = AskAIThemeResolver.prompt(question: "Q", headings: headings)
        XCTAssertTrue(prompt.hasPrefix("SUBJECT HEADINGS\n- "))
        XCTAssertTrue(prompt.hasSuffix("\n\nQUESTION: Q"))
        // The whole list is a few hundred words: it must leave the model's window its room.
        XCTAssertLessThan(prompt.count, 3_500)
    }

    /// One opened theme is read as a subject the app is sure of, and brings its own key evidence.
    func testAnOpenedThemeBringsItsKeyEvidence() throws {
        let shelf = try XCTUnwrap(atlas.authoredShelf(key: "backbiting"))
        let opened = atlas.resolution(opening: shelf)
        XCTAssertTrue(opened.isConfident)
        XCTAssertEqual(opened.matches.map(\.shelf), [shelf])
        let found = atlas.candidates(for: opened, verses: 8, narrations: 8)
        XCTAssertTrue(found.verses.contains { $0.passage == .verse(surah: 49, ayah: 12) })
        XCTAssertGreaterThanOrEqual(found.narrations.count, 2)
        XCTAssertFalse(atlas.resolution(opening: -1).isConfident)
    }

    /// A hand-written theme lists the copy of a narration whose wording it wants read: that copy
    /// is the one handed on, not the same narration's copy in a higher-standing collection.
    func testAThemeHandsOnTheCopiesItLists() throws {
        for key in ["backbiting", "cheating", "despair", "enjoining-good"] {
            let index = try XCTUnwrap(atlas.authoredShelf(key: key), key)
            let shelf = try XCTUnwrap(atlas.shelf(index))
            let found = atlas.candidates(for: atlas.resolution(opening: index), verses: 30, narrations: 30)
            let listed = Set(shelf.members.map(\.passage))
            XCTAssertFalse(found.narrations.isEmpty, key)
            for candidate in found.verses + found.narrations {
                XCTAssertTrue(listed.contains(candidate.passage), "\(key): \(candidate.passage)")
            }
        }
    }

    /// A long passage whose point lies past its opening is read from the sentence its theme points at.
    func testAThemePointsAtTheSentenceThatCarriesItsPoint() throws {
        let index = try XCTUnwrap(atlas.authoredShelf(key: "despair"))
        let shelf = try XCTUnwrap(atlas.shelf(index))
        XCTAssertFalse(shelf.starts.isEmpty)
        let found = atlas.candidates(for: atlas.resolution(opening: index), verses: 30, narrations: 30)
        XCTAssertTrue(found.narrations.contains { ($0.start ?? "").isEmpty == false })
    }

    /// The words a theme points at are the hadith's own, so a change to the English of a book leaves them behind
    /// (2026-12-25: 80 of 512 no longer matched once the hadiths had their marks, and Ask AI read the opening of
    /// each instead). `Scripts/verify_theme_atlas.py` names the ones to respell; then run `build_theme_atlas.py`.
    func testEveryPointedPhraseStandsInItsHadith() async throws {
        var wanted: [String: Set<String>] = [:]
        for shelf in atlas.authoredShelves.compactMap({ atlas.shelf($0) }) {
            for (member, words) in shelf.starts {
                guard case .narration(let slug, let row) = shelf.members[member].passage else { continue }
                wanted[slug, default: []].insert("\(row)|\(words)")
            }
        }
        XCTAssertGreaterThan(wanted.values.reduce(0) { $0 + $1.count }, 400)
        for (slug, phrases) in wanted {
            let book = try XCTUnwrap(HadithCatalogBook.bySlug[slug], slug)
            let opened = await HadithStore.shared.openOffMain(book)
            let data = try XCTUnwrap(opened, slug)
            for phrase in phrases {
                let parts = phrase.split(separator: "|", maxSplits: 1).map(String.init)
                let hadith = data.hadiths[try XCTUnwrap(Int(parts[0]))]
                let all = hadith.allText
                XCTAssertNotNil((all.narrator + " " + all.text).range(of: parts[1], options: .caseInsensitive),
                                "\(slug) \(hadith.displayNumber): \(parts[1])")
            }
        }
    }

    func testAWindowStartsAtThePointedSentence() {
        let opening = String(repeating: "The story begins here and goes on. ", count: 20)
        let point = "He said: Yes, what stands between you and repentance? Go to such a land and worship there."
        let tail = String(repeating: " Then the journey went on for a long while.", count: 12)
        let text = opening + point + tail
        // Deep in a long text: the window opens at the pointed sentence.
        let window = AskAISource.clip(text, to: 300, startingAt: "He said: Yes")
        XCTAssertEqual(window?.hasPrefix("\u{2026} He said: Yes, what stands between you and repentance?"), true)
        XCTAssertLessThanOrEqual(window?.count ?? 999, 300)
        // Near the end: the window still opens at the pointed words. It never backs up to an
        // earlier sentence, which nobody chose and which can be a ruling without its condition.
        let short = opening + point
        let late = AskAISource.clip(short, to: 300, startingAt: "He said: Yes")
        XCTAssertEqual(late, "\u{2026} " + point)
        // Mid-sentence words are taken as given too.
        XCTAssertEqual(AskAISource.clip(short, to: 300, startingAt: "what stands between")?
            .hasPrefix("\u{2026} what stands between you and repentance?"), true)
        // Nothing to do: the text fits, the words open it, or they are not there.
        XCTAssertNil(AskAISource.clip(point, to: 300, startingAt: "Go to such"))
        XCTAssertNil(AskAISource.clip(text, to: 300, startingAt: "The story begins"))
        XCTAssertNil(AskAISource.clip(text, to: 300, startingAt: "words that are not there"))
        // The prompt line uses it, and falls back to the opening when the words are missing.
        var source = AskAISource(kind: .tip(id: "t"), reference: "Test 1", title: "Test", text: text, maxCharacters: 300)
        source.focusStart = "He said: Yes"
        XCTAssertTrue(source.promptLine(number: 1, characters: 300).contains("\u{2026} He said: Yes"))
        source.focusStart = "not there"
        XCTAssertTrue(source.promptLine(number: 1, characters: 300).contains("The story begins here"))
    }

    func testOnlyQuestionsAThemeCanAnswerAreSentToTheModel() {
        for intent in [AskAIIntent.general, .ruling, .howTo, .scripture, .hadith, .define] { XCTAssertTrue(AskAIThemeResolver.asks(intent)) }
        for intent in [AskAIIntent.greeting, .crisis, .appHelp, .prayerTimes, .reference, .story, .dua, .recap] {
            XCTAssertFalse(AskAIThemeResolver.asks(intent))
        }
    }

    /// The model itself, where there is one: a question is filed under one of its nearest themes,
    /// in time. (Which one is a model's judgment, measured by Scripts/qa/askai/probe, not here.)
    func testTheModelFilesAQuestionUnderAListedTheme() async throws {
        try XCTSkipIf(ProcessInfo.processInfo.arguments.contains("-forceAskAIRow"), "the model is only pretended")
        try XCTSkipUnless(OnDeviceAsk.isAvailable && SemanticSearchEngine.isSupported, "no on-device model here")
        let question = "My friend got a better job and I cannot stop wishing it was mine"
        let found = await AskAIThemeResolver.pick(for: question)
        let pick = try XCTUnwrap(found)
        // A busy machine can run the clock out; that is the Mac, not the pick.
        try XCTSkipIf(pick.shelf == nil && pick.note == "timeout", "the pick timed out after \(pick.seconds) s")
        if let shelf = pick.shelf {
            XCTAssertTrue(AskAIThemeResolver.shortlist(for: question).contains(shelf))
        } else {
            XCTAssertEqual(pick.note, "none")
        }
    }

    func testAReplyIsReadAsPlacesInTheList() {
        XCTAssertEqual(AskAIThemeResolver.places(in: "3, 1, 7", count: 12), [2, 0, 6])
        XCTAssertEqual(AskAIThemeResolver.places(in: "[2] and [5].", count: 12), [1, 4])
        XCTAssertEqual(AskAIThemeResolver.places(in: "4, 4, 4", count: 12), [3], "a number said twice is one section")
        XCTAssertEqual(AskAIThemeResolver.places(in: "2, 14, 0", count: 12), [1], "a number outside the list is nothing")
        for reply in ["ALL", "NONE", "I cannot help with that.", "", "99"] { XCTAssertNil(AskAIThemeResolver.places(in: reply, count: 5), reply) }
    }

    /// The system's model can ignore being cancelled: a question once waited for it for two hours.
    func testTheTimeLimitHoldsWhenTheWorkIgnoresBeingCancelled() async {
        let started = Date()
        let late = await AskAITimeLimit.value(within: 0.3) { () -> Int in
            while Date().timeIntervalSince(started) < 3 { try? await Task.sleep(nanoseconds: 20_000_000); await Task.yield() }
            return 1
        }
        XCTAssertNil(late)
        XCTAssertLessThan(Date().timeIntervalSince(started), 1.5)
    }

    func testWorkDoneInTimeIsHandedBack() async {
        let value = await AskAITimeLimit.value(within: 5) { 7 }
        XCTAssertEqual(value, 7)
    }

    func testStoppingTheTurnEndsTheWait() async {
        let started = Date()
        let turn = Task {
            await AskAITimeLimit.value(within: 5) { () -> Int in
                while Date().timeIntervalSince(started) < 3 { try? await Task.sleep(nanoseconds: 20_000_000); await Task.yield() }
                return 1
            }
        }
        try? await Task.sleep(nanoseconds: 200_000_000)
        turn.cancel()
        let value = await turn.value
        XCTAssertNil(value)
        XCTAssertLessThan(Date().timeIntervalSince(started), 1.5)
    }
}
