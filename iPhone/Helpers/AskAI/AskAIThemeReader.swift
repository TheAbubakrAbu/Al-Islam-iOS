import Foundation

// Ask AI's broad answer, planned: "What does Islam say about mercy?" opens the whole theme, section
// by section, instead of the eight passages that share the most words with the question
// (Docs/Product/Ask AI Themes Plan.md, section 4.4).
//
// This file only decides: whether a question is about a subject as a whole, which hand-written theme
// that is, and which of its passages are shown, in what order. No model is asked anything. The
// passages and their headings were written and checked ahead of time (Scripts/theme_atlas), so what
// comes out is the same every time the question is asked.

#if os(iOS)

enum AskAIThemeReader {
    /// Sections shown at first; the theme's others are behind Go Deeper.
    static let sectionsAtOnce = 3
    /// Passages shown in a section at first.
    static let passagesPerSection = 3
    /// A theme answers as a whole when it has at least this many sections to show.
    private static let fewestSections = 2
    /// "What does the Quran say" is kept to verses while the theme has at least this many of them.
    private static let fewestOfOneBook = 4
    /// The theme must be this close to the question's best match in the whole Atlas.
    private static let nearBest = 0.8
    /// ... and its name must carry every subject word of the question.
    private static let wholeQuestion = 0.999

    struct Passage: Equatable {
        let passage: ThemeAtlas.Passage
        /// The words the passage's point starts at, when it lies past its opening.
        let start: String?
    }

    struct Section: Equatable {
        let label: String
        /// Every passage of the section, best first.
        let passages: [Passage]
    }

    struct Reading: Equatable {
        /// The theme's shelf in the Atlas, its id and its title.
        let shelf: Int
        let key: String
        let title: String
        /// Every section, in the theme's own order.
        let sections: [Section]
        /// How many verses and narrations the library files under the subject.
        let totalVerses: Int
        let totalNarrations: Int

        /// The sections shown at first.
        var opening: [Section] { Array(sections.prefix(sectionsAtOnce)) }
    }

    /// The theme `question` is about, laid out, or nil when the question wants an answer of its own
    /// (a ruling, a how-to, a yes or a no, something about the person asking) or no theme carries it.
    static func reading(of question: AskAIQuestion, resolution: ThemeAtlas.Resolution, scope: AskAIScope,
                        atlas: ThemeAtlas = .shared) -> Reading? {
        guard !ThemeAtlas.isOff, scope == .everything || scope == .quran || scope == .hadith,
              asksForASubject(question), resolution.isConfident, let best = resolution.matches.first?.score else { return nil }
        // The best hand-written theme, when the question's words are all in its name.
        guard let match = resolution.matches.first(where: { atlas.shelf($0.shelf)?.kind == .authored }),
              match.score >= nearBest * best, match.coverage >= wholeQuestion,
              let theme = atlas.shelf(match.shelf), !theme.standsAlone else { return nil }

        func sections(_ keeps: (ThemeAtlas.Passage) -> Bool) -> [Section] {
            var seen = Set<ThemeAtlas.Passage>()
            return theme.facets.compactMap { facet in
                let passages = facet.members.compactMap { index -> Passage? in
                    guard theme.members.indices.contains(index) else { return nil }
                    let member = theme.members[index]
                    guard keeps(member.passage), seen.insert(member.same).inserted else { return nil }
                    return Passage(passage: member.passage, start: theme.starts[index])
                }
                return passages.isEmpty ? nil : Section(label: facet.label, passages: passages)
            }
        }
        func isVerse(_ passage: ThemeAtlas.Passage) -> Bool {
            if case .verse = passage { return true }
            return false
        }

        var kept: [Section]
        switch scope {
        case .quran: kept = sections(isVerse)
        case .hadith: kept = sections { !isVerse($0) }
        default:
            // "What does the Quran say about patience?" is answered from the Quran, unless the theme
            // has next to nothing there; the same for "What did the Prophet say about ...?".
            kept = []
            if question.leansQuran != question.leansHadith {
                kept = sections { isVerse($0) == question.leansQuran }
            }
            if kept.count < fewestSections || kept.reduce(0, { $0 + $1.passages.count }) < fewestOfOneBook {
                kept = sections { _ in true }
            }
        }
        guard kept.count >= fewestSections else { return nil }

        // How much the library files under the subject: the largest Quran label the question
        // matches, and the chapters whose headings do. Never fewer than the theme itself lists.
        let labels = resolution.matches.compactMap { atlas.shelf($0.shelf) }
        let listed = theme.members.map(\.passage)
        let listedVerses = listed.filter(isVerse).count
        let verses = labels.filter { $0.kind == .theme || $0.kind == .topic }.map(\.total).max() ?? 0
        let narrations = labels.filter { $0.kind == .chapter }.map(\.total).reduce(0, +)
        return Reading(shelf: match.shelf, key: theme.key, title: theme.title, sections: kept,
                       totalVerses: max(verses, listedVerses),
                       totalNarrations: max(narrations, listed.count - listedVerses))
    }

    // MARK: The question's shape

    /// Whether the question asks for a subject as a whole ("What does Islam say about envy?",
    /// "Tell me about gratitude"), and not for an answer to something about it.
    static func asksForASubject(_ question: AskAIQuestion) -> Bool {
        guard !question.isArabic, !question.isFollowUp, !question.asksForRuling, !question.findsPassage else { return false }
        let lowered = AskAILexicon.fold(question.raw)
        let words = lowered.split(separator: " ").map(String.init)
        guard let first = words.first, !yesOrNo.contains(first) else { return false }
        // "Tell me about": the only "me" that is not the subject of the question.
        let asked = words.count > 2 && politeVerbs.contains(first) && words[1] == "me" ? Array(words.dropFirst(2)) : words
        guard Set(asked).isDisjoint(with: aboutThemselves) else { return false }
        switch question.intent {
        case .scripture, .hadith, .define, .general: return true
        // "Tell me about gratitude" reads as a story; "Tell me the story of Yusuf" is one.
        case .story: return asked.first == "about" && !lowered.contains("story")
        default: return false
        }
    }

    private static let politeVerbs: Set<String> = ["tell", "teach", "show", "give"]

    private static let yesOrNo: Set<String> = [
        "can", "could", "do", "does", "did", "is", "are", "was", "were", "am", "will", "would", "should", "shall",
        "may", "might", "must", "has", "have", "had", "isnt", "arent", "dont", "doesnt", "cant",
    ]

    private static let aboutThemselves: Set<String> = [
        "i", "im", "ive", "id", "ill", "me", "my", "mine", "myself",
    ]
}

#endif
