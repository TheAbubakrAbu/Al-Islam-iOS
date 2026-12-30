import SwiftUI

/// The ayah's meaning in the language the reader chose (`QuranTranslations.swift`), as the rows draw it: the
/// words in their own direction, whatever the interface's, whose they are, and the translator's own footnotes
/// one tap away. The [1] marks stay in the text either way: QuranEnc's terms keep it as published.
struct OtherTranslationLine<Footer: View>: View {
    let meaning: AyahMeaning
    /// The ayah's number in front of the words, where no line above already opens with it.
    var number: Int? = nil
    var term: String = ""
    let size: CGFloat
    var color: Color = .primary
    let accent: Color
    var highlightAllahNames = false
    var guaranteeMatch = false
    /// A compact row and the watch have no room for them.
    var offersNotes = false
    /// The caption line: whose translation it is, and the ayah's place while the reader is searched.
    @ViewBuilder let footer: () -> Footer

    private var text: String {
        guard let number, !meaning.carriesNumber else { return meaning.text }
        return "\(number). " + meaning.text
    }

    /// The notes one by one, each with its "[1]" as published.
    private var notes: [Footnote] {
        guard offersNotes, let notes = meaning.notes else { return [] }
        return FootnoteStyle.apart(notes, numbers: FootnoteStyle.bracketedNumbers(in: notes), keepsMark: true)
    }

    var body: some View {
        let notes = notes
        let numbered = Set(notes.compactMap(\.number))
        VStack(alignment: .leading, spacing: 2) {
            HighlightedSnippet(
                source: text,
                term: term,
                font: .system(size: size),
                accent: accent,
                fg: color,
                highlightAllahNames: highlightAllahNames,
                guaranteeMatch: guaranteeMatch,
                noteNumbers: numbered.isEmpty ? [] : FootnoteStyle.bracketedNumbers(in: text).filter { numbered.contains($0.number) }
            )
            .opensFootnotes(notes, accent: accent)

            FootnotesDisclosure(count: notes.count, size: AyahRow.footerFontSize(englishSize: size), accent: accent, caption: footer) {
                FootnoteList(notes: notes, size: AyahRow.footerFontSize(englishSize: size), accent: accent)
            }
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lineLimit(nil)
        .environment(\.layoutDirection, meaning.isRightToLeft ? .rightToLeft : .leftToRight)
    }
}
