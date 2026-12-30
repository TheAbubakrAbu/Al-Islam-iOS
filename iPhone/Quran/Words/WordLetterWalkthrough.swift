#if os(iOS)
import SwiftUI

// MARK: - The marks, in words

/// What each mark the Hafs text writes on a letter means, for the walkthrough's letter page. The Hafs
/// text's own marks: U+06E1 is the sukoon, U+0652 and U+06DF a letter never read, U+06E0 an alif read
/// only at a stop, the stacked tanween (U+064B U+064C U+064D) is said clearly and the open one (U+0657
/// U+065E U+0656) merges into or hides before the next word.
enum ArabicMarkGuide {
    struct Entry: Hashable {
        let title: String
        let detail: String
    }

    static func entry(for mark: UnicodeScalar) -> Entry? {
        switch mark.value {
        case 0x064E: return Entry(title: String(localized: "Fatha"), detail: String(localized: "A short a."))
        case 0x0650: return Entry(title: String(localized: "Kasra"), detail: String(localized: "A short i."))
        case 0x064F: return Entry(title: String(localized: "Damma"), detail: String(localized: "A short u."))
        case 0x06E1: return Entry(title: String(localized: "Sukoon"), detail: String(localized: "No vowel: the letter closes the sound before it."))
        case 0x0651: return Entry(title: String(localized: "Shaddah"), detail: String(localized: "The letter twice: once with a sukoon, then again with its vowel."))
        case 0x064B: return Entry(title: String(localized: "Tanween Fath"), detail: String(localized: "-an. The two marks stacked: the noon sound is said clearly."))
        case 0x064D: return Entry(title: String(localized: "Tanween Kasr"), detail: String(localized: "-in. The two marks stacked: the noon sound is said clearly."))
        case 0x064C: return Entry(title: String(localized: "Tanween Damm"), detail: String(localized: "-un. The two marks stacked: the noon sound is said clearly."))
        case 0x0657: return Entry(title: String(localized: "Tanween Fath"), detail: String(localized: "-an. The two marks one after the other: the noon sound merges into, or hides before, the next word."))
        case 0x0656: return Entry(title: String(localized: "Tanween Kasr"), detail: String(localized: "-in. The two marks one after the other: the noon sound merges into, or hides before, the next word."))
        case 0x065E: return Entry(title: String(localized: "Tanween Damm"), detail: String(localized: "-un. The two marks one after the other: the noon sound merges into, or hides before, the next word."))
        case 0x0670: return Entry(title: String(localized: "Small Alif"), detail: String(localized: "A long aa, two counts, though no full alif is written."))
        case 0x06E5: return Entry(title: String(localized: "Small Waaw"), detail: String(localized: "The damma held long, uu, two counts."))
        case 0x06E6: return Entry(title: String(localized: "Small Yaa"), detail: String(localized: "The kasra held long, ii, two counts."))
        case 0x06E7: return Entry(title: String(localized: "Small Yaa Above"), detail: String(localized: "A yaa the line leaves out: read it."))
        case 0x06E8: return Entry(title: String(localized: "Small Noon"), detail: String(localized: "A noon the line leaves out: read it."))
        case 0x0653: return Entry(title: String(localized: "Maddah"), detail: String(localized: "In the Quran it asks for a longer hold: four, five or six counts, not the usual two."))
        case 0x0652, 0x06DF: return Entry(title: String(localized: "Small Circle"), detail: String(localized: "Written but never read."))
        case 0x06E0: return Entry(title: String(localized: "Upright Oval"), detail: String(localized: "This alif is read only when you stop on the word; reading on, it is silent."))
        case 0x06E2, 0x06ED: return Entry(title: String(localized: "Small Meem"), detail: String(localized: "The noon sound before a baa is read as a meem, with ghunnah (iqlab)."))
        case 0x0654: return Entry(title: String(localized: "Hamza"), detail: String(localized: "A catch in the throat."))
        case 0x0655: return Entry(title: String(localized: "Hamza Below"), detail: String(localized: "A catch in the throat, with a kasra."))
        case 0x06EA: return Entry(title: String(localized: "Imaalah Sign"), detail: String(localized: "The aa leans toward an e sound. Hafs reads this only in 11:41."))
        case 0x06EB: return Entry(title: String(localized: "Ishmaam Sign"), detail: String(localized: "Round the lips while the two noons merge. Hafs reads this only in 12:11."))
        case 0x06EC: return Entry(title: String(localized: "Tas-heel Dot"), detail: String(localized: "The second hamza is eased, between a hamza and an alif. Hafs reads this only in 41:44."))
        default: return nil
        }
    }
}

// MARK: - The walkthrough

/// The word card's LETTER BY LETTER (Abu, 2026-12-09: "For tajweed allow me to go letter by letter graying
/// out everything but the letter and showing what all the rules are there one at a time"): the word with
/// everything greyed but one letter, stepped through in reading order, and under it all that letter carries:
/// its marks in words, where it is said from, the rules painted on it and why, its weight, and the notes
/// on starting and stopping that fall on it. By Rule steps through the rules instead, lighting the letters
/// each one falls on.
struct WordLetterWalkthrough: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    let steps: TajweedWordSteps
    let causes: [TajweedWordRule: TajweedRuleCause]
    let notes: [TajweedReadingNote]
    let weights: [TajweedLetterWeight]
    let endsAyah: Bool
    let fontName: String

    enum Mode: Hashable { case letters, rules }

    @State private var mode: Mode = .letters
    @State private var letterIndex = 0
    @State private var ruleIndex = 0
    /// The letter under the finger that is reading the folded card's word; nil with no finger on it.
    @State private var fingerLetter: Int?

    private var accent: Color { settings.accentColor.color }

    /// Open or folded (Abu, 2026-12-12: "For tajweed by default make it look like kind of what it looked like
    /// before ... compact and not overwhelming but allowing users to do more if they want", then "letter by
    /// letter looks good when compact like that, put it back at the top and when clicked start or clicked on
    /// a letter then make it expand"). Folded, the card is the word's letters as tiles and two buttons; Start,
    /// By Rule or a tile opens it. The word card owns the flag: every card opens folded, and once opened the
    /// walk stays open while the reader steps from word to word.
    var isOpen: Binding<Bool> = .constant(true)
    /// Open with no fold button: the card is the whole page (`QuranWordLettersSheet`).
    var alwaysOpen = false
    /// The Simple tab's word: no rule is painted on it, so the card speaks of the letters only (Abu, 2026-12-29,
    /// of the letter steps: "maybe something similar for simple mode").
    var plain = false

    private var showsOpen: Bool { alwaysOpen || isOpen.wrappedValue }

    var body: some View {
        if !steps.letters.isEmpty {
            StudyCard(title: String(localized: "LETTER BY LETTER")) {
                if showsOpen {
                    openCard
                } else {
                    foldedCard
                }
            }
            #if DEBUG
            // "-wordStep <n>" opens the card on that step (from 1), "-wordStepByRule" on By Rule: the
            // simulator cannot be tapped from a script. Without either it opens folded.
            .onAppear {
                let arguments = ProcessInfo.processInfo.arguments
                if arguments.contains("-wordStepByRule") { mode = .rules; isOpen.wrappedValue = true }
                if let i = arguments.firstIndex(of: "-wordStep"), arguments.indices.contains(i + 1),
                   let step = Int(arguments[i + 1]) {
                    isOpen.wrappedValue = true
                    if mode == .rules { ruleIndex = step - 1 } else { letterIndex = step - 1 }
                }
            }
            #endif
        }
    }

    private var openCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            // no rules to pick between and nothing to fold: no header row at all
            if !steps.rules.isEmpty || !alwaysOpen {
                HStack(spacing: 10) {
                    if !steps.rules.isEmpty {
                        Picker(String(localized: "Step Through"), selection: $mode) {
                            Text("By Letter").tag(Mode.letters)
                            Text("By Rule").tag(Mode.rules)
                        }
                        .pickerStyle(.segmented)
                    } else if !alwaysOpen {
                        Spacer(minLength: 0)
                    }
                    if !alwaysOpen {
                        Button {
                            settings.hapticFeedback()
                            withAnimation(.easeInOut(duration: 0.2)) { isOpen.wrappedValue = false }
                        } label: {
                            Image(systemName: "chevron.up")
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(.secondary)
                                .frame(width: 32, height: 32)
                                .background(Circle().fill(Color.secondary.opacity(0.13)))
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("Fold Letter by Letter"))
                    }
                }
            }

            // By letter, a finger slid over the word moves the step with it, and the page below follows.
            WordUnderFinger(text: litWord, spans: letterSpans, font: wordFont,
                            usesCustomFace: settings.quranUsesCustomArabicFace,
                            reads: !inRuleMode,
                            onLetter: { letter in
                                guard let letter, letter != clampedLetter else { return }
                                letterIndex = letter
                            })
                .padding(.vertical, 4)
                .accessibilityLabel(Text(counterTitle))

            stepper

            if !inRuleMode {
                letterStrip
                Divider()
                letterPage(clampedLetter)
            } else {
                ruleStrip
                Divider()
                rulePage(steps.rules[clampedRule])
            }
        }
    }

    /// The folded card: one line of what it does, the letters as tiles with a dot for each rule on them, and
    /// Start (or By Rule). Small enough to sit at the top of the Tajweed tab without pushing the rules down.
    private var foldedCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            // The word as the page colors it, read with a finger the way a chart is (Abu, 2026-12-29: "have the
            // word colored and then I move around it similar like I do with a chart and it tells me each tajweed
            // rule of the letter I'm hovering on"): the letter under the finger stays lit, the rest go grey, and
            // a callout over it names the letter and the rules on it. A tap opens the walk at that letter.
            WordUnderFinger(text: fingerLetter.map { word(lit: Set(steps.letters[$0].range)) } ?? coloredWord,
                            spans: letterSpans, font: wordFont,
                            usesCustomFace: settings.quranUsesCustomArabicFace,
                            onLetter: { fingerLetter = $0 },
                            onTap: { open(mode: .letters, at: $0) },
                            callout: callout(for:))
                .accessibilityLabel(Text(steps.word))
            Text(plain
                 ? String(localized: "Slide a finger over the word to see each letter’s name and marks. Start goes through it one letter at a time: its shape, its sound and where it is said.")
                 : String(localized: "Slide a finger over the word to see the rules on each letter. Start goes through it one letter at a time: its shape, its sound, where it is said and its marks."))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            letterStrip
            HStack(spacing: 10) {
                // The verb, as a button: plain "Start" in the catalog is the noun (a letter's first
                // position, a page's start), so every other language read this button as "Beginning".
                // counter.start is the verb key the rakah counter's Start button already uses.
                foldedButton(String(localized: "counter.start", defaultValue: "Start"), system: "chevron.left", prominent: true) {
                    open(mode: .letters, at: 0)
                }
                if !steps.rules.isEmpty {
                    foldedButton(String(localized: "By Rule"), system: "paintpalette", prominent: false) {
                        open(mode: .rules, at: 0)
                    }
                }
                Spacer(minLength: 0)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func open(mode: Mode, at index: Int) {
        settings.hapticFeedback()
        self.mode = mode
        if mode == .rules { ruleIndex = index } else { letterIndex = index }
        withAnimation(.easeInOut(duration: 0.2)) { isOpen.wrappedValue = true }
    }

    private func foldedButton(_ title: String, system: String, prominent: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: system)
                Text(title)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(prominent ? accent : Color.primary)
            .padding(.horizontal, 16)
            .frame(minHeight: 40, maxHeight: .infinity)
            .background(ChipShape(.subheadline).fill((prominent ? accent : Color.secondary).opacity(0.13)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var inRuleMode: Bool { mode == .rules && !steps.rules.isEmpty }
    private var clampedLetter: Int { min(max(letterIndex, 0), steps.letters.count - 1) }
    private var clampedRule: Int { min(max(ruleIndex, 0), max(steps.rules.count - 1, 0)) }
    private var count: Int { inRuleMode ? steps.rules.count : steps.letters.count }
    private var position: Int { inRuleMode ? clampedRule : clampedLetter }

    private var counterTitle: String {
        let number = "\(position + 1)".localizedDigits, total = "\(count)".localizedDigits
        return inRuleMode
            ? String(localized: "Rule \(number) of \(total)")
            : String(localized: "Letter \(number) of \(total)")
    }

    private func go(_ delta: Int) {
        let next = position + delta
        guard next >= 0, next < count else { return }
        settings.hapticFeedback()
        withAnimation(.easeInOut(duration: 0.15)) {
            if inRuleMode { ruleIndex = next } else { letterIndex = next }
        }
    }

    // MARK: The lit word

    /// The word with only the step lit: the letter (in the colors painted on it), or the characters the rule
    /// wins with the rest of their letters half lit. A glyph takes the color of its first character, so where
    /// the face draws the lit character inside a glyph that starts earlier (لا), the whole glyph is lit.
    private var litWord: AttributedString {
        guard inRuleMode else { return word(lit: Set(steps.letters[clampedLetter].range)) }
        let rule = steps.rules[clampedRule]
        var half = Set<Int>()
        for letter in steps.letters where letter.rules.contains(rule) {
            half.formUnion(letter.range)
        }
        return word(lit: steps.slots(of: rule), half: half)
    }

    /// The word with the `lit` slots in their colors, the `half` ones half lit and the rest greyed.
    private func word(lit: Set<Int>, half: Set<Int> = []) -> AttributedString {
        let text = NSMutableAttributedString(string: steps.word)
        let length = text.length
        guard length == steps.painters.count else { return AttributedString(steps.word) }
        // Dim enough that a letter lit in a silent rule's own grey still stands out.
        let dim = UIColor.label.withAlphaComponent(0.13)
        let halfColor = UIColor.label.withAlphaComponent(0.5)
        for slot in 0..<length {
            let color: UIColor
            if lit.contains(slot) {
                // A rule that paints its letter grey ("not read") would leave the lit letter as grey as
                // the rest: it is lit in the plain text color, and the page below says it is silent.
                if let painter = steps.painters[slot], !Self.greyRules.contains(painter.category) {
                    color = UIColor(painter.color)
                } else {
                    color = .label
                }
            } else if half.contains(slot) {
                color = halfColor
            } else {
                color = dim
            }
            text.addAttribute(.foregroundColor, value: color, range: NSRange(location: slot, length: 1))
        }
        let starts = FontGlyphs.starts(word: steps.word, fontName: fontName)
        for (k, start) in starts.enumerated() where start < length {
            let end = k + 1 < starts.count ? starts[k + 1] : length
            guard end - start > 1, !lit.contains(start),
                  let first = (start..<end).first(where: lit.contains),
                  let color = text.attribute(.foregroundColor, at: first, effectiveRange: nil) else { continue }
            text.addAttribute(.foregroundColor, value: color, range: NSRange(location: start, length: 1))
        }
        return AttributedString(text)
    }

    // MARK: The word under a finger

    private var wordFont: Font { Font.arabic(fontName, size: CGFloat(settings.fontArabicSize) + 16) }

    /// Every letter lit: the word as the page colors it.
    private var coloredWord: AttributedString {
        TajweedStore.shared.paintedWord(steps.word, painters: steps.painters, fontName: fontName)
    }

    private var letterSpans: [ClosedRange<CGFloat>] {
        WordLetterSpans.spans(word: steps.word, letters: steps.letters.map(\.range), fontName: fontName)
    }

    /// What the callout says of the letter under the finger: its name, then each rule on it beside its color,
    /// its weight where no color says it, and what the card's notes say of it.
    private func callout(for index: Int) -> DataCallout? {
        guard steps.letters.indices.contains(index) else { return nil }
        let letter = steps.letters[index]
        var lines = letter.rules.map { DataCallout.Line(value: $0.englishTitle, color: $0.color) }
        let isPaintedHeavy = letter.rules.contains { $0.category == .tafkhim }
        for weight in weights where letter.range.contains(weight.offset) && !isPaintedHeavy {
            lines.append(DataCallout.Line(value: weight.title,
                                          color: weight.kind == .light ? nil : TajweedLegendCategory.tafkhim.color))
        }
        for note in notes where letter.range.contains(note.offset) {
            lines.append(DataCallout.Line(value: Self.noteTitle(note)))
        }
        if plain {
            // No rule is painted on the simple word: the letter's marks instead, by name.
            lines = letter.text.unicodeScalars.dropFirst()
                .compactMap { Self.markEntry($0, on: letter)?.title }
                .map { DataCallout.Line(value: $0) }
            if lines.isEmpty { lines = [DataCallout.Line(value: String(localized: "No mark on this letter"))] }
        }
        if lines.isEmpty { lines = [DataCallout.Line(value: String(localized: "No rule on this letter"))] }
        return DataCallout(Self.title(WordLetterBreakdown.name(of: letter.base)), lines: lines)
    }

    // MARK: Stepping

    /// Next on the left and Back on the right: the word reads right to left, so the next letter is the one
    /// to the left.
    private var stepper: some View {
        HStack(spacing: 12) {
            stepButton(system: "chevron.left", label: String(localized: "Next"), enabled: position + 1 < count) { go(1) }
            Spacer(minLength: 0)
            VStack(spacing: 1) {
                Text(counterTitle)
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                Text(stepSubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            Spacer(minLength: 0)
            stepButton(system: "chevron.right", label: String(localized: "Back"), enabled: position > 0) { go(-1) }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private var stepSubtitle: String {
        if inRuleMode { return steps.rules[clampedRule].englishTitle }
        let letter = steps.letters[clampedLetter]
        return Self.title(WordLetterBreakdown.name(of: letter.base))
    }

    private func stepButton(system: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if system == "chevron.left" { Image(systemName: system) }
                Text(label)
                if system == "chevron.right" { Image(systemName: system) }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(enabled ? accent : Color.secondary)
            .padding(.horizontal, 14)
            .frame(minHeight: 40)
            .background(ChipShape(.subheadline).fill((enabled ? accent : Color.secondary).opacity(0.13)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(Text(system == "chevron.left"
                                 ? (inRuleMode ? String(localized: "Next rule") : String(localized: "Next letter"))
                                 : (inRuleMode ? String(localized: "Previous rule") : String(localized: "Previous letter"))))
    }

    /// Every letter as a tile, right to left as the word is read, a dot under it for each rule it carries.
    private var letterStrip: some View {
        WrappingHStack(spacing: 6, lineSpacing: 6, alignment: .leading) {
            ForEach(steps.letters) { letter in
                let isOn = showsOpen && letter.id == clampedLetter
                Button {
                    guard showsOpen else { return open(mode: .letters, at: letter.id) }
                    guard letter.id != clampedLetter else { return }
                    settings.hapticFeedback()
                    withAnimation(.easeInOut(duration: 0.15)) { letterIndex = letter.id }
                } label: {
                    VStack(spacing: 2) {
                        Text(letter.text)
                            .font(Font.arabic(fontName, size: 20))
                            .arabicFontDesign(custom: settings.quranUsesCustomArabicFace)
                            .foregroundStyle(.primary)
                            .frame(minWidth: 28, minHeight: 34)
                        HStack(spacing: 2) {
                            ForEach(letter.rules.prefix(3)) { rule in
                                Circle().fill(rule.color).frame(width: 5, height: 5)
                            }
                        }
                        .frame(height: 5)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(isOn ? accent.opacity(0.18) : Color.secondary.opacity(0.08)))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(isOn ? accent : .clear, lineWidth: 1.5))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .environment(\.layoutDirection, .leftToRight)
                .accessibilityLabel(Text(Self.title(WordLetterBreakdown.name(of: letter.base))))
                .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    private var ruleStrip: some View {
        WrappingHStack(spacing: 6, lineSpacing: 6, alignment: .leading) {
            ForEach(Array(steps.rules.enumerated()), id: \.element) { index, rule in
                let isOn = index == clampedRule
                Button {
                    guard index != clampedRule else { return }
                    settings.hapticFeedback()
                    withAnimation(.easeInOut(duration: 0.15)) { ruleIndex = index }
                } label: {
                    HStack(spacing: 5) {
                        Circle().fill(rule.color).frame(width: 8, height: 8)
                        Text(rule.englishTitle)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.primary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(ChipShape(.caption).fill(isOn ? rule.color.opacity(0.22) : Color.secondary.opacity(0.08)))
                    .overlay(ChipShape(.caption).strokeBorder(isOn ? rule.color : .clear, lineWidth: 1.5))
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
            }
        }
    }

    // MARK: One letter

    private func letterPage(_ index: Int) -> some View {
        let letter = steps.letters[index]
        let shapes = WordLetterBreakdown.letters(of: steps.word)
        let shape = shapes.count == steps.letters.count ? shapes[index] : nil
        let previous = index > 0 ? steps.letters[index - 1] : nil
        let next = index + 1 < steps.letters.count ? steps.letters[index + 1] : nil
        let marks = letter.text.unicodeScalars.dropFirst().filter { $0.value != 0x0640 }
        let facts = Self.facts(WordLetterBreakdown.facts(of: steps.word, endsAyah: endsAyah), covering: index)
        // What the letter is doing, when no rule row below says it already (colors off, or no rule here);
        // a hamza's seat is never a rule's to explain.
        // The alif of a laam alif: the laam alif fact says what it does, with the word cut around it.
        let saidByLaamAlif = letter.base != "ل" && facts.contains { !$0.pieces.isEmpty }
        let role = (letter.rules.isEmpty || ["أ", "إ", "آ", "ؤ", "ئ"].contains(letter.base)) && !saidByLaamAlif
            ? Self.role(of: letter, previous: previous, next: next) : nil
        let pair = laamAlifPair(index, shapes: shapes)
        let mine = notes.filter { letter.range.contains($0.offset) }
        let weighed = weights.filter { letter.range.contains($0.offset) }
        let exit = Self.makhraj(of: letter, previous: previous)
        let quiet = !plain && letter.rules.isEmpty && mine.isEmpty && weighed.isEmpty && facts.isEmpty && role == nil
        let data = Self.letterData(for: letter.base)
        let sound = Self.sound(of: letter, previous: previous, next: next, role: role,
                               isUnread: isUnread(letter, notes: mine))

        return VStack(alignment: .leading, spacing: 12) {
            // The letter itself is the door to its page in the Arabic Alphabet (Abu, 2026-12-29: "if I click on
            // it or something it opens the letter itself"); the row at the foot of the step names the same door.
            if let data {
                NavigationLink {
                    LazyDestination { ArabicLetterView(letterData: data) }
                } label: {
                    letterHeading(letter, pair: pair, shape: shape, exit: exit, opens: true)
                }
                .buttonStyle(.plain)
                .accessibilityHint(Text("Opens this letter’s page"))
            } else {
                letterHeading(letter, pair: pair, shape: shape, exit: exit, opens: false)
            }

            // How it is said, in the Arabic Alphabet's own words (Abu, 2026-12-29: "explain how to pronounce each
            // letter using things from Arabic alphabet").
            if let sound {
                soundRow(sound)
            }

            ForEach(Array(marks.enumerated()), id: \.offset) { _, mark in
                if let entry = Self.markEntry(mark, on: letter) {
                    markRow(String(String.UnicodeScalarView([letter.text.unicodeScalars.first!, mark])), entry)
                }
            }

            // A letter its Latin spelling misleads on: the ẓ of ٱلظَّٰلِمِينَ is no z.
            if let caution = LetterCaution.of(String(letter.base)) {
                infoRow(symbol: "exclamationmark.circle", title: caution.title, detail: caution.text, tint: .secondary)
            }
            if let role {
                infoRow(symbol: "info.circle", title: role.title, detail: role.detail, tint: .secondary)
            }
            ForEach(facts) { fact in
                infoRow(symbol: "lightbulb", title: fact.title, detail: fact.detail, tint: .secondary)
                if !fact.pieces.isEmpty {
                    WordPiecesSplit(pieces: fact.pieces, fontName: fontName, steps: steps)
                        .padding(.leading, 32)
                }
            }

            if !letter.rules.isEmpty {
                sectionLabel(letter.rules.count == 1
                             ? String(localized: "THE RULE ON THIS LETTER")
                             : String(localized: "THE RULES ON THIS LETTER"))
                ForEach(letter.rules) { rule in
                    ruleBlock(rule)
                }
            }
            ForEach(weighed) { weight in
                ExplainedRuleRow(ruleID: weight.legendRuleID, focus: weight.legendFocus, lessonID: weight.lessonID) {
                    infoRowContent(symbol: "scalemass", title: weight.title, detail: weight.reason,
                                   tint: weight.kind == .light ? .secondary : TajweedLegendCategory.tafkhim.color)
                }
            }
            ForEach(mine) { note in
                ExplainedRuleRow(ruleID: note.legendRuleID, focus: note.legendFocus, lessonID: note.lessonID) {
                    infoRowContent(symbol: Self.symbol(for: note.group),
                                   title: Self.noteTitle(note), detail: note.detail, tint: .secondary)
                }
            }
            if quiet {
                Text("No tajweed rule falls on this letter: read it as its marks say.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let data {
                NavigationLink {
                    LazyDestination { ArabicLetterView(letterData: data) }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "character.book.closed")
                        Text(String(localized: "All About the Letter \(Self.title(WordLetterBreakdown.name(of: letter.base)))"))
                            .fontWeight(.medium)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.forward")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .font(.subheadline)
                    .foregroundStyle(accent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(accent.opacity(0.10)))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .id(letter.id)
    }

    /// The letter's tile, its name, its shape here and where it is said from. `opens`: it is a door, so a
    /// chevron says so.
    private func letterHeading(_ letter: TajweedWordSteps.Letter, pair: (text: String, caption: String)?,
                               shape: WordLetterBreakdown.Letter?, exit: LetterMakhraj?, opens: Bool) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text(pair?.text ?? shape?.shown ?? letter.text)
                .font(Font.arabic(fontName, size: 30))
                .arabicFontDesign(custom: settings.quranUsesCustomArabicFace)
                .frame(minWidth: 58, minHeight: 58)
                .padding(.horizontal, pair == nil ? 0 : 6)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(accent.opacity(0.12)))
            VStack(alignment: .leading, spacing: 2) {
                Text(Self.title(WordLetterBreakdown.name(of: letter.base)))
                    .font(.headline)
                if let pair {
                    QuotedArabicText(pair.caption, .caption)
                        .foregroundStyle(.secondary)
                } else if let shape {
                    Text(String(localized: "Its \(shape.position.label.lowercasedInSentence) shape"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let exit {
                    Text(String(localized: "Said from \(exit.name): \(exit.place.lowercasedFirst)"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            if opens {
                Image(systemName: "chevron.forward")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    /// A letter written and not read here has no sound to describe: one a rule paints grey, one under the small
    /// circle or the upright oval, a connecting alif, the laam before a sun letter, the first laam of Allah's name.
    private func isUnread(_ letter: TajweedWordSteps.Letter, notes: [TajweedReadingNote]) -> Bool {
        let slot = letter.range.lowerBound
        if steps.painters.indices.contains(slot), let painter = steps.painters[slot],
           Self.greyRules.contains(painter.category) { return true }
        return Self.has(letter, 0x0652, 0x06DF, 0x06E0) || letter.base == "ٱ"
            || notes.contains { $0.kind == .firstLaamOfAllah }
    }

    // MARK: One rule

    private func rulePage(_ rule: TajweedWordRule) -> some View {
        let on = steps.letters.filter { $0.rules.contains(rule) }
        return VStack(alignment: .leading, spacing: 10) {
            ruleBlock(rule)
            HStack(spacing: 6) {
                Text("Falls on")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                ForEach(on) { letter in
                    Button {
                        settings.hapticFeedback()
                        withAnimation(.easeInOut(duration: 0.15)) {
                            letterIndex = letter.id
                            mode = .letters
                        }
                    } label: {
                        Text(letter.text)
                            .font(Font.arabic(fontName, size: 20))
                            .arabicFontDesign(custom: settings.quranUsesCustomArabicFace)
                            .foregroundStyle(rule.color)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(rule.color.opacity(0.14)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(Self.title(WordLetterBreakdown.name(of: letter.base))))
                    .accessibilityHint(Text("Shows this letter on its own"))
                }
            }
            Text("Tap a letter to see everything on it.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .id(rule.id)
    }

    // MARK: Rows

    /// A rule: its color, names and lesson, then what sets it off and the letter groups behind it.
    private func ruleBlock(_ rule: TajweedWordRule) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ExplainedRuleRow(ruleID: rule.legendRuleID(cause: causes[rule]), focus: causes[rule]?.legendFocus, lessonID: rule.lessonID) {
                HStack(alignment: .top, spacing: 10) {
                    Circle()
                        .fill(rule.color)
                        .frame(width: 12, height: 12)
                        .padding(.top, 5)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(rule.englishTitle)
                            .font(.subheadline.weight(.medium))
                        Text(causes[rule]?.named?.name ?? rule.transliteration)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    Text(causes[rule]?.named?.arabic ?? rule.arabicTitle)
                        .arabicName(.subheadline)
                        .foregroundStyle(rule.color)
                }
            }
            if let cause = causes[rule] {
                VStack(alignment: .leading, spacing: 6) {
                    QuotedArabicText(cause.reason, .caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    LetterFamilyPills(ids: cause.familyIDs, tint: rule.color)
                }
                .padding(.leading, 22)
            }
        }
    }

    private func markRow(_ shown: String, _ entry: ArabicMarkGuide.Entry) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text(shown)
                .font(Font.arabic(fontName, size: 22))
                .arabicFontDesign(custom: settings.quranUsesCustomArabicFace)
                .frame(minWidth: 44, minHeight: 40)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.secondary.opacity(0.10)))
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.title)
                    .font(.subheadline.weight(.medium))
                QuotedArabicText(entry.detail, .caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    /// The letter's sound, on a tile as wide as a mark's so the two kinds of row line up: the sound first, then
    /// what each mark does to it.
    private func soundRow(_ sound: String) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "ear")
                .font(.body.weight(.medium))
                .foregroundStyle(accent)
                .frame(minWidth: 44, minHeight: 40)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(accent.opacity(0.12)))
            VStack(alignment: .leading, spacing: 1) {
                Text("Its Sound")
                    .font(.subheadline.weight(.medium))
                QuotedArabicText(sound, .caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private func infoRow(symbol: String, title: String, detail: String, tint: Color) -> some View {
        infoRowContent(symbol: symbol, title: title, detail: detail, tint: tint)
            .padding(.trailing, 20)
    }

    private func infoRowContent(symbol: String, title: String, detail: String, tint: Color) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .font(.subheadline)
                .foregroundStyle(tint)
                .frame(width: 22)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                QuotedArabicText(detail, .caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .tracking(AppLanguage.letterSpacing(0.5))
            .foregroundStyle(.secondary)
            .padding(.top, 2)
    }

    // MARK: What a letter is

    /// A laam alif's two letters are drawn as one shape, so the tile of either draws both and says so:
    /// the laam alone in its start shape (لـ) was a shape the word never shows.
    private func laamAlifPair(_ index: Int, shapes: [WordLetterBreakdown.Letter]) -> (text: String, caption: String)? {
        let letters = steps.letters
        let alifs: Set<Character> = ["ا", "أ", "إ", "آ", "ٱ"]
        let laamIndex: Int
        if letters[index].base == "ل", index + 1 < letters.count, alifs.contains(letters[index + 1].base) {
            laamIndex = index
        } else if alifs.contains(letters[index].base), index > 0, letters[index - 1].base == "ل" {
            laamIndex = index - 1
        } else {
            return nil
        }
        let joinedBefore = shapes.count == letters.count
            && (shapes[laamIndex].position == .middle || shapes[laamIndex].position == .end)
        let text = (joinedBefore ? "\u{0640}" : "") + letters[laamIndex].text + letters[laamIndex + 1].text
        let caption = laamIndex == index
            ? String(localized: "One shape with the alif after it")
            : String(localized: "One shape with the laam before it")
        return (text, caption)
    }

    /// The mark in words. None for أٓ: that is the laam alif's way of writing ءَا, two letters and not a mark
    /// to hold longer for, and `role` and the letters card's fact say so (Abu, 2026-12-20: "it says madd sign
    /// but we removed it so no more madd sign").
    private static func markEntry(_ mark: UnicodeScalar, on letter: TajweedWordSteps.Letter) -> ArabicMarkGuide.Entry? {
        if mark.value == maddah, letter.base == "أ" || letter.base == "آ" { return nil }
        return ArabicMarkGuide.entry(for: mark)
    }

    struct Role: Hashable {
        let title: String
        let detail: String
    }

    /// The rules painted grey, "not read".
    private static let greyRules: Set<TajweedLegendCategory> = [.hamzatWaslSilent, .droppedLetter, .lamShamsiyah,
                                                                .idghamBilaGhunnah]

    private static let fatha: UInt32 = 0x064E, kasra: UInt32 = 0x0650, damma: UInt32 = 0x064F
    private static let shadda: UInt32 = 0x0651, maddah: UInt32 = 0x0653

    private static func has(_ letter: TajweedWordSteps.Letter, _ values: UInt32...) -> Bool {
        letter.text.unicodeScalars.dropFirst().contains { values.contains($0.value) }
    }

    private static func isBare(_ letter: TajweedWordSteps.Letter) -> Bool {
        letter.text.unicodeScalars.dropFirst().allSatisfy { $0.value == maddah }
    }

    /// A bare alif, waaw or yaa stretching the vowel before it.
    private static func isLongVowel(_ letter: TajweedWordSteps.Letter, previous: TajweedWordSteps.Letter?) -> Bool {
        guard isBare(letter), let previous else { return false }
        switch letter.base {
        case "ا": return has(previous, fatha) && !has(previous, 0x0670)
        case "و": return has(previous, damma)
        case "ي": return has(previous, kasra)
        default: return false
        }
    }

    /// What the letter is doing here, when that is not plain from its marks. The taa marbuuTah, the alif
    /// maqSoorah and the final yaa are the letters card's facts, listed beside this.
    private static func role(of letter: TajweedWordSteps.Letter, previous: TajweedWordSteps.Letter?,
                             next: TajweedWordSteps.Letter?) -> Role? {
        if isLongVowel(letter, previous: previous) {
            return Role(title: String(localized: "A Long Vowel Letter"),
                        detail: has(letter, maddah)
                            ? String(localized: "It has no vowel of its own: it stretches the vowel before it, held longer for the madd sign.")
                            : String(localized: "It has no vowel of its own: it stretches the vowel before it to two counts."))
        }
        // ٱلصَّلَوٰةَ: the waaw only carries the small alif.
        if letter.base == "و", has(letter, 0x0670), !has(letter, fatha, kasra, damma, shadda) {
            return Role(title: String(localized: "A Seat for the Small Alif"),
                        detail: String(localized: "This waaw is not read as a waaw: it only carries the small alif, a long aa."))
        }
        switch letter.base {
        case "ٱ":
            return Role(title: String(localized: "Hamzatul WaSl"),
                        detail: String(localized: "A connecting alif: silent when you read on into the word, read with a vowel when you start on it."))
        case "أ" where has(letter, maddah), "آ":
            // ٱلۡأٓخِرَةِ: the laam alif's spelling of ءَا (all 277 أٓ of the Hafs text follow a laam).
            return Role(title: String(localized: "A Hamza, Then a Long Alif"),
                        detail: String(localized: "This one alif stands for two letters: a hamza with a fatha, then a long alif, ءَا. Read the catch in the throat, then hold the aa two counts."))
        case "أ", "إ":
            return Role(title: String(localized: "Hamza on an Alif"),
                        detail: String(localized: "The alif only carries the hamza: read the hamza, a catch in the throat, with its vowel."))
        case "ؤ":
            return Role(title: String(localized: "Hamza on a Waaw"),
                        detail: String(localized: "The waaw only carries the hamza: read the hamza with its vowel."))
        case "ئ":
            return Role(title: String(localized: "Hamza on a Yaa"),
                        detail: String(localized: "The yaa only carries the hamza: read the hamza with its vowel. It has no dots."))
        case "ل" where isBare(letter) && next.map({ has($0, shadda) }) == true:
            return Role(title: String(localized: "A Silent Laam"),
                        detail: String(localized: "The laam of al- before a sun letter is not read: the letter after it is doubled instead."))
        default:
            return nil
        }
    }

    /// The letters card's facts about this letter: its own, or a pair it starts or ends.
    private static func facts(_ all: [WordLetterBreakdown.Fact], covering index: Int) -> [WordLetterBreakdown.Fact] {
        all.filter { fact in
            guard let number = Int(fact.id.drop(while: { !$0.isNumber })) else { return false }
            return fact.link == nil ? number == index : (number == index || number + 1 == index)
        }
    }

    /// Where the letter is said from: a long vowel from the empty space of the mouth, waaw and yaa as
    /// consonants from their own places, the hamza seats from the throat.
    private static func makhraj(of letter: TajweedWordSteps.Letter, previous: TajweedWordSteps.Letter?) -> LetterMakhraj? {
        let base: String
        switch letter.base {
        case "أ", "إ", "ؤ", "ئ", "آ": base = "ء"
        case "ة": base = "ت"
        case "ى": base = "ا"
        case "ٱ": return nil
        default: base = String(letter.base)
        }
        let exits = LetterTraits.makharij(of: base)
        let long = base == "ا" || isLongVowel(letter, previous: previous)
        return long ? exits.first { $0.zoneID == "jawf" } : (exits.first { $0.zoneID != "jawf" && $0.id != 17 } ?? exits.first)
    }

    private static func letterData(for base: Character) -> LetterData? {
        let key = String(base == "ى" ? "ى" : base)
        return standardArabicLetters.first { $0.letter == key } ?? otherArabicLetters.first { $0.letter == key }
    }

    /// What the letter sounds like, as its page in the Arabic Alphabet says it under the letter. A hamza is one
    /// sound on any seat (the alif seats' own row says it already); nothing for a letter that is not read, or
    /// for one whose row above already says it only stretches a vowel.
    private static func sound(of letter: TajweedWordSteps.Letter, previous: TajweedWordSteps.Letter?,
                              next: TajweedWordSteps.Letter?, role: Role?, isUnread: Bool) -> String? {
        guard !isUnread else { return nil }
        if role != nil, isLongVowel(letter, previous: previous) { return nil }
        // The laam of al- before a sun letter.
        if letter.base == "ل", isBare(letter), next.map({ has($0, shadda) }) == true { return nil }
        switch letter.base {
        case "ء", "ؤ", "ئ":
            return String(localized: "A catch in the throat, as between the two halves of “uh-oh”.")
        default:
            return letterData(for: letter.base)?.englishSound?.localizedDisplay
        }
    }

    private static func symbol(for group: TajweedReadingNote.Group) -> String {
        switch group {
        case .reading: return "text.book.closed"
        case .starting: return "arrow.right.to.line"
        case .stopping: return "pause.circle"
        }
    }

    private static func noteTitle(_ note: TajweedReadingNote) -> String {
        switch note.group {
        case .reading: return note.title
        case .starting: return String(localized: "If You Start Here: \(note.title)")
        case .stopping: return String(localized: "If You Stop Here: \(note.title)")
        }
    }

    /// "ṣād" → "Ṣād", "ʿayn" → "ʿAyn".
    static func title(_ name: String) -> String { name.capitalizingFirstLetter }
}

private extension String {
    /// A label taken into a sentence reads in lower case ("Its start shape", "Said from Saad: the tip of the
    /// tongue"), except in German, which writes every noun with a capital ("Seine Form: Anfang").
    var lowercasedFirst: String {
        guard let first, !Self.keepsNounCapitals else { return self }
        return first.lowercased() + dropFirst()
    }

    var lowercasedInSentence: String {
        Self.keepsNounCapitals ? self : lowercased()
    }

    private static var keepsNounCapitals: Bool { AppLanguage.code.hasPrefix("de") }
}
// MARK: - One word, letter by letter, anywhere

/// One Quran word, letter by letter, on a sheet of its own (Abu, 2026-12-12: "I like the letter by letter thing
/// see if there's anywhere else we can add that"): a page that teaches with a Quran word opens it here, the
/// walkthrough already open. Read from the Hafs text, as the word card's walkthrough is.
// MARK: - A word read with a finger

/// Where each letter of a word stands along its line, for the finger that reads it.
enum WordLetterSpans {
    /// Each letter's span from the line's left edge, as fractions of the line's width. `letters` are their utf16
    /// ranges in `word`, in reading order; the face shapes the word, so a letter is as wide as it is drawn, and
    /// the letters of a joined glyph share its width. A face that does not load gives equal spans, right to left.
    static func spans(word: String, letters: [Range<Int>], fontName: String) -> [ClosedRange<CGFloat>] {
        let count = CGFloat(max(letters.count, 1))
        let even = letters.indices.map { index -> ClosedRange<CGFloat> in
            let right = 1 - CGFloat(index) / count
            return (right - 1 / count)...right
        }
        guard let font = QuranFontCache.font(name: fontName, size: 40) else { return even }
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: word, attributes: [.font: font]))
        let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        let length = (word as NSString).length
        guard width > 0, letters.allSatisfy({ $0.lowerBound >= 0 && $0.upperBound <= length }) else { return even }
        return letters.map { range in
            let start = CTLineGetOffsetForStringIndex(line, range.lowerBound, nil) / width
            let end = CTLineGetOffsetForStringIndex(line, range.upperBound, nil) / width
            let low = min(max(min(start, end), 0), 1), high = min(max(max(start, end), 0), 1)
            return low...high
        }
    }

    /// The letter at `place` (a fraction of the line's width from its left): the one whose span holds it, else
    /// the one nearest, so a finger past either end reads the end letter.
    static func letter(at place: CGFloat, in spans: [ClosedRange<CGFloat>]) -> Int? {
        guard !spans.isEmpty else { return nil }
        if let inside = spans.firstIndex(where: { $0.contains(place) && $0.upperBound > $0.lowerBound }) { return inside }
        func distance(_ span: ClosedRange<CGFloat>) -> CGFloat {
            abs((span.lowerBound + span.upperBound) / 2 - place)
        }
        return spans.indices.min { distance(spans[$0]) < distance(spans[$1]) }
    }
}

/// A word that a finger reads the way it reads a chart (`DataScrubSurface`, the charts' own): a sideways slide
/// or a touch held still reports the letter under it, a tick marks each new letter, and an up or down swipe
/// stays the page's scroll. The whole row answers, so a finger need not start on the word itself.
struct WordUnderFinger: View {
    let text: AttributedString
    let spans: [ClosedRange<CGFloat>]
    let font: Font
    let usesCustomFace: Bool
    /// False: the word is only drawn.
    var reads = true
    /// The letter under the finger, nil when it lifts.
    let onLetter: (Int?) -> Void
    var onTap: ((Int) -> Void)? = nil
    /// What to say over the letter; nil draws no callout.
    var callout: ((Int) -> DataCallout?)? = nil

    @Environment(\.layoutDirection) private var direction
    /// The word's own width, inside the row.
    @State private var wordWidth: CGFloat = 0
    @State private var shown: Shown?

    private struct Shown: Equatable {
        var letter: Int
        var finger: CGPoint
    }

    var body: some View {
        Text(text)
            .font(font)
            .arabicFontDesign(custom: usesCustomFace)
            .multilineTextAlignment(.center)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { wordWidth = $0 }
            .frame(maxWidth: .infinity)
            .overlay {
                if reads, !spans.isEmpty {
                    GeometryReader { geometry in
                        ZStack(alignment: .topLeading) {
                            DataScrubSurface(track: { location in
                                let next = location.flatMap { place in
                                    letter(at: place.x, in: geometry.size.width).map { Shown(letter: $0, finger: place) }
                                }
                                DataScrubFeedback.step(from: shown.map { AnyHashable($0.letter) },
                                                       to: next.map { AnyHashable($0.letter) })
                                if next?.letter != shown?.letter { onLetter(next?.letter) }
                                shown = next
                            }, tap: onTap.map { tap in
                                { place in
                                    if let letter = letter(at: place.x, in: geometry.size.width) { tap(letter) }
                                }
                            })
                            if let shown, spans.indices.contains(shown.letter), let said = callout?(shown.letter) {
                                let span = spans[shown.letter]
                                let left = (geometry.size.width - wordWidth) / 2
                                DataCalloutPlacement(x: left + (span.lowerBound + span.upperBound) / 2 * wordWidth, top: 0) {
                                    DataCalloutView(callout: said)
                                        .environment(\.layoutDirection, direction)
                                }
                                .allowsHitTesting(false)
                            }
                        }
                    }
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityHidden(true)
                }
            }
    }

    /// The letter under `x` of a row `width` wide, the word centered in it.
    private func letter(at x: CGFloat, in width: CGFloat) -> Int? {
        guard wordWidth > 0 else { return nil }
        return WordLetterSpans.letter(at: (x - (width - wordWidth) / 2) / wordWidth, in: spans)
    }
}

struct QuranWordLettersSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    let surah: Int
    let ayah: Int
    /// The word as the Hafs text spells it; its first match in the ayah is the one walked through.
    let word: String

    private struct Place {
        let text: String
        let range: NSRange
        let isLast: Bool
    }

    private var place: Place? {
        guard let found = QuranData.shared.ayah(surah: surah, ayah: ayah) else { return nil }
        let text = found.rawArabicText(surahId: surah, qiraahOverride: "")
        let tokens = WordTokens.tokens(in: text)
        let ranges = WordTokens.ranges(in: text)
        guard tokens.count == ranges.count, let index = tokens.firstIndex(of: word) else { return nil }
        return Place(text: text, range: ranges[index], isLast: index == tokens.count - 1)
    }

    var body: some View {
        SheetNavigationContainer {
            Group {
                if let place {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            Text(reference)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(settings.accentColor.color)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(ChipShape(.subheadline).fill(settings.accentColor.color.opacity(0.13)))
                            walkthrough(place)
                        }
                        .padding()
                    }
                } else {
                    EmptyStateView("The Quran is still loading. Try again in a moment.", symbol: "book", tint: .orange, size: .page)
                        .padding()
                }
            }
            .navigationTitle("Letter by Letter")
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
        }
        .smallMediumSheetPresentation()
    }

    private var reference: String {
        let name = QuranData.shared.surah(surah)?.nameTransliteration ?? ""
        return "\(name) \(surah):\(ayah)".trimmingCharacters(in: .whitespaces)
    }

    private func walkthrough(_ place: Place) -> some View {
        let tajweed = TajweedStore.shared
        // The rules letter by letter, tajweed colors on or off (2026-12-13), as on the word card.
        return WordLetterWalkthrough(
            steps: tajweed.wordSteps(surah: surah, ayah: ayah, text: place.text, wordRange: place.range, painted: true),
            causes: tajweed.ruleCauses(surah: surah, ayah: ayah, text: place.text, wordRange: place.range),
            notes: tajweed.readingNotes(surah: surah, ayah: ayah, text: place.text, wordRange: place.range),
            weights: tajweed.letterWeights(text: place.text, wordRange: place.range),
            endsAyah: place.isLast,
            fontName: settings.quranArabicFontName(for: nil),
            alwaysOpen: true
        )
    }
}

/// A small "Letter by Letter" button that opens `QuranWordLettersSheet` for one word. It carries its own
/// sheet: a presentation hung on a List section is applied to every row in it.
struct QuranWordLettersButton: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    let surah: Int
    let ayah: Int
    let word: String
    @State private var isPresented = false

    var body: some View {
        Button {
            settings.hapticFeedback()
            isPresented = true
        } label: {
            Label("Letter by Letter", systemImage: "character.cursor.ibeam")
                .font(.caption.weight(.semibold))
                .foregroundStyle(settings.accentColor.color)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(ChipShape(.caption).fill(settings.accentColor.color.opacity(0.13)))
                .contentShape(Capsule())
        }
        .buttonStyle(.borderless)
        .sheet(isPresented: $isPresented) {
            QuranWordLettersSheet(surah: surah, ayah: ayah, word: word)
        }
        #if DEBUG
        // "-openLettersSheet <surah:ayah>" opens this button's sheet: the simulator cannot be tapped.
        .onAppear {
            let arguments = ProcessInfo.processInfo.arguments
            if let i = arguments.firstIndex(of: "-openLettersSheet"), arguments.indices.contains(i + 1),
               arguments[i + 1] == "\(surah):\(ayah)" {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { isPresented = true }
            }
        }
        #endif
    }
}

#endif
