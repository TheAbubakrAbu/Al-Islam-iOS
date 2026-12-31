import Foundation

// The libraries Ask AI reads besides the Quran, the hadith, the articles, the duas and the Names
// (Abu, 2026-12-13: "make ask ai see all those things what the heck why cant it see it").
//
// The article corpus (IslamArticles.json.deflate) carries the pages written as SwiftUI views; the
// pages built from data never went in, so the chat could not see them. Each is read here from its
// library's own data, the first time Ask AI needs them, so a page and what the chat reads of it never
// differ:
//
//   the Sunnahs of the Prophet, the Prophecies of the Prophet, the Miracles of the Prophets,
//   the Miracles of the Quran, the Tajweed Course's lessons, Arabic Grammar's lessons,
//   the letters of the Arabic Alphabet and its other pages,
//
// searched the way the articles are (`IslamArticles.search`), in a lane of their own so the corpus's
// own ranking is not disturbed. The Hadith Encyclopedia (hadeethenc.com) is its own lane: its
// narrations are thousands, read through the store's own index (`HadeethEncStore.ranked`). The
// dhikr list joins the duas (`AskAIRetriever.duaSources`).
//
// Each page is an `.article` source under an id the pages already use where they have one
// ("Sunnah-<id>", `IslamArticle.lessonPrefix`, "Grammar-<key>", `IslamArticle.encyclopediaPrefix`),
// so a chat opened from the page itself (its AI button) and a search hit are the same source.

#if os(iOS)
import SwiftUI

@MainActor
enum AskAILibrary {
    /// Which library a page id belongs to.
    enum Shelf {
        case sunnah, prophecy, prophetMiracle, miracle, lesson, grammar, letter, alphabet, encyclopedia

        /// The source card's kind line, in the interface language.
        var label: String {
            switch self {
            case .sunnah: return String(localized: "askai.sunnah", defaultValue: "Sunnah")
            case .prophecy: return String(localized: "askai.prophecy", defaultValue: "Prophecy")
            case .prophetMiracle: return String(localized: "askai.miracle", defaultValue: "Miracle")
            case .miracle: return String(localized: "Miracles of the Quran")
            case .lesson: return String(localized: "Tajweed Course")
            case .grammar: return String(localized: "Grammar Course")
            case .letter: return String(localized: "Letter")
            case .alphabet: return String(localized: "Arabic Alphabet")
            case .encyclopedia: return String(localized: "Hadith Encyclopedia")
            }
        }

        /// The library's own symbol on the Islam tab, so a card looks like the door it came from.
        var systemImage: String {
            switch self {
            case .sunnah: return NewerSymbol.named("sun.horizon.fill")
            case .prophecy: return "checkmark.seal.fill"
            case .prophetMiracle: return "staroflife.fill"
            case .miracle: return "sparkle.magnifyingglass"
            case .lesson: return "graduationcap.fill"
            case .grammar: return "character.textbox.ar"
            case .letter, .alphabet: return "textformat.size.ar"
            case .encyclopedia: return "text.book.closed.fill"
            }
        }

        /// Where the model is told the page comes from (English: the model reads it).
        var home: String {
            switch self {
            case .sunnah: return "the Sunnahs of the Prophet library"
            case .prophecy: return "the Prophecies of the Prophet library"
            case .prophetMiracle: return "the Miracles of the Prophets library"
            case .miracle: return "the Miracles of the Quran library"
            case .lesson: return "the Tajweed Course"
            case .grammar: return "the Grammar Course"
            case .letter: return "the Arabic Alphabet, a letter's page"
            case .alphabet: return "the Arabic Alphabet"
            case .encyclopedia: return "the Hadith Encyclopedia (hadeethenc.com)"
            }
        }

        /// A letter or an alphabet page is no article: its card opens with a plain "Open".
        var isArticle: Bool { self != .letter && self != .alphabet }
    }

    // Plain values, read from any thread: a source's card label asks for its shelf.
    nonisolated static let letterPrefix = "ArabicLetter-"
    nonisolated static let alphabetPrefix = "ArabicTopic-"
    nonisolated private static let sunnahPrefix = "Sunnah-"
    nonisolated private static let prophecyPrefix = "Prophecy-"
    nonisolated private static let prophetMiraclePrefix = "ProphetMiracle-"
    nonisolated private static let miraclePrefix = "Miracle-"
    nonisolated private static let grammarPrefix = "Grammar-"

    nonisolated static func shelf(of id: String) -> Shelf? {
        if id.hasPrefix(sunnahPrefix) { return .sunnah }
        if id.hasPrefix(prophecyPrefix) { return .prophecy }
        if id.hasPrefix(prophetMiraclePrefix) { return .prophetMiracle }
        if id.hasPrefix(miraclePrefix) { return .miracle }
        if id.hasPrefix(IslamArticle.lessonPrefix) { return .lesson }
        if id.hasPrefix(grammarPrefix) { return .grammar }
        if id.hasPrefix(letterPrefix) { return .letter }
        if id.hasPrefix(alphabetPrefix) { return .alphabet }
        if id.hasPrefix(IslamArticle.encyclopediaPrefix) { return .encyclopedia }
        return nil
    }

    // MARK: - The pages

    private static var built: [IslamArticle]?
    private static var building: Task<[IslamArticle], Never>?

    /// Every page, built once (the packs they need parse off the main actor) and kept.
    static func pages() async -> [IslamArticle] {
        if let built { return built }
        if let building { return await building.value }
        let task = Task { @MainActor in await build() }
        building = task
        let pages = await task.value
        built = pages
        building = nil
        return pages
    }

    /// Built ahead of the first question, when the chat opens (`AskAIRetriever.prewarm`).
    static func prewarm() {
        Task { @MainActor in _ = await pages() }
    }

    /// The pages that answer `query` best, as `IslamArticles.search` scores the corpus.
    static func search(_ query: String, limit: Int) async -> [(article: IslamArticle, section: IslamArticle.Section)] {
        let corpus = await pages()
        return await Task.detached(priority: .userInitiated) {
            IslamArticles.search(query, in: corpus, limit: limit, titleAlone: true)
        }.value
    }

    /// The page of the letter a question writes on its own ("how is ض said?"): a letter is one
    /// character, under the three the search reads, so it is matched here.
    static func letterPage(asked question: String) async -> IslamArticle? {
        let alone = question.split(whereSeparator: { $0.isWhitespace || $0.isPunctuation || $0.isSymbol })
            .map(String.init)
            .filter { $0.unicodeScalars.filter { $0.properties.generalCategory != .nonspacingMark }.count == 1 }
        guard let asked = alone.first(where: { $0.unicodeScalars.contains { (0x0600...0x06FF).contains($0.value) } }),
              let letter = LetterData.everyLetter.first(where: { $0.letter == asked }) else { return nil }
        return await pages().first { $0.id == letterPrefix + String(letter.id) }
    }

    private static func build() async -> [IslamArticle] {
        let started = CFAbsoluteTimeGetCurrent()
        // The two packs parse off the main actor, together.
        async let miracleLibrary = Task.detached(priority: .userInitiated) { MiraclesStore.shared.library() }.value
        async let course = Task.detached(priority: .userInitiated) { TajweedLessonsStore.shared.course() }.value

        var pages: [IslamArticle] = []
        for entry in SunnahView.entries {
            pages.append(page(id: sunnahPrefix + entry.id, title: entry.title, aliases: entry.aliases,
                              lead: entry.summary, sections: entry.sections))
        }
        for entry in PropheciesView.entries {
            pages.append(page(id: prophecyPrefix + entry.id, title: entry.title, aliases: entry.aliases,
                              lead: entry.summary, sections: entry.sections))
        }
        for entry in ProphetMiraclesView.entries {
            pages.append(page(id: prophetMiraclePrefix + entry.id, title: entry.title, aliases: entry.aliases,
                              lead: entry.summary, sections: entry.sections))
        }
        for topic in ArabicGrammarTopic.allCases {
            if let lesson = topic.lesson {
                pages.append(lesson.aiArticle)
            } else if topic != .terms {
                pages.append(grammarOutline(topic))
            }
        }
        for letter in LetterData.everyLetter {
            pages.append(letterArticle(letter))
        }
        for topic in ArabicTopicCatalog.all where alphabetPage(topic) {
            pages.append(alphabetArticle(topic))
        }
        #if HAS_QURAN
        if let library = await miracleLibrary {
            let quranData = QuranData.shared
            for article in library.articles { pages.append(article.aiArticle(quranData: quranData)) }
        }
        #else
        _ = await miracleLibrary
        #endif
        if let course = await course {
            for lesson in course.lessons { pages.append(lesson.aiArticle) }
        }
        // A page with nothing to read (a lesson still being written) is no source.
        pages.removeAll { $0.sections.isEmpty }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-askAILog") {
            print(String(format: "askai: library %d pages in %.0f ms", pages.count, (CFAbsoluteTimeGetCurrent() - started) * 1000))
        }
        #else
        _ = started
        #endif
        return pages
    }

    /// A Sunnah, Prophecy or Miracles of the Prophets entry: its one-line summary first, then its
    /// sections as the page shows them. Its other spellings rank with the title.
    private static func page(id: String, title: String, aliases: [String], lead: String, sections: [SignSection]) -> IslamArticle {
        var parts = IslamArticle.generated(id: id, title: title, sections: sections).sections
        let summary = lead.trimmingCharacters(in: .whitespacesAndNewlines)
        if !summary.isEmpty {
            parts.insert(IslamArticle.Section(heading: "", text: summary, folded: IslamArticles.fold(summary)), at: 0)
        }
        parts.removeAll { $0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        return IslamArticle(id: id, title: title, sections: parts,
                            foldedTitle: IslamArticles.fold(([title] + aliases).joined(separator: " ")))
    }

    /// A letter's page as words: its place in the alphabet, its sound, how English says it, its weight
    /// and the facts its page shows at a glance. The Arabic stays on the card (`letterSource`).
    private static func letterArticle(_ letter: LetterData) -> IslamArticle {
        let name = letter.shareTitle
        var lines: [String] = []
        if letter.id <= 28 {
            lines.append("\(name) is letter \(letter.id) of the 28 letters of the Arabic alphabet, written in Latin letters as \u{201C}\(letter.transliteration)\u{201D}.")
        } else {
            lines.append("\(name) is a letter of the Arabic script beyond the 28 of the alphabet, written in Latin letters as \u{201C}\(letter.transliteration)\u{201D}.")
        }
        if !letter.sound.isEmpty { lines.append("Its sound is written \u{201C}\(letter.sound)\u{201D}.") }
        if let english = letter.englishSound, !english.isEmpty { lines.append(english) }
        if let caution = LetterCaution.of(letter.letter) { lines.append("\(caution.title). \(caution.text)") }
        if let rule = letter.weightRule, !rule.isEmpty { lines.append(rule) }
        let facts = ArabicLetterPage.quickFacts(for: letter).map(\.text)
        if !facts.isEmpty { lines.append("At a glance: " + facts.joined(separator: ", ") + ".") }
        let written = letter.forms.filter { !$0.isEmpty }.count
        if written > 1 { lines.append("It has \(written) written forms, by where it sits in a word.") }
        let title = "\(name) (\(letter.transliteration))"
        return IslamArticle.built(id: letterPrefix + String(letter.id), title: title,
                                  passages: [("", lines.joined(separator: " "))])
    }

    /// A grammar page whose lesson is not written as text yet: its name and what it teaches, so a
    /// question still finds the page and its card opens it.
    private static func grammarOutline(_ topic: ArabicGrammarTopic) -> IslamArticle {
        var caption = topic.caption
        if let last = caption.last, !".?!".contains(last) { caption += "." }
        let text = "\(topic.title) (\(topic.reading), \(topic.arabic)) is a page of the Grammar Course. It teaches: \(caption)"
        return IslamArticle.built(id: topic.pageID, title: "\(topic.title) (\(topic.reading))", passages: [("", text)])
    }

    /// The Alphabet's pages a link can open, less the ones read elsewhere: the grammar pages (their
    /// lessons are read whole) and Quran Words with its list of roots (a resource of its own).
    private static func alphabetPage(_ topic: ArabicTopic) -> Bool {
        topic.section != .grammar && topic.section != .quranWords && !topic.id.contains(":")
    }

    /// An Alphabet page as its catalog describes it: its title, its caption, its other names and what
    /// it is about; a special rule adds its own explanation and points.
    private static func alphabetArticle(_ topic: ArabicTopic) -> IslamArticle {
        var passages: [(heading: String, text: String)] = []
        var lead = "\(topic.title): \(topic.caption)."
        let latin = topic.aliases.filter { !$0.containsArabicLetters }
        if !latin.isEmpty { lead += " Also called: \(latin.joined(separator: ", "))." }
        if !topic.keywords.isEmpty { lead += " About: \(topic.keywords.joined(separator: ", "))." }
        passages.append(("", lead))
        if let rule = SpecialRule(topicID: topic.id) {
            passages.append(("", rule.lead))
            if !rule.bullets.isEmpty { passages.append(("", rule.bullets.joined(separator: "\n"))) }
        }
        let built = IslamArticle.built(id: alphabetPrefix + topic.id, title: topic.title, passages: passages)
        return IslamArticle(id: built.id, title: built.title, sections: built.sections,
                            foldedTitle: IslamArticles.fold(([topic.title] + latin).joined(separator: " ")))
    }

    // MARK: - Sources

    /// The libraries a question names by their own words ("the sunnah of ...", "a prophecy about",
    /// "how is the letter said"), whose pages then lead their lane.
    static func shelvesNamed(in words: [String]) -> Set<Shelf> {
        var named: Set<Shelf> = []
        for word in words {
            switch word {
            case "sunnah", "sunnahs", "sunna", "sunan": named.insert(.sunnah)
            case "prophecy", "prophecies", "foretold", "foretell", "predicted", "prediction", "predictions": named.insert(.prophecy)
            case "miracle", "miracles": named.formUnion([.prophetMiracle, .miracle])
            case "tajweed", "tajwid": named.insert(.lesson)
            case "grammar", "nahw", "sarf", "verb", "verbs", "noun", "nouns", "irab": named.insert(.grammar)
            case "letter", "letters", "alphabet", "pronounce", "pronounced", "pronunciation", "makhraj", "harakat", "tashkeel":
                named.formUnion([.letter, .alphabet])
            default: break
            }
        }
        return named
    }

    /// A page's section as a source: the article factory's shape, with the library named as its home.
    /// A Sunnah, Prophecy or Miracle page leads with its one-line summary whichever section answered,
    /// so the model always reads what the page is about: one source per page.
    static func source(_ article: IslamArticle, section: IslamArticle.Section, maxCharacters: Int) -> AskAISource {
        let shelf = shelf(of: article.id)
        var section = section
        if let shelf, [.sunnah, .prophecy, .prophetMiracle].contains(shelf),
           let lead = article.sections.first, lead.heading.isEmpty {
            let text = lead.text == section.text ? lead.text
                : lead.text + "\n" + (section.heading.isEmpty ? "" : section.heading.capitalized + ": ") + section.text
            section = IslamArticle.Section(heading: "", text: text, folded: section.folded)
        }
        var source = AskAISourceFactory.article(article, section: section, maxCharacters: maxCharacters)
        guard let shelf, shelf != .encyclopedia, shelf != .lesson else { return source }
        var provenance = ["\(AppIdentifiers.appName)\u{2019}s page \u{201C}\(article.title)\u{201D} in \(shelf.home)"]
        if !section.heading.isEmpty { provenance.append("Section: \(section.heading.capitalized)") }
        source.provenance = provenance
        if shelf == .letter, let id = Int(article.id.dropFirst(letterPrefix.count)), let letter = LetterData.linked(id) {
            source.arabic = letter.letter
        }
        return source
    }

    // MARK: - Opening a page

    /// The link that opens a page (its card's Share Link and Open).
    static func link(for id: String) -> AppLink? {
        guard let shelf = shelf(of: id) else { return nil }
        switch shelf {
        case .sunnah: return .sunnah(String(id.dropFirst(sunnahPrefix.count)))
        case .prophecy: return .prophecy(String(id.dropFirst(prophecyPrefix.count)))
        case .prophetMiracle: return .prophetMiracle(String(id.dropFirst(prophetMiraclePrefix.count)))
        case .miracle: return .miracle(String(id.dropFirst(miraclePrefix.count)))
        case .lesson: return .lesson(String(id.dropFirst(IslamArticle.lessonPrefix.count)))
        case .grammar:
            return ArabicGrammarTopic.topic(pageID: id).map { .grammar($0.linkKey) }
        case .letter: return Int(id.dropFirst(letterPrefix.count)).map { .letter($0) }
        case .alphabet: return .arabicTopic(String(id.dropFirst(alphabetPrefix.count)))
        case .encyclopedia: return .encyclopedia(String(id.dropFirst(IslamArticle.encyclopediaPrefix.count)))
        }
    }

    /// Whether a source card of this page opens a screen.
    static func opens(_ id: String) -> Bool { shelf(of: id) != nil }

    /// The page itself, pushed from its source card, as its library opens it.
    @available(iOS 16.0, *)
    @ViewBuilder
    static func destination(for id: String) -> some View {
        switch shelf(of: id) {
        case .sunnah:
            if let entry = SunnahView.entries.first(where: { $0.id == String(id.dropFirst(sunnahPrefix.count)) }) {
                SunnahArticleView(entry: entry)
            } else {
                SunnahView()
            }
        case .prophecy:
            if let entry = PropheciesView.entries.first(where: { $0.id == String(id.dropFirst(prophecyPrefix.count)) }) {
                ProphecyArticleView(entry: entry)
            } else {
                PropheciesView()
            }
        case .prophetMiracle:
            if let entry = ProphetMiraclesView.entries.first(where: { $0.id == String(id.dropFirst(prophetMiraclePrefix.count)) }) {
                ProphetMiracleArticleView(entry: entry)
            } else {
                ProphetMiraclesView()
            }
        case .miracle:
            if let article = MiraclesStore.shared.article(slug: String(id.dropFirst(miraclePrefix.count))) {
                MiracleArticleView(article: article)
            } else {
                MiraclesView()
            }
        case .lesson:
            TajweedLessonScreen(lessonID: String(id.dropFirst(IslamArticle.lessonPrefix.count)))
        case .grammar:
            if let topic = ArabicGrammarTopic.topic(pageID: id) {
                topic.pagedDestination
            } else {
                ArabicGrammarView()
            }
        case .letter:
            if let letter = Int(id.dropFirst(letterPrefix.count)).flatMap({ LetterData.linked($0) }) {
                ArabicLetterView(letterData: letter)
            } else {
                ArabicView()
            }
        case .alphabet:
            ArabicTopicDestination(id: String(id.dropFirst(alphabetPrefix.count)))
        case .encyclopedia:
            #if HAS_HADITH
            if let entry = HadeethEncStore.shared.library()?.entriesById[String(id.dropFirst(IslamArticle.encyclopediaPrefix.count))] {
                HadeethEncHadithView(entry: entry)
            }
            #else
            EmptyView()
            #endif
        case nil:
            EmptyView()
        }
    }
}

// MARK: - The Hadith Encyclopedia

#if HAS_HADITH
extension AskAILibrary {
    /// The encyclopedia's narrations that carry the most of the question's words, each read with its
    /// explanation: the narration and the explanation as one source, since the explanation is what
    /// the chat cannot find anywhere else.
    nonisolated private static let askingWords: Set<String> = [
        "explain", "explained", "explanation", "meaning", "means", "mean", "hadith", "hadiths", "narration",
        "narrated", "tell", "says", "said", "about", "describe", "prophet", "messenger",
    ]

    nonisolated static func encyclopediaSources(words: [String], limit: Int, maxCharacters: Int) async -> [AskAISource] {
        // Words every entry's explanation uses say nothing about which hadith is meant. A plural
        // reads as its singular ("intentions" finds "intention" and "intentions" alike).
        let telling = words.filter { !askingWords.contains($0.lowercased()) }.map { word -> String in
            let lowered = word.lowercased()
            return lowered.count > 4 && lowered.hasSuffix("s") && !lowered.hasSuffix("ss") ? String(lowered.dropLast()) : lowered
        }
        guard !telling.isEmpty else { return [] }
        let entries = await Task.detached(priority: .userInitiated) {
            HadeethEncStore.shared.ranked(words: telling, limit: limit)
        }.value
        var sources: [AskAISource] = []
        for entry in entries {
            guard let hadith = await Task.detached(priority: .userInitiated, operation: { HadeethEncStore.shared.hadith(for: entry) }).value else { continue }
            let english = hadith.english
            guard !english.body.isEmpty else { continue }
            let grading = [english.attribution, english.grade].filter { !$0.isEmpty }.joined(separator: " \u{00B7} ")
            var text = "The hadith: \(english.body)"
            if !grading.isEmpty { text += " (\(grading))" }
            if !english.explanation.isEmpty { text += "\nExplanation: \(english.explanation)" }
            let article = IslamArticle.built(id: IslamArticle.encyclopediaPrefix + entry.id, title: entry.title,
                                             passages: [("", text)])
            guard let section = article.sections.first else { continue }
            let source = await MainActor.run {
                AskAISourceFactory.article(article, section: section, maxCharacters: maxCharacters)
            }
            sources.append(source)
        }
        return sources
    }
}
#endif

// MARK: - The dhikr list

/// A dhikr of the app's list (`commonDhikrItems`), pushed from its source card: the row as the
/// Dhikr & Remembrances page draws it, with its Share and its counter.
@available(iOS 16.0, *)
struct AskAIDhikrPage: View {
    @ObservedObject private var hadithSettings = HadithSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared

    let number: Int
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        List {
            if commonDhikrItems.indices.contains(number - 1) {
                let dhikr = commonDhikrItems[number - 1]
                Section(header: Text("REMEMBRANCES OF ALLAH")) {
                    AdhkarRow(
                        arabicText: dhikr.arabicText,
                        transliteration: dhikr.transliteration,
                        translation: dhikr.translation,
                        useQuranicFont: quranDisplay.useFontArabic,
                        speechEnabled: true,
                        source: dhikr.source
                    )
                    .shared(.dhikr(number), as: .dhikr)
                    .equatable()
                    .spokenRowWash(dhikr.arabicText)
                }
                .themedListRowBackground()
            }
        }
        .applyConditionalListStyle()
        .navigationTitle(String(localized: "Dhikr & Remembrances"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

extension AskAISourceFactory {
    /// A dhikr of the app's list: what it means, said as the list gives it, with its source.
    static func dhikr(_ dhikr: CommonDhikr, number: Int) -> AskAISource? {
        let translation = dhikr.translation.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !translation.isEmpty else { return nil }
        var provenance = ["Dhikr from \(AppIdentifiers.appName)\u{2019}s \u{201C}Dhikr & Remembrances\u{201D} list"]
        if let source = dhikr.source, !source.isEmpty { provenance.append(source) }
        return AskAISource(
            kind: .dhikr(number: number),
            reference: "Dhikr: \(AskAISource.clip(dhikr.transliteration, to: 48))",
            title: "Dhikr \u{00B7} \(dhikr.transliteration)",
            text: translation,
            arabic: dhikr.arabicText.isEmpty ? nil : dhikr.arabicText,
            transliteration: dhikr.transliteration.isEmpty ? nil : dhikr.transliteration,
            provenance: provenance,
            aliases: [dhikr.transliteration.lowercased()],
            maxCharacters: 400)
    }
}

#endif
