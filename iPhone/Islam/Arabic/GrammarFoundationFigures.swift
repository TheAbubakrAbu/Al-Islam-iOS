#if os(iOS)
import SwiftUI

// The pictures drawn for Grammar Foundations (Docs/Product/Foundations Course Practice Design.md): one a
// page, each saying the page's idea before a word of it is read, and large enough to turn round and show a
// class (LessonSlides.swift hosts them at a bigger text size, so nothing here is a fixed height). The other
// pages use drawings the course already has (`GrammarFigureView`).

// MARK: - Two phrases, one difference

/// Two short phrases one over the other: the same words with the endings swapped, a noun with and without
/// al, a sentence that opens on a noun over one that opens on a verb. Each part wears its job's colour and
/// name, as in every example card, so the eye finds what moved. A tap says a made-up phrase aloud.
struct GrammarPairFigure: View {
    @Environment(\.appearance) private var appearance

    let first: GrammarPairSide
    let second: GrammarPairSide

    var body: some View {
        VStack(spacing: 10) {
            card(first)
            card(second)
        }
        .padding(.vertical, 4)
    }

    private func card(_ side: GrammarPairSide) -> some View {
        let example = side.example
        let isQuran = example.reference != nil
        return VStack(spacing: 8) {
            Text(side.label)
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            WrappingHStack(spacing: 6, lineSpacing: 8, alignment: .center) {
                ForEach(Array(example.parts.enumerated()), id: \.offset) { _, part in
                    GrammarPartBlock(part: part, hasJobs: example.hasJobs,
                                     font: isQuran ? .arabic(Settings.hafsUthmaniFontName, size: 28, relativeTo: .title)
                                                   : appearance.islamArabicFont(base: 28, relativeTo: .title),
                                     customFace: isQuran || appearance.islamUsesCustomArabicFace, accent: appearance.accent)
                }
            }
            .frame(maxWidth: .infinity)
            // The first word on the right, as Arabic reads.
            .environment(\.layoutDirection, .rightToLeft)

            VStack(spacing: 2) {
                QuotedArabicText(GrammarPaint.translation(example.translation, highlightAllah: appearance.highlightAllahIslam),
                                 .subheadline, weight: .semibold)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text(marked: example.reading)
                    .font(.caption.italic())
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let reference = example.reference {
                    Text(QuranSurahNames.naming(String(localized: "Quran \(reference)")).articleDisplayDigits)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .padding(.horizontal, 10)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(appearance.accent.opacity(0.08)))
        .contentShape(Rectangle())
        .onTapGesture {
            guard !isQuran else { return }
            Settings.shared.hapticFeedback()
            ArabicSpeech.shared.speak(example.arabic)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(side.label): \(example.arabic), \(GrammarMarkup.plain(example.translation))")
        .accessibilityAddTraits(isQuran ? [] : .isButton)
    }
}

// MARK: - One root, five forms

/// The root of knowing in five of the ten verb forms: the three root letters stay in plain ink and what each
/// form adds is lit, so the meaning's turn is seen beside the letter that turned it.
struct RootFormsFigure: View {
    @Environment(\.appearance) private var appearance

    private struct Form: Identifiable {
        let number: String
        /// The added letters in brackets (`DiagramPaint`).
        let arabic: String
        let reading: String
        let english: String

        var id: String { number }
    }

    private static let forms = [
        Form(number: "I", arabic: "عَلِمَ", reading: "ʿalima", english: String(localized: "he knew")),
        Form(number: "II", arabic: "عَ[لَّ]مَ", reading: "ʿallama", english: String(localized: "he taught")),
        Form(number: "IV", arabic: "[أَ]عۡلَمَ", reading: "aʿlama", english: String(localized: "he informed")),
        Form(number: "V", arabic: "[تَ]عَ[لَّ]مَ", reading: "taʿallama", english: String(localized: "he learned")),
        Form(number: "X", arabic: "[ٱسۡتَ]عۡلَمَ", reading: "istaʿlama", english: String(localized: "he asked to know")),
    ]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Self.forms) { form in
                if form.number != "I" { Divider() }
                row(form)
            }
        }
        .padding(.vertical, 2)
        .padding(.horizontal, 12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(appearance.accent.opacity(0.08)))
        .padding(.vertical, 4)
    }

    private func row(_ form: Form) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text(form.number)
                .font(.caption.weight(.heavy))
                .foregroundColor(appearance.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: 30, height: 30)
                .background(Circle().fill(appearance.accent.opacity(0.14)))
                .insidePicture()
            VStack(alignment: .leading, spacing: 1) {
                Text(form.english)
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                Text(marked: form.reading)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            DiagramArabic(form.arabic, size: 28, lit: appearance.accent, quran: false)
                .layoutPriority(1)
        }
        .padding(.vertical, 9)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Form \(form.number): \(DiagramPaint.plain(form.arabic)), \(form.english)"))
    }
}

// MARK: - Where the weak letter sits

/// Four roots, three boxes each and read from the right, with the waaw or the yaa lit: first, in the middle,
/// last, or twice.
struct WeakRootsFigure: View {
    @Environment(\.appearance) private var appearance
    private let side: CGFloat = 42

    private struct Kind: Identifiable {
        let name: String
        let root: [String]
        let weak: Set<Int>
        let verb: String

        var id: String { verb }
    }

    // The verbs of the lesson's first step, and the letters its present tenses show.
    private static let kinds = [
        Kind(name: String(localized: "Weak first"), root: ["و", "ع", "د"], weak: [0], verb: "وَعَدَ"),
        Kind(name: String(localized: "Hollow"), root: ["ق", "و", "ل"], weak: [1], verb: "قَالَ"),
        Kind(name: String(localized: "Weak last"), root: ["د", "ع", "و"], weak: [2], verb: "دَعَا"),
        Kind(name: String(localized: "Doubly weak"), root: ["و", "ق", "ي"], weak: [0, 2], verb: "وَقَىٰ"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Self.kinds) { kind in
                if kind.name != Self.kinds[0].name { Divider() }
                row(kind)
            }
        }
        .padding(.vertical, 2)
        .padding(.horizontal, 12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(appearance.accent.opacity(0.08)))
        .padding(.vertical, 4)
    }

    private func row(_ kind: Kind) -> some View {
        BesideOrBelow(spacing: 12, lineSpacing: 6) {
            VStack(alignment: .leading, spacing: 1) {
                Text(kind.name)
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                DiagramArabic(kind.verb, size: 22, lit: appearance.accent, quran: false)
            }
        } value: {
            HStack(spacing: 5) {
                ForEach(Array(kind.root.enumerated()), id: \.offset) { place, letter in
                    let lit = kind.weak.contains(place)
                    DiagramArabic(letter, size: 24, lit: appearance.accent,
                                  base: lit ? appearance.accent : .primary, quran: false)
                        .frame(width: side, height: side)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(lit ? appearance.accent.opacity(0.18) : Color.secondary.opacity(0.10)))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(appearance.accent, lineWidth: lit ? 1.5 : 0))
                }
            }
            .insidePicture()
            .environment(\.layoutDirection, .rightToLeft)
        }
        .padding(.vertical, 9)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(kind.name): \(kind.verb), \(kind.root.joined(separator: " "))")
    }
}

// MARK: - What a small word does

/// The small words that change the word after them, a card for each thing they do: the words, what the next
/// word turns to, and a short phrase with the ending they caused lit.
struct WordPowersFigure: View {
    @Environment(\.appearance) private var appearance

    private struct Power: Identifiable {
        let id: Int
        let words: String
        let effect: String
        /// The ending the word causes, in brackets (`DiagramPaint`).
        let phrase: String
        let english: String
    }

    private static let powers = [
        Power(id: 0, words: "فِي \u{00B7} مِنۡ \u{00B7} إِلَىٰ \u{00B7} عَلَىٰ", effect: String(localized: "The next noun takes the i-case"),
              phrase: "فِي ٱلۡبَيۡ[تِ]", english: String(localized: "in the house")),
        Power(id: 1, words: "إِنَّ \u{00B7} أَنَّ \u{00B7} لَٰكِنَّ", effect: String(localized: "The subject takes the a-case"),
              phrase: "إِنَّ ٱلۡبَيۡ[تَ] كَبِيرٌ", english: String(localized: "indeed, the house is big")),
        Power(id: 2, words: "كَانَ \u{00B7} أَصۡبَحَ \u{00B7} لَيۡسَ", effect: String(localized: "The predicate takes the a-case"),
              phrase: "كَانَ ٱلۡبَيۡتُ كَبِي[رًا]", english: String(localized: "the house was big")),
        Power(id: 3, words: "أَن \u{00B7} لَن", effect: String(localized: "The present verb takes the a-case"),
              phrase: "لَن يَكۡتُ[بَ]", english: String(localized: "he will never write")),
        Power(id: 4, words: "لَمۡ", effect: String(localized: "The present verb stops on a sukoon"),
              phrase: "لَمۡ يَكۡتُ[بۡ]", english: String(localized: "he did not write")),
    ]

    var body: some View {
        VStack(spacing: 8) {
            ForEach(Self.powers) { card($0) }
        }
        .padding(.vertical, 4)
    }

    private func card(_ power: Power) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            DiagramArabic(power.words, size: 22, lit: appearance.accent, base: appearance.accent, quran: false)
                .frame(maxWidth: .infinity, alignment: .trailing)
                // On the right, as Arabic sits, in either interface.
                .environment(\.layoutDirection, .leftToRight)
            Text(power.effect)
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            BesideOrBelow(spacing: 8, lineSpacing: 2) {
                Text(power.english)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } value: {
                DiagramArabic(power.phrase, size: 22, lit: appearance.accent, quran: false)
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(appearance.accent.opacity(0.08)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(power.words): \(power.effect). \(DiagramPaint.plain(power.phrase)), \(power.english)")
    }
}
#endif
