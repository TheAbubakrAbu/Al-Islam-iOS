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

    @State private var showsNotes = false

    private var text: String {
        guard let number, !meaning.carriesNumber else { return meaning.text }
        return "\(number). " + meaning.text
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HighlightedSnippet(
                source: text,
                term: term,
                font: .system(size: size),
                accent: accent,
                fg: color,
                highlightAllahNames: highlightAllahNames,
                guaranteeMatch: guaranteeMatch
            )

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                footer()
                if offersNotes, meaning.notes != nil { notesButton }
            }

            if showsNotes, let notes = meaning.notes {
                Text(verbatim: notes)
                    .font(.system(size: AyahRow.footerFontSize(englishSize: size)))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lineLimit(nil)
        .environment(\.layoutDirection, meaning.isRightToLeft ? .rightToLeft : .leftToRight)
    }

    private var notesButton: some View {
        Button {
            Settings.shared.hapticFeedback()
            showsNotes.toggle()
        } label: {
            HStack(spacing: 3) {
                Text("Footnotes")
                Image(systemName: "chevron.down")
                    .font(.system(size: AyahRow.footerFontSize(englishSize: size) * 0.7, weight: .semibold))
                    .rotationEffect(.degrees(showsNotes ? 180 : 0))
                    .accessibilityHidden(true)
            }
            .font(.system(size: AyahRow.footerFontSize(englishSize: size)))
            .foregroundColor(accent)
            .lineLimit(1)
            .fixedSize()
            // A caption-sized word with a finger-sized target.
            .padding(.vertical, 10)
            .padding(.horizontal, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .padding(.vertical, -10)
        .padding(.horizontal, -8)
    }
}
