// The letters from a real reciter (Abu, 2026-12-24, of "letter sounds from a real reciter; the alphabet
// uses the phone's voice": "Yes do all that").
//
// The phone's Arabic voice says a letter roughly, and it is worst where a learner most needs it: ظ comes out
// close to a z. So a letter's page now has it RECITED, once for each vowel, in words of the Quran, with the
// per-word clips the reader already plays (`WordClipPlayer`). Two rules:
//
// - Whole words, always. A recitation is never cut into syllables to make a letter sound out of it.
// - A practice row that quotes the Quran plays the reciter too (`PracticeListenButton.recited`), and the
//   phone's voice only when the clip cannot play. A mark on a letter, a letter's name, or a word that is not
//   the Quran's has no recording, so there the phone's voice stays.
import SwiftUI

/// Words of the Quran a practice row quotes, and where from.
struct RecitedPlace: Hashable {
    let surah: Int
    let ayah: Int
    /// The mushaf's own spelling, by which they are found in the ayah.
    let words: String

    init(surah: Int, ayah: Int, words: String) {
        self.surah = surah
        self.ayah = ayah
        self.words = words
    }
}

#if os(iOS)
extension RecitedPlace {
    /// A word of the Reading Test's bank, which gives its place as "2:29". Nil for one with no place.
    init?(_ item: ReadingItem) {
        let parts = (item.reference ?? "").split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else { return nil }
        self.init(surah: parts[0], ayah: parts[1], words: item.arabic)
    }
}
#endif

#if os(iOS) && HAS_QURAN
extension RecitedPlace {
    /// Which words of the ayah these are, counted from 1 as the clips are, or nil when the ayah does not have
    /// them. The marks have to agree as well as the letters. Two things are set aside, since they belong to the
    /// ayah and not to the word: the pause signs, and how a tanween is printed (stacked, staggered, or with the
    /// small meem), which only says what letter comes next. A word quoted alone is printed stacked.
    @MainActor
    func positions() -> ClosedRange<Int>? {
        guard let verse = QuranData.shared.ayah(surah: surah, ayah: ayah) else { return nil }
        let raw = verse.textHafs
        let ns = raw as NSString
        let all = QuranWords.ranges(in: raw).map { Self.plain(ns.substring(with: $0)) }
        let quoted = words as NSString
        let wanted = QuranWords.ranges(in: words).map { Self.plain(quoted.substring(with: $0)) }
        guard !wanted.isEmpty, all.count >= wanted.count else { return nil }
        for start in 0...(all.count - wanted.count) where Array(all[start ..< start + wanted.count]) == wanted {
            return (start + 1)...(start + wanted.count)
        }
        return nil
    }

    private static func plain(_ word: String) -> String {
        var out = String.UnicodeScalarView()
        for scalar in QuranFragmentPaint.withoutPauseMarks(word).unicodeScalars {
            if scalar == "\u{06E2}" || scalar == "\u{06ED}", let vowel = out.last, let tanween = beforeMeem[vowel] {
                out.removeLast()
                out.append(tanween)
            } else {
                out.append(stacked[scalar] ?? scalar)
            }
        }
        return String(out).precomposedStringWithCanonicalMapping
    }

    private static let stacked: [Unicode.Scalar: Unicode.Scalar] = [
        "\u{0657}": "\u{064B}", "\u{0656}": "\u{064D}", "\u{065E}": "\u{064C}",
    ]
    private static let beforeMeem: [Unicode.Scalar: Unicode.Scalar] = [
        "\u{064E}": "\u{064B}", "\u{0650}": "\u{064D}", "\u{064F}": "\u{064C}",
    ]
}

/// `PracticeListenButton` for words of the Quran: the reciter says them, and the phone's voice reads them
/// only when the clip cannot play (no network and nothing kept).
struct RecitedListenButton: View {
    @ObservedObject private var clips = WordClipPlayer.shared
    @ObservedObject private var speech = ArabicSpeech.shared

    /// What the phone's voice would say.
    let text: String
    let place: RecitedPlace
    /// Found when it is tapped: a page of these rows looks nothing up until then.
    @State private var positions: ClosedRange<Int>?

    var body: some View {
        let reciting = positions.map { clips.isPlaying(surah: place.surah, ayah: place.ayah, positions: $0) } ?? false
        let speaking = speech.currentText == text
        PracticeListenLabel(isPlaying: reciting || speaking) {
            Settings.shared.hapticFeedback()
            if reciting || speaking {
                clips.stop()
                speech.stop()
                return
            }
            speech.stop()
            positions = place.positions()
            guard let positions else {
                speech.speak(text)
                return
            }
            let text = text
            clips.playWords(surah: place.surah, ayah: place.ayah, positions: positions) {
                ArabicSpeech.shared.speak(text)
            }
        }
    }
}

// MARK: - A letter, recited

/// One word of the Quran that has a letter with one mark on it.
struct LetterRecitedWord: Hashable, Identifiable {
    enum Mark: String, CaseIterable {
        case fatha, kasra, damma, sukoon, shaddah, longAa

        var title: String {
            switch self {
            case .fatha: return String(localized: "Fatha")
            case .kasra: return String(localized: "Kasra")
            case .damma: return String(localized: "Damma")
            case .sukoon: return String(localized: "Sukoon")
            case .shaddah: return String(localized: "Shaddah")
            case .longAa: return String(localized: "Long Aa", comment: "The long vowel, on a tile of a letter's page beside the short vowels")
            }
        }
    }

    let mark: Mark
    /// The mushaf's own spelling.
    let text: String
    let surah: Int
    let ayah: Int
    /// The word's place in the ayah, counted from 1: the clip's number.
    let word: Int
    let reading: String

    var id: Mark { mark }

    init(_ mark: Mark, _ text: String, _ surah: Int, _ ayah: Int, word: Int, _ reading: String) {
        self.mark = mark
        self.text = text
        self.surah = surah
        self.ayah = ayah
        self.word = word
        self.reading = reading
    }

    /// Which letter of the word carries the mark, counted as `ArabicLetterMatch` counts them. The word may
    /// have the letter more than once, under another mark.
    func letterIndex(of glyphs: Set<Character>) -> Int? {
        let clusters = Self.clusters(text)
        return clusters.indices.first { index in
            guard glyphs.contains(clusters[index].letter) else { return false }
            let marks = clusters[index].marks
            switch mark {
            case .fatha: return marks == "\u{064E}"
            case .kasra: return marks == "\u{0650}"
            case .damma: return marks == "\u{064F}"
            case .sukoon: return marks == "\u{06E1}"
            case .shaddah: return marks.unicodeScalars.contains("\u{0651}")
            case .longAa:
                return marks == "\u{064E}" && clusters.indices.contains(index + 1) && clusters[index + 1].letter == "\u{0627}"
            }
        }
    }

    /// The word a letter at a time, each with the marks written on it.
    static func clusters(_ text: String) -> [(letter: Character, marks: String)] {
        var out: [(letter: Character, marks: String)] = []
        for scalar in text.unicodeScalars {
            if (0x0621...0x064A).contains(scalar.value) && scalar.value != 0x0640 || scalar.value == 0x0671 {
                out.append((Character(scalar), ""))
            } else if !out.isEmpty {
                out[out.count - 1].marks.unicodeScalars.append(scalar)
            }
        }
        return out
    }

    /// The letters a page's words are looked for under: every seat of the hamza is the hamza.
    static func glyphs(for letter: String) -> Set<Character> {
        hamzas.contains(letter) ? Set(hamzas.compactMap(\.first)) : Set(letter.first.map { [$0] } ?? [])
    }

    private static let hamzas: Set<String> = ["ء", "أ", "إ", "ئ", "ؤ"]

    /// The letter's words, in the order the tiles show them. Empty for a letter with no sound of its own.
    static func words(for letter: String) -> [LetterRecitedWord] {
        table[hamzas.contains(letter) ? "ء" : letter] ?? []
    }

    /// Short, common words, the letter first in them where the Quran has such a word. The hamza and the ghayn
    /// have no doubled one: the Quran has neither inside a word.
    static let table: [String: [LetterRecitedWord]] = [
        "ء": [
            .init(.fatha, "أَحَدٌ", 112, 1, word: 4, "aḥadun"),
            .init(.kasra, "إِذَا", 110, 1, word: 1, "idhā"),
            .init(.damma, "أُنزِلَ", 2, 4, word: 4, "unzila"),
            .init(.sukoon, "يُؤۡمِنُ", 65, 2, word: 21, "yuʾminu"),
            .init(.longAa, "ءَامَنَ", 2, 13, word: 6, "āmana"),
        ],
        "ب": [
            .init(.fatha, "بَعۡدُ", 95, 7, word: 3, "baʿdu"),
            .init(.kasra, "بِسۡمِ", 1, 1, word: 1, "bismi"),
            .init(.damma, "بُشۡرَىٰ", 3, 126, word: 5, "bushrā"),
            .init(.sukoon, "قَبۡلُ", 51, 46, word: 4, "qablu"),
            .init(.shaddah, "رَبِّ", 1, 2, word: 3, "rabbi"),
            .init(.longAa, "بَابٖ", 12, 67, word: 6, "bābin"),
        ],
        "ت": [
            .init(.fatha, "تَبَّتۡ", 111, 1, word: 1, "tabbat"),
            .init(.kasra, "تِلۡكَ", 79, 12, word: 2, "tilka"),
            .init(.damma, "تُتۡلَىٰ", 83, 13, word: 2, "tutlā"),
            .init(.sukoon, "كَانَتۡ", 78, 21, word: 3, "kānat"),
            .init(.shaddah, "حَتَّىٰ", 97, 5, word: 3, "ḥattā"),
            .init(.longAa, "تَابَ", 5, 39, word: 2, "tāba"),
        ],
        "ث": [
            .init(.fatha, "ثَمُودُ", 91, 11, word: 2, "thamūdu"),
            .init(.kasra, "ثِيَابُ", 76, 21, word: 2, "thiyābu"),
            .init(.damma, "ثُمَّ", 102, 4, word: 1, "thumma"),
            .init(.sukoon, "مِثۡلُ", 2, 228, word: 31, "mithlu"),
            .init(.shaddah, "بَثَّ", 42, 29, word: 7, "baththa"),
            .init(.longAa, "ثَاقِبٞ", 37, 10, word: 7, "thāqibun"),
        ],
        "ج": [
            .init(.fatha, "جَعَلَ", 50, 26, word: 2, "jaʿala"),
            .init(.kasra, "جِئۡنَا", 4, 41, word: 3, "jiʾnā"),
            .init(.damma, "جُنُودُ", 48, 4, word: 13, "junūdu"),
            .init(.sukoon, "أَجۡرٌ", 84, 25, word: 7, "ajrun"),
            .init(.shaddah, "سُجَّدٗا", 2, 58, word: 13, "sujjadan"),
            .init(.longAa, "جَارِيَةٞ", 88, 12, word: 3, "jāriyatun"),
        ],
        "ح": [
            .init(.fatha, "حَسَدَ", 113, 5, word: 5, "ḥasada"),
            .init(.kasra, "حِسَابٗا", 78, 27, word: 5, "ḥisāban"),
            .init(.damma, "حُسۡنٗا", 2, 83, word: 18, "ḥusnan"),
            .init(.sukoon, "نَحۡنُ", 50, 43, word: 2, "naḥnu"),
            .init(.shaddah, "شُحَّ", 59, 9, word: 27, "shuḥḥa"),
            .init(.longAa, "حَاسِدٍ", 113, 5, word: 3, "ḥāsidin"),
        ],
        "خ": [
            .init(.fatha, "خَلَقَ", 96, 1, word: 5, "khalaqa"),
            .init(.kasra, "خِفۡتُمۡ", 2, 229, word: 24, "khiftum"),
            .init(.damma, "خُسۡرٍ", 103, 2, word: 4, "khusrin"),
            .init(.sukoon, "يَخۡرُجُ", 86, 7, word: 1, "yakhruju"),
            .init(.shaddah, "سَخَّرَ", 16, 14, word: 3, "sakhkhara"),
            .init(.longAa, "خَافَ", 79, 40, word: 3, "khāfa"),
        ],
        "د": [
            .init(.fatha, "دَخَلَ", 71, 28, word: 6, "dakhala"),
            .init(.kasra, "دِهَاقٗا", 78, 34, word: 2, "dihāqan"),
            .init(.damma, "دُكَّتِ", 89, 21, word: 3, "dukkati"),
            .init(.sukoon, "قَدۡ", 87, 14, word: 1, "qad"),
            .init(.shaddah, "أَشَدُّ", 79, 27, word: 2, "ashaddu"),
            .init(.longAa, "دَارُ", 40, 39, word: 10, "dāru"),
        ],
        "ذ": [
            .init(.fatha, "ذَهَبَ", 75, 33, word: 2, "dhahaba"),
            .init(.kasra, "ذِكۡرٞ", 81, 27, word: 4, "dhikrun"),
            .init(.damma, "ذُكِرَ", 6, 118, word: 3, "dhukira"),
            .init(.sukoon, "إِذۡ", 79, 16, word: 1, "idh"),
            .init(.shaddah, "كَذَّبَ", 92, 16, word: 2, "kadhdhaba"),
            .init(.longAa, "ذَاتَ", 111, 3, word: 3, "dhāta"),
        ],
        "ر": [
            .init(.fatha, "رَسُولٞ", 98, 2, word: 1, "rasūlun"),
            .init(.kasra, "رِحۡلَةَ", 106, 2, word: 2, "riḥlata"),
            .init(.damma, "رُسُلٞ", 3, 183, word: 18, "rusulun"),
            .init(.sukoon, "مَرۡيَمَ", 57, 27, word: 9, "maryama"),
            .init(.shaddah, "ٱلرَّحۡمَٰنِ", 1, 1, word: 3, "ar-raḥmāni"),
            .init(.longAa, "رَاضِيَةٗ", 89, 28, word: 4, "rāḍiyatan"),
        ],
        "ز": [
            .init(.fatha, "زَكَّىٰهَا", 91, 9, word: 4, "zakkāhā"),
            .init(.kasra, "زِدۡنِي", 20, 114, word: 16, "zidnī"),
            .init(.damma, "زُلۡزِلَتِ", 99, 1, word: 2, "zulzilati"),
            .init(.sukoon, "رِزۡقٗا", 2, 22, word: 16, "rizqan"),
            .init(.shaddah, "نَزَّلَ", 67, 9, word: 9, "nazzala"),
            .init(.longAa, "زَاغَ", 53, 17, word: 2, "zāgha"),
        ],
        "س": [
            .init(.fatha, "سَلَٰمٌ", 97, 5, word: 1, "salāmun"),
            .init(.kasra, "سِحۡرٞ", 54, 2, word: 6, "siḥrun"),
            .init(.damma, "سُئِلَتۡ", 81, 8, word: 3, "suʾilat"),
            .init(.sukoon, "يُسۡرٗا", 94, 6, word: 4, "yusran"),
            .init(.shaddah, "مَسَّهُ", 70, 20, word: 2, "massahu"),
            .init(.longAa, "سَاعَةٗ", 7, 34, word: 9, "sāʿatan"),
        ],
        "ش": [
            .init(.fatha, "شَهۡرٖ", 97, 3, word: 6, "shahrin"),
            .init(.kasra, "شِفَآءٞ", 16, 69, word: 17, "shifāʾun"),
            .init(.damma, "شُكۡرٗا", 34, 13, word: 15, "shukran"),
            .init(.sukoon, "نَشۡرَحۡ", 94, 1, word: 2, "nashraḥ"),
            .init(.shaddah, "ٱلشَّمۡسُ", 81, 1, word: 2, "ash-shamsu"),
            .init(.longAa, "شَاكِرٗا", 76, 3, word: 5, "shākiran"),
        ],
        "ص": [
            .init(.fatha, "صَدَقَ", 3, 95, word: 2, "ṣadaqa"),
            .init(.kasra, "صِرَٰطَ", 1, 7, word: 1, "ṣirāṭa"),
            .init(.damma, "صُحُفِ", 87, 19, word: 1, "ṣuḥufi"),
            .init(.sukoon, "نَصۡرُ", 110, 1, word: 3, "naṣru"),
            .init(.shaddah, "فُصِّلَتۡ", 11, 1, word: 6, "fuṣṣilat"),
            .init(.longAa, "صَادِقَ", 19, 54, word: 7, "ṣādiqa"),
        ],
        "ض": [
            .init(.fatha, "ضَرَبَ", 66, 10, word: 1, "ḍaraba"),
            .init(.kasra, "ضِعۡفٗا", 7, 38, word: 32, "ḍiʿfan"),
            .init(.damma, "ضُحٗى", 7, 98, word: 7, "ḍuḥan"),
            .init(.sukoon, "فَضۡلُ", 57, 21, word: 17, "faḍlu"),
            .init(.shaddah, "فَضَّلَ", 4, 32, word: 4, "faḍḍala"),
            .init(.longAa, "ضَاحِكَةٞ", 80, 39, word: 1, "ḍāḥikatun"),
        ],
        "ط": [
            .init(.fatha, "طَبَقٖ", 84, 19, word: 4, "ṭabaqin"),
            .init(.kasra, "طِفۡلٗا", 22, 5, word: 37, "ṭiflan"),
            .init(.damma, "طُوًى", 79, 16, word: 6, "ṭuwan"),
            .init(.sukoon, "بَطۡشَ", 85, 12, word: 2, "baṭsha"),
            .init(.shaddah, "عُطِّلَتۡ", 81, 4, word: 3, "ʿuṭṭilat"),
            .init(.longAa, "طَابَ", 4, 3, word: 9, "ṭāba"),
        ],
        "ظ": [
            .init(.fatha, "ظَلَمَ", 65, 1, word: 32, "ẓalama"),
            .init(.kasra, "ظِلَٰلٖ", 77, 41, word: 4, "ẓilālin"),
            .init(.damma, "ظُلُمَٰتٖ", 2, 17, word: 15, "ẓulumātin"),
            .init(.sukoon, "أَظۡلَمُ", 61, 7, word: 2, "aẓlamu"),
            .init(.shaddah, "ٱلظَّنَّ", 53, 23, word: 17, "aẓ-ẓanna"),
            .init(.longAa, "ظَالِمٞ", 18, 35, word: 4, "ẓālimun"),
        ],
        "ع": [
            .init(.fatha, "عَلَىٰ", 83, 14, word: 4, "ʿalā"),
            .init(.kasra, "عِلۡمٞ", 3, 66, word: 7, "ʿilmun"),
            .init(.damma, "عُسۡرٖ", 65, 7, word: 24, "ʿusrin"),
            .init(.sukoon, "نَعۡبُدُ", 1, 5, word: 2, "naʿbudu"),
            .init(.shaddah, "فَعَّالٞ", 85, 16, word: 1, "faʿʿālun"),
            .init(.longAa, "عَابِدٞ", 109, 4, word: 3, "ʿābidun"),
        ],
        "غ": [
            .init(.fatha, "غَفُورٞ", 57, 28, word: 20, "ghafūrun"),
            .init(.kasra, "غِلَاظٞ", 66, 6, word: 13, "ghilāẓun"),
            .init(.damma, "غُلَٰمٞ", 3, 40, word: 6, "ghulāmun"),
            .init(.sukoon, "يَغۡفِرُ", 3, 129, word: 8, "yaghfiru"),
            .init(.longAa, "غَاسِقٍ", 113, 3, word: 3, "ghāsiqin"),
        ],
        "ف": [
            .init(.fatha, "فَلَا", 87, 6, word: 2, "fa-lā"),
            .init(.kasra, "فِتۡنَةٞ", 64, 15, word: 4, "fitnatun"),
            .init(.damma, "فُتِحَتۡ", 21, 96, word: 3, "futiḥat"),
            .init(.sukoon, "نَفۡسٖ", 86, 4, word: 3, "nafsin"),
            .init(.shaddah, "صَفّٗا", 89, 22, word: 4, "ṣaffan"),
            .init(.longAa, "فَازَ", 3, 185, word: 17, "fāza"),
        ],
        "ق": [
            .init(.fatha, "قَدِيرٞ", 59, 6, word: 25, "qadīrun"),
            .init(.kasra, "قِبۡلَةٗ", 2, 144, word: 8, "qiblatan"),
            .init(.damma, "قُلۡ", 112, 1, word: 1, "qul"),
            .init(.sukoon, "ٱقۡرَأۡ", 96, 1, word: 1, "iqraʾ"),
            .init(.shaddah, "ٱلۡحَقُّ", 78, 39, word: 3, "al-ḥaqqu"),
            .init(.longAa, "قَالَ", 83, 13, word: 5, "qāla"),
        ],
        "ك": [
            .init(.fatha, "كَتَبَ", 58, 21, word: 1, "kataba"),
            .init(.kasra, "كِتَٰبٞ", 83, 9, word: 1, "kitābun"),
            .init(.damma, "كُتِبَ", 2, 183, word: 4, "kutiba"),
            .init(.sukoon, "أَكۡبَرُ", 68, 33, word: 5, "akbaru"),
            .init(.shaddah, "تَزَكَّىٰ", 79, 18, word: 6, "tazakkā"),
            .init(.longAa, "كَانَ", 110, 3, word: 6, "kāna"),
        ],
        "ل": [
            .init(.fatha, "لَهُمۡ", 84, 20, word: 2, "lahum"),
            .init(.kasra, "لِمَنۡ", 98, 8, word: 19, "li-man"),
            .init(.damma, "لُقۡمَٰنَ", 31, 12, word: 3, "luqmāna"),
            .init(.sukoon, "قُلۡ", 112, 1, word: 1, "qul"),
            .init(.shaddah, "إِلَّا", 103, 3, word: 1, "illā"),
            .init(.longAa, "لَا", 2, 2, word: 3, "lā"),
        ],
        "م": [
            .init(.fatha, "مَلِكِ", 114, 2, word: 1, "maliki"),
            .init(.kasra, "مِثۡلَ", 2, 113, word: 21, "mithla"),
            .init(.damma, "مُلۡكُ", 85, 9, word: 3, "mulku"),
            .init(.sukoon, "أَلَمۡ", 105, 1, word: 1, "a-lam"),
            .init(.shaddah, "ثُمَّ", 102, 4, word: 1, "thumma"),
            .init(.longAa, "مَالٗا", 104, 2, word: 3, "mālan"),
        ],
        "ن": [
            .init(.fatha, "نَعۡبُدُ", 1, 5, word: 2, "naʿbudu"),
            .init(.kasra, "نِعۡمَةَ", 2, 211, word: 11, "niʿmata"),
            .init(.damma, "نُزُلٗا", 3, 198, word: 13, "nuzulan"),
            .init(.sukoon, "مِنۡهُ", 78, 37, word: 9, "minhu"),
            .init(.shaddah, "إِنَّ", 108, 3, word: 1, "inna"),
            .init(.longAa, "نَارٗا", 111, 3, word: 2, "nāran"),
        ],
        "ه": [
            .init(.fatha, "هَلۡ", 88, 1, word: 1, "hal"),
            .init(.kasra, "هِيَ", 97, 5, word: 2, "hiya"),
            .init(.damma, "هُوَ", 112, 1, word: 2, "huwa"),
            .init(.sukoon, "أَهۡلِ", 98, 1, word: 6, "ahli"),
            .init(.shaddah, "وَهَّاجٗا", 78, 13, word: 3, "wahhājan"),
            .init(.longAa, "هَاوِيَةٞ", 101, 9, word: 2, "hāwiyatun"),
        ],
        "و": [
            .init(.fatha, "وَلَا", 1, 7, word: 8, "wa-lā"),
            .init(.kasra, "وِزۡرَكَ", 94, 2, word: 3, "wizraka"),
            .init(.damma, "وُجُوهٞ", 80, 38, word: 1, "wujūhun"),
            .init(.sukoon, "يَوۡمَ", 78, 17, word: 2, "yawma"),
            .init(.shaddah, "قُوَّةٖ", 86, 10, word: 4, "quwwatin"),
            .init(.longAa, "وَاقِعٖ", 70, 1, word: 4, "wāqiʿin"),
        ],
        "ي": [
            .init(.fatha, "يَوۡمَ", 78, 17, word: 2, "yawma"),
            .init(.kasra, "مَعَٰيِشَ", 7, 10, word: 8, "maʿāyisha"),
            .init(.damma, "يُسۡرٗا", 94, 6, word: 4, "yusran"),
            .init(.sukoon, "خَيۡرٞ", 97, 3, word: 3, "khayrun"),
            .init(.shaddah, "إِيَّاكَ", 1, 5, word: 1, "iyyāka"),
            .init(.longAa, "ٱلدُّنۡيَا", 87, 16, word: 4, "ad-dunyā"),
        ],
    ]
}

/// HEAR IT RECITED, on a letter's page: the letter with each mark, in a word of the Quran, from a reciter.
struct LetterRecitedSection: View {
    let letter: String
    let name: String
    let words: [LetterRecitedWord]
    let hideEnglish: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Section {
            SummaryTileGrid(columns: typeSize.isAccessibilitySize ? 2 : 3, spacing: 8, rightToLeft: true) {
                ForEach(words) { word in
                    LetterRecitedTile(word: word, glyphs: LetterRecitedWord.glyphs(for: letter), all: words, hideEnglish: hideEnglish)
                }
            }
            .padding(.vertical, 4)
        } header: {
            Text("HEAR IT RECITED")
        } footer: {
            Text("\(name.shownMarks) with each mark, in words of the Quran read by a reciter. Tap a word to hear it. The first time needs the internet.")
        }
    }
}

private struct LetterRecitedTile: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var clips = WordClipPlayer.shared

    let word: LetterRecitedWord
    let glyphs: Set<Character>
    /// The page's other words, fetched with the first one tapped so the rest play at once.
    let all: [LetterRecitedWord]
    let hideEnglish: Bool

    private var isPlaying: Bool { clips.isPlaying(surah: word.surah, ayah: word.ayah, position: word.word) }

    private var painted: AttributedString {
        var text = AttributedString(word.text)
        guard let index = word.letterIndex(of: glyphs) else { return text }
        // The letter with its marks: scalar offsets, since a mark can share a character with its letter.
        let clusters = LetterRecitedWord.clusters(word.text)
        let start = clusters[..<index].reduce(0) { $0 + 1 + $1.marks.unicodeScalars.count }
        let length = 1 + clusters[index].marks.unicodeScalars.count
        let scalars = text.unicodeScalars
        guard let from = scalars.index(scalars.startIndex, offsetBy: start, limitedBy: scalars.endIndex),
              let to = scalars.index(from, offsetBy: length, limitedBy: scalars.endIndex) else { return text }
        text[from..<to].foregroundColor = appearance.accent
        return text
    }

    var body: some View {
        let reference = "\(word.surah):\(word.ayah)".localizedDigits
        Button(action: play) {
            VStack(spacing: 4) {
                HStack(spacing: 4) {
                    Text(word.mark.title)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Image(systemName: isPlaying ? "stop.fill" : "speaker.wave.2.fill")
                        .imageScale(.small)
                        .foregroundStyle(appearance.accent)
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

                // The mushaf's own face, as every quoted ayah on the page.
                Text(painted)
                    .font(Font.arabic(Settings.hafsUthmaniFontName, size: 27, relativeTo: .title2))
                    .arabicFontDesign(custom: true)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)

                if !hideEnglish {
                    Text(marked: word.reading)
                        .font(.footnote)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .leftToRightContent(true)
                }

                Text(reference)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 6)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(appearance.accent.opacity(isPlaying ? 0.22 : 0.08))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(String(localized: "\(word.mark.title): \(word.reading), Quran \(reference)"))
        .accessibilityHint(isPlaying ? "" : String(localized: "Plays the reciter"))
    }

    private func play() {
        Settings.shared.hapticFeedback()
        ArabicSpeech.shared.stop()
        if isPlaying {
            clips.stop()
            return
        }
        let text = word.text
        clips.playWord(surah: word.surah, ayah: word.ayah, position: word.word) {
            ArabicSpeech.shared.speak(text)
        }
        PlaybackAudioCache.shared.prefetch(all.compactMap {
            WordClipPlayer.clipURL(surah: $0.surah, ayah: $0.ayah, position: $0.word)
        })
    }
}
#endif
