import SwiftUI

// The drawings the grammar lessons show (`GrammarFigure`, drawn by `GrammarFigureView`), the colours they
// share, and the Grammar Terms page. They outlived the old grammar pages when the course replaced them
// (2026-12-13).

// MARK: - The figure a lesson names

/// Draws a `GrammarFigure`. Phone only: the watch's compact lesson leaves every figure out but the table.
#if os(iOS)
struct GrammarFigureView: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    let figure: GrammarFigure

    /// The line under a drawing starts at the card's edge, as it does under a paragraph: left alone, a list
    /// starts it at the drawing's first words, which here are often in the middle.
    var body: some View {
        drawing.alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
    }

    @ViewBuilder private var drawing: some View {
        switch figure {
        case .wordKinds(let current):
            WordKindsStrip(current: current)
        case .endingTrio(let fixed):
            EndingTrio(kind: fixed ? .fixed : .moving)
        case .caseGrid:
            CaseGrid()
        case .pronounTable:
            VStack(spacing: 10) {
                pronouns(String(localized: "I AND WE"), PronounEntry.first)
                pronouns(String(localized: "grammar.you", defaultValue: "YOU"), PronounEntry.second)
                pronouns(String(localized: "HE, SHE AND THEY"), PronounEntry.third)
            }
        case .pluralKinds:
            PluralKindsStrip()
        case .pluralCountLadder:
            PluralCountLadder()
        case .pluralRecipe(let caption, let pieces):
            PluralRecipe(caption: caption, pieces: pieces)
        case .pluralCaseTable(let kinds):
            PluralCaseTable(kinds: kinds)
        case .brokenPlural(let singular, let plural, let root, let singularPattern, let pluralPattern, let reading, let gloss):
            BrokenPluralRow(singular: singular, plural: plural, root: root, singularPattern: singularPattern,
                            pluralPattern: pluralPattern, reading: reading, gloss: gloss)
        case .negationTimeline:
            NegationTimeline()
        case .verbSigns:
            VerbSignsFigure()
        case .twoTaas:
            TwoTaasFigure()
        case .wordKindTester:
            WordKindTester()
        case .futureLine:
            FutureLineFigure()
        case .meetingSukoons:
            MeetingSukoonsFigure()
        case .twoPatterns:
            TwoPatternsFigure()
        case .bookOpening:
            BookOpeningFigure()
        case .iraab(let words):
            IraabGrid(words: words)
        case .countChart(let title, let note, let rows, let total, let emphasized):
            GrammarCountChart(title: title, note: note, rows: rows, total: total, emphasized: emphasized)
        case .pair(let first, let second):
            GrammarPairFigure(first: first, second: second)
        case .rootFamily:
            RootFamilyDiagram()
        case .verbTimeline:
            VerbTimeline()
        case .rootForms:
            RootFormsFigure()
        case .wordPowers:
            WordPowersFigure()
        case .weakRoots:
            WeakRootsFigure()
        case .table(let table):
            GrammarTableView(table: table)
        }
    }

    /// One person's pronouns under the table's column names, as the old Pronouns page set them.
    private func pronouns(_ title: String, _ entries: [PronounEntry]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            PronounColumnsHeader(title: title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            ForEach(entries, id: \.alone) { PronounRow(entry: $0) }
        }
    }
}
#endif

// MARK: - Pronouns

/// One pronoun: the word on its own, and the ending it becomes, shown on رَبّ (Lord).
struct PronounEntry {
    let alone: String
    let readingAlone: String
    let example: String
    let readingExample: String
    /// The ending inside `example`, tinted.
    let ending: String
    let person: String
    let gloss: String

    static let first: [PronounEntry] = [
        PronounEntry(alone: "أَنَا", readingAlone: "anā", example: "رَبِّي", readingExample: "rabbī", ending: "ي",
                     person: String(localized: "I"), gloss: String(localized: "my Lord")),
        PronounEntry(alone: "نَحۡنُ", readingAlone: "naḥnu", example: "رَبُّنَا", readingExample: "rabbunā", ending: "نَا",
                     person: String(localized: "we"), gloss: String(localized: "our Lord")),
    ]

    static let second: [PronounEntry] = [
        PronounEntry(alone: "أَنتَ", readingAlone: "anta", example: "رَبُّكَ", readingExample: "rabbuka", ending: "كَ",
                     person: String(localized: "you, one man"), gloss: String(localized: "your Lord")),
        PronounEntry(alone: "أَنتِ", readingAlone: "anti", example: "رَبُّكِ", readingExample: "rabbuki", ending: "كِ",
                     person: String(localized: "you, one woman"), gloss: String(localized: "your Lord")),
        PronounEntry(alone: "أَنتُمَا", readingAlone: "antumā", example: "رَبُّكُمَا", readingExample: "rabbukumā", ending: "كُمَا",
                     person: String(localized: "you two"), gloss: String(localized: "your Lord")),
        PronounEntry(alone: "أَنتُمۡ", readingAlone: "antum", example: "رَبُّكُمۡ", readingExample: "rabbukum", ending: "كُمۡ",
                     person: String(localized: "you all"), gloss: String(localized: "your Lord")),
        PronounEntry(alone: "أَنتُنَّ", readingAlone: "antunna", example: "رَبُّكُنَّ", readingExample: "rabbukunna", ending: "كُنَّ",
                     person: String(localized: "you all, women only"), gloss: String(localized: "your Lord")),
    ]

    static let third: [PronounEntry] = [
        PronounEntry(alone: "هُوَ", readingAlone: "huwa", example: "رَبُّهُ", readingExample: "rabbuhu", ending: "هُ",
                     person: String(localized: "he, it"), gloss: String(localized: "his Lord")),
        PronounEntry(alone: "هِيَ", readingAlone: "hiya", example: "رَبُّهَا", readingExample: "rabbuhā", ending: "هَا",
                     person: String(localized: "she, it"), gloss: String(localized: "her Lord")),
        PronounEntry(alone: "هُمَا", readingAlone: "humā", example: "رَبُّهُمَا", readingExample: "rabbuhumā", ending: "هُمَا",
                     person: String(localized: "they two"), gloss: String(localized: "their Lord")),
        PronounEntry(alone: "هُمۡ", readingAlone: "hum", example: "رَبُّهُمۡ", readingExample: "rabbuhum", ending: "هُمۡ",
                     person: String(localized: "they"), gloss: String(localized: "their Lord")),
        PronounEntry(alone: "هُنَّ", readingAlone: "hunna", example: "رَبُّهُنَّ", readingExample: "rabbuhunna", ending: "هُنَّ",
                     person: String(localized: "they, women only"), gloss: String(localized: "their Lord")),
    ]
}

/// The two Arabic columns of a pronoun row share one width, so the rows line up as a table under
/// the section header's column names.
enum PronounColumns {
    static let width: CGFloat = 78
    static let spacing: CGFloat = 10
}

/// A pronoun section's header: its name, then the two column names over the Arabic, right to left
/// like the columns (alone first, the ending after). One word each: "AS AN ENDING" truncated at 78 pt.
struct PronounColumnsHeader: View {
    @ScaledMetric(relativeTo: .title2) private var columnWidth = PronounColumns.width
    let title: String

    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: PronounColumns.spacing) {
            // The section's name wraps at a large text size rather than shrinking (Abu, 2026-12-10).
            Text(title)
                .wrapOnPhone(lines: 3, watchScale: 0.7)
            Spacer(minLength: 8)
            // The column names keep their columns' fixed widths, and the shrink that guards them.
            Group {
                Text("ENDING")
                    .frame(width: columnWidth)
                Text("ALONE")
                    .frame(width: columnWidth)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        }
    }
}

/// One pronoun on its own and as an ending: the person and the example's meaning leading, the two
/// Arabic columns trailing in fixed widths (a selection's play button can never squeeze them), each
/// with its reading under it. Tap to select; the voice says both.
struct PronounRow: View {
    @Environment(\.appearance) private var appearance
    /// Snapshotted at creation (the NameRow rule): the page observes the slices and rebuilds the rows.
    var letterSizeSteps: Int = Settings.shared.arabicLetterSizeIndex
    var hideEnglish: Bool = Settings.shared.hideEnglishInArabicLetters
    var useFontArabic: Bool = Settings.shared.useFontArabic
    @ObservedObject private var selection = ArabicPracticeSelection.shared
    @ScaledMetric(relativeTo: .title2) private var columnWidth = PronounColumns.width

    let entry: PronounEntry

    var body: some View {
        let id = "pronoun:" + entry.alone
        let isSelected = selection.isSelected(id)
        let ending = GrammarTint.ranges(of: [entry.ending], in: entry.example)

        return HStack(alignment: .center, spacing: PronounColumns.spacing) {
            if !hideEnglish {
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.person)
                        .font(.subheadline.weight(.semibold))

                    Text(entry.gloss)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 4)

            cell(Text(GrammarTint.attributed(entry.example, ranges: ending, color: appearance.accent)),
                 reading: entry.readingExample)

            cell(Text(entry.alone).foregroundColor(appearance.accent), reading: entry.readingAlone)
        }
        .opensBeside(isSelected, spacing: PronounColumns.spacing) { PracticeListenButton(text: "\(entry.alone)، \(entry.example)") }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .arabicPracticeRowSelection(isSelected, hInset: -8, vInset: -2)
        .onTapGesture {
            Settings.shared.hapticFeedback()
            RowGrowth.toggle { selection.toggle(id) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(isSelected
            ? String(localized: "\(entry.person), \(entry.gloss), selected")
            : String(localized: "\(entry.person), \(entry.gloss)"))
    }

    private func cell(_ arabic: Text, reading: String) -> some View {
        VStack(spacing: 0) {
            arabic
                .font(useFontArabic ? appearance.islamArabicFont(base: 24, relativeTo: .title2) : .title2)
                .arabicFontDesign(custom: useFontArabic && appearance.islamUsesCustomArabicFace)
                .arabicLetterTypeFloor(steps: letterSizeSteps)
                .lineLimit(1)
                .minimumScaleFactor(0.4)

            // The two columns' readings are equals: they wrap, never shrink one by one (Abu, 2026-12-10).
            if !hideEnglish {
                Text(marked: reading)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .wrapOnPhone(watchScale: 0.6)
            }
        }
        .frame(width: columnWidth)
    }
}

// MARK: - Cases

/// The name of Allah in its three cases, a card each, right to left from raf\u{2018}: the word with its
/// last letter tinted, the mark's name and the case's (`GrammarNounView.oneWordSection`). CaseGrid's
/// cards with one word in place of the two rows.
struct EndingTrio: View {
    @Environment(\.appearance) private var appearance
    /// The name of Allah in its three endings, or haadhaa, mabnee, the same in all three jobs.
    enum Kind { case moving, fixed }
    var kind: Kind = .moving
    var letterSizeSteps: Int = Settings.shared.arabicLetterSizeIndex
    var hideEnglish: Bool = Settings.shared.hideEnglishInArabicLetters
    var useFontArabic: Bool = Settings.shared.useFontArabic

    private struct Ending {
        let word: String
        let ending: String
        let reading: String
        let mark: String
        let state: String
    }

    private var endings: [Ending] {
        if kind == .fixed {
            let fixed = String(localized: "fixed")
            return [
                Ending(word: "هَٰذَا", ending: "", reading: "hādhā", mark: fixed, state: String(localized: "Raf\u{2018}")),
                Ending(word: "هَٰذَا", ending: "", reading: "hādhā", mark: fixed, state: String(localized: "NaSb")),
                Ending(word: "هَٰذَا", ending: "", reading: "hādhā", mark: fixed, state: String(localized: "Jarr")),
            ]
        }
        return [
            Ending(word: "ٱللَّهُ", ending: "هُ", reading: "allāhu", mark: String(localized: "damma"), state: String(localized: "Raf\u{2018}")),
            Ending(word: "ٱللَّهَ", ending: "هَ", reading: "allāha", mark: String(localized: "fatha"), state: String(localized: "NaSb")),
            Ending(word: "ٱللَّهِ", ending: "هِ", reading: "allāhi", mark: String(localized: "kasra"), state: String(localized: "Jarr")),
        ]
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            ForEach(endings, id: \.state) { ending in
                VStack(spacing: 3) {
                    // A fixed word has no ending to light: the empty piece tints nothing.
                    Text(GrammarTint.attributed(ending.word, ranges: ending.ending.isEmpty ? [] : GrammarTint.ranges(of: [ending.ending], in: ending.word), color: appearance.accent))
                        .font(useFontArabic ? appearance.islamArabicFont(base: 30, relativeTo: .title) : .title)
                        .arabicFontDesign(custom: useFontArabic && appearance.islamUsesCustomArabicFace)
                        .arabicLetterTypeFloor(steps: letterSizeSteps)
                        .lineLimit(1)
                        .minimumScaleFactor(0.4)

                    if !hideEnglish {
                        Text(marked: ending.reading)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }

                    Text(ending.mark)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(appearance.accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(appearance.accent.opacity(0.14)))

                    Text(ending.state)
                        .font(.caption2.weight(.medium))
                        .foregroundColor(.secondary)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.vertical, 10)
                .padding(.horizontal, 6)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(appearance.accent.opacity(0.08))
                )
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        // The columns share the width, so past this size "dammah" is cut short in its pill. One limit for all of
        // them keeps the three the same size.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        // Right to left, like the script: raf\u{2018} first, on the right, as in the six endings above.
        .environment(\.layoutDirection, .rightToLeft)
        .padding(.vertical, 4)
    }
}

/// The six endings at a glance: a column per case, right to left from raf\u{2018}; ٱلۡكِتَاب with its
/// one mark on top, كِتَاب with its tanween underneath, the ending tinted in each.
struct CaseGrid: View {
    @Environment(\.appearance) private var appearance
    var letterSizeSteps: Int = Settings.shared.arabicLetterSizeIndex
    var hideEnglish: Bool = Settings.shared.hideEnglishInArabicLetters
    var useFontArabic: Bool = Settings.shared.useFontArabic

    private struct Column {
        let name: String
        let definite: String
        let definiteReading: String
        let definiteEnding: String
        let definiteMark: String
        let indefinite: String
        let indefiniteReading: String
        let indefiniteEnding: String
        let indefiniteMark: String
    }

    private var columns: [Column] {
        [
            Column(name: String(localized: "Raf\u{2018}"),
                   definite: "ٱلۡكِتَابُ", definiteReading: "al-kitābu", definiteEnding: "بُ", definiteMark: String(localized: "damma"),
                   indefinite: "كِتَابٌ", indefiniteReading: "kitābun", indefiniteEnding: "بٌ", indefiniteMark: String(localized: "dammatayn")),
            Column(name: String(localized: "NaSb"),
                   definite: "ٱلۡكِتَابَ", definiteReading: "al-kitāba", definiteEnding: "بَ", definiteMark: String(localized: "fatha"),
                   indefinite: "كِتَابًا", indefiniteReading: "kitāban", indefiniteEnding: "بًا", indefiniteMark: String(localized: "fathatayn")),
            Column(name: String(localized: "Jarr"),
                   definite: "ٱلۡكِتَابِ", definiteReading: "al-kitābi", definiteEnding: "بِ", definiteMark: String(localized: "kasra"),
                   indefinite: "كِتَابٍ", indefiniteReading: "kitābin", indefiniteEnding: "بٍ", indefiniteMark: String(localized: "kasratayn")),
        ]
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            ForEach(columns, id: \.definite) { column in
                VStack(spacing: 3) {
                    Text(column.name)
                        .font(.subheadline.weight(.semibold))

                    word(column.definite, ending: column.definiteEnding, reading: column.definiteReading, mark: column.definiteMark)

                    Divider()
                        .padding(.vertical, 3)

                    word(column.indefinite, ending: column.indefiniteEnding, reading: column.indefiniteReading, mark: column.indefiniteMark)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.vertical, 10)
                .padding(.horizontal, 6)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(appearance.accent.opacity(0.08))
                )
                .accessibilityElement(children: .combine)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        // Right to left, like the script: raf\u{2018} first, on the right.
        .environment(\.layoutDirection, .rightToLeft)
        .padding(.vertical, 4)
    }

    private func word(_ arabic: String, ending: String, reading: String, mark: String) -> some View {
        VStack(spacing: 1) {
            Text(GrammarTint.attributed(arabic, ranges: GrammarTint.ranges(of: [ending], in: arabic), color: appearance.accent))
                .font(useFontArabic ? appearance.islamArabicFont(base: 24, relativeTo: .title2) : .title2)
                .arabicFontDesign(custom: useFontArabic && appearance.islamUsesCustomArabicFace)
                .arabicLetterTypeFloor(steps: letterSizeSteps)
                .lineLimit(1)
                .minimumScaleFactor(0.4)

            if !hideEnglish {
                Text(marked: reading)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            Text(mark)
                .font(.caption.weight(.medium))
                .foregroundColor(appearance.accent)
        }
        // The readings and marks (the Arabic keeps its own one line): the three columns' words are
        // equals, so they wrap rather than shrink one by one (Abu, 2026-12-10: "it's chopped").
        .multilineTextAlignment(.center)
        .wrapOnPhone(watchScale: 0.6)
    }
}

// MARK: - Plurals

/// The three kinds of plural side by side, the noun page's word kinds' cards: the page opens on them.
struct PluralKindsStrip: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            GrammarCard(specimen: "مُسۡلِمُونَ", reading: "muslimūna",
                        title: String(localized: "Sound masculine"), caption: String(localized: "for men: adds an ending"))
            GrammarCard(specimen: "مُسۡلِمَاتٌ", reading: "muslimātun",
                        title: String(localized: "Sound feminine"), caption: String(localized: "for women, and words with ة"))
            GrammarCard(specimen: "رِجَالٌ", reading: "rijālun",
                        title: String(localized: "Broken"), caption: String(localized: "for anyone: reshapes the word"))
        }
        .fixedSize(horizontal: false, vertical: true)
        // Right to left, like the script: the sound masculine first, on the right.
        .environment(\.layoutDirection, .rightToLeft)
        .padding(.vertical, 4)
    }
}

/// One, two, and three or more, for a man and for a woman: two rows read from the right, the ending
/// that changes tinted in each word.
struct PluralCountLadder: View {
    @Environment(\.appearance) private var appearance
    var letterSizeSteps: Int = Settings.shared.arabicLetterSizeIndex
    var hideEnglish: Bool = Settings.shared.hideEnglishInArabicLetters
    var useFontArabic: Bool = Settings.shared.useFontArabic

    private struct Step {
        let word: String
        let ending: String
        let reading: String
        let count: String
    }

    private struct Line {
        let title: String
        let arabicTitle: String
        let steps: [Step]
    }

    private var lines: [Line] {
        [
            Line(title: String(localized: "Masculine"), arabicTitle: "مُذَكَّر", steps: [
                Step(word: "مُسۡلِمٌ", ending: "", reading: "muslimun", count: String(localized: "one")),
                Step(word: "مُسۡلِمَانِ", ending: "انِ", reading: "muslimāni", count: String(localized: "two")),
                Step(word: "مُسۡلِمُونَ", ending: "ونَ", reading: "muslimūna", count: String(localized: "three or more")),
            ]),
            Line(title: String(localized: "Feminine"), arabicTitle: "مُؤَنَّث", steps: [
                Step(word: "مُسۡلِمَةٌ", ending: "ةٌ", reading: "muslimatun", count: String(localized: "one")),
                Step(word: "مُسۡلِمَتَانِ", ending: "تَانِ", reading: "muslimatāni", count: String(localized: "two")),
                Step(word: "مُسۡلِمَاتٌ", ending: "اتٌ", reading: "muslimātun", count: String(localized: "three or more")),
            ]),
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(lines, id: \.arabicTitle) { line in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text(line.title.localizedUppercase)
                            .font(.caption.weight(.semibold))
                        Text(line.arabicTitle)
                            .islamArabicFace(base: 12, relativeTo: .caption)
                            .font(.caption)
                    }
                    .foregroundColor(.secondary)

                    HStack(alignment: .center, spacing: 4) {
                        ForEach(Array(line.steps.enumerated()), id: \.offset) { index, step in
                            if index > 0 {
                                // Forward in a right-to-left row points left, toward the larger number.
                                Image(systemName: "chevron.forward")
                                    .font(.caption2.weight(.bold))
                                    .foregroundColor(appearance.accent.opacity(0.7))
                                    .accessibilityHidden(true)
                            }
                            cell(step)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    // Right to left, like the script: one on the right.
                    .environment(\.layoutDirection, .rightToLeft)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func cell(_ step: Step) -> some View {
        let ranges = step.ending.isEmpty ? [] : GrammarTint.ranges(of: [step.ending], in: step.word)
        return VStack(spacing: 2) {
            Text(GrammarTint.attributed(step.word, ranges: ranges, color: appearance.accent))
                .font(useFontArabic ? appearance.islamArabicFont(base: 22, relativeTo: .title3) : .title3)
                .arabicFontDesign(custom: useFontArabic && appearance.islamUsesCustomArabicFace)
                .arabicLetterTypeFloor(steps: letterSizeSteps)
                .lineLimit(1)
                .minimumScaleFactor(0.4)

            if !hideEnglish {
                Text(marked: step.reading)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            Text(step.count)
                .font(.caption.weight(.medium))
                .foregroundColor(appearance.accent)
        }
        // The readings and counts (the Arabic keeps its own one line) are the three cells' equals:
        // "three or more" wraps rather than shrinking beside "one" (Abu, 2026-12-10: "it's chopped").
        .multilineTextAlignment(.center)
        .wrapOnPhone(watchScale: 0.6)
        // The row's cells one height, whichever wraps.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(appearance.accent.opacity(0.08))
        )
        .accessibilityElement(children: .combine)
    }
}

/// How a word is built, drawn as a sum read from the right: the singular, the ending added (and for a
/// woman's word, the ة taken off), and the plural it makes, its new ending tinted. A reading under
/// each piece, and a caption naming the case the line is for.
struct PluralRecipe: View {
    @Environment(\.appearance) private var appearance
    var letterSizeSteps: Int = Settings.shared.arabicLetterSizeIndex
    var hideEnglish: Bool = Settings.shared.hideEnglishInArabicLetters
    var useFontArabic: Bool = Settings.shared.useFontArabic

    enum Piece {
        case word(String, reading: String)
        case ending(String, reading: String)
        case result(String, ending: String, reading: String)
        case plus, minus, equals

        var reading: String? {
            switch self {
            case .word(_, let reading), .ending(_, let reading), .result(_, _, let reading): return reading
            case .plus: return "+"
            case .minus: return "\u{2212}"
            case .equals: return "="
            }
        }
    }

    let caption: String
    let pieces: [Piece]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(caption)
                .font(.caption.weight(.semibold))
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(alignment: .top, spacing: 6) {
                ForEach(Array(pieces.enumerated()), id: \.offset) { _, piece in
                    view(for: piece)
                }
            }
            .frame(maxWidth: .infinity)
            // Right to left, like the script: the singular first, on the right.
            .environment(\.layoutDirection, .rightToLeft)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(caption + ": " + pieces.compactMap(\.reading).joined(separator: " "))
    }

    @ViewBuilder
    private func view(for piece: Piece) -> some View {
        switch piece {
        case .word(let arabic, let reading):
            chip(Text(arabic), reading: reading, fill: Color.primary.opacity(0.06), stroke: .clear)
        case .ending(let arabic, let reading):
            chip(Text(arabic).foregroundColor(appearance.accent), reading: reading,
                 fill: appearance.accent.opacity(0.12), stroke: appearance.accent.opacity(0.35))
        case .result(let arabic, let ending, let reading):
            chip(Text(GrammarTint.attributed(arabic, ranges: GrammarTint.ranges(of: [ending], in: arabic), color: appearance.accent)),
                 reading: reading, fill: appearance.accent.opacity(0.08), stroke: appearance.accent.opacity(0.6))
        case .plus:
            operatorSymbol("plus")
        case .minus:
            operatorSymbol("minus")
        case .equals:
            operatorSymbol("equal")
        }
    }

    private func chip(_ text: Text, reading: String, fill: Color, stroke: Color) -> some View {
        VStack(spacing: 2) {
            text
                .font(useFontArabic ? appearance.islamArabicFont(base: 22, relativeTo: .title3) : .title3)
                .arabicFontDesign(custom: useFontArabic && appearance.islamUsesCustomArabicFace)
                .arabicLetterTypeFloor(steps: letterSizeSteps)
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .padding(.horizontal, 8)
                .padding(.vertical, useFontArabic ? 2 : 6)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(fill))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(stroke, lineWidth: 1))

            if !hideEnglish {
                Text(verbatim: reading)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
        }
    }

    private func operatorSymbol(_ name: String) -> some View {
        Image(systemName: name)
            .font(.caption.weight(.bold))
            .foregroundColor(.secondary)
            // One box for all three, so the short minus centres where the plus and equals do.
            .frame(width: 14, height: 14)
            // Level with the chips' Arabic, not with their readings under them.
            .padding(.top, useFontArabic ? 12 : 14)
    }
}

/// The three cases of a plural kind in columns read from the right, raf\u{2018} first. Where naSb and jarr
/// share their ending (both sound plurals) the two columns are one cell, so the diagram says it.
struct PluralCaseTable: View {
    @Environment(\.appearance) private var appearance
    /// The interface's own direction, for the row names: the table itself runs right to left.
    @Environment(\.layoutDirection) private var interfaceDirection
    var letterSizeSteps: Int = Settings.shared.arabicLetterSizeIndex
    var hideEnglish: Bool = Settings.shared.hideEnglishInArabicLetters
    var useFontArabic: Bool = Settings.shared.useFontArabic

    enum Kind: CaseIterable {
        case masculine, feminine, broken

        var title: String {
            switch self {
            case .masculine: return String(localized: "Sound masculine")
            case .feminine: return String(localized: "Sound feminine")
            case .broken: return String(localized: "Broken")
            }
        }

        /// Raf\u{2018}, then naSb and jarr: one entry for the two where they share an ending.
        var cells: [Cell] {
            switch self {
            case .masculine:
                return [Cell(word: "مُسۡلِمُونَ", ending: "ونَ", reading: "muslimūna", mark: String(localized: "waaw")),
                        Cell(word: "مُسۡلِمِينَ", ending: "ينَ", reading: "muslimīna", mark: String(localized: "yaa, for both"))]
            case .feminine:
                return [Cell(word: "مُسۡلِمَاتٌ", ending: "اتٌ", reading: "muslimātun", mark: String(localized: "dammatayn")),
                        Cell(word: "مُسۡلِمَاتٍ", ending: "اتٍ", reading: "muslimātin", mark: String(localized: "kasratayn, for both"))]
            case .broken:
                return [Cell(word: "رِجَالٌ", ending: "لٌ", reading: "rijālun", mark: String(localized: "dammatayn")),
                        Cell(word: "رِجَالًا", ending: "لًا", reading: "rijālan", mark: String(localized: "fathatayn")),
                        Cell(word: "رِجَالٍ", ending: "لٍ", reading: "rijālin", mark: String(localized: "kasratayn"))]
            }
        }
    }

    struct Cell {
        let word: String
        let ending: String
        let reading: String
        let mark: String
    }

    let kinds: [Kind]

    var body: some View {
        Grid(horizontalSpacing: 6, verticalSpacing: 6) {
            GridRow {
                caseName(String(localized: "Raf\u{2018}"))
                caseName(String(localized: "NaSb"))
                caseName(String(localized: "Jarr"))
            }

            ForEach(kinds, id: \.self) { kind in
                // A lone kind is named by its section; several need their names.
                if kinds.count > 1 {
                    Text(kind.title.localizedUppercase)
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .environment(\.layoutDirection, interfaceDirection)
                        .padding(.top, 4)
                }

                GridRow {
                    let cells = kind.cells
                    ForEach(Array(cells.enumerated()), id: \.offset) { index, item in
                        cell(item)
                            .gridCellColumns(cells.count == 2 && index == 1 ? 2 : 1)
                    }
                }
            }
        }
        // Right to left, like the script: raf\u{2018} first, on the right.
        .environment(\.layoutDirection, .rightToLeft)
        .padding(.vertical, 4)
    }

    private func caseName(_ name: String) -> some View {
        Text(name)
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity)
    }

    private func cell(_ item: Cell) -> some View {
        VStack(spacing: 1) {
            Text(GrammarTint.attributed(item.word, ranges: GrammarTint.ranges(of: [item.ending], in: item.word), color: appearance.accent))
                .font(useFontArabic ? appearance.islamArabicFont(base: 22, relativeTo: .title3) : .title3)
                .arabicFontDesign(custom: useFontArabic && appearance.islamUsesCustomArabicFace)
                .arabicLetterTypeFloor(steps: letterSizeSteps)
                .lineLimit(1)
                .minimumScaleFactor(0.4)

            if !hideEnglish {
                Text(marked: item.reading)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            Text(item.mark)
                .font(.caption.weight(.medium))
                .foregroundColor(appearance.accent)
        }
        // The readings and marks (the Arabic keeps its own one line) are the table's equals: "kasratayn,
        // for both" wraps rather than shrinking beside "dammatayn" (Abu, 2026-12-10: "it's chopped").
        .multilineTextAlignment(.center)
        .wrapOnPhone(watchScale: 0.6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(appearance.accent.opacity(0.08))
        )
        .accessibilityElement(children: .combine)
    }
}

/// A lesson's table: the columns named once along the top, then a row of cells for each name down the
/// side, in the interface's own order. A row's cells are one height whatever is in them. At the
/// accessibility text sizes, and on the watch, the name moves to a line of its own above its cells, so the
/// Arabic has the whole width.
struct GrammarTableView: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    var letterSizeSteps: Int = Settings.shared.arabicLetterSizeIndex
    var hideEnglish: Bool = Settings.shared.hideEnglishInArabicLetters
    var useFontArabic: Bool = Settings.shared.useFontArabic

    let table: GrammarTable

    private var stacked: Bool { WatchMetric.pick(dynamicTypeSize.isAccessibilitySize, watch: true) }
    private var gap: CGFloat { WatchMetric.pick(6, watch: 3) }

    var body: some View {
        Grid(horizontalSpacing: gap, verticalSpacing: gap) {
            GridRow(alignment: .bottom) {
                if !stacked { Color.clear.frame(width: 0, height: 0) }
                ForEach(Array(table.columns.enumerated()), id: \.offset) { _, name in
                    Text(name)
                        .font(WatchMetric.pick(.caption.weight(.semibold), watch: .footnote.weight(.semibold)))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                }
            }
            // Every row reads its columns' names itself.
            .accessibilityHidden(true)

            ForEach(Array(table.rows.enumerated()), id: \.offset) { _, row in
                if stacked {
                    label(row)
                        .padding(.top, 4)
                        .accessibilityLabel(spoken(row))
                }
                GridRow {
                    if !stacked {
                        label(row)
                            .gridColumnAlignment(.leading)
                            .accessibilityLabel(spoken(row))
                    }
                    ForEach(Array(row.cells.enumerated()), id: \.offset) { _, item in
                        cell(item).accessibilityHidden(true)
                    }
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 4)
    }

    private func label(_ row: GrammarTable.Row) -> some View {
        Text(row.label)
            .font(WatchMetric.pick(.subheadline.weight(.semibold), watch: .caption2.weight(.semibold)))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: stacked ? .infinity : nil, alignment: .leading)
    }

    private func spoken(_ row: GrammarTable.Row) -> String {
        let cells = zip(table.columns, row.cells).map { "\($0): \($1.plainText)" }
        return ([row.label] + cells).joined(separator: ", ")
    }

    @ViewBuilder
    private func content(_ item: GrammarTable.Cell) -> some View {
        switch item {
        case .arabic(let word, let reading, let ending):
            Text(GrammarTint.attributed(word, ranges: ending.map { GrammarTint.ranges(of: [$0], in: word) } ?? [],
                                        color: appearance.accent))
                .font(useFontArabic ? appearance.islamArabicFont(base: WatchMetric.pick(22, watch: 17), relativeTo: .title3) : .title3)
                .arabicFontDesign(custom: useFontArabic && appearance.islamUsesCustomArabicFace)
                .arabicLetterTypeFloor(steps: letterSizeSteps)
                .lineLimit(1)
                .minimumScaleFactor(0.4)
            if let reading, !hideEnglish {
                Text(marked: reading)
                    .font(WatchMetric.pick(.caption2, watch: .system(size: 10)))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
        case .text(let text):
            QuotedArabicText(text, WatchMetric.pick(.footnote, watch: .footnote))
                .fixedSize(horizontal: false, vertical: true)
        case .yes:
            mark("checkmark", appearance.accent)
        case .no:
            mark("xmark", .secondary)
        }
    }

    private func mark(_ symbol: String, _ color: Color) -> some View {
        Image(systemName: symbol)
            .font(WatchMetric.pick(.body.weight(.semibold), watch: .caption2.weight(.semibold)))
            .foregroundColor(color)
    }

    private func cell(_ item: GrammarTable.Cell) -> some View {
        VStack(spacing: 1) { content(item) }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.vertical, WatchMetric.pick(8, watch: 4))
            .padding(.horizontal, 4)
            .background(
                RoundedRectangle(cornerRadius: WatchMetric.pick(12, watch: 8), style: .continuous)
                    .fill(appearance.accent.opacity(0.08))
            )
    }
}

/// A broken plural beside its singular, read from the right: the root letters tinted in both, so the
/// eye sees them stay put while the shape around them changes, and under each the pattern it follows,
/// written on ف ع ل with those three tinted the same way. Tap to select; the voice says both.
struct BrokenPluralRow: View {
    @Environment(\.appearance) private var appearance
    var letterSizeSteps: Int = Settings.shared.arabicLetterSizeIndex
    var hideEnglish: Bool = Settings.shared.hideEnglishInArabicLetters
    var useFontArabic: Bool = Settings.shared.useFontArabic
    @ObservedObject private var selection = ArabicPracticeSelection.shared

    let singular: String
    let plural: String
    /// The root letters, bare: each letter of a form whose base is one of these is tinted.
    let root: String
    let singularPattern: String
    let pluralPattern: String
    let reading: String
    let gloss: String

    var body: some View {
        let id = "plural:" + singular
        let isSelected = selection.isSelected(id)

        return HStack(alignment: .center, spacing: 12) {
            if !hideEnglish {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: reading)
                        .font(.subheadline.weight(.semibold))
                    Text(gloss)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            HStack(alignment: .center, spacing: 10) {
                form(singular, pattern: singularPattern)
                // Forward in a right-to-left row points left, from the singular to the plural.
                Image(systemName: "arrow.forward")
                    .font(.caption.weight(.bold))
                    .foregroundColor(.secondary)
                    .accessibilityHidden(true)
                form(plural, pattern: pluralPattern)
            }
            .environment(\.layoutDirection, .rightToLeft)
        }
        .opensBeside(isSelected, spacing: 12) { PracticeListenButton(text: "\(singular)، \(plural)") }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .arabicPracticeRowSelection(isSelected, hInset: -8, vInset: -2)
        .onTapGesture {
            Settings.shared.hapticFeedback()
            RowGrowth.toggle { selection.toggle(id) }
        }
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(isSelected ? String(localized: "\(reading), \(gloss), selected") : String(localized: "\(reading), \(gloss)"))
    }

    private func form(_ word: String, pattern: String) -> some View {
        VStack(spacing: 1) {
            Text(RootTint.attributed(word, root: root, color: appearance.accent))
                .font(useFontArabic ? appearance.islamArabicFont(base: 24, relativeTo: .title2) : .title2)
                .arabicFontDesign(custom: useFontArabic && appearance.islamUsesCustomArabicFace)
                .arabicLetterTypeFloor(steps: letterSizeSteps)
                .lineLimit(1)
                .minimumScaleFactor(0.5)

            Text(RootTint.attributed(pattern, root: "فعل", color: appearance.accent.opacity(0.75)))
                .arabicName(.footnote)
                .foregroundColor(.secondary)
                .lineLimit(1)
        }
    }
}

// MARK: - Colours, cards and word kinds

/// Tints the letters of a word that belong to its root: each Character (a letter with its marks) whose
/// base letter is one of `root`'s, so a vowel never splits from its letter.
enum RootTint {
    static func attributed(_ word: String, root: String, color: Color) -> AttributedString {
        let letters = Set(root.unicodeScalars)
        var attributed = AttributedString()
        for character in word {
            var piece = AttributedString(String(character))
            if let base = character.unicodeScalars.first, letters.contains(base) {
                piece.foregroundColor = color
            }
            attributed += piece
        }
        return attributed
    }
}

/// Finds and tints the part of an Arabic phrase a grammar row is about.
enum GrammarTint {
    /// The ranges of each piece in `text`, matched Character by Character. A Character is a letter
    /// with its marks, so a match always starts and ends on whole letters (a tinted ending never splits
    /// a letter from its vowel), and Character equality is canonical, so a piece typed fatha-then-shaddah
    /// still finds the Quran text's shaddah-then-fatha.
    static func ranges(of pieces: [String], in text: String, every: Bool = false) -> [Range<String.Index>] {
        let characters = Array(text)
        let starts = Array(text.indices) + [text.endIndex]
        var found: [Range<String.Index>] = []
        for piece in pieces {
            let target = Array(piece)
            guard !target.isEmpty, target.count <= characters.count else { continue }
            var matches: [Int] = []
            for start in 0...(characters.count - target.count)
            where characters[start..<(start + target.count)].elementsEqual(target) {
                matches.append(start)
            }
            for start in every ? matches : Array(matches.suffix(1)) {
                found.append(starts[start]..<starts[start + target.count])
            }
        }
        return found
    }

    /// `text` with `ranges` in `color`: one attributed string, so the letters still join across a tint.
    /// With `highlightAllah`, the name of Allah is red first (Islam Settings' Highlight Allah, as
    /// `Text.islamArabic` paints it) and the tint goes over it only where a row is ABOUT that word, the
    /// way a tajweed rule's paint outranks the name in the readers.
    static func attributed(_ text: String, ranges: [Range<String.Index>], color: Color,
                           highlightAllah: Bool = false) -> AttributedString {
        var attributed = Text.islamHighlighted(text, highlightAllah: highlightAllah) ?? AttributedString(text)
        for range in ranges {
            if let start = AttributedString.Index(range.lowerBound, within: attributed),
               let end = AttributedString.Index(range.upperBound, within: attributed) {
                attributed[start..<end].foregroundColor = color
            }
        }
        return attributed
    }
}

/// A tile in a grammar page's strip: an Arabic specimen and its reading over a title and a caption,
/// the Hamzatul WaSl page's two-hamza card. `isCurrent` fills it, for the page you are on.
struct GrammarCard: View {
    @Environment(\.appearance) private var appearance
    var letterSizeSteps: Int = Settings.shared.arabicLetterSizeIndex
    var hideEnglish: Bool = Settings.shared.hideEnglishInArabicLetters
    var useFontArabic: Bool = Settings.shared.useFontArabic

    let specimen: String
    let reading: String
    let title: String
    let caption: String
    var isCurrent = false

    var body: some View {
        VStack(spacing: 3) {
            Text(specimen)
                .font(useFontArabic ? appearance.islamArabicFont(base: 28, relativeTo: .title) : .title)
                .arabicFontDesign(custom: useFontArabic && appearance.islamUsesCustomArabicFace)
                .arabicLetterTypeFloor(steps: letterSizeSteps)
                .foregroundColor(appearance.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.4)

            if !hideEnglish {
                Text(marked: reading)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            Text(title)
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.center)

            if !hideEnglish {
                Text(caption)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(appearance.accent.opacity(isCurrent ? 0.2 : 0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(appearance.accent.opacity(isCurrent ? 0.6 : 0), lineWidth: 1.5)
        )
        .accessibilityElement(children: .combine)
    }
}

/// The three kinds of word, the page's own filled: the noun, verb and harf pages open on it, so each
/// says where it sits among the other two.
struct WordKindsStrip: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    let current: ArabicGrammarTopic

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            GrammarCard(specimen: ArabicGrammarTopic.noun.specimen, reading: "ism",
                        title: String(localized: "Noun"), caption: String(localized: "a name: a person, a thing, an idea"),
                        isCurrent: current == .noun)
            GrammarCard(specimen: ArabicGrammarTopic.verb.specimen, reading: "fiʿl",
                        title: String(localized: "Verb"), caption: String(localized: "an action, in a time"),
                        isCurrent: current == .verb)
            // "Particle" under the reading Harf, so the tile does not say Harf twice. Dotted keys here and on
            // the verb page's cards: the catalog's plain "Particle" and "Command" are the word-grammar
            // card's لام الحرف and لام الأمر (Localization Guide, "Two meanings, two keys").
            GrammarCard(specimen: ArabicGrammarTopic.harf.specimen, reading: "ḥarf",
                        title: String(localized: "grammar.particle", defaultValue: "Particle"), caption: String(localized: "a link: in, from, and"),
                        isCurrent: current == .harf)
        }
        .fixedSize(horizontal: false, vertical: true)
        // Right to left, like the script: the noun first, on the right.
        .environment(\.layoutDirection, .rightToLeft)
        .padding(.vertical, 4)
    }
}

// MARK: - Negation, parsing and counts

/// Which word of no goes with which time: maa and lam over the past, laa over now, lan over what is to
/// come, on one arrow that runs the way the interface reads (right to left in Arabic and Urdu).
struct NegationTimeline: View {
    @Environment(\.appearance) private var appearance
    var letterSizeSteps: Int = Settings.shared.arabicLetterSizeIndex
    var useFontArabic: Bool = Settings.shared.useFontArabic

    private struct Stop: Identifiable {
        let id: String
        let words: [String]
        let time: String
    }

    private var stops: [Stop] {
        [
            Stop(id: "past", words: ["مَا", "لَمۡ"], time: String(localized: "grammar.past", defaultValue: "Past")),
            Stop(id: "now", words: ["لَا"], time: String(localized: "Now")),
            Stop(id: "future", words: ["لَنۡ"], time: String(localized: "Future")),
        ]
    }

    var body: some View {
        let accent = appearance.accent
        VStack(spacing: 6) {
            HStack(spacing: 0) {
                ForEach(stops) { stop in
                    HStack(spacing: 6) {
                        // Right to left inside a stop: maa, then lam.
                        ForEach(stop.words, id: \.self) { word in
                            Text(word)
                                .font(useFontArabic ? appearance.islamArabicFont(base: 24, relativeTo: .title2) : .title2)
                                .arabicFontDesign(custom: useFontArabic && appearance.islamUsesCustomArabicFace)
                                .arabicLetterTypeFloor(steps: letterSizeSteps)
                                .foregroundColor(accent)
                                .lineLimit(1)
                                .minimumScaleFactor(0.5)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(accent.opacity(0.14)))
                        }
                    }
                    .environment(\.layoutDirection, .rightToLeft)
                    .frame(maxWidth: .infinity)
                }
            }

            // The arrow of time: three equal stretches with a tick between each, pointing on.
            HStack(spacing: 0) {
                ForEach(Array(stops.enumerated()), id: \.element.id) { index, _ in
                    Rectangle().fill(accent.opacity(0.55)).frame(height: 2)
                    if index < stops.count - 1 {
                        Rectangle().fill(accent.opacity(0.55)).frame(width: 2, height: 12)
                    }
                }
            }
            .overlay(
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.bold))
                    .foregroundColor(accent.opacity(0.8))
                    .offset(x: 3),
                alignment: .trailing
            )

            HStack(spacing: 0) {
                ForEach(stops) { stop in
                    Text(stop.time)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Past: maa and lam. Now: laa. Future: lan."))
    }
}

/// One ayah's words across the top, right to left, and under each its kind, its job, its case and the
/// sign that shows it: the four questions of i'raab as a table.
struct IraabGrid: View {
    struct Word: Identifiable {
        var id: String { arabic }
        let arabic: String
        let kind: String
        let job: String
        let state: String
        let sign: String
    }

    @Environment(\.appearance) private var appearance
    var letterSizeSteps: Int = Settings.shared.arabicLetterSizeIndex
    var useFontArabic: Bool = Settings.shared.useFontArabic

    let words: [Word]
    private let labelWidth: CGFloat = 44

    private var rows: [(label: String, cell: (Word) -> String)] {
        [
            (String(localized: "Kind"), { $0.kind }),
            (String(localized: "Job"), { $0.job }),
            (String(localized: "Case"), { $0.state }),
            (String(localized: "Sign"), { $0.sign }),
        ]
    }

    var body: some View {
        let accent = appearance.accent
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Color.clear.frame(width: labelWidth, height: 1)
                HStack(spacing: 4) {
                    ForEach(words) { word in
                        Text(word.arabic)
                            .font(useFontArabic ? appearance.islamArabicFont(base: 22, relativeTo: .title3) : .title3)
                            .arabicFontDesign(custom: useFontArabic && appearance.islamUsesCustomArabicFace)
                            .arabicLetterTypeFloor(steps: letterSizeSteps)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .frame(maxWidth: .infinity)
                    }
                }
                // Right to left, like the ayah: wa on the right.
                .environment(\.layoutDirection, .rightToLeft)
            }

            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                HStack(spacing: 4) {
                    Text(row.label)
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(width: labelWidth, alignment: .leading)
                    HStack(spacing: 4) {
                        ForEach(words) { word in
                            let text = row.cell(word)
                            Text(text)
                                .font(.caption.weight(index >= 2 ? .semibold : .regular))
                                .foregroundColor(index >= 2 ? accent : .primary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                                .padding(.vertical, 3)
                                // One height along the row, though a long word shrinks to fit.
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(
                                    Capsule().fill(text.isEmpty ? Color.clear : accent.opacity(index >= 2 ? 0.14 : 0.07))
                                )
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .environment(\.layoutDirection, .rightToLeft)
                }
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}

/// One count per row: the chart kit's ranked bars on the phone, the figures alone on the watch,
/// which has no chart kit.
struct GrammarCountChart: View {
    struct Row: Identifiable {
        let id: String
        let label: String
        let count: Int
    }

    let title: String
    var note: String? = nil
    let rows: [Row]
    /// What each row is a share of, for VoiceOver.
    let total: Int
    var emphasized: Int? = nil

    var body: some View {
        #if os(iOS)
        DataChartBlock(title: title, note: note) {
            DataRowChart(
                bars: rows.map { row in
                    DataBar(id: row.id, label: row.label, value: Double(row.count),
                            spoken: String(localized: "\(row.count) times, \((Double(row.count) / Double(max(total, 1))).formatted(.percent.precision(.fractionLength(1))))"))
                },
                rowHeight: 26,
                labelFont: .footnote,
                emphasized: emphasized,
                labelLimit: 190
            )
        }
        .padding(.vertical, 4)
        #else
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.headline)
            ForEach(rows) { row in
                HStack {
                    Text(row.label)
                    Spacer(minLength: 4)
                    Text(row.count.formatted())
                        .monospacedDigit()
                        .foregroundColor(.secondary)
                }
                .font(.footnote)
            }
            if let note {
                Text(note)
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
        }
        #endif
    }
}

// MARK: - Grammar Terms

/// Grammar Terms: every term the course teaches, built from the lessons themselves
/// (`ArabicGrammarTopic.allTerms`), by chapter in course order. Each row is one term in English and
/// Arabic with what it means, and opens the lesson that teaches it.
struct GrammarTermsView: View {
    private typealias Item = (term: GrammarTerm, topic: ArabicGrammarTopic)

    private let all = ArabicGrammarTopic.allTerms

    private var chapters: [(chapter: GrammarChapter, terms: [Item])] {
        GrammarChapter.allCases.compactMap { chapter in
            let terms = all.filter { $0.topic.chapter == chapter }
            return terms.isEmpty ? nil : (chapter: chapter, terms: terms)
        }
    }

    var body: some View {
        let page = ArabicGrammarTopic.terms
        List {
            Group {
                Section {
                    ResourceHero(eyebrow: String(localized: "Grammar Course").localizedUppercase, systemImage: page.systemImage,
                                 headline: page.title, arabic: page.arabic, source: page.reading,
                                 message: String(localized: "Every term the course teaches, in English and Arabic, in the order the lessons meet them. Tap one to open the lesson that teaches it."),
                                 stats: [ResourceHeroStat(all.count.formatted(), String(localized: "terms")),
                                         ResourceHeroStat(ArabicGrammarTopic.lessons.count.formatted(), String(localized: "lessons"))])
                }
                ForEach(chapters, id: \.chapter) { group in
                    Section {
                        ForEach(group.terms, id: \.term.id) { item in
                            NavigationLink {
                                LazyDestination { item.topic.pagedDestination }
                            } label: {
                                GrammarTermRow(term: item.term, lesson: item.topic.number ?? 0)
                            }
                        }
                    } header: {
                        Text("Chapter \(group.chapter.rawValue) \u{00B7} \(group.chapter.title)", comment: "Grammar Terms section header")
                    }
                }
            }
            .themedListRowBackground()
        }
        .islamPageBar(resource: "arabicGrammar")
        .navigationTitle(page.title)
        .openScreen(.arabicGrammar, id: page.rawValue)
    }
}

/// One row of Grammar Terms: the English name and what it means, the lesson that teaches it, and the
/// Arabic in its job's colour (the accent for a term with no job).
private struct GrammarTermRow: View {
    @Environment(\.appearance) private var appearance
    let term: GrammarTerm
    let lesson: Int

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(term.english)
                    .font(.headline)
                Text(term.gloss)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Lesson \(lesson) \u{00B7} \(term.reading)", comment: "Grammar Terms row: the lesson that teaches the term, then how it is read")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            Spacer(minLength: 8)
            Text(term.arabic)
                .font(appearance.islamArabicFont(base: 22, relativeTo: .title3))
                .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                .foregroundColor(term.role?.color ?? appearance.accent)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}
