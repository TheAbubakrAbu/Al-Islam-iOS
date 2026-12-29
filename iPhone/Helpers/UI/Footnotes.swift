import SwiftUI

/// Where a footnote's number stands in a text, in UTF-16 units: the raised number is drawn there (`Footnotes.swift`).
struct FootnoteMark: Hashable, Sendable {
    let offset: Int
    let number: Int
}

/// A note a translator or an editor wrote on a text. The number is nil when no mark in the text leads to it.
struct Footnote: Hashable, Sendable {
    var number: Int?
    let text: String
}

/// The footnotes of a translation or a hadith, one look everywhere (2026-12-25): a small raised number in the text
/// in the accent color, and the notes beneath, smaller and secondary, behind the Footnotes button. Used by the
/// Quran's translations (`AyahRow`, `OtherTranslationLine`, the ayah sheet's card) and the hadiths (`HadithRow`).
enum FootnoteStyle {
    #if DEBUG
    /// `-footnotesOpen`: every note opened, for a screenshot (a tap cannot be scripted in the simulator).
    static let opensAll = ProcessInfo.processInfo.arguments.contains("-footnotesOpen")
    #else
    static let opensAll = false
    #endif

    /// The address of a number that opens its note where it stands (`TafsirNotes`): "alislam-note:12".
    static let linkScheme = "alislam-note"

    /// ¹ ² ³: the type's own raised numbers, as the editor's marks in Bulugh al-Maram are drawn.
    static func raised(_ number: Int) -> String {
        String(String(number).compactMap { $0.wholeNumberValue.map { digits[$0] } })
    }

    private static let digits = Array("\u{2070}\u{00B9}\u{00B2}\u{00B3}\u{2074}\u{2075}\u{2076}\u{2077}\u{2078}\u{2079}")
    private static let digitUnits = Set(digits.flatMap(\.utf16))

    /// Where raised numbers already stand in a text (Bulugh al-Maram's Arabic), to be painted as these are.
    static func numbers(in text: String) -> [NSRange] {
        var out: [NSRange] = []
        for (index, unit) in text.utf16.enumerated() where digitUnits.contains(unit) {
            if let last = out.last, NSMaxRange(last) == index { out[out.count - 1].length += 1 } else { out.append(NSRange(location: index, length: 1)) }
        }
        return out
    }

    /// `text`, drawn from `source`, with its marks set in. Last, after every highlight: the paint is counted in the
    /// source's own letters. A word joiner keeps a number on its word's line.
    static func marked(_ text: AttributedString, source: String, marks: [FootnoteMark], accent: Color) -> AttributedString {
        guard !marks.isEmpty else { return text }
        var out = AttributedString()
        var from = text.startIndex
        for mark in marks.sorted(by: { $0.offset < $1.offset }) {
            guard let place = Range(NSRange(location: mark.offset, length: 0), in: source)?.lowerBound,
                  let at = AttributedString.Index(place, within: text), at >= from else { continue }
            out.append(text[from..<at])
            var number = AttributedString("\u{2060}" + raised(mark.number))
            number.foregroundColor = accent
            out.append(number)
            from = at
        }
        out.append(text[from...])
        return out
    }
}

/// The Footnotes button, beside the caption that names a translation or under a hadith, and what it opens.
struct FootnotesDisclosure<Caption: View, Notes: View>: View {
    var alignment: HorizontalAlignment = .leading
    /// False draws the caption alone.
    var hasNotes = true
    /// The caption's size: the button is set in it.
    let size: CGFloat
    let accent: Color
    /// Open until the reader closes them: a search found its words in a note, or the note is a caution.
    var startsOpen = false
    @ViewBuilder let caption: () -> Caption
    @ViewBuilder let notes: () -> Notes

    /// Nil until the button is touched.
    @State private var choice: Bool?
    private var isOpen: Bool { choice ?? (startsOpen || FootnoteStyle.opensAll) }

    var body: some View {
        VStack(alignment: alignment, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                caption()
                if hasNotes { button }
            }
            if hasNotes, isOpen { notes() }
        }
        // Closed by hand before a search: they open again when it finds its words in them (2026-12-28).
        .onChange(of: startsOpen) { opens in if opens, choice == false { choice = nil } }
    }

    private var button: some View {
        Button {
            Settings.shared.hapticFeedback()
            choice = !isOpen
        } label: {
            // On the word's baseline: a centered row answers with the chevron's own, and the word then hung under
            // the caption beside it. The chevron stands at half a capital's height.
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text("Footnotes")
                Image(systemName: "chevron.down")
                    .font(.system(size: size * 0.7, weight: .semibold))
                    .rotationEffect(.degrees(isOpen ? 180 : 0))
                    .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + size * 0.35 }
                    .accessibilityHidden(true)
            }
            .font(.system(size: size))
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
        .accessibilityValue(isOpen ? Text("Expanded") : Text("Collapsed"))
    }
}

extension FootnotesDisclosure where Caption == EmptyView {
    init(alignment: HorizontalAlignment = .leading, size: CGFloat, accent: Color, startsOpen: Bool = false,
         @ViewBuilder notes: @escaping () -> Notes) {
        self.init(alignment: alignment, size: size, accent: accent, startsOpen: startsOpen, caption: { EmptyView() }, notes: notes)
    }
}

/// The notes themselves, each on its own lines behind its number.
struct FootnoteList: View {
    let notes: [Footnote]
    let size: CGFloat
    let accent: Color
    /// What a search paints, and the spans it found in each note.
    var term: String = ""
    var spans: [[NSRange]] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(notes.enumerated()), id: \.offset) { index, note in
                HighlightedSnippet(
                    source: note.text, term: term, font: .system(size: size), accent: accent, fg: .secondary,
                    leadingPrefix: note.number.map { FootnoteStyle.raised($0) + " " } ?? "",
                    leadingPrefixColor: accent,
                    extraHighlightRanges: spans.indices.contains(index) ? spans[index] : []
                )
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .multilineTextAlignment(.leading)
        .lineLimit(nil)
    }
}
