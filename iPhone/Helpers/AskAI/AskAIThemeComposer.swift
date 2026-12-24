#if os(iOS)
import Foundation

/// An answer laid out by its theme: the theme's name, its opening when the question is about all of
/// it, and one section at a time what its passages teach, with the passages' own words under it.
/// Set down by the app from words written and checked ahead of time (`ThemeAnswerText`); no model
/// writes any of it. Kept whole in the message, so a conversation reopened later reads as it did.
struct AskAIThemeAnswer: Codable, Equatable {
    struct Sentence: Codable, Equatable {
        let text: String
        /// The passages it rests on, by their number in the answer (from 1, a place in the message's `sources`).
        let numbers: [Int]
        /// The answer on IslamQA that sets out the view it gives. Nil for a sentence its passages carry alone.
        var explained: String?
    }

    /// The site whose view the sentences follow where scholars differ (Abu, 2026-12-23).
    enum IslamQA {
        /// An answer by its number, or another page by its path.
        static func url(_ place: String) -> URL? {
            URL(string: "https://islamqa.info/en/" + (place.contains("/") ? place : "answers/" + place))
        }

        /// "249", also of "articles/60".
        static func number(_ place: String) -> String { place.split(separator: "/").last.map(String.init) ?? place }
    }

    /// The answers behind `sentences`, each once, in their order.
    private static func pages(_ sentences: [Sentence]) -> [String] {
        sentences.compactMap(\.explained).reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
    }

    struct Row: Codable, Equatable {
        let number: Int
        /// The passage's own words that carry the section's point.
        let words: String
        /// The verse finishes the sentence of the verse above it ("So woe to those who pray", "who are
        /// heedless of their prayer"), and is read as one with it.
        var goesOn: Bool?
    }

    struct Section: Codable, Equatable, Identifiable {
        /// Its place among the theme's sections.
        let id: Int
        let label: String
        let sentences: [Sentence]
        let rows: [Row]

        var prose: String { AskAIThemeAnswer.prose(sentences) }
        var pages: [String] { AskAIThemeAnswer.pages(sentences) }

        /// The rows as they are read: verses that make one sentence together in one.
        var runs: [[Row]] {
            rows.reduce(into: []) { runs, row in
                if row.goesOn == true, !runs.isEmpty { runs[runs.count - 1].append(row) } else { runs.append([row]) }
            }
        }
    }

    /// Which of the theme's passages the question asked for.
    enum Side: String, Codable { case both, verses, narrations }

    /// The theme's id in the Atlas ("mercy").
    let key: String
    let title: String
    var side: Side = .both
    var opening: [Sentence] = []
    var sections: [Section]
    /// The theme's other sections, in its order: what Go Deeper brings.
    var remaining: [Int]
    /// How many passages the theme holds (of the side asked for).
    let total: Int
    /// The theme laid out from its opening, not sections picked to answer one question about it.
    var isWhole = true
    /// Opened by a tap on its name: nobody asked anything the app could have misread.
    var isOpened = false

    /// The opening's answers that no section below it leads to.
    var openingPages: [String] {
        let below = Set(sections.flatMap(\.pages))
        return Self.pages(opening).filter { !below.contains($0) }
    }

    /// Every answer it leads to, each once: for sharing.
    var pages: [String] { Self.pages(opening + sections.flatMap(\.sentences)) }

    /// The passages set down so far.
    var shown: Int { Set(sections.flatMap { $0.rows.map(\.number) }).count }

    /// Sentences as the answer's prose is written: each followed by its "[n]" marks.
    static func prose(_ sentences: [Sentence]) -> String {
        sentences.map { $0.numbers.isEmpty ? $0.text : $0.text + " " + $0.numbers.sorted().map { "[\($0)]" }.joined() }.joined(separator: " ")
    }

    /// A passage's words without quotation marks of their own around them: they are set between the
    /// app's, and "“"The best of you ..."”" had two pairs. One left without its other half by where the
    /// words were cut goes too; what is quoted inside the words stays as it is.
    static func unquoted(_ words: String) -> String {
        let marks: Set<Character> = ["\"", "\u{201C}", "\u{201D}"]
        var out = words.trimmingCharacters(in: .whitespaces)
        let count = out.filter(marks.contains).count
        guard let first = out.first, let last = out.last else { return out }
        if count == 2, marks.contains(first), marks.contains(last) {
            out = String(out.dropFirst().dropLast())
        } else if count == 1, marks.contains(first) {
            out.removeFirst()
        } else if count == 1, marks.contains(last) {
            out.removeLast()
        }
        return out.trimmingCharacters(in: .whitespaces)
    }

    /// The whole answer as plain text: for copying, sharing, History and the next turn.
    var text: String {
        ((opening.isEmpty ? [] : [Self.prose(opening)])
            + sections.map { $0.sentences.isEmpty ? $0.label + "\n" + $0.rows.map { "\u{201C}\($0.words)\u{201D} [\($0.number)]" }.joined(separator: "\n")
                                                  : $0.label + "\n" + $0.prose }).joined(separator: "\n\n")
    }
}

/// Lays a theme's written words out as the answer to a question. No model and no view: the same
/// question always gets the same answer, and every number in it is a passage the sentence rests on.
enum AskAIThemeComposer {
    /// Sections set down at first, and with each Go Deeper.
    static let sectionsAtOnce = 3
    /// Passages under a section when its sentences rest on fewer.
    static let fewestRows = 3

    #if DEBUG
    /// "-askAINoThemeAnswers": themes find the passages and the model writes, to compare the two.
    static let isOff = ProcessInfo.processInfo.arguments.contains("-askAINoThemeAnswers")
    #else
    static let isOff = false
    #endif

    struct Composed {
        var answer: AskAIThemeAnswer
        /// The passages, in the order of their numbers.
        var sources: [AskAISource]
    }

    /// The side of a theme a question asks for: the library chosen above the composer, else what its
    /// own words lean on ("What does the Quran say about patience?").
    static func side(of question: AskAIQuestion, scope: AskAIScope) -> AskAIThemeAnswer.Side? {
        guard scope == .everything, question.leansQuran != question.leansHadith else { return side(of: scope) }
        return question.leansQuran ? .verses : .narrations
    }

    /// A theme about the Quran, its surahs or the Sunnah themselves, by its title ("Reciting and
    /// learning the Quran"), and not about what is told in them ("Parables in the Quran and hadith").
    private static func isAboutABook(_ title: String) -> Bool {
        let name = AskAILexicon.fold(title)
        return bookRegex.firstMatch(in: name, range: NSRange(location: 0, length: (name as NSString).length)) != nil
    }

    private static let bookRegex = try! NSRegularExpression(pattern: #"(?<!\bin the )\b(quran|surahs|sunnah)\b"#)

    /// The side a library holds; nil for one a theme's passages are not from.
    private static func side(of scope: AskAIScope) -> AskAIThemeAnswer.Side? {
        switch scope {
        case .everything: return .both
        case .quran: return .verses
        case .hadith: return .narrations
        default: return nil
        }
    }

    /// The answer to `question` from the theme the search opened: the sections picked for it, or the
    /// theme from its opening when it is about all of it. Nil when the theme has no words for it.
    @MainActor
    static func answer(to question: AskAIQuestion, theme shelf: Int, leading: [Int], scope: AskAIScope) async -> Composed? {
        guard !isOff, var side = side(of: question, scope: scope) else { return nil }
        // "What is the reward for reading Quran?": the Quran is what is asked about, not the book to
        // answer from.
        if scope == .everything, let theme = ThemeAtlas.shared.shelf(shelf), isAboutABook(theme.title) { side = .both }
        if let composed = await compose(shelf: shelf, sections: leading.isEmpty ? nil : leading, side: side) { return composed }
        // "What does the Quran say about ...?" on a theme with next to nothing there is still best
        // answered by the theme; a library chosen on purpose is kept to.
        guard scope == .everything, side != .both else { return nil }
        return await compose(shelf: shelf, sections: leading.isEmpty ? nil : leading, side: .both)
    }

    /// The whole theme from its opening: a related theme tapped under an answer. Nil when the library
    /// chosen has too little of it.
    @MainActor
    static func answer(opening shelf: Int, scope: AskAIScope) async -> Composed? {
        guard !isOff, let side = side(of: scope) else { return nil }
        var composed = await compose(shelf: shelf, sections: nil, side: side)
        composed?.answer.isOpened = true
        return composed
    }

    /// `composed` with the theme's next sections after the ones it has. Its numbers stay as they are.
    @MainActor
    static func deeper(_ answer: AskAIThemeAnswer, sources: [AskAISource]) async -> Composed? {
        guard let shelf = ThemeAtlas.shared.authoredShelf(key: answer.key), !answer.remaining.isEmpty else { return nil }
        return await compose(shelf: shelf, sections: Array(answer.remaining.prefix(sectionsAtOnce)), side: answer.side,
                             after: Composed(answer: answer, sources: sources))
    }

    // MARK: Follow-ups inside the open theme

    /// What a follow-up asks of the theme on screen: its next sections ("tell me more"), or the
    /// sections whose heading it names ("what about animals?" under Mercy). Nil for anything else.
    static func sections(for question: AskAIQuestion, in answer: AskAIThemeAnswer) -> [Int]? {
        guard question.isFollowUp, !question.isArabic, let shelf = ThemeAtlas.shared.authoredShelf(key: answer.key),
              let theme = ThemeAtlas.shared.shelf(shelf) else { return nil }
        let asked = AskAILexicon.fold(question.raw)
        if AskAILexicon.goesOnRegex.firstMatch(in: asked, range: NSRange(location: 0, length: (asked as NSString).length)) != nil {
            return answer.remaining.isEmpty ? nil : Array(answer.remaining.prefix(sectionsAtOnce))
        }
        guard aboutRegex.firstMatch(in: asked, range: NSRange(location: 0, length: (asked as NSString).length)) != nil else { return nil }
        let words = Set(AskAIWords.stems(question.contentWords.joined(separator: " ")))
        guard !words.isEmpty, words.count <= 3 else { return nil }
        let named = theme.facets.indices.filter { words.isSubset(of: Set(AskAIWords.stems(theme.facets[$0].label.foldingLatinDiacritics))) }
        return named.isEmpty ? nil : Array(named.prefix(2))
    }

    /// The other theme a follow-up names after one laid out whole ("What about patience?" after
    /// mercy). After an answer to one question the same words ask that question of something else;
    /// "Tell me about patience" never does.
    static func theme(named question: AskAIQuestion, after answer: AskAIThemeAnswer) -> Int? {
        guard question.isFollowUp, !question.isArabic, !question.asksForRuling else { return nil }
        let asked = AskAILexicon.fold(question.raw)
        let whole = NSRange(location: 0, length: (asked as NSString).length)
        guard aboutRegex.firstMatch(in: asked, range: whole) != nil, answer.isWhole || asked.hasPrefix(tellMeAbout) else { return nil }
        let subject = aboutRegex.stringByReplacingMatches(in: asked, range: whole, withTemplate: "").trimmingCharacters(in: .whitespaces)
        guard !subject.isEmpty, subject.split(separator: " ").count <= 4 else { return nil }
        return AskAIThemeReader.named(by: ThemeAtlas.shared.resolve(subject))
    }

    private static let tellMeAbout = "tell me about"
    private static let aboutRegex = try! NSRegularExpression(pattern: #"^(and|but|what about|how about|and what about|tell me about|more about)\b"#)

    /// A follow-up's answer from the theme on screen, kept to the library chosen now: the reader may
    /// have changed it since that theme was opened.
    @MainActor
    static func answer(followUp question: AskAIQuestion, in answer: AskAIThemeAnswer, scope: AskAIScope) async -> Composed? {
        guard !isOff, let asked = side(of: question, scope: scope) else { return nil }
        // "Tell me more" after "What does the Quran say about ...?" is still about the Quran.
        let side = asked == .both ? answer.side : asked
        // "Tell me about death" after Hell names a theme, not the heading "No death there and no relief".
        let isNewSubject = AskAILexicon.fold(question.raw).hasPrefix(tellMeAbout)
        let named = isNewSubject ? nil : sections(for: question, in: answer)
        if named == nil, let other = theme(named: question, after: answer) {
            return await compose(shelf: other, sections: nil, side: side)
        }
        guard let sections = named ?? sections(for: question, in: answer),
              let shelf = ThemeAtlas.shared.authoredShelf(key: answer.key) else { return nil }
        guard var next = await compose(shelf: shelf, sections: sections, side: side) else { return nil }
        // Go Deeper goes on from here, not back to what the conversation has already shown.
        next.answer.remaining.removeAll { !answer.remaining.contains($0) }
        return next
    }

    // MARK: Setting it down

    /// `sections` nil lays the theme out from its opening. `after` continues an answer.
    @MainActor
    private static func compose(shelf: Int, sections picked: [Int]?, side: AskAIThemeAnswer.Side, after: Composed? = nil) async -> Composed? {
        guard let theme = ThemeAtlas.shared.shelf(shelf), theme.kind == .authored else { return nil }
        let key = theme.key
        guard let text = await Task.detached(priority: .userInitiated, operation: { ThemeAnswerText.load(key: key) }).value,
              text.sections.count == theme.facets.count, !Task.isCancelled else { return nil }

        func admits(_ passage: ThemeAtlas.Passage) -> Bool {
            switch passage {
            case .verse:
                #if HAS_QURAN
                return side != .narrations
                #else
                return false
                #endif
            case .narration:
                #if HAS_HADITH
                return side != .verses
                #else
                return false
                #endif
            }
        }
        /// The sentences whose passages are all of the side asked for. A scholars' sentence belongs
        /// to the one before it and goes with it; one that comes first is said for all of them.
        func kept(_ sentences: [ThemeAnswerText.Sentence]) -> [ThemeAnswerText.Sentence] {
            guard sentences.contains(where: { !$0.passages.isEmpty && $0.passages.allSatisfy(admits) }) else { return [] }
            var out: [ThemeAnswerText.Sentence] = []
            var follows = true
            for sentence in sentences {
                if sentence.passages.isEmpty {
                    if follows { out.append(sentence) }
                } else {
                    follows = sentence.passages.allSatisfy(admits)
                    if follows { out.append(sentence) }
                }
            }
            return out
        }
        /// A section's passages in the order they are shown: the ones its sentences rest on first.
        func rows(_ index: Int) -> [ThemeAtlas.Passage] {
            var cited: [ThemeAtlas.Passage] = []
            for passage in kept(text.sections[index].sentences).flatMap(\.passages) where !cited.contains(passage) { cited.append(passage) }
            for line in text.sections[index].words where cited.count < fewestRows && admits(line.passage) && !cited.contains(line.passage) {
                cited.append(line.passage)
            }
            return cited
        }

        let order = theme.facets.indices.filter { !rows($0).isEmpty }
        let isWhole = picked == nil
        let chosen = (picked ?? Array(order.prefix(sectionsAtOnce))).filter { order.contains($0) }
        // Too little on this side to lay a theme out by.
        guard !chosen.isEmpty, !isWhole || order.count >= 2 || side == .both else { return nil }
        // A picked section must have something to say, not only passages to show.
        if picked != nil, after == nil, !chosen.contains(where: { !kept(text.sections[$0].sentences).isEmpty }) { return nil }

        // The passages, read before anything is set down.
        let opening = isWhole ? kept(text.opening) : []
        var needed: [ThemeAtlas.Passage] = []
        for passage in opening.flatMap(\.passages) + chosen.flatMap(rows) where !needed.contains(passage) { needed.append(passage) }
        let found = await sources(for: needed)
        guard !Task.isCancelled else { return nil }

        var sources = after?.sources ?? []
        var numbers: [ThemeAtlas.Passage: Int] = [:]
        func number(_ passage: ThemeAtlas.Passage) -> Int? {
            if let number = numbers[passage] { return number }
            guard let source = found[passage] else { return nil }
            if let at = sources.firstIndex(where: { $0.reference == source.reference }) {
                numbers[passage] = at + 1
            } else {
                sources.append(source)
                numbers[passage] = sources.count
            }
            return numbers[passage]
        }
        // What scholars say is written into every section it guards, since a section may stand alone
        // ("Scholars say this is for a court and a ruler, never for private people."): said once in
        // one answer.
        var said = Set((after.map { $0.answer.opening + $0.answer.sections.flatMap(\.sentences) } ?? []).map(\.text))
        /// A sentence that would lose a number is not set down.
        func numbered(_ sentences: [ThemeAnswerText.Sentence]) -> [AskAIThemeAnswer.Sentence] {
            sentences.compactMap { sentence in
                let marks = sentence.passages.compactMap(number)
                guard marks.count == sentence.passages.count, said.insert(sentence.text).inserted || !marks.isEmpty else { return nil }
                return AskAIThemeAnswer.Sentence(text: sentence.text, numbers: marks, explained: sentence.explained)
            }
        }
        let first = numbered(opening)
        let laid: [AskAIThemeAnswer.Section] = chosen.compactMap { index in
            let sentences = numbered(kept(text.sections[index].sentences))
            let words = Dictionary(text.sections[index].words.map { ($0.passage, $0.text) }, uniquingKeysWith: { first, _ in first })
            var above: ThemeAtlas.Passage?
            let lines = rows(index).compactMap { passage -> AskAIThemeAnswer.Row? in
                guard let number = number(passage) else { return nil }
                defer { above = passage }
                let goesOn = above.map { runsOn(from: $0, to: passage, words: words, sources: found) } ?? false
                return AskAIThemeAnswer.Row(number: number, words: AskAIThemeAnswer.unquoted(words[passage] ?? ""), goesOn: goesOn ? true : nil)
            }
            return lines.isEmpty ? nil : AskAIThemeAnswer.Section(id: index, label: theme.facets[index].label, sentences: sentences, rows: lines)
        }
        guard !laid.isEmpty else { return nil }
        if var answer = after?.answer {
            answer.sections += laid
            answer.remaining.removeAll { chosen.contains($0) }
            return Composed(answer: answer, sources: sources)
        }
        let answer = AskAIThemeAnswer(key: key, title: theme.title, side: side, opening: first, sections: laid,
                                      remaining: order.filter { !chosen.contains($0) },
                                      total: theme.members.filter { admits($0.passage) }.count, isWhole: isWhole)
        return Composed(answer: answer, sources: sources)
    }

    /// Whether the words shown of one verse stop at its end in the middle of a sentence, and the next
    /// verse's take it up from its beginning.
    private static func runsOn(from first: ThemeAtlas.Passage, to second: ThemeAtlas.Passage, words: [ThemeAtlas.Passage: String],
                               sources: [ThemeAtlas.Passage: AskAISource]) -> Bool {
        guard case .verse(let surah, let ayah) = first, case .verse(let nextSurah, let nextAyah) = second,
              surah == nextSurah, nextAyah == ayah + 1,
              let head = words[first]?.trimmingCharacters(in: .whitespaces), let tail = words[second], let last = head.last,
              !".?!\"\u{201D}".contains(last) else { return false }
        return sources[first]?.text.trimmingCharacters(in: .whitespacesAndNewlines).hasSuffix(head) == true
            && sources[second]?.text.hasPrefix(tail) == true
    }

    /// The passages as sources, the narrations' books opened and their words read off the main thread.
    @MainActor
    private static func sources(for passages: [ThemeAtlas.Passage]) async -> [ThemeAtlas.Passage: AskAISource] {
        var out: [ThemeAtlas.Passage: AskAISource] = [:]
        #if HAS_QURAN
        await QuranData.shared.waitUntilCoreLoaded()
        for case .verse(let surah, let ayah) in passages {
            out[.verse(surah: surah, ayah: ayah)] = AskAISourceFactory.ayah(surah: surah, ayah: ayah, quranData: QuranData.shared)
        }
        #endif
        #if HAS_HADITH
        var narrations: [(passage: ThemeAtlas.Passage, book: HadithCatalogBook, data: HadithBookData, row: Int)] = []
        for case .narration(let slug, let row) in passages {
            guard let book = HadithCatalogBook.bySlug[slug], let data = await HadithStore.shared.openOffMain(book),
                  data.hadiths.indices.contains(row) else { continue }
            narrations.append((.narration(slug: slug, row: row), book, data, row))
        }
        await AskAIRetriever.prewarmHadithText(narrations.map { ($0.data, $0.row) })
        for item in narrations {
            out[item.passage] = AskAISourceFactory.hadith(book: item.book, data: item.data, hadith: item.data.hadiths[item.row])
        }
        #endif
        return out
    }
}
#endif
