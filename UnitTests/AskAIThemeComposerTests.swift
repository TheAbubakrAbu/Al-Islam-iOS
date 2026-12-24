import XCTest
@testable import iPhone

/// A theme's answer, set down from the words written ahead of time (ThemeAnswerText.swift,
/// AskAIThemeComposer.swift): the pack against the Atlas, and what a question, Go Deeper and a
/// follow-up get. No model is asked anything.
@MainActor
final class AskAIThemeComposerTests: XCTestCase {
    private typealias Composer = AskAIThemeComposer

    private func shelf(_ key: String) throws -> Int { try XCTUnwrap(ThemeAtlas.shared.authoredShelf(key: key), key) }

    private func question(_ text: String, after topic: String? = nil) -> AskAIQuestion {
        AskAIQuestion.analyze(text, previousTopic: topic, hasHistory: topic != nil)
    }

    private func isVerse(_ source: AskAISource) -> Bool {
        if case .ayah = source.kind { return true }
        return false
    }

    /// Every number points at a passage, no passage has two, and every section shows something.
    private func check(_ composed: Composer.Composed, _ name: String) {
        let answer = composed.answer
        let places = 1...max(1, composed.sources.count)
        XCTAssertEqual(Set(composed.sources.map(\.reference)).count, composed.sources.count, name)
        for sentence in answer.opening + answer.sections.flatMap(\.sentences) {
            XCTAssertFalse(sentence.text.isEmpty, name)
            XCTAssertTrue(sentence.numbers.allSatisfy(places.contains), "\(name): \(sentence)")
        }
        for section in answer.sections {
            XCTAssertFalse(section.rows.isEmpty, "\(name): \(section.label)")
            let rows = Set(section.rows.map(\.number))
            XCTAssertEqual(rows.count, section.rows.count, name)
            for row in section.rows {
                XCTAssertTrue(places.contains(row.number), name)
                XCTAssertFalse(row.words.isEmpty, "\(name): \(section.label), \(composed.sources[row.number - 1].reference)")
            }
            // A section's sentences rest on passages shown under it.
            XCTAssertTrue(section.sentences.flatMap(\.numbers).allSatisfy(rows.contains), "\(name): \(section.label)")
        }
        // What scholars say guards every section it is written in, and is said once in one answer.
        let unnumbered = (answer.opening + answer.sections.flatMap(\.sentences)).filter { $0.numbers.isEmpty }.map(\.text)
        XCTAssertEqual(Set(unnumbered).count, unnumbered.count, "\(name): \(unnumbered)")
        XCTAssertEqual(Set(answer.sections.map(\.id)).count, answer.sections.count, name)
        XCTAssertTrue(Set(answer.sections.map(\.id)).isDisjoint(with: answer.remaining), name)
        XCTAssertGreaterThanOrEqual(answer.total, answer.shown, name)
    }

    // MARK: The pack

    /// Every theme that has words can answer, and each of its sections has a sentence that rests on a passage.
    func testEveryThemeHasItsWords() throws {
        let atlas = ThemeAtlas.shared
        let themes = atlas.authoredShelves.compactMap { atlas.shelf($0) }
        XCTAssertGreaterThan(themes.count, 300)
        let written = Set(ThemeAnswerText.keys())
        // A theme without words is still found, and the model writes its answer: none that has them
        // may lose them.
        XCTAssertEqual(written.count, 364)
        XCTAssertEqual(written.subtracting(themes.map(\.key)), [], "words without a theme")
        for theme in themes where written.contains(theme.key) {
            guard let text = ThemeAnswerText.load(key: theme.key) else { XCTFail("\(theme.key) cannot be read"); continue }
            XCTAssertEqual(text.sections.count, theme.facets.count, theme.key)
            XCTAssertFalse(text.opening.isEmpty, theme.key)
            for (index, section) in text.sections.enumerated() where theme.facets.indices.contains(index) {
                let members = Set(theme.facets[index].members.map { theme.members[$0].passage })
                XCTAssertTrue(section.sentences.contains { !$0.passages.isEmpty }, "\(theme.key): \(theme.facets[index].label)")
                XCTAssertTrue(section.sentences.flatMap(\.passages).allSatisfy(members.contains), "\(theme.key): \(theme.facets[index].label)")
                XCTAssertTrue(section.words.allSatisfy { members.contains($0.passage) && !$0.text.isEmpty }, "\(theme.key): \(theme.facets[index].label)")
            }
        }
    }

    /// A view of scholars leads to the IslamQA answer that sets it out; a theme for someone in danger, or
    /// losing their faith, leads nowhere. (That every view has its source is Scripts/check_theme_sentences.py's to check.)
    func testAViewOfScholarsLeadsToItsSource() throws {
        var views = 0
        let atlas = ThemeAtlas.shared
        for key in ThemeAnswerText.keys() {
            let text = try XCTUnwrap(ThemeAnswerText.load(key: key), key)
            let isGentle = ["striking-and-discord", "apostasy"].contains(key) || atlas.authoredShelf(key: key).flatMap { atlas.shelf($0)?.standsAlone } == true
            for sentence in text.opening + text.sections.flatMap(\.sentences) {
                if isGentle { XCTAssertNil(sentence.explained, "\(key): \(sentence.text)"); continue }
                guard let page = sentence.explained else { continue }
                views += 1
                XCTAssertNotNil(page.range(of: #"^([a-z]+/)?\d+$"#, options: .regularExpression), "\(key): \(page)")
                XCTAssertEqual(AskAIThemeAnswer.IslamQA.url(page)?.host, "islamqa.info", page)
            }
        }
        XCTAssertGreaterThan(views, 300)
    }

    func testASectionLeadsToEachAnswerOnce() {
        func sentence(_ text: String, _ page: String?) -> AskAIThemeAnswer.Sentence { .init(text: text, numbers: [], explained: page) }
        let section = AskAIThemeAnswer.Section(id: 0, label: "", sentences: [sentence("a", "249"), sentence("b", nil), sentence("c", "249"), sentence("d", "articles/60")], rows: [])
        XCTAssertEqual(section.pages, ["249", "articles/60"])
        let answer = AskAIThemeAnswer(key: "", title: "", opening: [sentence("e", "249"), sentence("f", "13810")], sections: [section], remaining: [], total: 0)
        XCTAssertEqual(answer.openingPages, ["13810"])
        XCTAssertEqual(answer.pages, ["249", "13810", "articles/60"])
        XCTAssertEqual(AskAIThemeAnswer.IslamQA.url("249")?.absoluteString, "https://islamqa.info/en/answers/249")
        XCTAssertEqual(AskAIThemeAnswer.IslamQA.url("articles/60")?.absoluteString, "https://islamqa.info/en/articles/60")
        XCTAssertEqual(AskAIThemeAnswer.IslamQA.number("articles/60"), "60")
        let shared = AskAIText.shareText(answer: "a", cited: [], allSources: [], pages: answer.pages)
        XCTAssertTrue(shared.contains("https://islamqa.info/en/answers/249"), shared)
    }

    /// An answer kept from before sentences named their source still opens.
    func testAnOlderAnswerIsStillRead() throws {
        let kept = #"{"text":"Scholars differ.","numbers":[]}"#
        let sentence = try JSONDecoder().decode(AskAIThemeAnswer.Sentence.self, from: Data(kept.utf8))
        XCTAssertNil(sentence.explained)
    }

    func testEveryThemeIsLaidOut() async throws {
        let atlas = ThemeAtlas.shared
        let written = Set(ThemeAnswerText.keys())
        for index in atlas.authoredShelves {
            let theme = try XCTUnwrap(atlas.shelf(index))
            guard written.contains(theme.key) else { continue }
            guard let composed = await Composer.answer(opening: index, scope: .everything) else { XCTFail(theme.key); continue }
            check(composed, theme.key)
            XCTAssertTrue(composed.answer.isWhole, theme.key)
            XCTAssertEqual(composed.answer.sections.count + composed.answer.remaining.count, theme.facets.count, theme.key)
        }
    }

    // MARK: A question

    func testABroadAnswerHasItsOpeningAndASpecificOneItsSections() async throws {
        let mercy = try shelf("mercy")
        let found1 = await Composer.answer(to: question("What does Islam say about mercy?"), theme: mercy, leading: [], scope: .everything)
        let broad = try XCTUnwrap(found1)
        check(broad, "broad")
        XCTAssertFalse(broad.answer.opening.isEmpty)
        XCTAssertEqual(broad.answer.sections.count, Composer.sectionsAtOnce)
        XCTAssertTrue(broad.sources.contains(where: isVerse)); XCTAssertTrue(broad.sources.contains { !isVerse($0) })
        XCTAssertTrue(broad.answer.text.contains("[1]"))

        let found2 = await Composer.answer(to: question("Does Allah show mercy to animals?"), theme: mercy, leading: [2], scope: .everything)
        let specific = try XCTUnwrap(found2)
        check(specific, "specific")
        XCTAssertFalse(specific.answer.isWhole)
        XCTAssertEqual(specific.answer.sections.map(\.id), [2])
        XCTAssertFalse(specific.answer.remaining.contains(2))
    }

    /// The library asked for is the library answered from.
    func testTheReaderGetsTheBookTheyAskedFor() async throws {
        let patience = try shelf("patience")
        let found1 = await Composer.answer(to: question("What does the Quran say about patience?"), theme: patience, leading: [], scope: .everything)
        let quran = try XCTUnwrap(found1)
        check(quran, "quran")
        XCTAssertTrue(quran.sources.allSatisfy(isVerse))
        let found2 = await Composer.answer(to: question("What does Islam say about patience?"), theme: patience, leading: [], scope: .hadith)
        let hadith = try XCTUnwrap(found2)
        check(hadith, "hadith")
        XCTAssertFalse(hadith.sources.contains(where: isVerse))
        let none = await Composer.answer(to: question("What does Islam say about patience?"), theme: patience, leading: [], scope: .articles)
        XCTAssertNil(none)
        // The Quran is what a question about reading it is about, not the book to answer from.
        let reading = try shelf("reciting-quran")
        let found3 = await Composer.answer(to: question("What is the reward for reading Quran?"), theme: reading, leading: [], scope: .everything)
        let reward = try XCTUnwrap(found3)
        check(reward, "reading")
        XCTAssertTrue(reward.sources.contains { !isVerse($0) })
        XCTAssertTrue(reward.answer.sections.allSatisfy { !$0.sentences.isEmpty })
        XCTAssertEqual(reward.answer.side, .both)
        let found4 = await Composer.answer(to: question("What does the Quran say about parables in the Quran?"), theme: try shelf("parables-of-the-quran"), leading: [], scope: .everything)
        XCTAssertTrue(try XCTUnwrap(found4).sources.allSatisfy(isVerse))
    }

    // MARK: Going on

    func testGoDeeperKeepsWhatIsThere() async throws {
        let first = await Composer.answer(opening: try shelf("mercy"), scope: .everything)
        var composed = try XCTUnwrap(first)
        let opening = composed
        var rounds = 0
        while !composed.answer.remaining.isEmpty {
            let next = await Composer.deeper(composed.answer, sources: composed.sources)
            let deeper = try XCTUnwrap(next)
            check(deeper, "round \(rounds)")
            XCTAssertEqual(Array(deeper.sources.prefix(composed.sources.count)).map(\.reference), composed.sources.map(\.reference))
            XCTAssertEqual(Array(deeper.answer.sections.prefix(composed.answer.sections.count)), composed.answer.sections)
            XCTAssertLessThan(deeper.answer.remaining.count, composed.answer.remaining.count)
            composed = deeper
            rounds += 1
            XCTAssertLessThan(rounds, 10)
        }
        XCTAssertGreaterThan(rounds, 0)
        XCTAssertEqual(composed.answer.opening, opening.answer.opening)
        let end = await Composer.deeper(composed.answer, sources: composed.sources)
        XCTAssertNil(end)
    }

    func testAFollowUpStaysInsideTheTheme() async throws {
        let mercy = try shelf("mercy")
        let first = await Composer.answer(opening: mercy, scope: .everything)
        let open = try XCTUnwrap(first)
        for text in ["tell me more", "more", "go deeper", "what else?"] {
            let next = await Composer.answer(followUp: question(text, after: "mercy"), in: open.answer, scope: .everything)
            let more = try XCTUnwrap(next, text)
            check(more, text)
            XCTAssertEqual(more.answer.sections.first?.id, open.answer.remaining.first, text)
        }
        let labels = try XCTUnwrap(ThemeAtlas.shared.shelf(mercy)).facets.map(\.label)
        let animals = try XCTUnwrap(labels.firstIndex { $0.lowercased().contains("animal") })
        let next = await Composer.answer(followUp: question("what about animals?", after: "mercy"), in: open.answer, scope: .everything)
        XCTAssertEqual(next?.answer.sections.map(\.id), [animals])
        // Another theme's name opens that theme, from its opening.
        let other = await Composer.answer(followUp: question("what about patience?", after: "mercy"), in: open.answer, scope: .everything)
        XCTAssertEqual(other?.answer.key, "patience")
        XCTAssertEqual(other?.answer.isWhole, true)
        // Anything else is the search's to answer.
        let not = await Composer.answer(followUp: question("why did he say that?", after: "mercy"), in: open.answer, scope: .everything)
        XCTAssertNil(not)
    }

    func testTellMeMoreNeverGoesBackToWhatWasShown() async throws {
        let first = await Composer.answer(opening: try shelf("mercy"), scope: .everything)
        var open = try XCTUnwrap(first)
        var shown = open.answer.sections.map(\.id)
        let animals = await Composer.answer(followUp: question("what about animals?", after: "mercy"), in: open.answer, scope: .everything)
        open = try XCTUnwrap(animals)
        shown += open.answer.sections.map(\.id)
        while !open.answer.remaining.isEmpty {
            let next = await Composer.answer(followUp: question("tell me more", after: "mercy"), in: open.answer, scope: .everything)
            open = try XCTUnwrap(next)
            XCTAssertTrue(Set(open.answer.sections.map(\.id)).isDisjoint(with: Set(shown)), "\(shown) then \(open.answer.sections.map(\.id))")
            shown += open.answer.sections.map(\.id)
        }
        XCTAssertEqual(Set(shown).count, try XCTUnwrap(ThemeAtlas.shared.shelf(try shelf("mercy"))).facets.count)
    }

    func testAFollowUpKeepsToTheLibraryChosenNow() async throws {
        let first = await Composer.answer(opening: try shelf("patience"), scope: .everything)
        let open = try XCTUnwrap(first)
        let verses = await Composer.answer(followUp: question("tell me more", after: "patience"), in: open.answer, scope: .quran)
        XCTAssertTrue(try XCTUnwrap(verses).sources.allSatisfy(isVerse))
        let narrations = await Composer.answer(followUp: question("tell me more", after: "patience"), in: open.answer, scope: .hadith)
        XCTAssertFalse(try XCTUnwrap(narrations).sources.contains(where: isVerse))
        let articles = await Composer.answer(followUp: question("tell me more", after: "patience"), in: open.answer, scope: .articles)
        XCTAssertNil(articles)
        // A theme tapped by its name under a library with next to nothing of it is not opened from the other.
        let rites = await Composer.answer(opening: try shelf("funeral-rites"), scope: .quran)
        XCTAssertTrue(rites?.sources.allSatisfy(isVerse) ?? true)
    }

    func testTellMeAboutNamesATheme() async throws {
        let first = await Composer.answer(opening: try shelf("hell"), scope: .everything)
        let open = try XCTUnwrap(first)
        let death = await Composer.answer(followUp: question("tell me about death", after: "hell"), in: open.answer, scope: .everything)
        XCTAssertEqual(death?.answer.key, "death")
        XCTAssertEqual(death?.answer.isWhole, true)
    }

    func testVersesThatMakeOneSentenceAreReadAsOne() async throws {
        let first = await Composer.answer(opening: try shelf("time-and-youth"), scope: .everything)
        let composed = try XCTUnwrap(first)
        var all = composed
        while let next = await Composer.deeper(all.answer, sources: all.sources) { all = next }
        let runs = all.answer.sections.flatMap(\.runs)
        let time = try XCTUnwrap(runs.first { run in run.contains { all.sources[$0.number - 1].reference == "103:1" } })
        XCTAssertEqual(time.map { all.sources[$0.number - 1].reference }, ["103:1", "103:2", "103:3"])
        XCTAssertEqual(all.answer.sections.map { $0.runs.flatMap { $0 } }, all.answer.sections.map(\.rows))
        // A run never joins a narration, or verses that do not follow one another.
        for run in runs where run.count > 1 {
            for (one, two) in zip(run, run.dropFirst()) {
                guard case .ayah(let surah, let ayah) = all.sources[one.number - 1].kind,
                      case .ayah(let nextSurah, let nextAyah) = all.sources[two.number - 1].kind else { return XCTFail("\(run)") }
                XCTAssertEqual([surah, ayah + 1], [nextSurah, nextAyah])
            }
        }
    }

    /// The app sets a passage's words between quotation marks of its own: "“"The best of you ..."”" had two pairs.
    func testAPassageIsQuotedOnce() async throws {
        XCTAssertEqual(AskAIThemeAnswer.unquoted("\"The best of you is the one who is best to his wife.\""), "The best of you is the one who is best to his wife.")
        XCTAssertEqual(AskAIThemeAnswer.unquoted("\"Allah created Adam, making him 60 cubits tall."), "Allah created Adam, making him 60 cubits tall.")
        XCTAssertEqual(AskAIThemeAnswer.unquoted("resembling one body with it.\""), "resembling one body with it.")
        // What is quoted inside the words stays.
        for whole in ["he said, \"Do not grieve; indeed Allah is with us.\"", "\"Prostrate before Adam\"; so they prostrated.", "\"Are you mad?\" He said \"No.\""] {
            XCTAssertEqual(AskAIThemeAnswer.unquoted(whole), whole)
        }
        let marriage = try XCTUnwrap(ThemeAtlas.shared.authoredShelf(key: "cruelty-in-marriage"))
        let composed = await AskAIThemeComposer.answer(opening: marriage, scope: .everything)
        let rows = try XCTUnwrap(composed).answer.sections.flatMap(\.rows)
        let best = try XCTUnwrap(rows.first { $0.words.contains("best to his wife") })
        XCTAssertFalse(best.words.hasPrefix("\"") || best.words.hasSuffix("\""), best.words)
    }

    // MARK: Kept

    func testAConversationKeepsItsAnswer() async throws {
        let first = await Composer.answer(opening: try shelf("mercy"), scope: .everything)
        let composed = try XCTUnwrap(first)
        var message = AskAIConversation.Message(role: .assistant, text: composed.answer.text)
        message.theme = composed.answer
        message.sources = composed.sources
        let data = try JSONEncoder().encode(message)
        let read = try JSONDecoder().decode(AskAIConversation.Message.self, from: data)
        XCTAssertEqual(read.theme, composed.answer)
        XCTAssertEqual(read.sources.map(\.reference), composed.sources.map(\.reference))

        // A layout this build cannot read leaves the same answer as text.
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object["theme"] = ["key": 7]
        let odd = try JSONDecoder().decode(AskAIConversation.Message.self, from: JSONSerialization.data(withJSONObject: object))
        XCTAssertNil(odd.theme)
        XCTAssertEqual(odd.text, composed.answer.text)
    }
}
