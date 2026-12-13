import SwiftUI

// The drawings a grammar lesson shows, by `GrammarFigure` case. The figure views themselves still sit
// in the old page files (ArabicGrammarViews.swift, ArabicGrammarMorePages.swift) until those pages are
// deleted; then they move here. Phone only: the watch's compact lesson leaves figures out.

#if os(iOS)
struct GrammarFigureView: View {
    let figure: GrammarFigure

    var body: some View {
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
        case .iraab(let words):
            IraabGrid(words: words)
        case .countChart(let title, let note, let rows, let total, let emphasized):
            GrammarCountChart(title: title, note: note, rows: rows, total: total, emphasized: emphasized)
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
