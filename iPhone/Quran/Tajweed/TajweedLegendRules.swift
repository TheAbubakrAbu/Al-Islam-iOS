#if os(iOS)
import SwiftUI

// Every tajweed rule the Legend explains, one entry each, under the headings a teacher uses: the noon,
// the meem, the laam of al-, the silent letters, the letters that merge, qalqalah, heavy and light, and
// the madds by what makes them longer (Abu, 2026-12-21: "show all tajweed rules like mad leen madd badal
// idgham shafawi and whatnot I want everything divide into nuun and meem i want everything").
//
// The Legend listed its seventeen COLORS before, and several rules share one: the green of a hum stands
// for five of them, the grey for nine. The colors stay what the engine paints (`TajweedLegendCategory`);
// an entry here only names the color it wears, or none, since a clear noon or a light raa is colored by
// nothing. The full page is this list, a tile each under its groups (Abu, 2026-12-23: "bring back grid mode
// divided into all the new groups"). The first page is the shorter `LegendKey` list at the foot of the
// file: what each color marks, on one screen (Abu, 2026-12-22: "I liked that short compact look we had
// before where we didn't need to scroll"). `LegendRuleTests` holds every example to its words, every
// color to an entry and every colored rule to one tile.

/// The kind of a rule that a word is, for a card asked for from that word (`LegendRuleCard.focus`).
struct LegendRuleFocus: Hashable {
    /// A `TajweedRuleKind.id` of the rule.
    let kind: String
    /// The kind is known by a name of its own (Madd al-Farq), so the card is named for it and says which rule
    /// it is a kind of. False for a case of the rule (a raa heavy by its own vowel): the card keeps the rule's
    /// names and puts the case first.
    var takesNames = false
}

struct LegendRule: Identifiable {
    let id: String
    /// Romanized, as the rest of the app names rules.
    let name: String
    let arabic: String
    /// The name in plain English, a few words.
    let meaning: String
    /// The letters it is about, for a tile that has no word of its own.
    let sample: String
    /// The color it wears in the mushaf; nil for a rule nothing colors.
    var color: TajweedLegendCategory? = nil
    /// How long it is held.
    var length: QiraatMaddLength? = nil
    /// What to do, in a sentence or two.
    let gist: String
    /// What to look for on the page.
    var tip: String? = nil
    var letters: (caption: String, letters: [String])? = nil
    /// The color those letters wear on the page; nil where nothing colors them.
    var lettersWear: TajweedLegendCategory? = nil
    /// What each color says, where its examples wear two.
    var parts: [LegendPart] = []
    /// `LetterFamily` ids: the letter groups behind the rule, each opening to its phrase.
    var families: [String] = []
    /// Its examples, where the rule is one thing.
    var examples: [TajweedPhraseExample] = []
    /// Its kinds, each with its own examples, where it is several.
    var kinds: [TajweedRuleKind] = []
    /// The example its tile and its card lead with, where that is not its first: one of the above.
    var hero: TajweedPhraseExample? = nil

    /// Its name as a sentence says it: the two necessary madds and the hukmi one are listed under "Madd", so
    /// their short names leave the word out.
    var fullName: String { ["laazimKalimi", "laazimHarfi", "munfasilHukmi"].contains(id) ? "Madd " + name : name }

    var allExamples: [TajweedPhraseExample] { examples + kinds.flatMap(\.examples) }
    var lead: TajweedPhraseExample? { hero ?? allExamples.first }
    /// It is several things and no one word stands for them all, so its card shows a word of each.
    var showsKinds: Bool { examples.isEmpty && hero == nil && !kinds.isEmpty }

    /// The longer note on its color, on the one rule that stands for the color.
    var note: String? {
        guard let color, Self.standsFor[color] == id else { return nil }
        return color.longDescription
    }

    static let standsFor: [TajweedLegendCategory: String] = [
        .lamShamsiyah: "laamShamsiyyah", .droppedLetter: "harfZaaid", .hamzatWaslSilent: "hamzatWasl",
        .idghamBilaGhunnah: "idghaamBilaaGhunnah", .idghamGhunnah: "idghaamShafawi", .generalGhunnah: "noonMushaddadah",
        .ikhfaaLight: "ikhfaaLight", .ikhfaaHeavy: "ikhfaaHeavy", .iqlaab: "iqlaab",
        .qalqalah: "qalqalahSughra", .tafkhim: "heavyLetters",
        .maddNatural: "maddTabee", .maddNaturalMiniature: "maddSmall", .maddSukoon: "aarid",
        .maddSeparated: "munfasil", .maddConnected: "muttasil", .maddNecessary: "laazimKalimi",
    ]

    /// The other rules in the same color, by name: hiding or recoloring one does it to them all.
    var sharesColorWith: [String] {
        guard let color else { return [] }
        return LegendRuleSection.hafs.flatMap(\.rules).filter { $0.color == color && $0.id != id }.map(\.name)
    }
}

/// One color of a rule's examples and what it is on: "The heavy letter".
struct LegendPart: Identifiable {
    let color: TajweedLegendCategory
    let text: String
    var id: String { color.rawValue }
}

struct LegendRuleSection: Identifiable {
    let id: String
    let title: String
    let caption: String
    let rules: [LegendRule]

    static func rule(_ id: String) -> LegendRule? {
        hafs.lazy.flatMap(\.rules).first { $0.id == id }
    }

    /// The group a rule stands in.
    static func section(of ruleID: String) -> LegendRuleSection? {
        hafs.first { $0.rules.contains { $0.id == ruleID } }
    }

    static let hafs: [LegendRuleSection] = [
        noon, meem, laam, silent, merging, qalqalah, weight, maddTwo, maddHamzah, maddSukoon
    ]

    // MARK: The noon

    private static let afterNoon = String(localized: "After a noon sakin or a tanween")

    private static let noon = LegendRuleSection(
        id: "noon",
        title: String(localized: "Noon Sakin and Tanween"),
        caption: String(localized: "A noon with no vowel, or the noon sound that ends a tanween. The letter after it decides how it is read."),
        rules: [
            LegendRule(
                id: "idhaarHalqi", name: "Iẓhār Ḥalqī", arabic: "إِظهَارٌ حَلقِيّ",
                meaning: String(localized: "Read clearly"), sample: "نۡ ع",
                gist: String(localized: "Before a throat letter the noon is read plainly, with no held hum."),
                tip: String(localized: "The noon has its sukoon printed on it, and a tanween has its two marks stacked one over the other."),
                letters: (afterNoon, ["ء", "ه", "ع", "ح", "غ", "خ"]), families: ["idhaar"],
                examples: [TajweedPhraseExample(1, 7, 2, paints: [], TajweedExampleType.oneWord),
                           TajweedPhraseExample(106, 4, 5, 6, paints: [], TajweedExampleType.twoWords),
                           TajweedPhraseExample(97, 5, 0, 1, paints: [], TajweedExampleType.tanween)]
            ),
            LegendRule(
                id: "idhaarMutlaq", name: "Iẓhār Muṭlaq", arabic: "إِظهَارٌ مُطلَق",
                meaning: String(localized: "Read clearly in one word"), sample: "نۡ و",
                gist: String(localized: "The noon comes before a waw or a yaa inside one word, so it is read clearly and never merged. Only four words in the Quran do this."),
                tip: String(localized: "Between two words the same letters merge: مَن يَقُولُ. Inside one word a merge would hide what the word is, so ٱلدُّنۡيَا stays ad-dunyaa. Hafs also reads the noon clearly at the end of the opening letters of 36:1 (يسٓ) and 68:1 (نٓ), though a waw follows."),
                examples: [TajweedPhraseExample(2, 86, 4, paints: []), TajweedPhraseExample(61, 4, 9, paints: []),
                           TajweedPhraseExample(6, 99, 22, paints: []), TajweedPhraseExample(13, 4, 9, paints: [])]
            ),
            LegendRule(
                id: "idghaamGhunnah", name: "Idghām bi-Ghunnah", arabic: "إِدغَامٌ بِغُنَّة",
                meaning: String(localized: "Merged with a hum"), sample: "ن يّ", color: .generalGhunnah, length: .init(2),
                gist: String(localized: "Before a letter of يَنۡمُو the noon merges into it, with a hum of two counts. The noon turns grey, and the hum is colored on the letter it merges into."),
                tip: String(localized: "The noon has no mark on it at all. Before م and ن the next letter also has a shaddah."),
                letters: (afterNoon, ["ي", "ن", "م", "و"]), lettersWear: .generalGhunnah,
                parts: [LegendPart(color: .idghamBilaGhunnah, text: String(localized: "The noon, not read")),
                        LegendPart(color: .generalGhunnah, text: String(localized: "The hum"))],
                families: ["idghamGhunnah"],
                kinds: kinds(.idghamGhunnah, "kaamil", "naaqis"),
                hero: example(.idghamGhunnah, "naaqis", at: 0)
            ),
            LegendRule(
                id: "idghaamBilaaGhunnah", name: "Idghām Bilā Ghunnah", arabic: "إِدغَامٌ بِلَا غُنَّة",
                meaning: String(localized: "Merged with no hum"), sample: "ن لّ", color: .idghamBilaGhunnah,
                gist: detail(.idghamBilaGhunnah, "bilaGhunnah"),
                letters: (afterNoon, ["ل", "ر"]), families: ["idghamBilaGhunnah"],
                examples: examples(.idghamBilaGhunnah, "bilaGhunnah")
            ),
            LegendRule(
                id: "iqlaab", name: "Iqlāb", arabic: "إِقلَاب",
                meaning: String(localized: "Turned into a meem"), sample: "نۢ ب", color: .iqlaab, length: .init(2),
                gist: detail(.iqlaab, "iqlaab"),
                letters: (afterNoon, ["ب"]), families: ["iqlaab"], examples: examples(.iqlaab, "iqlaab")
            ),
            LegendRule(
                id: "ikhfaaLight", name: String(localized: "Ikhfaa, Light"), arabic: "إِخفَاءٌ مُرَقَّق",
                meaning: String(localized: "Hidden, with a light hum"), sample: "ن ت", color: .ikhfaaLight, length: .init(2),
                gist: detail(.ikhfaaLight, "haqeeqi"),
                letters: (afterNoon, ["ت", "ث", "ج", "د", "ذ", "ز", "س", "ش", "ف", "ك"]), families: ["ikhfaa"],
                examples: examples(.ikhfaaLight, "haqeeqi"), hero: example(.ikhfaaLight, "haqeeqi", at: 1)
            ),
            LegendRule(
                id: "ikhfaaHeavy", name: String(localized: "Ikhfaa, Heavy"), arabic: "إِخفَاءٌ مُفَخَّم",
                meaning: String(localized: "Hidden, with a heavy hum"), sample: "ن ق", color: .ikhfaaHeavy, length: .init(2),
                gist: detail(.ikhfaaHeavy, "haqeeqi"),
                // The letter that makes it heavy keeps the blue it has in the mushaf (Abu, 2026-12-23: "help make it
                // clearer by making the heavy letter colored too").
                letters: (afterNoon, ["ص", "ض", "ط", "ظ", "ق"]), lettersWear: .tafkhim,
                parts: [LegendPart(color: .ikhfaaHeavy, text: String(localized: "The noon, hidden")),
                        LegendPart(color: .tafkhim, text: String(localized: "The heavy letter"))],
                families: ["ikhfaa"],
                examples: examples(.ikhfaaHeavy, "haqeeqi"), hero: example(.ikhfaaHeavy, "haqeeqi", at: 1)
            ),
            LegendRule(
                id: "noonMushaddadah", name: "Nūn Mushaddadah", arabic: "نُونٌ مُشَدَّدَة",
                meaning: String(localized: "A noon with a shaddah"), sample: "نّ", color: .generalGhunnah, length: .init(2),
                gist: detail(.generalGhunnah, "noon"), families: ["ghunnah"], examples: examples(.generalGhunnah, "noon")
            ),
        ])

    // MARK: The meem

    private static let meem = LegendRuleSection(
        id: "meem",
        title: String(localized: "Meem Sakin"),
        caption: String(localized: "A meem with no vowel. The letter after it decides."),
        rules: [
            LegendRule(
                id: "idhaarShafawi", name: "Iẓhār Shafawī", arabic: "إِظهَارٌ شَفَوِيّ",
                meaning: String(localized: "Read clearly"), sample: "مۡ",
                gist: String(localized: "Before every letter but م and ب the meem is read plainly: the lips close and open, with no held hum. Close them fully before و and ف, where it is easy to hide it."),
                tip: String(localized: "The meem has its sukoon printed on it."),
                families: ["idhaarShafawi"],
                examples: [TajweedPhraseExample(105, 1, 0, 1, paints: []),
                           TajweedPhraseExample(109, 6, 0, 1, paints: []),
                           TajweedPhraseExample(2, 25, 31, 32, paints: [], String(localized: "Before a faa")),
                           TajweedPhraseExample(1, 7, 6, 7, paints: [], String(localized: "Before a waaw"))]
            ),
            LegendRule(
                id: "ikhfaaShafawi", name: "Ikhfāʾ Shafawī", arabic: "إِخفَاءٌ شَفَوِيّ",
                meaning: String(localized: "Hidden at the lips"), sample: "م ب", color: .iqlaab, length: .init(2),
                gist: detail(.iqlaab, "shafawi"),
                letters: (String(localized: "After a meem sakin"), ["ب"]), families: ["ikhfaaShafawi"],
                examples: examples(.iqlaab, "shafawi"), hero: example(.iqlaab, "shafawi", at: 1)
            ),
            LegendRule(
                id: "idghaamShafawi", name: "Idghām Shafawī", arabic: "إِدغَامٌ شَفَوِيّ",
                meaning: String(localized: "Merged into a meem"), sample: "م مّ", color: .idghamGhunnah, length: .init(2),
                gist: detail(.idghamGhunnah, "shafawi"),
                letters: (String(localized: "After a meem sakin"), ["م"]), lettersWear: .idghamGhunnah, families: ["idghamShafawi"],
                examples: examples(.idghamGhunnah, "shafawi")
            ),
            LegendRule(
                id: "meemMushaddadah", name: "Mīm Mushaddadah", arabic: "مِيمٌ مُشَدَّدَة",
                meaning: String(localized: "A meem with a shaddah"), sample: "مّ", color: .generalGhunnah, length: .init(2),
                gist: detail(.generalGhunnah, "meem"), families: ["ghunnah"], examples: examples(.generalGhunnah, "meem")
            ),
        ])

    // MARK: The laam of al-

    private static let laam = LegendRuleSection(
        id: "laam",
        title: String(localized: "The Laam of Al-"),
        caption: String(localized: "The marks tell the two apart, so there is no list to learn."),
        rules: [
            LegendRule(
                id: "laamShamsiyyah", name: "Lām Shamsiyyah", arabic: "اللَّامُ الشَّمسِيَّة",
                meaning: String(localized: "Sun letter: laam not read"), sample: "ٱلشّ", color: .lamShamsiyah,
                gist: detail(.lamShamsiyah, "shamsiyyah"),
                tip: String(localized: "The laam has no mark on it at all, and the letter after it has a shaddah."),
                letters: (String(localized: "The sun letters"), ["ت", "ث", "د", "ذ", "ر", "ز", "س", "ش", "ص", "ض", "ط", "ظ", "ل", "ن"]),
                families: ["sunLetters"], examples: examples(.lamShamsiyah, "shamsiyyah")
            ),
            LegendRule(
                id: "laamQamariyyah", name: "Lām Qamariyyah", arabic: "اللَّامُ القَمَرِيَّة",
                meaning: String(localized: "Moon letter: laam read"), sample: "ٱلۡق",
                gist: String(localized: "Before a moon letter the laam is read clearly: ٱلۡقَمَرُ is al-qamar."),
                tip: String(localized: "The laam has a sukoon on it, and the letter after it has no shaddah."),
                letters: (String(localized: "The moon letters"), ["ء", "ب", "ج", "ح", "خ", "ع", "غ", "ف", "ق", "ك", "م", "ه", "و", "ي"]),
                families: ["moonLetters"], examples: examples(.lamShamsiyah, "qamariyyah")
            ),
        ])

    // MARK: Silent letters

    private static let silent = LegendRuleSection(
        id: "silent",
        title: String(localized: "Silent Letters"),
        caption: String(localized: "Written in the mushaf and not read, always or only while you read on."),
        rules: [
            LegendRule(
                id: "hamzatWasl", name: "Hamzat al-Waṣl", arabic: "هَمزَةُ الوَصل",
                meaning: String(localized: "The connecting alif"), sample: "ٱ", color: .hamzatWaslSilent,
                gist: detail(.hamzatWaslSilent, "wasl"),
                tip: String(localized: "A small saad sits on the alif: ٱ."),
                examples: examples(.hamzatWaslSilent, "wasl")
            ),
            LegendRule(
                id: "harfZaaid", name: "Ḥarf Zāʾid", arabic: "حَرفٌ زَائِد",
                meaning: String(localized: "Added letter, never read"), sample: "واْ", color: .droppedLetter,
                gist: String(localized: "A letter added in the writing alone. It is not read when you read on, and not when you stop."),
                tip: String(localized: "A small round circle over a letter means it is added. A sukoon looks different: the open head of a small ح."),
                kinds: [
                    kind(.droppedLetter, "pluralAlif"),
                    TajweedRuleKind(id: "alif", name: String(localized: "Alif Inside a Word"), arabic: "",
                                    detail: String(localized: "The word مِاْئَةَ is mi'ah, a hundred. لَأَاْذۡبَحَنَّهُۥٓ is la-adhbahannahu, \"I will surely slaughter it\": read the alif by mistake and the word would say the opposite."),
                                    examples: [TajweedPhraseExample(2, 259, 18, paints: [.droppedLetter]),
                                               TajweedPhraseExample(27, 21, 4, paints: [.droppedLetter])]),
                    TajweedRuleKind(id: "waaw", name: String(localized: "Waaw"), arabic: "",
                                    detail: String(localized: "The waaw of أُوْلَٰٓئِكَ is never read: ulaa'ika, with a short u."),
                                    examples: [TajweedPhraseExample(2, 5, 0, paints: [.droppedLetter])]),
                    TajweedRuleKind(id: "yaa", name: String(localized: "Yaa"), arabic: "",
                                    detail: String(localized: "In 51:47, بِأَيۡيْدٖ is written with two yaas and read with one: bi-aydin, \"with strength\". Scholars of the script say the second yaa sets the word apart from أَيۡدِي, \"hands\". In 6:34, نَّبَإِيْ ends on an added yaa too."),
                                    examples: [TajweedPhraseExample(51, 47, 1, 2, paints: [.droppedLetter]),
                                               TajweedPhraseExample(6, 34, 19, 20, paints: [.droppedLetter])]),
                ]
            ),
            LegendRule(
                id: "sevenAlifs", name: String(localized: "The Seven Alifs"), arabic: "الأَلِفَاتُ السَّبع",
                meaning: String(localized: "Read only at a stop"), sample: "نَا۠", color: .droppedLetter,
                gist: String(localized: "Seven words end in an alif that is not read when you read on, and is read as a long aa when you stop on the word. The first is أَنَا۠, \"I\", wherever it comes."),
                tip: String(localized: "A small upright oval over the alif marks them. سَلَٰسِلَاْ has the round circle instead, since you may also stop on its laam."),
                // Which are gray and which are not, and why (Abu, 2026-12-29: "The seven alifs some are grayed in
                // the example some arent"): the color follows what is read where the word stands.
                kinds: [
                    TajweedRuleKind(id: "inside", name: String(localized: "Inside an Āyah: Gray"), arabic: "",
                                    detail: String(localized: "You read on from these words, so the alif is not said, and it is gray. Stop on one of them and it is said."),
                                    examples: [TajweedPhraseExample(109, 4, 1, paints: [.droppedLetter]),
                                               TajweedPhraseExample(18, 38, 0, paints: [.droppedLetter]),
                                               TajweedPhraseExample(76, 4, 3, paints: [.droppedLetter])]),
                    TajweedRuleKind(id: "ayahEnd", name: String(localized: "At the End of an Āyah: Not Gray"), arabic: "",
                                    detail: String(localized: "These four words end their āyah, where you stop, so the alif is said, and it keeps its own color. Join one to the next āyah and it is not said."),
                                    examples: [TajweedPhraseExample(33, 10, 15, paints: []), TajweedPhraseExample(33, 66, 10, paints: []),
                                               TajweedPhraseExample(33, 67, 7, paints: []), TajweedPhraseExample(76, 15, 7, paints: [])]),
                ],
                hero: TajweedPhraseExample(109, 4, 1, paints: [.droppedLetter])
            ),
            LegendRule(
                id: "tanweenAlif", name: String(localized: "Alif of the Tanween"), arabic: "أَلِفُ تَنوِينِ الفَتح",
                meaning: String(localized: "Silent while you read on"), sample: "رٗا", color: .droppedLetter,
                gist: detail(.droppedLetter, "tanweenAlif"), examples: examples(.droppedLetter, "tanweenAlif")
            ),
            LegendRule(
                id: "alifSeat", name: String(localized: "Seat of the Small Alif"), arabic: "كُرسِيُّ الأَلِفِ الخَنجَرِيَّة",
                meaning: String(localized: "Only carries the small alif"), sample: "وٰ", color: .droppedLetter,
                gist: String(localized: "This letter only carries the small alif above it and is not read itself: read the small alif, a long aa."),
                examples: [TajweedPhraseExample(2, 3, 4, paints: [.droppedLetter], String(localized: "On a waaw")),
                           TajweedPhraseExample(2, 43, 3, paints: [.droppedLetter], String(localized: "On a waaw")),
                           // Over a yaa the mushaf's color takes the letter and the small alif together.
                           TajweedPhraseExample(93, 1, 0, paints: [.maddNaturalMiniature], String(localized: "On a yaa, colored as the madd"))]
            ),
            LegendRule(
                id: "longVowelDropped", name: String(localized: "Long Vowel Dropped"), arabic: "التِقَاءُ السَّاكِنَين",
                meaning: String(localized: "Before a connecting alif"), sample: "ي ٱ", color: .droppedLetter,
                gist: String(localized: "The next word starts with a connecting alif, so reading on, this long vowel is dropped and the word runs straight into the next one. Stop on this word and it is read."),
                examples: [TajweedPhraseExample(2, 11, 5, 6, paints: [.droppedLetter], String(localized: "A yaa")),
                           TajweedPhraseExample(101, 2, 0, 1, paints: [.droppedLetter], String(localized: "An alif")),
                           TajweedPhraseExample(2, 43, 0, 1, paints: [.droppedLetter], String(localized: "A waaw"))]
            ),
        ])

    // MARK: Letters that merge

    private static let merging = LegendRuleSection(
        id: "merging",
        title: String(localized: "Two Letters Merged"),
        caption: String(localized: "A letter with no vowel runs into the one after it. The merged letter has no mark, and the one after it has a shaddah."),
        rules: [
            LegendRule(
                id: "mutamaathilayn", name: "Mutamāthilayn", arabic: "إِدغَامُ مُتَمَاثِلَين",
                meaning: String(localized: "The same letter twice"), sample: "ت تّ", color: .droppedLetter,
                gist: String(localized: "The same letter twice. The first has no vowel, so it is not read on its own: the second is read with a shaddah."),
                examples: [TajweedPhraseExample(2, 16, 6, 7, paints: [.droppedLetter], TajweedExampleType.twoWords),
                           TajweedPhraseExample(2, 60, 6, 7, paints: [.droppedLetter], TajweedExampleType.twoWords),
                           TajweedPhraseExample(4, 78, 2, paints: [.droppedLetter], TajweedExampleType.oneWord)]
            ),
            LegendRule(
                id: "mutajaanisayn", name: "Mutajānisayn", arabic: "إِدغَامُ مُتَجَانِسَين",
                meaning: String(localized: "Two letters of one place"), sample: "د تّ", color: .droppedLetter,
                gist: String(localized: "Two letters from the same place in the mouth. The first is not read: the second is read with a shaddah."),
                examples: [TajweedPhraseExample(2, 256, 4, 5, paints: [.droppedLetter], TajweedExampleType.twoWords),
                           TajweedPhraseExample(43, 39, 3, 4, paints: [.droppedLetter], TajweedExampleType.twoWords),
                           TajweedPhraseExample(109, 4, 4, paints: [.droppedLetter], TajweedExampleType.oneWord)]
            ),
            LegendRule(
                id: "mutaqaaribayn", name: "Mutaqāribayn", arabic: "إِدغَامُ مُتَقَارِبَين",
                meaning: String(localized: "Two letters of close places"), sample: "ل رّ", color: .droppedLetter,
                gist: String(localized: "Two letters from places close together in the mouth. The first is not read: the second is read with a shaddah."),
                examples: [TajweedPhraseExample(17, 24, 6, 7, paints: [.droppedLetter], TajweedExampleType.twoWords),
                           TajweedPhraseExample(4, 158, 0, 1, paints: [.droppedLetter], TajweedExampleType.twoWords),
                           TajweedPhraseExample(77, 20, 1, paints: [.droppedLetter], TajweedExampleType.oneWord)]
            ),
            LegendRule(
                id: "idghaamNaaqis", name: "Idghām Nāqiṣ", arabic: "إِدغَامٌ نَاقِص",
                meaning: String(localized: "An incomplete merge"), sample: "طت",
                gist: String(localized: "The heavy letter ط merges into the ت after it but keeps its heaviness: clamp the tongue for ط, then release a ت."),
                tip: String(localized: "Why it is not grey: grey is for a letter that is not read at all, and this ط is half read, its heaviness is still heard. The printed tajweed mushaf leaves it black too. Its sign is in the marks: the ط has no sukoon, and the ت after it has no shaddah, so the merge is not complete."),
                examples: [TajweedPhraseExample(5, 28, 1, paints: []),
                           TajweedPhraseExample(27, 22, 4, paints: []),
                           TajweedPhraseExample(12, 80, 20, paints: [])]
            ),
        ])

    // MARK: Qalqalah

    private static let qalqalahLetters = (caption: String(localized: "The letters that bounce"), letters: ["ق", "ط", "ب", "ج", "د"])

    private static let qalqalah = LegendRuleSection(
        id: "qalqalah",
        title: "Qalqalah",
        caption: String(localized: "The five letters of قُطۡبُ جَدٍّ bounce when they have no vowel, in three strengths."),
        rules: [
            LegendRule(
                id: "qalqalahSughra", name: "Qalqalah Ṣughrā", arabic: "قَلقَلَةٌ صُغرَى",
                meaning: String(localized: "The lightest bounce"), sample: "دۡ", color: .qalqalah,
                gist: detail(.qalqalah, "sughra"), letters: qalqalahLetters, lettersWear: .qalqalah, families: ["qalqalah"],
                examples: examples(.qalqalah, "sughra")
            ),
            LegendRule(
                id: "qalqalahKubra", name: "Qalqalah Kubrā", arabic: "قَلقَلَةٌ كُبرَى",
                meaning: String(localized: "Stronger, at a stop"), sample: "قِ", color: .qalqalah,
                gist: String(localized: "You stop on the letter, so its vowel is dropped and it bounces more strongly than inside a word."),
                tip: String(localized: "The color shows it at the end of an ayah, where everyone stops. Stop on any other word that ends in one of the five and it bounces the same."),
                letters: qalqalahLetters, lettersWear: .qalqalah, families: ["qalqalah"],
                examples: examples(.qalqalah, "kubra")
            ),
            LegendRule(
                id: "qalqalahAkbar", name: "Qalqalah Akbar", arabic: "قَلقَلَةٌ أَكبَر",
                meaning: String(localized: "Strongest, with a shaddah"), sample: "بَّ", color: .qalqalah,
                gist: String(localized: "You stop on one of the five letters and it has a shaddah: the strongest bounce there is. Press on the doubled letter, then let it bounce."),
                tip: String(localized: "Some teachers name only two strengths and count this one with Qalqalah Kubra. How it is read is the same."),
                letters: qalqalahLetters, lettersWear: .qalqalah, families: ["qalqalah"],
                examples: [TajweedPhraseExample(111, 1, 4, paints: [.qalqalah], String(localized: "At the end of an ayah")),
                           // The only ayah that ends on one. Anywhere else it takes a stop inside the ayah.
                           TajweedPhraseExample(103, 3, 6, paints: [], String(localized: "Only if you stop on it"))]
            ),
        ])

    // MARK: Heavy and light

    private static let weight = LegendRuleSection(
        id: "weight",
        title: String(localized: "Heavy and Light"),
        caption: String(localized: "Heavy fills the mouth, with the back of the tongue raised. Only what is heavy is colored."),
        rules: [
            LegendRule(
                id: "heavyLetters", name: String(localized: "Always Heavy"), arabic: "حُرُوفُ الِاستِعلَاء",
                meaning: String(localized: "The seven raised letters"), sample: "ص", color: .tafkhim,
                gist: detail(.tafkhim, "always"),
                tip: String(localized: "A kasra makes them lighter, never light. ص ض ط ظ stay clearly heavy under it."),
                letters: (String(localized: "Always heavy"), ["خ", "ص", "ض", "غ", "ط", "ق", "ظ"]), lettersWear: .tafkhim, families: ["heavy"],
                examples: examples(.tafkhim, "always")
            ),
            LegendRule(
                id: "raaHeavy", name: String(localized: "Heavy Raa"), arabic: "الرَّاءُ المُفَخَّمَة",
                meaning: String(localized: "With a fatha or a damma"), sample: "رَ", color: .tafkhim,
                gist: String(localized: "A raa with a fatha or a damma is heavy. A raa with a sukoon takes its weight from the vowel before it."),
                kinds: [
                    TajweedRuleKind(id: "vowel", name: String(localized: "Its Own Vowel"), arabic: "",
                                    detail: String(localized: "The raa carries a fatha or a damma."),
                                    examples: [TajweedPhraseExample(114, 1, 2, paints: [.tafkhim], TajweedExampleType.fatha),
                                               TajweedPhraseExample(2, 6, 2, paints: [.tafkhim], TajweedExampleType.damma)]),
                    TajweedRuleKind(id: "sukoon", name: String(localized: "A Sukoon After a Fatha or a Damma"), arabic: "",
                                    detail: String(localized: "The raa has a sukoon, and the vowel before it is a fatha or a damma."),
                                    examples: [TajweedPhraseExample(105, 3, 0, paints: [.tafkhim], TajweedExampleType.afterFatha),
                                               TajweedPhraseExample(2, 185, 5, paints: [.tafkhim], TajweedExampleType.afterDamma)]),
                    TajweedRuleKind(id: "beforeHeavy", name: String(localized: "A Heavy Letter After It"), arabic: "",
                                    detail: String(localized: "A kasra comes before it, but a heavy letter follows it in the same word."),
                                    examples: [TajweedPhraseExample(78, 21, 3, paints: [.tafkhim]),
                                               TajweedPhraseExample(6, 7, 5, paints: [.tafkhim])]),
                    TajweedRuleKind(id: "afterWasl", name: String(localized: "After a Connecting Alif"), arabic: "",
                                    detail: String(localized: "It comes right after a hamzat al-wasl, whose kasra does not thin it."),
                                    examples: [TajweedPhraseExample(89, 28, 0, paints: [.tafkhim]),
                                               TajweedPhraseExample(24, 50, 3, 4, paints: [.tafkhim])]),
                ]
            ),
            LegendRule(
                id: "raaLight", name: String(localized: "Light Raa"), arabic: "الرَّاءُ المُرَقَّقَة",
                meaning: String(localized: "With a kasra"), sample: "رِ",
                gist: String(localized: "A raa with a kasra is light, and so is a raa with a sukoon after a kasra."),
                kinds: [
                    TajweedRuleKind(id: "vowel", name: String(localized: "Its Own Vowel"), arabic: "",
                                    detail: String(localized: "The raa carries a kasra."),
                                    examples: [TajweedPhraseExample(106, 2, 1, paints: []),
                                               TajweedPhraseExample(72, 6, 2, paints: [])]),
                    TajweedRuleKind(id: "sukoon", name: String(localized: "A Sukoon After a Kasra"), arabic: "",
                                    detail: String(localized: "The raa has a sukoon, and the vowel before it is a kasra."),
                                    examples: [TajweedPhraseExample(89, 10, 0, paints: []),
                                               TajweedPhraseExample(11, 17, 28, paints: [])]),
                ]
            ),
            LegendRule(
                id: "raaStop", name: String(localized: "Raa at a Stop"), arabic: "الرَّاءُ عِندَ الوَقف",
                meaning: String(localized: "What is before it decides"), sample: "يۡر",
                gist: String(localized: "Stop on a raa and its own vowel is dropped, so what comes before it decides. The same raa can be heavy when you read on and light when you stop."),
                kinds: [
                    TajweedRuleKind(id: "yaa", name: String(localized: "After a Yaa: Light"), arabic: "",
                                    detail: String(localized: "A yaa with no vowel before the raa makes it light, long as in قَدِيرٞ or soft as in خَيۡرٞ. Read on and the raa's own damma makes it heavy again."),
                                    examples: [TajweedPhraseExample(2, 20, 24, paints: []), TajweedPhraseExample(97, 3, 2, paints: [])]),
                    TajweedRuleKind(id: "kasra", name: String(localized: "After a Kasra: Light"), arabic: "",
                                    detail: String(localized: "The vowel before it is a kasra, even with a letter that has a sukoon in between, as in ٱلذِّكۡرَ."),
                                    examples: [TajweedPhraseExample(102, 2, 2, paints: []), TajweedPhraseExample(54, 17, 3, paints: [])]),
                    TajweedRuleKind(id: "open", name: String(localized: "After a Fatha or a Damma: Heavy"), arabic: "",
                                    detail: String(localized: "The vowel before it is a fatha or a damma, or a long aa or oo. Its own kasra does not count: you do not say it."),
                                    examples: [TajweedPhraseExample(103, 1, 0, paints: [.tafkhim]), TajweedPhraseExample(97, 1, 4, paints: [.tafkhim])]),
                    TajweedRuleKind(id: "either", name: String(localized: "Read Both Ways"), arabic: "",
                                    detail: String(localized: "A heavy letter with a sukoon stands between the kasra and the raa. مِصۡرَ is better heavy and ٱلۡقِطۡرِ better light, each as it is when you read on."),
                                    examples: [TajweedPhraseExample(12, 99, 9, paints: [.tafkhim]), TajweedPhraseExample(34, 12, 9, paints: [.tafkhim])]),
                ]
            ),
            LegendRule(
                id: "laamAllah", name: String(localized: "The Laam of Allah"), arabic: "لَامُ لَفظِ الجَلَالَة",
                meaning: String(localized: "Heavy or light by the vowel before"), sample: "ٱللَّه", color: .tafkhim,
                gist: detail(.tafkhim, "laam"),
                kinds: [
                    TajweedRuleKind(id: "heavy", name: String(localized: "Heavy"), arabic: "تَفخِيم",
                                    detail: String(localized: "The laam of Allah's name is heavy after a fatha or a damma, and when you start on the name."),
                                    examples: examples(.tafkhim, "laam")),
                    TajweedRuleKind(id: "light", name: String(localized: "Light"), arabic: "تَرقِيق",
                                    detail: String(localized: "The laam of Allah's name is light after a kasra."),
                                    examples: [TajweedPhraseExample(1, 1, 0, 1, paints: []),
                                               TajweedPhraseExample(1, 2, 1, paints: [])]),
                    // Abu, 2026-12-29: "For double tap name of Allah for tajweed at least say the first laam is silent".
                    TajweedRuleKind(id: "first", name: String(localized: "The First Laam"), arabic: "",
                                    detail: String(localized: "The name is written with two laams. The first is not read on its own: it merges into the second, so the second has the shaddah and the first has no mark at all."),
                                    examples: [TajweedPhraseExample(2, 255, 0, paints: [])]),
                ]
            ),
            LegendRule(
                id: "alifFollows", name: String(localized: "The Alif Follows"), arabic: "الأَلِفُ تَابِعَةٌ لِمَا قَبلَهَا",
                meaning: String(localized: "Heavy after a heavy letter"), sample: "قَا",
                gist: String(localized: "An alif has no weight of its own. It is heavy after a heavy letter, as in قَالَ, and light after a light one, as in كَانَ."),
                families: ["followsPrevious"],
                examples: [TajweedPhraseExample(20, 19, 0, paints: [.tafkhim], String(localized: "Heavy, after a qaaf")),
                           TajweedPhraseExample(110, 3, 5, paints: [], String(localized: "Light, after a kaaf"))]
            ),
        ])

    // MARK: Madds

    private static let maddTwo = LegendRuleSection(
        id: "maddTwo",
        title: String(localized: "Madd of Two Counts"),
        caption: String(localized: "Madd is elongation: a long vowel held longer. With no hamzah and no sukoon after it, it is two counts, no more and no less."),
        rules: [
            LegendRule(
                id: "maddTabee", name: "Madd Ṭabīʿī", arabic: "مَدٌّ طَبِيعِيّ",
                meaning: String(localized: "The natural madd"), sample: "ـَا", color: .maddNatural, length: .init(2),
                gist: String(localized: "A long vowel letter after its matching vowel (alif after a fatha, yaa after a kasra, waaw after a damma): held two counts."),
                families: ["maddLetters"], kinds: TajweedLegendCategory.maddNatural.kinds
            ),
            LegendRule(
                id: "maddSmall", name: String(localized: "Small Madd Letters"), arabic: "حُرُوفُ المَدِّ الصَّغِيرَة",
                meaning: String(localized: "Written small, read the same"), sample: "ـٰ", color: .maddNaturalMiniature, length: .init(2),
                gist: String(localized: "A small letter written over or after a letter is a long vowel too, held two counts."),
                kinds: TajweedLegendCategory.maddNaturalMiniature.kinds
            ),
            LegendRule(
                id: "maddBadal", name: "Madd Badal", arabic: "مَدُّ البَدَل",
                meaning: String(localized: "Hamzah first, then the madd"), sample: "ءَا", color: .maddNatural, length: .init(2),
                gist: String(localized: "The hamzah comes first and its long vowel follows. Two counts in Hafs, like a natural madd."),
                tip: String(localized: "Warsh may also hold it four or six counts."),
                // Words whose one long vowel is the badal: ءَامَنُواْ and أُوتُواْ color a second, natural one.
                examples: [TajweedPhraseExample(2, 31, 1, paints: [.maddNatural], TajweedExampleType.alif),
                           TajweedPhraseExample(69, 19, 2, paints: [.maddNatural], TajweedExampleType.waaw),
                           TajweedPhraseExample(8, 2, 13, paints: [.maddNatural], TajweedExampleType.yaa)]
            ),
            LegendRule(
                id: "maddIwad", name: "Madd ʿIwaḍ", arabic: "مَدُّ العِوَض",
                meaning: String(localized: "In place of a tanween"), sample: "جٗا", length: .init(2),
                gist: String(localized: "Stop on a word that ends in an \"an\" tanween: the tanween is dropped, and an alif is held for two counts in its place."),
                tip: String(localized: "Not on a taa marbuuTah: رَحۡمَةٗ stops on a haa."),
                examples: [TajweedPhraseExample(110, 2, 6, paints: []),
                           TajweedPhraseExample(78, 6, 3, paints: [])]
            ),
            LegendRule(
                id: "silahSughra", name: "Madd Ṣilah Ṣughrā", arabic: "مَدُّ الصِّلَةِ الصُّغرَى",
                meaning: String(localized: "The haa of \"him\""), sample: "هُۥ", color: .maddNaturalMiniature, length: .init(2),
                gist: String(localized: "The haa that means \"him\" or \"his\", between two letters with vowels, is joined to a small waaw or yaa and held two counts."),
                tip: String(localized: "The mushaf prints the small letter after the haa. Stop on the word and it is dropped: innah."),
                examples: [TajweedPhraseExample(86, 8, 0, paints: [.maddNaturalMiniature], TajweedExampleType.waaw),
                           TajweedPhraseExample(100, 4, 1, paints: [.maddNaturalMiniature], TajweedExampleType.yaa)],
                kinds: [
                    TajweedRuleKind(id: "exceptions", name: String(localized: "Two Exceptions"), arabic: "اِستِثنَاءَان",
                                    detail: String(localized: "In Hafs, يَرۡضَهُ لَكُمۡ has vowels on both sides and is still not held. فِيهِۦ مُهَانًا comes after a yaa with no vowel and is held all the same."),
                                    examples: [TajweedPhraseExample(39, 7, 12, 13, paints: []), TajweedPhraseExample(25, 69, 6, 7, paints: [.maddNaturalMiniature])]),
                ]
            ),
            LegendRule(
                id: "tamkeen", name: "Madd Tamkīn", arabic: "مَدُّ التَّمكِين",
                meaning: String(localized: "Two yaas together"), sample: "يِّي", color: .maddNatural, length: .init(2),
                gist: String(localized: "A yaa with a shaddah and a kasra, then a yaa that lengthens it. Read both clearly, so the first does not swallow the second."),
                examples: [TajweedPhraseExample(4, 86, 1, paints: [.maddNatural]), TajweedPhraseExample(2, 61, 51, paints: [.maddNaturalMiniature])]
            ),
        ])

    private static let maddHamzah = LegendRuleSection(
        id: "maddHamzah",
        title: String(localized: "Madd Before a Hamzah"),
        caption: String(localized: "A hamzah after the long vowel makes it longer. What matters is whether the two are in one word."),
        rules: [
            LegendRule(
                id: "muttasil", name: "Madd Muttaṣil", arabic: "مَدٌّ مُتَّصِل",
                meaning: String(localized: "Joined: in one word"), sample: "ـَآء", color: .maddConnected,
                length: .init(4, 5),
                gist: detail(.maddConnected, "muttasil"), families: ["maddLetters"], examples: examples(.maddConnected, "muttasil")
            ),
            LegendRule(
                id: "munfasil", name: "Madd Munfaṣil", arabic: "مَدٌّ مُنفَصِل",
                meaning: String(localized: "Separated: across two words"), sample: "ـَآ أ", color: .maddSeparated,
                length: .init(2, 4, 5),
                gist: detail(.maddSeparated, "munfasil"),
                tip: String(localized: "Stop on the first word and the hamzah is no longer there, so the madd goes back to two counts."),
                families: ["maddLetters"], examples: examples(.maddSeparated, "munfasil"),
                // The shortest of them: on a tile it stands beside the longest of the numbers.
                hero: example(.maddSeparated, "munfasil", at: 2)
            ),
            LegendRule(
                id: "munfasilHukmi", name: "Munfaṣil Ḥukmī", arabic: "مَدٌّ مُنفَصِلٌ حُكمِيّ",
                meaning: String(localized: "Separated, though written as one word"), sample: "هَٰٓأ", color: .maddSeparated,
                length: .init(2, 4, 5),
                gist: String(localized: "It looks joined, because the mushaf writes the two words as one. They are still two words, so the madd is separated: read it as you read your munfasil, not your muttasil."),
                kinds: [
                    TajweedRuleKind(id: "yaa", name: String(localized: "Yaa, the Call"), arabic: "يَا النِّدَاء",
                                    detail: String(localized: "The call يَا means \"O\", and the word after it is the one called: yaa + ayyuhaa, yaa + Aadam, yaa + Ibraaheem."),
                                    examples: [TajweedPhraseExample(109, 1, 1, paints: [.maddSeparated]), TajweedPhraseExample(2, 35, 1, paints: [.maddSeparated])]),
                    TajweedRuleKind(id: "haa", name: String(localized: "Haa, the Pointer"), arabic: "هَا التَّنبِيه",
                                    detail: String(localized: "The word هَا draws attention, \"here\": haa + antum, haa + ulaa'i. هَٰٓؤُلَآءِ holds both madds: the first is separated, and the second, inside ulaa'i, is joined."),
                                    examples: [TajweedPhraseExample(3, 66, 0, paints: [.maddSeparated]), TajweedPhraseExample(2, 31, 11, paints: [.maddSeparated, .maddConnected])]),
                    TajweedRuleKind(id: "not", name: String(localized: "Not These"), arabic: "مُتَّصِل",
                                    detail: String(localized: "The words أُوْلَٰٓئِكَ, ٱلۡمَلَٰٓئِكَةِ and إِسۡرَٰٓءِيلَ are written the same way, but each is one word with nothing joined to it, so its madd is muttasil."),
                                    examples: [TajweedPhraseExample(2, 5, 0, paints: [.maddConnected])]),
                ]
            ),
            LegendRule(
                id: "silahKubra", name: "Madd Ṣilah Kubrā", arabic: "مَدُّ الصِّلَةِ الكُبرَى",
                meaning: String(localized: "The haa of \"him\" before a hamzah"), sample: "هُۥٓ", color: .maddSeparated,
                length: .init(2, 4, 5),
                gist: String(localized: "The same haa as the Silah Sughra, but the next word starts with a hamzah, so it is held as long as your munfasil."),
                examples: [TajweedPhraseExample(104, 3, 2, 3, paints: [.maddSeparated], TajweedExampleType.waaw),
                           TajweedPhraseExample(2, 27, 11, 12, paints: [.maddSeparated], TajweedExampleType.yaa)],
                hero: TajweedPhraseExample(2, 27, 11, 12, paints: [.maddSeparated], TajweedExampleType.yaa)
            ),
        ])

    private static let maddSukoon = LegendRuleSection(
        id: "maddSukoon",
        title: String(localized: "Madd Before a Sukoon"),
        caption: String(localized: "A sukoon after the long vowel makes it longer: one that is always there, or one your stop makes."),
        rules: [
            LegendRule(
                id: "laazimKalimi", name: "Lāzim Kalimī", arabic: "مَدٌّ لَازِمٌ كَلِمِيّ",
                meaning: String(localized: "Necessary, in a word"), sample: "ـَآلّ", color: .maddNecessary,
                length: .init(6),
                gist: String(localized: "A shaddah or a sukoon follows the long vowel in the same word, so it is held six counts."),
                families: ["maddLetters"],
                kinds: [
                    TajweedRuleKind(id: "muthaqqal", name: "Muthaqqal", arabic: "مُثَقَّل",
                                    detail: detail(.maddNecessary, "kalimi"), examples: examples(.maddNecessary, "kalimi")),
                    TajweedRuleKind(id: "mukhaffaf", name: "Mukhaffaf", arabic: "مُخَفَّف",
                                    detail: String(localized: "A long vowel before a sukoon with no shaddah. One word does this, twice: ءَآلۡـَٰٔنَ in 10:51 and 10:91."),
                                    examples: [TajweedPhraseExample(10, 51, 6, paints: [.maddNecessary]),
                                               TajweedPhraseExample(10, 91, 0, paints: [.maddNecessary])]),
                    TajweedRuleKind(id: "farq", name: "Madd al-Farq", arabic: "مَدُّ الفَرق",
                                    detail: String(localized: "A hamzah that asks a question meets al-. The connecting alif becomes a long aa, so the question is still heard: ءَآللَّهُ, \"Is it Allah?\""),
                                    examples: [TajweedPhraseExample(10, 59, 13, paints: [.maddNecessary]),
                                               TajweedPhraseExample(6, 143, 9, paints: [.maddNecessary])]),
                ]
            ),
            LegendRule(
                id: "laazimHarfi", name: "Lāzim Ḥarfī", arabic: "مَدٌّ لَازِمٌ حَرفِيّ",
                meaning: String(localized: "Necessary, in an opening letter"), sample: "الٓمٓ", color: .maddNecessary,
                length: .init(6),
                gist: detail(.maddNecessary, "harfi"), families: ["openersSix", "openersTwo", "openersNone"],
                examples: [TajweedPhraseExample(2, 1, 0, paints: [.maddNecessary]),
                           TajweedPhraseExample(50, 1, 0, paints: [.maddNecessary]),
                           TajweedPhraseExample(36, 1, 0, paints: [.maddNecessary]),
                           TajweedPhraseExample(68, 1, 0, paints: [.maddNecessary])]
            ),
            LegendRule(
                id: "aarid", name: "ʿĀriḍ li-s-Sukūn", arabic: "مَدٌّ عَارِضٌ لِلسُّكُون",
                meaning: String(localized: "Made by your stop"), sample: "ـِين", color: .maddSukoon,
                length: .init(2, 4, 6),
                gist: detail(.maddSukoon, "aarid"),
                tip: String(localized: "Choose one length and keep to it for the whole recitation. Read on and it is a natural madd of two counts."),
                families: ["maddLetters"], examples: examples(.maddSukoon, "aarid")
            ),
            LegendRule(
                id: "leen", name: "Madd Līn", arabic: "مَدُّ اللِّين",
                meaning: String(localized: "The soft letters, at a stop"), sample: "ـَيۡ", color: .maddSukoon,
                length: .init(2, 4, 6),
                gist: detail(.maddSukoon, "leen"),
                // Abu, 2026-12-29: "Doesn't hafs have madd lin?" He does, at a stop; the one a riwayah's legend
                // names is Warsh's, before a hamzah.
                tip: String(localized: "Hafs has this madd, at a stop only. Read on and there is no madd at all: a soft sound, not lengthened. Warsh has one more on the soft letters: before a hamzah in the same word, as in شَيۡء, he holds them four or six counts even reading on."),
                families: ["leen"], examples: examples(.maddSukoon, "leen")
            ),
        ])

    // MARK: From the colors' own notes

    /// A kind a color already explains (`TajweedLegendCategory.kinds`): its words are the same here, and
    /// already translated.
    private static func kind(_ category: TajweedLegendCategory, _ id: String) -> TajweedRuleKind {
        category.kinds.first { $0.id == id } ?? category.kinds[0]
    }

    private static func kinds(_ category: TajweedLegendCategory, _ ids: String...) -> [TajweedRuleKind] {
        ids.map { kind(category, $0) }
    }

    private static func detail(_ category: TajweedLegendCategory, _ id: String) -> String { kind(category, id).detail }

    private static func examples(_ category: TajweedLegendCategory, _ id: String) -> [TajweedPhraseExample] {
        kind(category, id).examples
    }

    private static func example(_ category: TajweedLegendCategory, _ id: String, at index: Int) -> TajweedPhraseExample {
        kind(category, id).examples[index]
    }
}

// MARK: - The first page

/// One tile of the Legend's first page: something the colors mark, said in a name, a few words and a mark
/// of its own, since four of the tiles are grey and five are green. It stands for one rule, whose card it
/// opens, or for a few that share its color, which its card lists.
struct LegendKey: Identifiable {
    let id: String
    let name: String
    /// For the card of a tile that stands for several rules; a single rule's card is the rule's own.
    var arabic = ""
    let brief: String
    let mark: LegendMark
    let color: TajweedLegendCategory
    var counts: QiraatMaddLength? = nil
    /// What the several rules have in common.
    var gist = ""
    let ruleIDs: [String]

    var rules: [LegendRule] { ruleIDs.compactMap(LegendRuleSection.rule) }

    /// The rules of other tiles in the same color: hiding it hides them too.
    var sharesColorWith: [String] {
        LegendRuleSection.hafs.flatMap(\.rules).filter { $0.color == color && !ruleIDs.contains($0.id) }.map(\.name)
    }
}

/// The letters on a small tile, each in the color it has on the page: the noon of a hidden noon is colored and
/// the letter that hides it is not, unless that letter is a heavy one.
struct LegendMark {
    let parts: [(text: String, color: TajweedLegendCategory?)]

    init(_ parts: (String, TajweedLegendCategory?)...) { self.parts = parts.map { (text: $0.0, color: $0.1) } }

    var text: String { parts.map(\.text).joined() }
}

struct LegendKeySection: Identifiable {
    let id: String
    let title: String
    let keys: [LegendKey]

    var hasCounts: Bool { keys.contains { $0.counts != nil } }

    private static let two = QiraatMaddLength(2)

    /// Every group even, so no row ends in one wide tile.
    static let hafs: [LegendKeySection] = [
        LegendKeySection(id: "noonMeem", title: String(localized: "Noon and Meem"), keys: [
            LegendKey(id: "idghaamGhunnah", name: String(localized: "Idghaam, Hum"), brief: String(localized: "Merged, ghunnah"), mark: LegendMark(("ن ", .idghamBilaGhunnah), ("يّ", .generalGhunnah)),
                      color: .generalGhunnah, counts: two, ruleIDs: ["idghaamGhunnah"]),
            LegendKey(id: "idghaamBilaaGhunnah", name: String(localized: "Idghaam, No Hum"), brief: String(localized: "Merged, no ghunnah"), mark: LegendMark(("ن ", .idghamBilaGhunnah), ("لّ", nil)),
                      color: .idghamBilaGhunnah, ruleIDs: ["idghaamBilaaGhunnah"]),
            LegendKey(id: "ikhfaaLight", name: String(localized: "Ikhfaa, Light"), brief: String(localized: "Hidden, light"), mark: LegendMark(("ن ", .ikhfaaLight), ("ت", nil)),
                      color: .ikhfaaLight, counts: two, ruleIDs: ["ikhfaaLight"]),
            LegendKey(id: "ikhfaaHeavy", name: String(localized: "Ikhfaa, Heavy"), brief: String(localized: "Hidden, heavy"), mark: LegendMark(("ن ", .ikhfaaHeavy), ("ق", .tafkhim)),
                      color: .ikhfaaHeavy, counts: two, ruleIDs: ["ikhfaaHeavy"]),
            LegendKey(id: "iqlaab", name: "Iqlāb", brief: String(localized: "Becomes a meem"), mark: LegendMark(("نۢ ", .iqlaab), ("ب", nil)),
                      color: .iqlaab, counts: two, ruleIDs: ["iqlaab"]),
            LegendKey(id: "ghunnah", name: "Ghunnah", arabic: "غُنَّة", brief: String(localized: "Nasal hum"), mark: LegendMark(("نّ", .generalGhunnah)),
                      color: .generalGhunnah, counts: two,
                      gist: String(localized: "A hum through the nose, held for two counts, on every noon and meem that has a shaddah."),
                      ruleIDs: ["noonMushaddadah", "meemMushaddadah"]),
            LegendKey(id: "ikhfaaShafawi", name: "Ikhfāʾ Shafawī", brief: String(localized: "Hidden before baa"), mark: LegendMark(("م ", .iqlaab), ("ب", nil)),
                      color: .iqlaab, counts: two, ruleIDs: ["ikhfaaShafawi"]),
            LegendKey(id: "idghaamShafawi", name: "Idghām Shafawī", brief: String(localized: "Merged into meem"), mark: LegendMark(("م مّ", .idghamGhunnah)),
                      color: .idghamGhunnah, counts: two, ruleIDs: ["idghaamShafawi"]),
        ]),
        LegendKeySection(id: "letters", title: String(localized: "Letters"), keys: [
            LegendKey(id: "laamShamsiyyah", name: "Lām Shamsiyyah", brief: String(localized: "Before a sun letter"), mark: LegendMark(("ٱ", nil), ("ل", .lamShamsiyah), ("شّ", nil)),
                      color: .lamShamsiyah, ruleIDs: ["laamShamsiyyah"]),
            LegendKey(id: "hamzatWasl", name: "Hamzat al-Waṣl", brief: String(localized: "Connecting alif"), mark: LegendMark(("ٱ", .hamzatWaslSilent)),
                      color: .hamzatWaslSilent, ruleIDs: ["hamzatWasl"]),
            LegendKey(id: "silent", name: String(localized: "Silent Letters"), arabic: "حُرُوفٌ لَا تُنطَق",
                      brief: String(localized: "Written, not read"), mark: LegendMark(("و", nil), ("اْ", .droppedLetter)), color: .droppedLetter,
                      gist: String(localized: "Written in the mushaf and not read, always or only while you read on."),
                      ruleIDs: ["harfZaaid", "sevenAlifs", "tanweenAlif", "alifSeat", "longVowelDropped"]),
            LegendKey(id: "merged", name: String(localized: "Merged Letters"), arabic: "إِدغَام",
                      brief: String(localized: "First one not read"), mark: LegendMark(("د ", .droppedLetter), ("تّ", nil)), color: .droppedLetter,
                      gist: String(localized: "A letter with no vowel runs into the one after it. The merged letter has no mark, and the one after it has a shaddah."),
                      ruleIDs: ["mutamaathilayn", "mutajaanisayn", "mutaqaaribayn"]),
            LegendKey(id: "qalqalah", name: "Qalqalah", arabic: "قَلقَلَة", brief: String(localized: "Echoing bounce"), mark: LegendMark(("دۡ", .qalqalah)),
                      color: .qalqalah,
                      gist: String(localized: "Five letters bounce when they have no vowel. The bounce grows at a stop, and is strongest on a letter with a shaddah."),
                      ruleIDs: ["qalqalahSughra", "qalqalahKubra", "qalqalahAkbar"]),
            LegendKey(id: "tafkheem", name: "Tafkhīm", arabic: "تَفخِيم", brief: String(localized: "Heavy sound"), mark: LegendMark(("ص", .tafkhim)),
                      color: .tafkhim,
                      gist: String(localized: "A full, heavy sound. Seven letters always have it. The raa and the laam of Allah's name have it by the vowels around them."),
                      ruleIDs: ["heavyLetters", "raaHeavy", "laamAllah"]),
        ]),
        LegendKeySection(id: "madd", title: TajweedLegendCategory.Section.madd.title, keys: [
            LegendKey(id: "maddTabee", name: "Madd Ṭabīʿī", arabic: "مَدٌّ طَبِيعِيّ", brief: String(localized: "Natural"), mark: LegendMark(("ـَا", .maddNatural)),
                      color: .maddNatural, counts: two,
                      gist: String(localized: "A long vowel with no hamzah and no sukoon after it, held for two counts."),
                      ruleIDs: ["maddTabee", "maddBadal", "tamkeen"]),
            LegendKey(id: "maddSmall", name: String(localized: "Small Madd"), arabic: "حُرُوفُ المَدِّ الصَّغِيرَة",
                      brief: String(localized: "Written small"), mark: LegendMark(("ـٰ", .maddNaturalMiniature)), color: .maddNaturalMiniature, counts: two,
                      gist: String(localized: "A small alif, waaw or yaa. It is read as the full letter is, for two counts."),
                      ruleIDs: ["maddSmall", "silahSughra"]),
            LegendKey(id: "muttasil", name: "Madd Muttaṣil", brief: String(localized: "Joined"), mark: LegendMark(("ـَآ", .maddConnected), ("ء", nil)),
                      color: .maddConnected, counts: QiraatMaddLength(4, 5), ruleIDs: ["muttasil"]),
            LegendKey(id: "munfasil", name: "Madd Munfaṣil", arabic: "مَدٌّ مُنفَصِل", brief: String(localized: "Separated"), mark: LegendMark(("ـَآ ", .maddSeparated), ("أ", nil)),
                      color: .maddSeparated, counts: QiraatMaddLength(2, 4, 5),
                      gist: String(localized: "A long vowel ends one word and a hamzah begins the next, even where the two are written as one word."),
                      ruleIDs: ["munfasil", "munfasilHukmi", "silahKubra"]),
            LegendKey(id: "aarid", name: "ʿĀriḍ & Līn", arabic: "المَدُّ العَارِضُ وَاللِّين", brief: String(localized: "At a stop"), mark: LegendMark(("ـِي", .maddSukoon), ("ن", nil)),
                      color: .maddSukoon, counts: QiraatMaddLength(2, 4, 6),
                      gist: String(localized: "Your stop takes the last letter's vowel away, so the long vowel or soft letter before it may be held longer."),
                      ruleIDs: ["aarid", "leen"]),
            LegendKey(id: "laazim", name: "Madd Lāzim", arabic: "مَدٌّ لَازِم", brief: String(localized: "Necessary"), mark: LegendMark(("ـَآ", .maddNecessary), ("لّ", nil)),
                      color: .maddNecessary, counts: QiraatMaddLength(6),
                      gist: String(localized: "A sukoon or a shaddah that never leaves follows the long vowel, so it is always held for six counts."),
                      ruleIDs: ["laazimKalimi", "laazimHarfi"]),
        ]),
    ]
}
#endif
