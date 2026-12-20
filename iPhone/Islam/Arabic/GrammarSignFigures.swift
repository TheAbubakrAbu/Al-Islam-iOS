#if os(iOS)
import SwiftUI

// The drawings of the signs a word is known by (Abu, 2026-12-19, sharing a reel series that walks through
// al-Ajurrumiyyah, and one on ar-RaHmaan and ar-RaHeem: "include all of these where it belongs"). Each is a
// `GrammarFigure` a lesson names:
//   - Noun, Verb or Harf: the book's opening, the verb's four signs hung from it, the two taas, and a word
//     put to the test of all eight signs;
//   - Roots and Patterns: one root on two patterns;
//   - Masculine and Feminine: two sukoons that meet (12:51);
//   - The Present and the Command: now, soon and further off.
//
// The kinds keep the course's colours (`GrammarRole`): a verb purple, a harf grey; a noun, which has no job
// of its own there, takes the subject's blue. Red stays the name of Allah's. A picture here is only ever of
// a pattern or of plain words, never of one of the Names of Allah.

// MARK: - Kit

/// Arabic in these drawings, with the letters a drawing is about lit: "[قَدۡ] أَفۡلَحَ" lights qad. The whole
/// phrase is one text, so a lit letter still joins its neighbours. The mushaf's own words are in Uthmani.
private struct SignArabic: View {
    @Environment(\.appearance) private var appearance
    let text: String
    var size: CGFloat = 26
    var lit: Color
    var base: Color = .primary
    var quran = false

    var body: some View {
        Text(DiagramPaint.marked(text, lit: lit, base: base))
            .font(quran ? Font.arabic(Settings.hafsUthmaniFontName, size: size, relativeTo: .title2)
                        : appearance.islamArabicFont(base: size, relativeTo: .title2))
            .arabicFontDesign(custom: quran || appearance.islamUsesCustomArabicFace)
            .lineLimit(1)
            .minimumScaleFactor(0.45)
    }
}

/// A few words on a tint of their kind's colour.
private struct SignChip: View {
    let text: String
    let color: Color
    var symbol: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            if let symbol { Image(systemName: symbol).font(.caption2.weight(.bold)) }
            Text(text).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(color)
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(color.opacity(0.13)))
    }
}

private extension View {
    /// A card that fills its row before it paints, so cards side by side are one height (Design Grammar 4b).
    func signCard(_ color: Color, outlined: Bool = false) -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .padding(.vertical, 12)
            .padding(.horizontal, 8)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(color.opacity(0.09)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(color.opacity(outlined ? 0.55 : 0), lineWidth: 1.5))
    }
}

/// The three kinds in the course's colours.
enum SignKind: String, CaseIterable {
    case noun, verb, harf

    var color: Color {
        switch self {
        case .noun: return GrammarTone.blue.color
        case .verb: return GrammarRole.verb.color
        case .harf: return GrammarRole.harf.color
        }
    }
}

// MARK: - The signs

/// The eight signs the lesson tests a word with: four only a noun takes, four only a verb takes. Al-Ajurrumiyyah
/// gives the verb these four; of the noun's it names tanween, al and the kasra with the harfs that bring it.
enum WordSign: String, CaseIterable, Identifiable {
    case tanween, al, kasra, yaa
    case qad, sa, sawfa, taa

    var id: String { rawValue }

    static let nounSigns: [WordSign] = [.tanween, .al, .kasra, .yaa]
    static let verbSigns: [WordSign] = [.qad, .sa, .sawfa, .taa]

    var kind: SignKind { Self.nounSigns.contains(self) ? .noun : .verb }

    var arabic: String {
        switch self {
        case .tanween: return "ــٌ"
        case .al: return "ٱلۡ"
        case .kasra: return "ــِ"
        case .yaa: return "يَا"
        case .qad: return "قَدۡ"
        case .sa: return "سَـ"
        case .sawfa: return "سَوۡفَ"
        case .taa: return "ـتۡ"
        }
    }

    var reading: String {
        switch self {
        case .tanween: return "-un"
        case .al: return "al-"
        case .kasra: return "-i"
        case .yaa: return "yaa"
        case .qad: return "qad"
        case .sa: return "sa-"
        case .sawfa: return "sawfa"
        case .taa: return "-at"
        }
    }
}

// MARK: - The verb's four signs

/// The verb's plate with its four signs hung under it, right to left. Tap one: what it goes with, and what it
/// says, on two cards. Every sign's cards are laid out at once, so the row never changes height.
struct VerbSignsFigure: View {
    @Environment(\.appearance) private var appearance
    @State private var selection: WordSign
    /// How far each sign is out of plumb, in degrees: the one just tapped swings once and settles.
    @State private var swing: [WordSign: Double] = [:]
    @ScaledMetric(relativeTo: .title3) private var bead: CGFloat = 54

    init(selection: WordSign = .qad) { _selection = State(initialValue: selection) }

    struct Card: Identifiable {
        let arabic: String
        let reading: String
        let english: String
        let note: String
        var id: String { arabic }
    }

    /// The sign's two cards, the first on the right. Brackets mark the sign.
    static func cards(_ sign: WordSign) -> [Card] {
        switch sign {
        case .qad:
            return [
                Card(arabic: "[قَدۡ] أَفۡلَحَ", reading: "qad aflaHa", english: String(localized: "he has succeeded"),
                     note: String(localized: "Before a past verb: it is done.")),
                Card(arabic: "[قَدۡ] يَذۡهَبُ", reading: "qad yadh-habu", english: String(localized: "he may go"),
                     note: String(localized: "Before a present verb: perhaps, or sometimes.")),
            ]
        case .sa:
            return [
                Card(arabic: "يَقُولُ", reading: "yaqoolu", english: String(localized: "he says"),
                     note: String(localized: "A present verb: now, or later.")),
                Card(arabic: "[سَ]يَقُولُ", reading: "sa-yaqoolu", english: String(localized: "he will say"),
                     note: String(localized: "Written onto its front: only the future.")),
            ]
        case .sawfa:
            return [
                Card(arabic: "يَقُولُ", reading: "yaqoolu", english: String(localized: "he says"),
                     note: String(localized: "A present verb: now, or later.")),
                Card(arabic: "[سَوۡفَ] يَقُولُ", reading: "sawfa yaqoolu", english: String(localized: "he will say"),
                     note: String(localized: "A word of its own in front: the future, often further off.")),
            ]
        case .taa:
            return [
                Card(arabic: "قَالَ", reading: "qaala", english: String(localized: "he said"),
                     note: String(localized: "A past verb.")),
                Card(arabic: "قَالَ[تۡ]", reading: "qaalat", english: String(localized: "she said"),
                     note: String(localized: "The quiet taa on its end: a she did it.")),
            ]
        case .tanween, .al, .kasra, .yaa:
            return []
        }
    }

    var body: some View {
        let color = SignKind.verb.color
        VStack(spacing: 12) {
            VStack(spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("A verb")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(color)
                    SignArabic(text: "فِعۡل", size: 28, lit: color)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(color.opacity(0.13)))

                Capsule().fill(color.opacity(0.8)).frame(height: 3).padding(.horizontal, 12)

                HStack(alignment: .top, spacing: 6) {
                    ForEach(WordSign.verbSigns) { pendant($0, color: color) }
                }
                .padding(.horizontal, 12)
                .environment(\.layoutDirection, .rightToLeft)
            }

            ZStack(alignment: .top) {
                ForEach(WordSign.verbSigns) { sign in
                    panel(sign, color: color)
                        .opacity(sign == selection ? 1 : 0)
                        .accessibilityHidden(sign != selection)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func pendant(_ sign: WordSign, color: Color) -> some View {
        let isSelected = sign == selection
        return Button {
            select(sign)
        } label: {
            VStack(spacing: 0) {
                Rectangle().fill(color.opacity(0.6)).frame(width: 2, height: 16)
                SignArabic(text: sign.arabic, size: 22, lit: .white, base: isSelected ? .white : color)
                    .insidePicture()
                    .padding(.horizontal, 5)
                    .frame(width: min(bead, 66), height: min(bead, 66))
                    .background(Circle().fill(isSelected ? color : color.opacity(0.14)))
                Text(verbatim: sign.reading)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(isSelected ? color : .secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.top, 5)
                    .environment(\.layoutDirection, .leftToRight)
            }
            .rotationEffect(.degrees(swing[sign] ?? 0), anchor: .top)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: sign.reading))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func select(_ sign: WordSign) {
        guard sign != selection else { return }
        Settings.shared.hapticFeedback()
        guard !appearance.reduceAnimations else { selection = sign; return }
        withAnimation(.easeInOut(duration: 0.2)) { selection = sign }
        swing[sign] = 9
        withAnimation(.interpolatingSpring(mass: 1, stiffness: 120, damping: 5)) { swing[sign] = 0 }
    }

    private func panel(_ sign: WordSign, color: Color) -> some View {
        HStack(alignment: .top, spacing: 8) {
            ForEach(Self.cards(sign)) { card in
                VStack(spacing: 4) {
                    SignArabic(text: card.arabic, size: 28, lit: color)
                    Text(verbatim: card.reading)
                        .font(.caption2.italic())
                        .foregroundStyle(.secondary)
                    Text(card.english)
                        .font(.subheadline.weight(.semibold))
                    Text(card.note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .environment(\.layoutDirection, .leftToRight)
                .signCard(color)
                .accessibilityElement(children: .combine)
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}

// MARK: - The two taas

/// The quiet taa of a verb beside the round taa of a noun.
struct TwoTaasFigure: View {
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            card("قَالَ[تۡ]", reading: "qaalat", kind: String(localized: "A verb\u{2019}s taa"),
                 note: String(localized: "Written open, with a sukoon. Stop on it and it stays a t."), color: SignKind.verb.color)
            card("فَاطِمَ[ةُ]", reading: "faaTimatu", kind: String(localized: "A noun\u{2019}s taa"),
                 note: String(localized: "Written round, with a vowel. Stop on it and it turns into an h."), color: SignKind.noun.color)
        }
        .fixedSize(horizontal: false, vertical: true)
        // Right to left, like the script: the verb first, on the right.
        .environment(\.layoutDirection, .rightToLeft)
        .padding(.vertical, 4)
    }

    private func card(_ arabic: String, reading: String, kind: String, note: String, color: Color) -> some View {
        VStack(spacing: 6) {
            SignArabic(text: arabic, size: 34, lit: color)
            Text(verbatim: reading)
                .font(.caption2.italic())
                .foregroundStyle(.secondary)
            SignChip(text: kind, color: color)
            Text(note)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.center)
        .environment(\.layoutDirection, .leftToRight)
        .signCard(color)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - A word put to the test

/// Pick a word and all eight signs are tried on it: the ones it takes light in their kind's colour, the rest
/// are struck out, and what is left says what the word is. A harf takes none.
struct WordKindTester: View {
    @Environment(\.appearance) private var appearance
    @State private var selection: String

    struct Word: Identifiable {
        let arabic: String
        let reading: String
        let english: String
        let kind: SignKind
        /// The word wearing each sign it takes, the sign in brackets.
        let forms: [WordSign: String]
        var id: String { arabic }
    }

    static let words: [Word] = [
        Word(arabic: "رَجُل", reading: "rajul", english: String(localized: "a man"), kind: .noun,
             forms: [.tanween: "رَجُ[لٌ]", .al: "[ٱل]رَّجُلُ", .kasra: "لِرَجُ[لٍ]", .yaa: "[يَا] رَجُلُ"]),
        Word(arabic: "قَالَ", reading: "qaala", english: String(localized: "he said"), kind: .verb,
             forms: [.qad: "[قَدۡ] قَالَ", .taa: "قَالَ[تۡ]"]),
        Word(arabic: "يَقُولُ", reading: "yaqoolu", english: String(localized: "he says"), kind: .verb,
             forms: [.qad: "[قَدۡ] يَقُولُ", .sa: "[سَ]يَقُولُ", .sawfa: "[سَوۡفَ] يَقُولُ"]),
        Word(arabic: "فِي", reading: "fee", english: String(localized: "in"), kind: .harf, forms: [:]),
        Word(arabic: "هَلۡ", reading: "hal", english: String(localized: "a question: is it?"), kind: .harf, forms: [:]),
        Word(arabic: "لَمۡ", reading: "lam", english: String(localized: "did not"), kind: .harf, forms: [:]),
    ]

    init(selection: String = "فِي") { _selection = State(initialValue: selection) }

    private var word: Word { Self.words.first { $0.id == selection } ?? Self.words[0] }

    var body: some View {
        VStack(spacing: 12) {
            Text("Pick a word and try all eight signs on it.")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 6) {
                ForEach(Self.words) { choice($0) }
            }
            .environment(\.layoutDirection, .rightToLeft)

            row(String(localized: "Signs of a noun"), WordSign.nounSigns)
            row(String(localized: "Signs of a verb"), WordSign.verbSigns)

            ZStack(alignment: .top) {
                ForEach(Self.words) { word in
                    verdict(word)
                        .opacity(word.id == selection ? 1 : 0)
                        .accessibilityHidden(word.id != selection)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func choice(_ word: Word) -> some View {
        let isSelected = word.id == selection, accent = appearance.accent
        return Button {
            guard !isSelected else { return }
            Settings.shared.hapticFeedback()
            withAnimation(appearance.reduceAnimations ? nil : .easeInOut(duration: 0.2)) { selection = word.id }
        } label: {
            SignArabic(text: word.arabic, size: 22, lit: accent, base: isSelected ? .white : accent)
                .insidePicture()
                .padding(.horizontal, 3)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isSelected ? accent : accent.opacity(0.12)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: "\(word.reading), \(word.english)"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func row(_ title: String, _ signs: [WordSign]) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            HStack(spacing: 6) {
                ForEach(signs) { tile($0) }
            }
            .environment(\.layoutDirection, .rightToLeft)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func tile(_ sign: WordSign) -> some View {
        let takes = word.forms[sign] != nil
        let color = takes ? sign.kind.color : Color.secondary
        return SignArabic(text: sign.arabic, size: 22, lit: color, base: takes ? color : .secondary)
            .insidePicture()
            .opacity(takes ? 1 : 0.6)
            .overlay {
                // Struck across at a slant, so a mark that sits on one line is still read under it.
                if !takes {
                    Capsule().fill(Color.secondary.opacity(0.8)).frame(width: 44, height: 1.5).rotationEffect(.degrees(-24))
                }
            }
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(color.opacity(takes ? 0.16 : 0.07)))
            .overlay(alignment: .topLeading) {
                if takes {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption2)
                        .foregroundStyle(color)
                        .padding(4)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(takes ? String(localized: "\(sign.reading): yes") : String(localized: "\(sign.reading): no"))
    }

    private func verdict(_ word: Word) -> some View {
        let color = word.kind.color
        return VStack(spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(title(word.kind))
                    .font(.headline)
                    .foregroundStyle(color)
                SignArabic(text: word.arabic, size: 30, lit: color)
            }
            Text(verbatim: "\(word.reading): \(word.english)")
                .font(.caption)
                .foregroundStyle(.secondary)
            if word.forms.isEmpty {
                Text("None of the eight fits. That is how a harf is known.")
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                WrappingHStack(spacing: 14, lineSpacing: 4, alignment: .center) {
                    ForEach(WordSign.allCases.filter { word.forms[$0] != nil }) { sign in
                        SignArabic(text: word.forms[sign] ?? "", size: 22, lit: color)
                    }
                }
                .environment(\.layoutDirection, .rightToLeft)
            }
        }
        .multilineTextAlignment(.center)
        .signCard(color, outlined: true)
        .accessibilityElement(children: .combine)
    }

    private func title(_ kind: SignKind) -> String {
        switch kind {
        case .noun: return String(localized: "A noun")
        case .verb: return String(localized: "A verb")
        case .harf: return String(localized: "A harf")
        }
    }
}

// MARK: - Now, soon, further

/// One present verb on a line of time: by itself, with sa-, with sawfa.
struct FutureLineFigure: View {
    private struct Stop: Identifiable {
        let arabic: String
        let reading: String
        let english: String
        let time: String
        var isFuture = true
        var id: String { arabic }
    }

    private var stops: [Stop] {
        [
            Stop(arabic: "يَقُولُ", reading: "yaqoolu", english: String(localized: "he says"), time: String(localized: "Now"), isFuture: false),
            Stop(arabic: "[سَ]يَقُولُ", reading: "sa-yaqoolu", english: String(localized: "he will say"), time: String(localized: "Soon")),
            Stop(arabic: "[سَوۡفَ] يَقُولُ", reading: "sawfa yaqoolu", english: String(localized: "he will say"), time: String(localized: "Further off")),
        ]
    }

    var body: some View {
        let color = GrammarRole.verb.color
        VStack(spacing: 10) {
            HStack(alignment: .top, spacing: 6) {
                ForEach(stops) { stop in
                    VStack(spacing: 4) {
                        SignArabic(text: stop.arabic, size: 24, lit: color)
                            .environment(\.layoutDirection, .rightToLeft)
                        Text(verbatim: stop.reading)
                            .font(.caption2.italic())
                            .foregroundStyle(.secondary)
                        Text(stop.english)
                            .font(.caption.weight(.semibold))
                    }
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .signCard(stop.isFuture ? color : .secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)

            // The line of time, a dot under each card, pointing on.
            HStack(spacing: 0) {
                ForEach(stops) { stop in
                    ZStack {
                        Rectangle().fill(color.opacity(0.45)).frame(height: 2)
                        Circle().fill(stop.isFuture ? color : Color.secondary).frame(width: 12, height: 12)
                    }
                }
            }
            .overlay(alignment: .trailing) {
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(color.opacity(0.8))
                    .offset(x: 3)
            }

            HStack(alignment: .top, spacing: 0) {
                ForEach(stops) { stop in
                    Text(stop.time)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(stop.isFuture ? color : .secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Yaqoolu, he says, now. Sa-yaqoolu, he will say, soon. Sawfa yaqoolu, he will say, further off."))
    }
}

// MARK: - Two sukoons meet

/// Qaalat before imra\u{2019}ah (12:51): the taa's sukoon meets the meem's, because the alif between them is not
/// read, so the taa takes a kasra to cross over.
struct MeetingSukoonsFigure: View {
    /// The ayah's words, the taa in brackets; `GrammarSignFiguresTests` holds them to the Hafs text.
    static let verse = "قَالَ[تِ] ٱمۡرَأَتُ ٱلۡعَزِيزِ"
    static let reference = "12:51"

    var body: some View {
        let clash = GrammarTone.orange.color, color = GrammarRole.verb.color
        VStack(spacing: 10) {
            HStack(spacing: 14) {
                SignArabic(text: "قَالَ[تۡ]", size: 30, lit: clash)
                Image(systemName: "plus")
                    .font(.footnote.weight(.heavy))
                    .foregroundStyle(.secondary)
                // The alif is written but not read here, so it stands back.
                WaslWord(clash: clash)
            }
            .environment(\.layoutDirection, .rightToLeft)

            SignChip(text: String(localized: "Two sukoons would meet: the alif is not read"), color: clash)

            Image(systemName: "arrow.down")
                .font(.footnote.weight(.heavy))
                .foregroundStyle(.secondary)

            SignArabic(text: Self.verse, size: 30, lit: color, quran: true)
            Text(verbatim: "qaalati mra\u{2019}atu l-\u{2018}azeez \u{00B7} \(Self.reference)")
                .font(.caption.italic())
                .foregroundStyle(.secondary)
            SignChip(text: String(localized: "The same taa, with a kasra to cross on"), color: color)
        }
        .multilineTextAlignment(.center)
        .signCard(color)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Qaalat and imra\u{2019}ah: two sukoons would meet, since the alif between them is not read. So the quiet taa takes a kasra: qaalati mra\u{2019}atu l-\u{2018}azeez, surah 12, ayah 51."))
    }

    /// Imra\u{2019}ah with its alif faded and its meem's sukoon lit, one text so the letters keep their shapes.
    private struct WaslWord: View {
        @Environment(\.appearance) private var appearance
        let clash: Color

        var body: some View {
            var alif = AttributedString("ٱ"), meem = AttributedString("مۡ"), rest = AttributedString("رَأَةٌ")
            alif.foregroundColor = Color.secondary.opacity(0.45)
            meem.foregroundColor = clash
            rest.foregroundColor = Color.primary
            return Text(alif + meem + rest)
                .font(appearance.islamArabicFont(base: 30, relativeTo: .title2))
                .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                .lineLimit(1)
                .minimumScaleFactor(0.45)
        }
    }
}

// MARK: - One root, two patterns

/// The root of mercy on fa\u{2018}laan and on fa\u{2018}eel, then what each pattern does to plain words: a cup filled
/// to its brim, and a line that does not stop. The drawings belong to the plain words only.
struct TwoPatternsFigure: View {
    private static let root = ["ر", "ح", "م"]
    /// As al-FaatiHah writes them (1:3).
    static let names = ["ٱلرَّحۡمَٰنِ", "ٱلرَّحِيمِ"]
    private let full = GrammarTone.orange.color
    private let lasting = GrammarTone.teal.color

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                ForEach(Self.root, id: \.self) { letter in
                    SignArabic(text: letter, size: 22, lit: .primary)
                        .insidePicture()
                        .frame(width: 42, height: 42)
                        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color.secondary.opacity(0.13)))
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
            BranchLines()
                .stroke(Color.secondary.opacity(0.4), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .frame(height: 24)
            pair {
                name(Self.names[0], pattern: "فَعۡلَان", reading: "fa\u{2018}laan", color: full)
                name(Self.names[1], pattern: "فَعِيل", reading: "fa\u{2018}eel", color: lasting)
            }
            Text("The same two patterns on plain words")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.top, 14)
                .padding(.bottom, 6)
            pair {
                habit(String(localized: "Full of it"), color: full,
                      words: [("غَضۡبَان", String(localized: "filled with anger")), ("عَطۡشَان", String(localized: "parched with thirst"))]) {
                    BrimmingCup(color: full).frame(width: 40, height: 40)
                }
                habit(String(localized: "A quality that stays"), color: lasting,
                      words: [("كَرِيم", String(localized: "generous")), ("عَلِيم", String(localized: "knowing"))]) {
                    LastingLine(color: lasting).frame(height: 40).padding(.horizontal, 18)
                }
            }
        }
        .padding(.vertical, 6)
    }

    /// Two cards of one height, the first on the right.
    private func pair<Cards: View>(@ViewBuilder _ cards: () -> Cards) -> some View {
        HStack(alignment: .top, spacing: 10) { cards() }
            .fixedSize(horizontal: false, vertical: true)
            .environment(\.layoutDirection, .rightToLeft)
    }

    private func name(_ arabic: String, pattern: String, reading: String, color: Color) -> some View {
        VStack(spacing: 6) {
            SignArabic(text: arabic, size: 30, lit: color, quran: true)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: reading)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                SignArabic(text: "[" + pattern + "]", size: 20, lit: color)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .signCard(color, outlined: true)
        .accessibilityElement(children: .combine)
    }

    private func habit<Art: View>(_ title: String, color: Color, words: [(arabic: String, english: String)],
                                  @ViewBuilder art: () -> Art) -> some View {
        VStack(spacing: 6) {
            art().accessibilityHidden(true)
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(color)
            ForEach(words, id: \.arabic) { word in
                VStack(spacing: 0) {
                    SignArabic(text: word.arabic, size: 24, lit: color)
                    Text(word.english)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .multilineTextAlignment(.center)
        .environment(\.layoutDirection, .leftToRight)
        .signCard(color)
        .accessibilityElement(children: .combine)
    }

    /// From the middle above to the middle of each card below.
    private struct BranchLines: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            for x in [rect.width * 0.25, rect.width * 0.75] {
                path.move(to: CGPoint(x: rect.midX, y: rect.minY + 4))
                path.addCurve(to: CGPoint(x: rect.minX + x, y: rect.maxY),
                              control1: CGPoint(x: rect.midX, y: rect.midY + 4),
                              control2: CGPoint(x: rect.minX + x, y: rect.midY - 4))
            }
            return path
        }
    }
}

/// A cup filled past its brim.
private struct BrimmingCup: View {
    let color: Color

    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            var cup = Path()
            cup.move(to: CGPoint(x: w * 0.2, y: h * 0.18))
            cup.addLine(to: CGPoint(x: w * 0.3, y: h * 0.96))
            cup.addLine(to: CGPoint(x: w * 0.7, y: h * 0.96))
            cup.addLine(to: CGPoint(x: w * 0.8, y: h * 0.18))
            // The water stands a little above the rim.
            var water = cup
            water.addQuadCurve(to: CGPoint(x: w * 0.2, y: h * 0.18), control: CGPoint(x: w * 0.5, y: h * 0.02))
            context.fill(water, with: .color(color.opacity(0.4)))
            context.stroke(cup, with: .color(color), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            for (x, down) in [(0.1, 0.5), (0.9, 0.66)] {
                var run = Path()
                run.move(to: CGPoint(x: w * (x < 0.5 ? 0.16 : 0.84), y: h * 0.17))
                run.addQuadCurve(to: CGPoint(x: w * x, y: h * down), control: CGPoint(x: w * x, y: h * 0.2))
                context.stroke(run, with: .color(color.opacity(0.55)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            }
        }
    }
}

/// A level line that goes on at both ends.
private struct LastingLine: View {
    let color: Color

    var body: some View {
        Canvas { context, size in
            let y = size.height / 2
            var line = Path()
            line.move(to: CGPoint(x: 0, y: y))
            line.addLine(to: CGPoint(x: size.width, y: y))
            context.stroke(line, with: .linearGradient(
                Gradient(stops: [.init(color: color.opacity(0), location: 0), .init(color: color, location: 0.2),
                                 .init(color: color, location: 0.8), .init(color: color.opacity(0), location: 1)]),
                startPoint: CGPoint(x: 0, y: y), endPoint: CGPoint(x: size.width, y: y)),
                           style: StrokeStyle(lineWidth: 4, lineCap: .round))
            let dot = CGRect(x: size.width / 2 - 7, y: y - 7, width: 14, height: 14)
            context.fill(Path(ellipseIn: dot), with: .color(Color(.systemBackground)))
            context.stroke(Path(ellipseIn: dot), with: .color(color), lineWidth: 3)
        }
    }
}

// MARK: - The book's opening

/// Al-Ajurrumiyyah and the four things it opens with, in its own order: this lesson's steps.
struct BookOpeningFigure: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let parts = [
        String(localized: "What a statement is"),
        String(localized: "The three kinds of word"),
        String(localized: "The signs of the noun"),
        String(localized: "The signs of the verb"),
    ]

    var body: some View {
        let accent = appearance.accent
        let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                                                         : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
        layout {
            cover(accent)
            VStack(alignment: .leading, spacing: 8) {
                Text("How al-Ajurrumiyyah opens")
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(Array(parts.enumerated()), id: \.offset) { index, part in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(verbatim: "\(index + 1)")
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(accent)
                            .frame(minWidth: 14)
                        Text(part)
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(accent.opacity(0.08)))
        .accessibilityElement(children: .combine)
    }

    /// A small closed book, its spine on the right as an Arabic book's is.
    private func cover(_ accent: Color) -> some View {
        VStack(spacing: 8) {
            SignArabic(text: "ٱلۡأٓجُرُّومِيَّة", size: 20, lit: .white, base: .white)
            Capsule().fill(Color.white.opacity(0.6)).frame(width: 40, height: 2)
            Text("Ibn Ajurrum")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .insidePicture()
        .padding(.leading, 8)
        .padding(.trailing, 16)
        .frame(width: 104, height: 138)
        .background(UnevenBook(inner: 4, outer: 10).fill(accent))
        .overlay(alignment: .trailing) {
            Rectangle().fill(Color.black.opacity(0.22)).frame(width: 2).padding(.trailing, 9)
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    /// A cover with a tight corner at its spine and a rounder one where it opens.
    private struct UnevenBook: Shape {
        let inner: CGFloat
        let outer: CGFloat

        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.minX + outer, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX - inner, y: rect.minY))
            path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + inner), control: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - inner))
            path.addQuadCurve(to: CGPoint(x: rect.maxX - inner, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX + outer, y: rect.maxY))
            path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - outer), control: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + outer))
            path.addQuadCurve(to: CGPoint(x: rect.minX + outer, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
            path.closeSubpath()
            return path
        }
    }
}
#endif
