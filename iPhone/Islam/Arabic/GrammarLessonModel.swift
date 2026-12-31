import SwiftUI

// The grammar course's lessons as data (Docs/Product/Grammar Course Design.md). A lesson is a value:
// its terms, its idea, its numbered steps (each with cards and one check) and what to remember. One
// renderer draws every lesson on the phone (`GrammarLessonView`) and a compact one on the watch; the
// page search and the AI read the same text through `searchPage()` and `aiArticle`.

/// The fixed palette of the course's jobs: one colour per job everywhere (cards, New Words, the
/// formula, the glossary). Red is not here: it stays the name of Allah's (Highlight Allah).
enum GrammarTone {
    case blue, orange, purple, teal, pink, gray, indigo, brown, mint, cyan

    /// The system colour in dark mode; in light mode the paler ones (orange, teal, brown, mint, cyan)
    /// a shade darker, so a word stays readable on its block's tint. Made once: a run's colour is
    /// compared with its role's (`GrammarPaint`, the unit tests).
    var color: Color { Self.palette[self] ?? .primary }

    private static let palette: [GrammarTone: Color] = {
        #if os(iOS)
        func tone(_ dark: UIColor, light: UIColor? = nil) -> Color {
            guard let light else { return Color(uiColor: dark) }
            return Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
        }
        return [
            .blue: tone(.systemBlue),
            .orange: tone(.systemOrange, light: UIColor(red: 0.85, green: 0.41, blue: 0.0, alpha: 1)),
            .purple: tone(.systemPurple),
            .teal: tone(.systemTeal, light: UIColor(red: 0.0, green: 0.50, blue: 0.60, alpha: 1)),
            .pink: tone(.systemPink),
            .gray: tone(.systemGray),
            .indigo: tone(.systemIndigo),
            .brown: tone(.systemBrown, light: UIColor(red: 0.52, green: 0.37, blue: 0.22, alpha: 1)),
            .mint: tone(.systemMint, light: UIColor(red: 0.0, green: 0.56, blue: 0.50, alpha: 1)),
            .cyan: tone(.systemCyan, light: UIColor(red: 0.0, green: 0.47, blue: 0.72, alpha: 1)),
        ]
        #else
        return [.blue: .blue, .orange: .orange, .purple: .purple, .teal: .teal, .pink: .pink,
                .gray: .gray, .indigo: .indigo, .brown: .brown, .mint: .mint, .cyan: .cyan]
        #endif
    }()
}

/// The job a part of a sentence does, with its English name, its Arabic term and the Latin reading.
/// The raw value is the name a translation's `{role|words}` mark uses.
enum GrammarRole: String, CaseIterable {
    case subject, predicate, kaanaNoun, kaanaPredicate, innaNoun, innaPredicate
    case verb, doer, standInDoer, object
    case harf, majroor, muDaaf, muDaafIlayhi, adjective
    case haal, tamyeez, absoluteObject, reasonObject, timePlaceObject, withObject
    case excepted, exceptedFrom, condition, answer

    var tone: GrammarTone {
        switch self {
        case .subject, .kaanaNoun, .innaNoun, .exceptedFrom: return .blue
        case .predicate, .kaanaPredicate, .innaPredicate, .answer: return .orange
        case .verb, .condition: return .purple
        case .doer, .standInDoer: return .teal
        case .object: return .pink
        case .harf: return .gray
        case .majroor, .muDaafIlayhi: return .indigo
        case .muDaaf: return .brown
        case .adjective: return .mint
        case .haal, .tamyeez, .absoluteObject, .reasonObject, .timePlaceObject, .withObject, .excepted: return .cyan
        }
    }

    var color: Color { tone.color }

    /// The plain English name shown under a block.
    var english: String {
        switch self {
        case .subject, .kaanaNoun, .innaNoun: return String(localized: "Subject", comment: "Grammar job")
        case .predicate, .kaanaPredicate, .innaPredicate: return String(localized: "Predicate", comment: "Grammar job")
        case .verb: return String(localized: "Verb", comment: "Grammar job")
        case .doer: return String(localized: "Doer", comment: "Grammar job")
        case .standInDoer: return String(localized: "Stand-in doer", comment: "Grammar job")
        case .object: return String(localized: "Object", comment: "Grammar job")
        case .harf: return String(localized: "Harf", comment: "Grammar job")
        case .majroor: return String(localized: "After harf", comment: "Grammar job: the noun after a ḥarf of jarr")
        case .muDaaf: return String(localized: "First noun", comment: "Grammar job: the first noun of an iḍāfah")
        case .muDaafIlayhi: return String(localized: "Second noun", comment: "Grammar job: the second noun of an iḍāfah")
        case .adjective: return String(localized: "Adjective", comment: "Grammar job")
        case .haal: return String(localized: "State", comment: "Grammar job: ḥāl")
        case .tamyeez: return String(localized: "Specifier", comment: "Grammar job: tamyīz")
        case .absoluteObject: return String(localized: "Absolute object", comment: "Grammar job")
        case .reasonObject: return String(localized: "Reason", comment: "Grammar job: the object of reason")
        case .timePlaceObject: return String(localized: "When or where", comment: "Grammar job: the object of time or place")
        case .withObject: return String(localized: "Along with", comment: "Grammar job: the object of accompaniment")
        case .excepted: return String(localized: "Excepted", comment: "Grammar job")
        case .exceptedFrom: return String(localized: "Excepted from", comment: "Grammar job")
        case .condition: return String(localized: "Condition", comment: "Grammar job")
        case .answer: return String(localized: "Answer", comment: "Grammar job: the answer of a condition")
        }
    }

    /// The Arabic grammar term, in Uthmani spelling.
    var arabic: String {
        switch self {
        case .subject: return "مُبۡتَدَأ"
        case .predicate: return "خَبَر"
        case .kaanaNoun: return "ٱسۡمُ كَانَ"
        case .kaanaPredicate: return "خَبَرُ كَانَ"
        case .innaNoun: return "ٱسۡمُ إِنَّ"
        case .innaPredicate: return "خَبَرُ إِنَّ"
        case .verb: return "فِعۡل"
        case .doer: return "فَاعِل"
        case .standInDoer: return "نَائِبُ فَاعِل"
        case .object: return "مَفۡعُول بِهِ"
        case .harf: return "حَرۡف"
        case .majroor: return "مَجۡرُور"
        case .muDaaf: return "مُضَاف"
        case .muDaafIlayhi: return "مُضَاف إِلَيۡهِ"
        case .adjective: return "نَعۡت"
        case .haal: return "حَال"
        case .tamyeez: return "تَمۡيِيز"
        case .absoluteObject: return "مَفۡعُول مُطۡلَق"
        case .reasonObject: return "مَفۡعُول لِأَجۡلِهِ"
        case .timePlaceObject: return "مَفۡعُول فِيهِ"
        case .withObject: return "مَفۡعُول مَعَهُ"
        case .excepted: return "مُسۡتَثۡنًى"
        case .exceptedFrom: return "مُسۡتَثۡنًى مِنۡهُ"
        case .condition: return "فِعۡلُ ٱلشَّرۡطِ"
        case .answer: return "جَوَابُ ٱلشَّرۡطِ"
        }
    }

    /// The Latin reading of `arabic`, a small helper under it.
    var reading: String {
        switch self {
        case .subject: return "mubtadaʾ"
        case .predicate: return "khabar"
        case .kaanaNoun: return "ism kāna"
        case .kaanaPredicate: return "khabar kāna"
        case .innaNoun: return "ism inna"
        case .innaPredicate: return "khabar inna"
        case .verb: return "fiʿl"
        case .doer: return "fāʿil"
        case .standInDoer: return "nāʾib fāʿil"
        case .object: return "mafʿūl bihi"
        case .harf: return "ḥarf"
        case .majroor: return "majrūr"
        case .muDaaf: return "muḍāf"
        case .muDaafIlayhi: return "muḍāf ilayhi"
        case .adjective: return "naʿt"
        case .haal: return "ḥāl"
        case .tamyeez: return "tamyīz"
        case .absoluteObject: return "mafʿūl muṭlaq"
        case .reasonObject: return "mafʿūl li-ajlihi"
        case .timePlaceObject: return "mafʿūl fīhi"
        case .withObject: return "mafʿūl maʿahu"
        case .excepted: return "mustathnā"
        case .exceptedFrom: return "mustathnā minhu"
        case .condition: return "fiʿl ash-sharṭ"
        case .answer: return "jawāb ash-sharṭ"
        }
    }
}

/// One piece of an example's Arabic: a job block, or plain words the step is not about. The parts of
/// an example, joined, are its Arabic with only spaces between (the quote checker and the unit tests
/// hold every lesson to that). Parts split only after a letter that never joins forward; an ending
/// inside a word is marked with `ending`, a whole-letter suffix of `text`, never split off.
struct GrammarPart: Equatable {
    let text: String
    let role: GrammarRole?
    let ending: String?
    /// A word whose point is its shape and not a job (a sign of a noun, a root, a pattern): tinted in
    /// the accent like a job, with no job named under it.
    var focus = false

    static func job(_ text: String, _ role: GrammarRole, ending: String? = nil) -> GrammarPart {
        GrammarPart(text: text, role: role, ending: ending)
    }

    static func focus(_ text: String, ending: String? = nil) -> GrammarPart {
        GrammarPart(text: text, role: nil, ending: ending, focus: true)
    }

    static func plain(_ text: String) -> GrammarPart {
        GrammarPart(text: text, role: nil, ending: nil)
    }
}

/// A card's sentence: a Quran quote (the Hafs text at `reference`, byte for byte) or a made-up phrase.
/// `translation` marks each job's words as `{role|words}` so they take the job's colour.
struct GrammarExample: Identifiable {
    let arabic: String
    let reference: String?
    let parts: [GrammarPart]
    let translation: String
    let reading: String
    let why: String?

    var id: String { "\(reference ?? "made"):\(arabic)" }

    /// Whether any part has a job to name under it.
    var hasJobs: Bool { parts.contains { $0.role != nil } }

    /// The surah of `reference` ("112:2" → 112), nil for a made-up phrase.
    var surah: Int? { referenceNumbers?.surah }
    /// The ayah of `reference` ("112:2" → 2).
    var ayah: Int? { referenceNumbers?.ayah }

    private var referenceNumbers: (surah: Int, ayah: Int)? {
        guard let reference else { return nil }
        let pieces = reference.split(separator: ":")
        guard pieces.count == 2, let s = Int(pieces[0]), let a = Int(pieces[1]) else { return nil }
        return (s, a)
    }

    // `arabic:` and `reference:` stay next to each other: Scripts/verify_grammar_quotes.py reads them.
    static func quran(arabic: String, reference: String, parts: [GrammarPart], translation: String,
                      reading: String, why: String? = nil) -> GrammarExample {
        GrammarExample(arabic: arabic, reference: reference, parts: parts, translation: translation,
                       reading: reading, why: why)
    }

    static func made(arabic: String, parts: [GrammarPart], translation: String, reading: String,
                     why: String? = nil) -> GrammarExample {
        GrammarExample(arabic: arabic, reference: nil, parts: parts, translation: translation,
                       reading: reading, why: why)
    }
}

/// One compact row of a word list: a pronoun, a plural, a verb form.
struct GrammarWord: Identifiable {
    let arabic: String
    let reading: String
    let english: String
    var ending: String? = nil
    var role: GrammarRole? = nil
    /// Which letters the row lights, for a row that holds several forms of one word.
    var lights: GrammarLights? = nil

    var id: String { arabic + "|" + english }
}

/// The letters a row of forms is about, lit while the rest stays in plain ink.
enum GrammarLights {
    /// A pattern on ف ع ل: every letter that is not one of the three, and a root letter that is doubled. The
    /// yaa a present verb opens on is the present's own sign, not an added letter.
    case added
    /// The last letter of each form.
    case last

    func ranges(in text: String) -> [Range<String.Index>] {
        var found: [Range<String.Index>] = []
        for form in text.split(separator: " ") {
            let bases = form.map { $0.unicodeScalars.first ?? " " }
            let isPattern = bases.contains { Self.model.contains($0) }
            for (place, index) in form.indices.enumerated() {
                let lit: Bool
                switch self {
                case .last:
                    lit = place == bases.count - 1
                case .added:
                    let doubled = form[index].unicodeScalars.contains("\u{0651}")
                    let sign = place == 0 && bases[place] == "\u{064A}"
                    lit = isPattern && !sign && (doubled || !Self.model.contains(bases[place]))
                }
                if lit { found.append(index..<form.index(after: index)) }
            }
        }
        return found
    }

    private static let model: Set<Unicode.Scalar> = ["\u{0641}", "\u{0639}", "\u{0644}"]
}

/// The one question after a step, answered by what the step just showed.
struct GrammarCheck {
    let prompt: String
    var arabic: String? = nil
    var reference: String? = nil
    let choices: [String]
    let answer: Int
    let explain: String
}

/// What a step shows, in order.
enum GrammarStepItem {
    case example(GrammarExample)
    case words([GrammarWord])
    case figure(GrammarFigure)
    case text(String)
}

/// A numbered step: a bold title, one line saying what to look for, its cards, then one check.
struct GrammarStep {
    let title: String
    let look: String
    let items: [GrammarStepItem]
    let check: GrammarCheck
}

/// A block of The Idea, the explanation before any example.
enum GrammarIdeaBlock {
    case text(String)
    case formula([GrammarRole])
    case figure(GrammarFigure)
}

/// A term the course teaches (once, in one lesson's New Words): the Arabic large, the English name,
/// a short gloss and the reading.
struct GrammarTerm: Identifiable {
    let id: String
    let arabic: String
    let english: String
    let gloss: String
    let reading: String
    var role: GrammarRole? = nil
}

/// A lesson of the course, top to bottom as its page draws it.
struct GrammarLesson {
    let topic: ArabicGrammarTopic
    let summary: String
    let buildsOn: [ArabicGrammarTopic]
    let terms: [GrammarTerm]
    /// The ids of terms taught in earlier lessons that this one leans on ("Also used").
    let alsoUsed: [String]
    let idea: [GrammarIdeaBlock]
    let steps: [GrammarStep]
    let remember: [String]

    /// Reading time: the English words of the page at 150 a minute, at least two.
    var minutes: Int {
        var texts: [String] = [summary] + remember
        for block in idea { if case .text(let t) = block { texts.append(GrammarMarkup.plain(t)) } }
        for step in steps {
            texts += [step.title, step.look, step.check.prompt, step.check.explain] + step.check.choices
            for item in step.items {
                switch item {
                case .example(let e): texts += [GrammarMarkup.plain(e.translation), e.why ?? ""]
                case .text(let t): texts.append(t)
                case .words, .figure: break
                }
            }
        }
        let words = texts.reduce(0) { $0 + $1.split(whereSeparator: { $0.isWhitespace }).count }
        return max(2, Int((Double(words) / 150).rounded()))
    }

    /// The key the page puts on a part's row (`articleAnchor`) and its search passage lands on:
    /// `anchor(.nominal, "step2")` is "grammar-lesson:nominal:step2".
    static func anchor(_ topic: ArabicGrammarTopic, _ part: String) -> String {
        "grammar-lesson:\(topic.rawValue):\(part)"
    }

    func anchor(_ part: String) -> String { Self.anchor(topic, part) }

    /// The page's passages in order, each with the heading the page shows and the anchor of its row.
    private var passages: [(heading: String, anchor: String, text: String)] {
        var out: [(heading: String, anchor: String, text: String)] = []
        out.append(("", anchor("hero"), [topic.title, topic.arabic, topic.reading, summary].joined(separator: "\n")))

        let words = terms.map { term in
            "\(term.english) (\(term.arabic), \(term.reading)): \(term.gloss)"
        }
        out.append((String(localized: "New Words", comment: "Grammar lesson section"), anchor("words"),
                    words.joined(separator: "\n")))

        let idea = idea.compactMap { block -> String? in
            switch block {
            case .text(let t): return GrammarMarkup.plain(t)
            case .formula(let roles): return roles.map { "\($0.english) (\($0.arabic))" }.joined(separator: " + ")
            case .figure(.table(let table)): return table.plainText
            case .figure(.pair(let first, let second)): return "\(first.plainText)\n\(second.plainText)"
            case .figure: return nil
            }
        }
        out.append((String(localized: "The Idea", comment: "Grammar lesson section"), anchor("idea"),
                    idea.joined(separator: "\n")))

        for (index, step) in steps.enumerated() {
            var lines = [GrammarMarkup.plain(step.look)]
            for item in step.items {
                switch item {
                case .example(let e):
                    lines += [e.arabic, GrammarMarkup.plain(e.translation), e.reading]
                    if let why = e.why { lines.append(GrammarMarkup.plain(why)) }
                case .words(let list):
                    lines += list.map { "\($0.arabic) \($0.reading): \(GrammarMarkup.plain($0.english))" }
                case .text(let t): lines.append(GrammarMarkup.plain(t))
                case .figure(.table(let table)): lines.append(table.plainText)
                case .figure(.pair(let first, let second)): lines += [first.plainText, second.plainText]
                case .figure: break
                }
            }
            lines.append(GrammarMarkup.plain(step.check.prompt))
            if let arabic = step.check.arabic { lines.append(arabic) }
            lines += step.check.choices.map(GrammarMarkup.plain)
            lines.append(GrammarMarkup.plain(step.check.explain))
            out.append((step.title, anchor("step\(index + 1)"), lines.joined(separator: "\n")))
        }

        out.append((String(localized: "Remember", comment: "Grammar lesson section"), anchor("remember"),
                    remember.map(GrammarMarkup.plain).joined(separator: "\n")))
        return out
    }

    /// The page as its own search bar reads it: each passage lands on its row.
    func searchPage() -> IslamArticle {
        IslamArticle.searchable(id: topic.pageID, title: topic.title, passages: passages.map {
            IslamArticle.PagePassage(heading: $0.heading, anchor: $0.anchor, text: $0.text)
        })
    }

    /// The page as Summarize with AI and Ask AI read it.
    var aiArticle: IslamArticle {
        IslamArticle.built(id: topic.pageID, title: topic.title, passages: passages.map { ($0.heading, $0.text) })
    }
}

/// A translation's job marks: `"{subject|Allah} is {predicate|the Eternal Refuge}."`. Fail-soft: a
/// role the course does not know reads its words plain, and a string whose marks are broken (an
/// unclosed `{`, a stray `}`) reads as plain text with the marks removed, never with braces showing.
enum GrammarMarkup {
    struct Run: Equatable {
        let text: String
        let role: GrammarRole?
    }

    static func runs(_ text: String) -> [Run] {
        guard let marked = parse(text) else { return [Run(text: stripped(text), role: nil)] }
        // Neighbouring plain runs read as one.
        var merged: [Run] = []
        for run in marked where !run.text.isEmpty {
            if run.role == nil, let last = merged.last, last.role == nil {
                merged[merged.count - 1] = Run(text: last.text + run.text, role: nil)
            } else {
                merged.append(run)
            }
        }
        return merged
    }

    static func plain(_ text: String) -> String {
        runs(text).map(\.text).joined()
    }

    /// The runs of well-formed marks, or nil when any mark is broken.
    private static func parse(_ text: String) -> [Run]? {
        var runs: [Run] = []
        var plain = ""
        var rest = Substring(text)
        while let open = rest.firstIndex(where: { $0 == "{" || $0 == "}" }) {
            guard rest[open] == "{" else { return nil }
            plain += rest[..<open]
            let inside = rest[rest.index(after: open)...]
            guard let close = inside.firstIndex(of: "}") else { return nil }
            let body = inside[..<close]
            if body.contains("{") { return nil }
            if !plain.isEmpty { runs.append(Run(text: plain, role: nil)); plain = "" }
            if let bar = body.firstIndex(of: "|") {
                let role = GrammarRole(rawValue: String(body[..<bar]))
                runs.append(Run(text: String(body[body.index(after: bar)...]), role: role))
            } else {
                runs.append(Run(text: String(body), role: nil))
            }
            rest = inside[inside.index(after: close)...]
        }
        plain += rest
        if !plain.isEmpty { runs.append(Run(text: plain, role: nil)) }
        return runs
    }

    /// Broken marks removed: every brace, and a role name with its bar right after an opening brace.
    private static func stripped(_ text: String) -> String {
        var out = ""
        var rest = Substring(text)
        while let index = rest.firstIndex(where: { $0 == "{" || $0 == "}" }) {
            out += rest[..<index]
            var after = rest[rest.index(after: index)...]
            if rest[index] == "{", let bar = after.firstIndex(of: "|"),
               after[..<bar].allSatisfy({ $0.isLetter }) {
                after = after[after.index(after: bar)...]
            }
            rest = after
        }
        return out + rest
    }
}

/// How a card paints its Arabic and its translation.
enum GrammarPaint {
    /// A job part in its role's colour (with `ending`, only the ending in full colour and the rest of the
    /// word softer); a plain part as `Text.islamHighlighted` paints it, the name of Allah red when the
    /// reader has Highlight Allah on. Inside a job block the job's colour wins.
    /// A focus part takes `focus` (the card's accent) the way a job takes its colour.
    static func part(_ part: GrammarPart, highlightAllah: Bool, focus: Color = .accentColor) -> AttributedString {
        let color: Color
        if let role = part.role {
            color = role.color
        } else if part.focus {
            color = focus
        } else {
            return Text.islamHighlighted(part.text, highlightAllah: highlightAllah) ?? AttributedString(part.text)
        }
        var attributed = AttributedString(part.text)
        attributed.foregroundColor = color
        let letters = Array(part.text)
        if let ending = part.ending {
            let tail = Array(ending)
            if !tail.isEmpty, tail.count < letters.count, letters.suffix(tail.count).elementsEqual(tail) {
                let split = part.text.index(part.text.endIndex, offsetBy: -tail.count)
                if let start = AttributedString.Index(split, within: attributed) {
                    attributed[attributed.startIndex..<start].foregroundColor = color.opacity(0.55)
                }
            }
        }
        return attributed
    }

    /// A translation with each job's words in the job's colour (marks as `GrammarMarkup` reads them).
    /// With `highlightAllah`, a plain run naming Allah is red, as the readers paint it.
    static func translation(_ text: String, highlightAllah: Bool = false) -> AttributedString {
        var out = AttributedString()
        for run in GrammarMarkup.runs(text) {
            if let role = run.role {
                var piece = AttributedString(run.text)
                piece.foregroundColor = role.color
                piece.inlinePresentationIntent = .stronglyEmphasized
                out += piece
            } else {
                out += Text.islamHighlighted(run.text, highlightAllah: highlightAllah) ?? AttributedString(run.text)
            }
        }
        return out
    }
}

/// A drawing a lesson shows (the case grid, a pronoun table, the plural recipe): one case per figure
/// view, its associated values the view's own parameters, drawn by `GrammarFigureView` (phone only;
/// the watch's compact lesson leaves figures out).
enum GrammarFigure {
    /// The noun, verb and harf cards (`WordKindsStrip`), `current` lit.
    case wordKinds(current: ArabicGrammarTopic)
    /// One word in its three cases (`EndingTrio`); `fixed` shows a word that never changes.
    case endingTrio(fixed: Bool)
    /// The six endings: three cases, with al and with tanween (`CaseGrid`).
    case caseGrid
    /// Every pronoun alone and as an ending on رَبّ (`PronounColumnsHeader` + `PronounRow`), by person.
    case pronounTable
    /// Singular, dual, plural (`PluralKindsStrip`).
    case pluralKinds
    /// One, two, three to ten, eleven and up (`PluralCountLadder`).
    case pluralCountLadder
    /// How a plural or dual is built, word + ending = result (`PluralRecipe`).
    case pluralRecipe(caption: String, pieces: [PluralRecipe.Piece])
    /// Plurals in their cases, the kinds asked for (`PluralCaseTable`).
    case pluralCaseTable([PluralCaseTable.Kind])
    /// One broken plural beside its singular, with both patterns (`BrokenPluralRow`).
    case brokenPlural(singular: String, plural: String, root: String, singularPattern: String,
                      pluralPattern: String, reading: String, gloss: String)
    /// Laa, lam, lan, maa and laysa on a line of time (`NegationTimeline`).
    case negationTimeline
    /// The verb with its four signs hung under it, a tap on each (`VerbSignsFigure`).
    case verbSigns
    /// The quiet taa of a verb beside the round taa of a noun (`TwoTaasFigure`).
    case twoTaas
    /// A word tried against all eight signs (`WordKindTester`).
    case wordKindTester
    /// A present verb alone, with sa- and with sawfa, on a line of time (`FutureLineFigure`).
    case futureLine
    /// Two sukoons that meet, and the kasra that carries the taa over (`MeetingSukoonsFigure`).
    case meetingSukoons
    /// The root of mercy on two patterns, and what each does to plain words (`TwoPatternsFigure`).
    case twoPatterns
    /// The four things al-Ajurrumiyyah opens with (`BookOpeningFigure`).
    case bookOpening
    /// A phrase parsed word by word (`IraabGrid`).
    case iraab([IraabGrid.Word])
    /// A bar chart of Quran counts (`GrammarCountChart`).
    case countChart(title: String, note: String?, rows: [GrammarCountChart.Row], total: Int, emphasized: Int?)

    // Drawn for Grammar Foundations, one a page (GrammarFoundationFigures.swift).

    /// Two short phrases one over the other, so the one thing that differs shows (`GrammarPairFigure`).
    case pair(GrammarPairSide, GrammarPairSide)
    /// Three root letters and four words grown from them (`RootFamilyDiagram`).
    case rootFamily
    /// Past, present and command along a line of time, by how often the Quran uses each (`VerbTimeline`).
    case verbTimeline
    /// One root in five of the verb forms, the added letters lit (`RootFormsFigure`).
    case rootForms
    /// The small words that change the word after them, by what they do (`WordPowersFigure`).
    case wordPowers
    /// Four roots in three boxes each, the waaw or the yaa lit (`WeakRootsFigure`).
    case weakRoots

    /// Names down the side and Arabic across, one card a row (`GrammarTableView`). The one drawing the
    /// watch shows too.
    case table(GrammarTable)
}

/// A small table for a lesson: a name for each column, and rows of cells under them. Every row has one
/// cell a column (GrammarLessonModelTests).
struct GrammarTable {
    enum Cell {
        /// A word, its reading under it, and the letters at its end the table is about.
        case arabic(String, reading: String? = nil, ending: String? = nil)
        case text(String)
        case yes, no
    }

    struct Row {
        let label: String
        let cells: [Cell]

        init(_ label: String, _ cells: [Cell]) {
            self.label = label
            self.cells = cells
        }
    }

    let columns: [String]
    let rows: [Row]

    /// The table as lines of words, for the page search and the AI: "Trees: The Kind shajar شَجَر, ...".
    var plainText: String {
        rows.map { row in
            let cells = zip(columns, row.cells).map { "\($0) \($1.plainText)" }
            return "\(row.label): \(cells.joined(separator: ", "))"
        }
        .joined(separator: "\n")
    }
}

extension GrammarTable.Cell {
    /// The cell as words: what VoiceOver, the page search and the AI read.
    var plainText: String {
        switch self {
        case .arabic(let word, let reading, _): return [word, reading].compactMap { $0 }.joined(separator: " ")
        case .text(let text): return text
        case .yes: return String(localized: "Yes")
        case .no: return String(localized: "No")
        }
    }
}

/// One phrase of a `GrammarFigure.pair`: what it shows, and the phrase.
struct GrammarPairSide {
    let label: String
    let example: GrammarExample

    /// The phrase as words, for the page search and the AI.
    var plainText: String {
        "\(label): \(example.arabic) \(example.reading), \(GrammarMarkup.plain(example.translation))"
    }
}
