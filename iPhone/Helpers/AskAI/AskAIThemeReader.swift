import Foundation

// Ask AI: is the question about a subject as a whole ("What does Islam say about mercy?"), or does it
// want an answer to something about it ("Can women go to the mosque?")? The first is answered with the
// whole theme laid out from its opening, the second with the sections that speak to it
// (Docs/Product/Ask AI Themes Plan.md, section 4.4). No model is asked anything.

#if os(iOS)

enum AskAIThemeReader {
    /// The theme must be this close to the question's best match in the whole Atlas.
    private static let nearBest = 0.8
    /// ... and its name must carry every subject word of the question.
    private static let wholeQuestion = 0.999

    /// The shelf of the theme `question` is about as a whole, or nil when the question wants an answer
    /// of its own (a ruling, a how-to, a yes or a no, something about the person asking) or no theme's
    /// name carries it.
    static func wholeTheme(of question: AskAIQuestion, resolution: ThemeAtlas.Resolution, scope: AskAIScope,
                           atlas: ThemeAtlas = .shared) -> Int? {
        guard !ThemeAtlas.isOff, scope == .everything || scope == .quran || scope == .hadith,
              asksForASubject(question) else { return nil }
        return named(by: resolution, atlas: atlas)
    }

    /// The hand-written theme whose name says all of the words `resolution` was read from.
    static func named(by resolution: ThemeAtlas.Resolution, atlas: ThemeAtlas = .shared) -> Int? {
        guard resolution.isConfident, let best = resolution.matches.first?.score,
              let match = resolution.matches.first(where: { atlas.shelf($0.shelf)?.kind == .authored }),
              match.score >= nearBest * best, match.coverage >= wholeQuestion,
              let theme = atlas.shelf(match.shelf), !theme.standsAlone else { return nil }
        return match.shelf
    }

    // MARK: The question's shape

    /// Whether the question asks for a subject as a whole ("What does Islam say about envy?",
    /// "Tell me about gratitude"), and not for an answer to something about it.
    static func asksForASubject(_ question: AskAIQuestion) -> Bool {
        guard !question.isArabic, !question.isFollowUp, !question.asksForRuling, !question.findsPassage else { return false }
        let lowered = AskAILexicon.fold(question.raw)
        let words = lowered.split(separator: " ").map(String.init)
        guard let first = words.first, !yesOrNo.contains(first) else { return false }
        // "Tell me ...": the only "me" that is not the subject of the question.
        let asked = words.count > 2 && politeVerbs.contains(first) && words[1] == "me" ? Array(words.dropFirst(2)) : words
        guard Set(asked).isDisjoint(with: aboutThemselves) else { return false }
        switch question.intent {
        // "Who was Khadijah?", "The story of Yusuf", "The battle of Badr": a theme has its own words for them.
        case .scripture, .hadith, .define, .general, .story: return true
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
