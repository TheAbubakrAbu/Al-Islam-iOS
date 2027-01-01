#if os(iOS)
import SwiftUI

// Why a word has a small letter (Abu, 2027-01-01: "explain alif sagheera and the other sagheeras too like sagheera yaa
// after haa is because of this but sometimes its in the word so explain why"). One card for each kind in the word, on its
// Grammar page: the reason, what is written, what is read, and for the هُ of “him” what is left when you stop.
//
// The reason is read off the word itself, never listed: where the small letter stands, which segment it belongs to and
// what comes next. Checked over the whole Quran (UnitTests/WordSmallLettersTests.swift): every هُ or هِ of “him” with a
// small letter stands after a vowel, 25:69 aside, and the next word never opens with hamzat al-waṣl.
// Lesson: SmallLettersView.

/// A small letter of a word, and why it is there.
struct SmallLetter: Identifiable, Equatable {
    enum Kind: String, CaseIterable { case alif, waw, yaa, nun, mim, sin }

    enum Reason: String, CaseIterable {
        // alif
        case leftOut, everyday, onYaa, onWaw, calling, we, seat
        // waaw and yaa
        case him, this, himAfterStill, inWord, ibrahim, me, longI
        // noon, meem, seen
        case twoNuns, stillNun, nunInside, tanween, readSin, either, silence, silenceOrJoin
    }

    enum Longer { case hamzah, doubled }

    let kind: Kind
    let reason: Reason
    /// A madd sign over it, and what asks for it.
    var longer: Longer?
    /// The last word of its ayah: nothing of the ayah comes after it.
    var isLast = false

    var id: String { kind.rawValue + "-" + reason.rawValue }

    private static func isStop(_ scalar: Unicode.Scalar) -> Bool {
        (0x06D6...0x06DB).contains(scalar.value) || scalar.value == 0x06DE || scalar.value == 0x06E9
    }

    private static func isLetter(_ scalar: Unicode.Scalar) -> Bool {
        (0x0621...0x064A).contains(scalar.value) && scalar.value != 0x0640 || scalar.value == 0x0671
    }

    /// The small letters of a word, each reason once, in the order they are read. `word` is without stop signs, `next`
    /// the word after it in its ayah.
    static func all(in word: String, grammar: WordGrammar?, next: String?) -> [SmallLetter] {
        let forms = grammar.map { $0.isCutFromToken ? $0.segments : [] } ?? []
        let text = Array((forms.isEmpty ? word : forms.map(\.form).joined()).unicodeScalars).filter { !isStop($0) }
        // The segment each letter belongs to.
        let owners = forms.flatMap { segment in segment.form.unicodeScalars.filter { !isStop($0) }.map { _ in segment } }
        var found: [SmallLetter] = []

        func add(_ kind: Kind, _ reason: Reason, at index: Int) {
            guard !found.contains(where: { $0.kind == kind && $0.reason == reason }) else { return }
            found.append(SmallLetter(kind: kind, reason: reason, longer: longer(after: index, in: text, next: next), isLast: next == nil))
        }
        for (index, scalar) in text.enumerated() {
            let before = text[..<index].last { isLetter($0) }
            let isLastLetter = !text[(index + 1)...].contains { isLetter($0) }
            let owner = owners.indices.contains(index) ? owners[index] : nil
            switch scalar.value {
            case 0x0670: add(.alif, alif(at: index, in: text, word: word, owner: owner, segments: forms), at: index)
            case 0x06E5: add(.waw, before == "ه" && isLastLetter ? .him : .inWord, at: index)
            case 0x06E6:
                if before == "ه", isLastLetter {
                    add(.yaa, word.contains("ذِهِ") ? .this : isStill(before: index, in: text) ? .himAfterStill : .him, at: index)
                } else {
                    add(.yaa, before == "ن" ? .me : before == "إ" ? .longI : .inWord, at: index)
                }
            case 0x06E7: add(.yaa, SmallWord.bare(word).contains("ابره") ? .ibrahim : .inWord, at: index)
            case 0x06E8: add(.nun, .twoNuns, at: index)
            case 0x06E2, 0x06ED: add(.mim, index > 0 && text[index - 1] == "ن" ? (isLastLetter ? .stillNun : .nunInside) : .tanween, at: index)
            case 0x06DC:
                if before == "ص" { add(.sin, SmallWord.bare(word).contains("مصيطر") ? .either : .readSin, at: index) }
                else { add(.sin, before == "ه" ? .silenceOrJoin : .silence, at: index) }
            default: break
            }
        }
        return found
    }

    /// What the madd sign over the letter at `index` asks for; nil with no such sign.
    private static func longer(after index: Int, in text: [Unicode.Scalar], next: String?) -> Longer? {
        guard index + 1 < text.count, text[index + 1] == "\u{0653}" else { return nil }
        let hamzahs: Set<Unicode.Scalar> = ["ء", "أ", "إ", "ؤ", "ئ", "\u{0654}", "\u{0655}"]
        var rest = Array(text[(index + 2)...])
        // The alif after a plural's waaw is not read: تَلۡوُۥٓاْ.
        if rest.starts(with: ["ا", "\u{0652}"]) { rest.removeFirst(2) }
        if let first = rest.first(where: { $0 != "\u{0640}" }) { return hamzahs.contains(first) ? .hamzah : .doubled }
        return next?.unicodeScalars.first.map(hamzahs.contains) == true ? .hamzah : nil
    }

    private static func alif(at index: Int, in text: [Unicode.Scalar], word: String, owner: WordSegment?, segments: [WordSegment]) -> Reason {
        if index > 0, text[index - 1] == "\u{0649}" { return .onYaa }
        // A waaw that carries a vowel of its own is read: أَزۡوَٰج.
        if index > 0, text[index - 1] == "و" { return .onWaw }
        // فَٱدَّٰرَٰءۡتُمۡ (2:72): no long vowel, only the hamzah's alif.
        if index + 2 < text.count, text[index + 1] == "ء", text[index + 2] == "\u{06E1}" { return .seat }
        if let owner {
            // هَٰٓأَنتُمۡ carries the same tag, and is not يَا.
            if owner.tag == "VOC", SmallWord.bare(owner.form) == "ي" { return .calling }
            if owner.kind == .suffix, owner.tag == "PRON", SmallWord.bare(owner.form) == "ن", owner.index + 1 < segments.count { return .we }
        }
        // Words that everyday Arabic writes without this alif too: هذا, ذلك, لكن, أولئك, إله, الرحمن.
        let head = String(String.UnicodeScalarView(text[...index])), tail = index + 1 < text.count ? String(String.UnicodeScalarView(text[(index + 1)...])) : ""
        let after = SmallWord.bare(tail)
        if head.hasSuffix("هَٰ"), after.hasPrefix("ذ") || after.hasPrefix("ؤ") || after.hasPrefix("كذ") { return .everyday }
        if head.hasSuffix("ذَٰ"), after.hasPrefix("ل") { return .everyday }
        if head.hasSuffix("لَٰ"), SmallWord.bare(head) == "ل" || SmallWord.bare(head) == "ول", after.hasPrefix("كن") { return .everyday }
        if head.hasSuffix("أُوْلَٰ"), after.hasPrefix("ئ") { return .everyday }
        if head.hasSuffix("إِلَٰ"), after.hasPrefix("ه") { return .everyday }
        if head.hasSuffix("حۡمَٰ"), after.hasPrefix("ن") { return .everyday }
        return .leftOut
    }

    /// Whether the letter before the haa has no vowel: فِيهِۦ, and not مَلَإِيْهِۦ, whose yaa is not read.
    private static func isStill(before index: Int, in text: [Unicode.Scalar]) -> Bool {
        guard let haa = text[..<index].lastIndex(of: "ه"), let previous = text[..<haa].last else { return false }
        return previous == "\u{064A}" || previous == "ا" || previous == "و" || previous == "\u{06E1}"
    }

    // MARK: What is read

    /// The word with this small letter written in full; nil for a silence, which writes none.
    static func full(_ word: String, kind: Kind) -> String? {
        func swap(_ pattern: String, _ with: String, _ text: String) -> String {
            text.replacingOccurrences(of: pattern, with: with, options: .regularExpression)
        }
        switch kind {
        case .alif:
            var text = swap("\u{0640}\u{064E}\u{0670}\u{0654}", "ءَا", word)
            text = swap("\u{0670}ء\u{06E1}", "أۡ", text)
            // ٱلرِّبَوٰاْ: the alif after the waaw is not read either.
            text = swap("و\u{0670}(\u{0653}?)ا\u{0652}", "ا$1", text)
            return swap("[\u{0649}و]?\u{0670}", "ا", text)
        case .waw: return swap("\u{06E5}", "و", word)
        case .yaa: return swap("\u{06E6}", "ي", swap("\u{0640}([\u{064B}-\u{0652}]*)\u{06E7}", "ي$1", word))
        case .nun: return swap("\u{0640}?\u{06E8}", "ن", word)
        case .mim: return swap("ن\u{06E2}", "مۡ", swap("([\u{064E}\u{064F}\u{0650}])[\u{06E2}\u{06ED}]ا?", "$1مۡ", word))
        case .sin: return word.unicodeScalars.contains("ص") ? swap("\u{06DC}", "", swap("ص", "س", word)) : nil
        }
    }

    /// The word as it is said when the reader stops on it, for the هُ whose long vowel is then dropped.
    static func stopped(_ word: String) -> String {
        word.replacingOccurrences(of: "ه[\u{064F}\u{0650}][\u{06E5}\u{06E6}][\u{0653}\u{06E4}]?$", with: "هۡ", options: .regularExpression)
    }

    var dropsAtAStop: Bool { [.him, .this, .himAfterStill].contains(reason) }

    // MARK: The words

    var sentence: String {
        switch longer {
        case .hamzah: return base + " " + String(localized: "The wavy line over it means longer still, because a hamzah comes next.")
        case .doubled: return base + " " + String(localized: "The wavy line over it means longer still, because a doubled letter comes next.")
        case nil: return base
        }
    }

    private var base: String {
        switch reason {
        case .leftOut: return String(localized: "You read a long ā here, but the first copies of the Quran wrote no alif. The small alif lets you read it without changing their spelling.")
        case .everyday: return String(localized: "You read a long ā here that has no alif, in the Quran and in everyday Arabic alike. The small alif tells you to read it.")
        case .onYaa: return String(localized: "The letter ى looks like a yāʾ, but here it is read as a long ā. The small alif on it tells you so.")
        case .onWaw: return String(localized: "The و here is written and not read. You read the small alif on it, a long ā.")
        case .calling: return String(localized: "This is يَا, “O”, joined to the word it calls. The Quran writes it without its alif, so the alif is small.")
        case .we: return String(localized: "This is نَا, “we” or “us”. When something is joined after it, the Quran leaves out its alif, so the alif is small.")
        case .seat: return String(localized: "This small alif is only a seat for the hamzah after it. It is not read long.")
        case .him where kind == .waw:
            return isLast ? String(localized: "This is هُ, “him”, “his” or “it”. It comes after a letter with a vowel, so its own vowel is held long when you read on. The small wāw shows that. It is not a letter of the word.")
                : String(localized: "This is هُ, “him”, “his” or “it”. It stands between two letters with a vowel, so its own vowel is held long. The small wāw shows that. It is not a letter of the word.")
        case .him:
            return isLast ? String(localized: "This is هِ, “him”, “his” or “it”. It comes after a letter with a vowel, so its own vowel is held long when you read on. The small yāʾ shows that. It is not a letter of the word.")
                : String(localized: "This is هِ, “him”, “his” or “it”. It stands between two letters with a vowel, so its own vowel is held long. The small yāʾ shows that. It is not a letter of the word.")
        case .this: return String(localized: "The هِ that ends “this” does not mean “him”, but it is read the same way: between two letters with a vowel it is held long. The small yāʾ shows that.")
        case .himAfterStill: return String(localized: "This is هِ, “it”. After a letter with no vowel it stays short everywhere else. In this one place Ḥafṣ holds it long, and the small yāʾ shows that.")
        case .inWord:
            return kind == .waw ? String(localized: "Two wāws are read here, and the first copies wrote one. The small wāw is the other one. It is a letter of the word, so it is always read.")
                : String(localized: "Two yāʾs are read here, and the first copies wrote one. The small yāʾ is the other one. It is a letter of the word, so it is always read.")
        case .ibrahim: return String(localized: "In Sūrat al-Baqarah this name is written without its yāʾ, and in every other sūrah with it. The small yāʾ is that letter, so the name is read the same.")
        case .me: return String(localized: "The word ends in a yāʾ, “me”, that the first copies did not write. The small yāʾ lets you read it.")
        case .longI: return String(localized: "You read a long ī here, but the first copies wrote no yāʾ. The small yāʾ lets you read it.")
        case .twoNuns: return String(localized: "Two nūns are read here, and the first copies wrote one. The small nūn is the other one.")
        case .stillNun, .nunInside: return String(localized: "A nūn with no vowel comes before a ب here, so it is read as a mīm, held through the nose. The small mīm tells you so.")
        case .tanween: return String(localized: "The tanwīn ends in the sound of a nūn. Before a ب that nūn is read as a mīm, held through the nose, and the small mīm tells you so.")
        case .readSin: return String(localized: "The letter written is a ص, and the letter read is a س. The small sīn above it tells you so.")
        case .either: return String(localized: "The letter written is a ص, and Ḥafṣ may be read with it or with a س. The ص is the better known way.")
        case .silence: return String(localized: "The small sīn here is not a letter. It means a short silence: stop the sound for a moment without taking a breath, then go on.")
        case .silenceOrJoin: return String(localized: "The small sīn here is not a letter. It means a short silence before the next word, without taking a breath. Reading the two words joined is allowed as well.")
        }
    }

    /// What the letter is called.
    static func name(_ kind: Kind) -> String {
        switch kind {
        case .alif: return String(localized: "Its Arabic name is alif ṣaghīrah, “small alif”. In English it is often called the dagger alif.")
        case .waw: return String(localized: "Its Arabic name is wāw ṣaghīrah, “small wāw”.")
        case .yaa: return String(localized: "Its Arabic name is yāʾ ṣaghīrah, “small yāʾ”.")
        case .nun: return String(localized: "Its Arabic name is nūn ṣaghīrah, “small nūn”.")
        case .mim: return String(localized: "Its Arabic name is mīm ṣaghīrah, “small mīm”.")
        case .sin: return String(localized: "Its Arabic name is sīn ṣaghīrah, “small sīn”.")
        }
    }

    /// The first words of its popover.
    var details: [String] {
        let fixed = String(localized: "The letters of the muṣḥaf were fixed in the copies ʿUthmān sent out, and nothing is added to them. So a letter that is read and not written is drawn small.")
        switch reason {
        case .leftOut, .everyday, .calling, .we:
            return [fixed, String(localized: "Why was it left out? The books on the muṣḥaf’s spelling give two main reasons: to write a common word shorter, and to leave room for another reading, as “Master” in 1:4 is also read “King”, without the long ā.")]
        case .onYaa: return [String(localized: "In many of these words the long ā comes from a yāʾ, and the yāʾ shows in another form of the word: “he guided” ends in ى, and “he guides” in a real yāʾ.")]
        case .onWaw: return [String(localized: "The books on the muṣḥaf’s spelling say the wāw points to the root. The plural of “prayer” says it aloud: ṣalawāt.")]
        case .seat: return [fixed]
        case .him, .this, .himAfterStill:
            return [String(localized: "The sound of ه is soft and easy to miss, and the long vowel makes it clear. It is there for the sound and adds no meaning. Tajwīd calls it the ṣilah, “the connection”."),
                    String(localized: "Hold it for two counts, or for four or five when a hamzah comes next. When you stop on the word, the long vowel is dropped.")]
        case .inWord, .twoNuns: return [String(localized: "The first copies often wrote one letter where two of the same shape would stand side by side. The small one is the one left out.")]
        case .ibrahim: return [String(localized: "Another of the readings says “Ibrāhām” in this sūrah. Written without the yāʾ, the name fits both.")]
        case .me, .longI: return [fixed]
        case .stillNun, .nunInside, .tanween: return [String(localized: "The lips close for a ب. The nūn before it turns into the sound that is made there, a mīm.")]
        case .readSin, .either: return [String(localized: "The letters were fixed in the first copies, so the ص stays as it is, and the reading is shown above it.")]
        case .silence, .silenceOrJoin: return [String(localized: "The silence keeps two words from being heard as one, or two meanings from running together.")]
        }
    }

    // MARK: Its kinds

    /// One of the ways a small letter is used, with a word of the Quran.
    struct Use: Identifiable {
        let title: String
        let caption: String
        let example: EndingExample
        let reasons: Set<Reason>
        var id: String { example.id }
    }

    static func uses(_ kind: Kind) -> [Use] {
        let wasl = Use(title: String(localized: "None before hamzat al-waṣl"), caption: String(localized: "The two words run together"), example: EndingExample("35:13:18", after: 1), reasons: [])
        let still = Use(title: String(localized: "None after a letter with no vowel"), caption: String(localized: "It stays short"), example: EndingExample("2:2:4", after: 1), reasons: [])
        func own(_ example: String) -> Use {
            Use(title: String(localized: "None when the ه is the word’s own"), caption: String(localized: "It is a letter of the root, and does not mean “him”"), example: EndingExample(example, after: 1), reasons: [])
        }
        switch kind {
        case .alif: return [
            Use(title: String(localized: "An alif left out"), caption: String(localized: "The first copies did not write it"), example: EndingExample("2:2:1"), reasons: [.leftOut]),
            Use(title: String(localized: "Left out in everyday Arabic too"), caption: String(localized: "As in “this”, “that” and “but”"), example: EndingExample("2:2:0"), reasons: [.everyday]),
            Use(title: String(localized: "On a ى"), caption: String(localized: "Shaped like a yāʾ, read as an ā"), example: EndingExample("2:5:1"), reasons: [.onYaa]),
            Use(title: String(localized: "On a و"), caption: String(localized: "The wāw is not read"), example: EndingExample("2:3:4"), reasons: [.onWaw]),
            Use(title: String(localized: "In “O”"), caption: String(localized: "When someone is called"), example: EndingExample("2:21:0"), reasons: [.calling]),
            Use(title: String(localized: "In “we” and “us”"), caption: String(localized: "When something is joined after it"), example: EndingExample("2:3:6"), reasons: [.we]),
        ]
        case .waw: return [
            Use(title: String(localized: "After هُ, “him”"), caption: String(localized: "A vowel before it and a vowel after it"), example: EndingExample("2:37:7", after: 1), reasons: [.him]),
            Use(title: String(localized: "Inside a word"), caption: String(localized: "Two wāws are read, one is written"), example: EndingExample("2:251:4"), reasons: [.inWord]),
            own("11:91:3"), still, wasl,
        ]
        case .yaa: return [
            Use(title: String(localized: "After هِ, “him”"), caption: String(localized: "A vowel before it and a vowel after it"), example: EndingExample("2:22:12", after: 1), reasons: [.him, .himAfterStill]),
            Use(title: String(localized: "After هَٰذِهِ, “this”"), caption: String(localized: "Read the same way"), example: EndingExample("6:138:1", after: 1), reasons: [.this]),
            Use(title: String(localized: "Inside a word"), caption: String(localized: "Two yāʾs are read, one is written"), example: EndingExample("2:258:17"), reasons: [.inWord]),
            Use(title: String(localized: "In the name Ibrāhīm"), caption: String(localized: "In Sūrat al-Baqarah only"), example: EndingExample("2:124:3"), reasons: [.ibrahim]),
            own("96:15:3"), still, wasl,
        ]
        case .nun: return []
        case .mim: return [
            Use(title: String(localized: "A nūn before a ب"), caption: String(localized: "Between two words"), example: EndingExample("2:27:4", after: 1), reasons: [.stillNun]),
            Use(title: String(localized: "Inside a word"), caption: String(localized: "The same rule"), example: EndingExample("2:33:2"), reasons: [.nunInside]),
            Use(title: String(localized: "A tanwīn before a ب"), caption: String(localized: "Its hidden nūn changes too"), example: EndingExample("2:95:7", after: 1), reasons: [.tanween]),
        ]
        case .sin: return [
            Use(title: String(localized: "Read a س"), caption: String(localized: "A ص is written"), example: EndingExample("2:245:13"), reasons: [.readSin]),
            Use(title: String(localized: "Read either one"), caption: String(localized: "The ص is better known"), example: EndingExample("52:37:6"), reasons: [.either]),
            Use(title: String(localized: "A short silence"), caption: String(localized: "At the end of a word"), example: EndingExample("75:27:1", after: 1), reasons: [.silence, .silenceOrJoin]),
        ]
        }
    }
}

// MARK: - The cards

/// A card for each kind of small letter in the word.
struct WordSmallLetterCards: View {
    let location: WordLocation
    let grammar: WordGrammar?
    let fontName: String
    let onOpenWord: (WordLocation) -> Void

    var body: some View {
        let tokens = EndingExample.tokens(surah: location.surah, ayah: location.ayah)
        if tokens.indices.contains(location.token) {
            let word = tokens[location.token]
            let letters = SmallLetter.all(in: word, grammar: grammar, next: tokens[(location.token + 1)...].first { !$0.isEmpty })
            if !letters.isEmpty { StudyGroupTitle(String(localized: "How It Is Read")) }
            ForEach(SmallLetter.Kind.allCases.filter { kind in letters.contains { $0.kind == kind } }, id: \.self) { kind in
                card(kind, letters.filter { $0.kind == kind }, word)
            }
        }
    }

    private func card(_ kind: SmallLetter.Kind, _ letters: [SmallLetter], _ word: String) -> some View {
        let uses = SmallLetter.uses(kind)
        return EndingCard(id: "small-" + kind.rawValue, title: title(kind), heading: heading(letters), door: .smallLetters) { _ in
            VStack(alignment: .leading, spacing: 8) {
                ForEach(letters) { letter in
                    QuotedArabicText(letter.sentence, .subheadline)
                        .foregroundStyle(.primary)
                }
                VStack(spacing: 0) {
                    if let full = SmallLetter.full(word, kind: kind) {
                        EndingRow(title: String(localized: "Written"), arabic: word, fontName: fontName, isOn: false)
                        EndingRow(title: letters.contains { $0.reason == .either } ? String(localized: "May sound like") : String(localized: "Sounds like"), arabic: full, fontName: fontName, isOn: true)
                    }
                    if letters.contains(where: \.dropsAtAStop) {
                        EndingRow(title: String(localized: "If you stop on it"), arabic: SmallLetter.stopped(word), fontName: fontName, isOn: false)
                    }
                }
            }
        } more: { close in
            ForEach(Array((letters.flatMap(\.details) + [SmallLetter.name(kind)]).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }.enumerated()), id: \.offset) { _, text in
                QuotedArabicText(text, .subheadline)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(spacing: 0) {
                ForEach(uses) { use in
                    EndingExampleRow(title: use.title, caption: use.caption, example: use.example, fontName: fontName,
                                     isOn: letters.contains { use.reasons.contains($0.reason) }) {
                        close()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { onOpenWord(use.example.location) }
                    }
                }
            }
        }
    }

    private func title(_ kind: SmallLetter.Kind) -> String {
        switch kind {
        case .alif: return String(localized: "THE SMALL ALIF")
        case .waw: return String(localized: "THE SMALL WĀW")
        case .yaa: return String(localized: "THE SMALL YĀʾ")
        case .nun: return String(localized: "THE SMALL NŪN")
        case .mim: return String(localized: "THE SMALL MĪM")
        case .sin: return String(localized: "THE SMALL SĪN")
        }
    }

    /// The reason in a few words; a word with two reasons gets the general one.
    private func heading(_ letters: [SmallLetter]) -> String {
        guard letters.count == 1, let reason = letters.first?.reason else { return String(localized: "Read, but Not Written") }
        switch reason {
        case .leftOut, .everyday, .calling, .we, .longI: return String(localized: "Read, but Not Written")
        case .onYaa: return String(localized: "A Yāʾ Shape Read as an Alif")
        case .onWaw: return String(localized: "A Wāw Read as an Alif")
        case .seat: return String(localized: "A Seat for the Hamzah")
        case .him, .this: return String(localized: "Only for the Sound")
        case .himAfterStill: return String(localized: "Long in This One Place")
        case .inWord: return String(localized: "A Letter of the Word")
        case .ibrahim: return String(localized: "A Letter of the Name")
        case .me: return String(localized: "“Me”, Left Out")
        case .twoNuns: return String(localized: "Two Nūns, One Written")
        case .stillNun, .nunInside, .tanween: return String(localized: "A Nūn Read as a Mīm")
        case .readSin, .either: return String(localized: "A Ṣād Read as a Sīn")
        case .silence, .silenceOrJoin: return String(localized: "A Short Silence")
        }
    }
}
#endif
