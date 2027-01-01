import Foundation

// MARK: - Another print's word in Hafs's signs

extension QiraatLetters {
    /// A riwayah's word in the signs Hafs's mushaf writes with, for the pages that read those (the Simple page and the
    /// Latin spelling under the word): the two prints write one sound in several ways, a joining alef with its starting
    /// vowel and a dot, a leaning fathah as a dot of its own shape. `signs` are the sounds no letter shows, whose dots
    /// are left out of the text and have to be said in words.
    struct HafsWriting: Equatable {
        var text = ""
        var signs: [UInt32] = []
    }

    static func hafsWriting(_ text: String, hafs: String? = nil) -> HafsWriting {
        var out = HafsWriting()
        // The letters that open some surahs are said by their names, in every riwayah: Warsh's print vowels them
        // as he joins them (أَلَٓمِّٓر), which is no spelling of a word.
        if let hafs, !hafs.unicodeScalars.contains(where: { voweled.contains($0.value) || $0.value == 0x06E1 || $0.value == 0x0651 }) {
            return HafsWriting(text: hafs)
        }
        let letters = letters(of: text), keys = letters.map(key)
        let ns = text as NSString
        let others = hafs.map { self.letters(of: $0) } ?? []
        let hafsHamzahs = hafs.map(sound)?.filter { $0.base == "ء" } ?? []
        var hamzahs = 0, at = 0
        func note(_ sign: UInt32) { if !out.signs.contains(sign) { out.signs.append(sign) } }

        for (index, letter) in letters.enumerated() {
            out.text += ns.substring(with: NSRange(location: at, length: max(0, letter.span.location - at)))
            at = max(at, NSMaxRange(letter.span))
            defer { if keys[index].base == "ء" { hamzahs += 1 } }
            var raw = String.UnicodeScalarView(ns.substring(with: letter.span).unicodeScalars.filter { !dots.contains($0.value) || letter.dot == Sign.held || letter.dot == Sign.smallSeen })
            let next = letters.indices.contains(index + 1) ? letters[index + 1] : nil
            let base = raw.first(where: isLetter)
            if letter.raised == nil, base == "ا", letter.dot == nil {
                let vowel = raw.first { (0x064E...0x0650).contains($0.value) }
                // The alef of a hamzah whose vowel the word before has taken (Warsh's naql): said, where one starts on it.
                if letter.opensWord, let vowel, !letter.raw.unicodeScalars.contains(where: { dots.contains($0.value) }) {
                    out.text += (vowel.value == Sign.kasrah ? "إ" : "أ") + String(vowel)
                    continue
                }
                if joins(letter, before: next) || (others.indices.contains(index) && others[index].raw.unicodeScalars.first == "ٱ") {
                    out.text += "ٱ"
                    continue
                }
                // ...and one that opens on the long vowel of that hamzah (Warsh's اٰتَيۡنَٰهُمۡ).
                if letter.opensWord, raw.count == 1, next?.raised == "ا" {
                    out.text += "ءَ"
                    continue
                }
                // Where that hamzah stood inside the word, its alef is left with nothing to say (اَ۬لُامُورَ).
                if !letter.opensWord, raw.count == 1, index > 0,
                   letters[index - 1].raw.unicodeScalars.contains(where: { $0.value == Sign.dammah || $0.value == Sign.kasrah }) {
                    out.text += "ا\u{0652}"
                    continue
                }
                // A tanween set on the alef it is written with is the letter's before it (بَغۡياَۢ).
                if !letter.opensWord, raw.contains(where: { voweled.contains($0.value) }) {
                    out.text += String(String.UnicodeScalarView(raw.filter { $0 != "ا" })) + "ا"
                    continue
                }
            }
            // The laam of ٱلَّذِي and of Allah's name, which some prints leave bare.
            if letter.raw == "ل", let next, others.indices.contains(index + 1), others[index].raw.hasPrefix("ل"),
               others[index].raw.unicodeScalars.contains(where: { $0.value == Sign.shaddah }), pairing(others[index + 1]) == pairing(next) {
                out.text += others[index].raw
                continue
            }
            // The small yaa over the waaw of ٱوتُمِنَ is for reading on to it from a kasrah.
            if letter.raised == "ي", index > 0, letters[index - 1].raw == "و" { continue }
            // The yaa a raised alef stands on is written without its dots.
            if base == "ي", carriesAlef(letter, after: index > 0 ? letters[index - 1] : nil), raw.contains(where: { $0.value == 0x0670 }) {
                raw = String.UnicodeScalarView(raw.map { $0 == "ي" ? "ى" : $0 })
            }
            func add(_ value: UInt32) { Unicode.Scalar(value).map { raw.append($0) } }
            switch letter.dot {
            case let lean? where lean == Sign.lean || lean == Sign.slightLean:
                note(lean)
                add(0x06EA)
            case Sign.softened?:
                note(Sign.softened)
                raw = String.UnicodeScalarView("ء".unicodeScalars)
                // Hafs may have one hamzah where this reader has two (أَ۟نَّكُمۡ, for إِنَّكُمۡ): the softened one is his.
                let vowels = hafsHamzahs.isEmpty ? [] : hafsHamzahs[min(hamzahs, hafsHamzahs.count - 1)].marks
                if let vowel = [Sign.fathah, Sign.kasrah, Sign.dammah].first(where: vowels.contains) { add(vowel) }
            case Sign.clipped?:
                note(Sign.clipped)
                // The dot stands where the vowel passed over would: under the letter, in its middle, or over it.
                let dot = letter.raw.unicodeScalars.map(\.value)
                add(dot.contains(0x06EA) || dot.contains(0x065C) ? Sign.kasrah : dot.contains(0x06DF) ? Sign.dammah : Sign.fathah)
            case Sign.rounded?:
                note(Sign.rounded)
                // Said as a kasrah begun with a dammah (قِيلَ), or with no vowel at all (لَدۡنِهِۦ).
                let kasrah = next.map { pairing($0) == "ي" || hasHamzah($0) || $0.raw == "ا\u{0652}" } ?? false
                add(kasrah ? Sign.kasrah : 0x06E1)
            case Sign.asSeen?:
                raw = String.UnicodeScalarView(raw.map { $0 == "ص" ? "س" : $0 })
            default:
                break
            }
            out.text += String(raw)
        }
        out.text += ns.substring(from: min(at, ns.length))
        return out
    }

    /// The prints' own dots, and the small seen over a saad.
    private static let dots: Set<UInt32> = [0x06EC, 0x06EA, 0x065C, 0x06DF, 0x06DC]

    private static let voweled: Set<UInt32> = [0x064B, 0x064C, 0x064D, 0x064E, 0x064F, 0x0650, 0x0656, 0x0657, 0x065E, 0x06E2]

    /// An alef that only joins: the one a word opens on with its starting vowel, or one after a prefix, before a
    /// letter with no vowel of its own.
    private static func joins(_ letter: Letter, before next: Letter?) -> Bool {
        let values = letter.raw.unicodeScalars.map(\.value)
        if letter.opensWord { return values.count > 1 }
        guard !values.contains(0x0653), let next, next.raised == nil, next.dot == nil, let base = next.raw.unicodeScalars.first else { return false }
        if values.contains(where: dots.contains) { return true }
        guard values.count == 1 else { return false }
        let marks = next.raw.unicodeScalars.dropFirst().map(\.value)
        return marks.isEmpty ? base == "ل" || base == "ن" : marks.allSatisfy { [0x06E1, 0x0651, 0x06E2].contains($0) || (marks.contains(0x0651) && (0x064E...0x0650).contains($0)) }
    }

    /// What one of `HafsWriting.signs` asks of the reciter.
    static func explained(_ sign: UInt32) -> String {
        switch sign {
        case Sign.lean: return QiraahTajweedStore.shortDescriptions["imalah"] ?? ""
        case Sign.slightLean: return QiraahTajweedStore.shortDescriptions["taqlil"] ?? ""
        case Sign.softened: return String(localized: "The hamzah is softened: said between a full hamzah and the long vowel of its own sign.")
        case Sign.clipped: return String(localized: "The vowel is passed over quickly, about two thirds of its usual length.")
        case Sign.rounded: return String(localized: "The lips round as if for a dammah, with no dammah heard in full.")
        default: return ""
        }
    }

    /// The vowel a word's joining alef is started with, where its print says so with a dot: over the alef a fathah,
    /// under it a kasrah, in its middle a dammah.
    static func startVowel(of word: String) -> UInt32? {
        guard let first = letters(of: word).first, first.raw.hasPrefix("ا") else { return nil }
        let values = first.raw.unicodeScalars.map(\.value)
        guard values.contains(where: { (0x064E...0x0650).contains($0) }) else { return nil }
        return values.contains(0x06EC) ? Sign.fathah : values.contains(0x06EA) ? Sign.kasrah : values.contains(0x06DF) ? Sign.dammah : nil
    }

    /// Whether a word is Hafs's own, sound for sound, its end as it reads on included.
    static func soundsAs(_ word: String, _ hafs: String) -> Bool {
        sound(word) == sound(hafs) || (!isHeardApart(word, from: hafs) && !endsOtherwise(word, than: hafs) && hafsWriting(word, hafs: hafs).signs.isEmpty
            && sound(hafsWriting(word, hafs: hafs).text) == sound(hafs))
    }
}
