import SwiftUI

struct LetterData: Identifiable, Codable, Equatable, Comparable {
    let id: Int
    let letter: String
    /// [final, medial, initial]. A letter that never joins forward (alif, daal, dhaal, raa, zaay,
    /// waaw, the hamza seats on alif and waaw, laam alif, zhe) shows the joined shape for the end and
    /// the middle and the bare shape for the start: a detached tatweel after a space ("ا ـ") used to
    /// stand for "the next letter starts fresh" and read as a stray dash on the tiles (Abu, 2026-10-22:
    /// "make sure the three forms of beginning, middle, and end look good everywhere"). A position the
    /// letter never takes is "" (taa marbutah and alif maqsurah only end a word, hamzat al-wasl only
    /// begins one); every renderer reads `writtenForms`, which skips those.
    let forms: [String]
    let name: String
    /// The letter's name in the app's English, marked and capitalized: "Ṣād", "Ḥāʾ", "Tāʾ Marbūṭah". Shown,
    /// never compared: `letter` is what tells one letter from another.
    let transliteration: String
    let showTashkeel: Bool
    /// The Latin letter this app writes it with ("ṣ", "kh", "ʿ").
    let sound: String

    /// What the letter sounds like in English, said as a comparison a reader can act on
    /// (Abu, 2026-09-19: "say what each letter sounds like in english like the dha and th like in
    /// three etc do that for each one").
    ///
    /// Deliberately names the ENGLISH WORD and, where English has two sounds spelled the same, says
    /// which one it is NOT: ث is the "th" of "three", ذ the "th" of "this", and a reader who is only
    /// told "th" has no way to tell them apart. Where English has no equivalent at all (ع, ق, ح, ض)
    /// it says so rather than offering a near-miss that teaches the wrong sound.
    ///
    /// Declared BEFORE `weight` because the memberwise init takes arguments in declaration order and
    /// every call site passes `weight:` last.
    var englishSound: String? = nil

    var weight: LetterWeight?
    var weightRule: String?

    /// The forms the letter is actually written in, [final, medial, initial] order, without the
    /// positions it never takes.
    var writtenForms: [String] { forms.prefix(3).filter { !$0.isEmpty } }

    /// The indices into `forms` of `writtenForms`, for a renderer that labels each position.
    var writtenFormIndices: [Int] { forms.prefix(3).indices.filter { !forms[$0].isEmpty } }

    static func < (lhs: LetterData, rhs: LetterData) -> Bool {
        lhs.id < rhs.id
    }

    var isNonArabicScriptLetter: Bool {
        nonArabicArabicScriptLetters.contains { $0.id == id }
    }
}

extension LetterData {
    /// The letter's name inside a sentence: its Arabic name (بَاء) in an Arabic interface, the Latin one
    /// in lower case ("bāʾ") otherwise.
    var displayName: String {
        AppLanguage.isArabicScript ? name : transliteration.lowercased()
    }
}

enum LetterWeight: String, Codable {
    case light
    case heavy
    case conditional
    case followsPrevious
}

struct Tashkeel: Identifiable, Equatable {
    /// The English name is already the key the tashkeel views use in their `ForEach`es, and it is unique.
    var id: String { english }

    let english: String
    let arabic: String
    let tashkeelMark: String
    /// What the mark adds to a letter's own sound: "a", "ā" for two counts, "āā" for a madd held for four or
    /// more.
    let transliteration: String

    /// The trilateral root of the mark's own Arabic name, spaced out (e.g. "ف ت ح" for fatḥah). The root is the
    /// teaching aid here: a fatḥah is named from "to open" because you open your mouth to say it, a kasrah from
    /// "to break" because you drop the jaw, a ḍammah from "to gather" because you gather the lips. Naming the
    /// root turns each mark from a symbol to memorize into an instruction.
    var root: String? = nil
    /// What that root means, phrased as the mouth movement it describes.
    var rootMeaning: String? = nil
    /// How to actually make the sound.
    var howTo: String? = nil
    /// How long the mark is held, in ḥarakāt. `nil` for marks that are not a vowel length at all (shaddah, sukūn).
    var length: String? = nil
}

/// Hands out the letters' ids. The three tables are lazily built globals, and each later table touches
/// the one before it first, so the ids are always standard 1-28, other 29-40, non-Arabic 41-52. They
/// used to follow first touch: a launch that opened a non-Arabic letter first numbered those six 1-6
/// (Quality Guide C8). Favorites no longer depend on ids at all; they match by `letter`.
private enum LetterID {
    private static var nextValue = 1

    static func next() -> Int {
        defer { nextValue += 1 }
        return nextValue
    }
}

let standardArabicLetters: [LetterData] = [
    LetterData(
        id: LetterID.next(),
        letter: "ا",
        forms: ["ـا", "ـا", "ا"],
        name: "أَلِف",
        transliteration: "Alif",
        showTashkeel: false,
        sound: "ā",
        englishSound: "Alif has no sound of its own: it stretches the fatha before it into a long “aa”, like the a in “father”.",
        weight: .followsPrevious,
        weightRule: "Alif has no weight of its own; it follows the heaviness or lightness of the previous letter."
    ),

    LetterData(id: LetterID.next(), letter: "ب", forms: ["ـب", "ـبـ", "بـ"], name: "بَاء", transliteration: "Bāʾ", showTashkeel: true, sound: "b", englishSound: "Like the b in “book”.", weight: .light),
    LetterData(id: LetterID.next(), letter: "ت", forms: ["ـت", "ـتـ", "تـ"], name: "تَاء", transliteration: "Tāʾ", showTashkeel: true, sound: "t", englishSound: "Like the t in “table”, but with the tongue on the back of the upper front teeth rather than behind them.", weight: .light),
    LetterData(id: LetterID.next(), letter: "ث", forms: ["ـث", "ـثـ", "ثـ"], name: "ثَاء", transliteration: "Thāʾ", showTashkeel: true, sound: "th", englishSound: "Like the th in “three” or “think” (the breathy one), never the th in “this”.", weight: .light),
    LetterData(id: LetterID.next(), letter: "ج", forms: ["ـج", "ـجـ", "جـ"], name: "جِيم", transliteration: "Jīm", showTashkeel: true, sound: "j", englishSound: "Like the j in “jam”.", weight: .light),
    LetterData(id: LetterID.next(), letter: "ح", forms: ["ـح", "ـحـ", "حـ"], name: "حَاء", transliteration: "Ḥāʾ", showTashkeel: true, sound: "ḥ", englishSound: "No English equivalent: a hard, breathy h made deep in the throat, much stronger than the h in “hat”.", weight: .light),

    LetterData(id: LetterID.next(), letter: "خ", forms: ["ـخ", "ـخـ", "خـ"], name: "خَاء", transliteration: "Khāʾ", showTashkeel: true, sound: "kh", englishSound: "No English equivalent: the ch in the Scottish “loch” or the German “Bach”, a scrape at the back of the mouth.", weight: .heavy),

    LetterData(id: LetterID.next(), letter: "د", forms: ["ـد", "ـد", "د"], name: "دَال", transliteration: "Dāl", showTashkeel: true, sound: "d", englishSound: "Like the d in “door”, with the tongue on the back of the upper front teeth.", weight: .light),
    LetterData(id: LetterID.next(), letter: "ذ", forms: ["ـذ", "ـذ", "ذ"], name: "ذَال", transliteration: "Dhāl", showTashkeel: true, sound: "dh", englishSound: "Like the th in “this” or “mother” (the voiced one), never the th in “three”.", weight: .light),

    LetterData(
        id: LetterID.next(),
        letter: "ر",
        forms: ["ـر", "ـر", "ر"],
        name: "رَاء",
        transliteration: "Rāʾ",
        showTashkeel: true,
        sound: "r",
        // A TAPPED r: Spanish "pero" (one tap), not "perro" (the trill), which the line used to name while
        // saying "a single tap" (2026-11-20); the sifat lesson teaches takrir as a fault to avoid.
        englishSound: "A tapped r, like the Spanish “pero”; a single tap, not the English r in “red”.",
        weight: .conditional,
        weightRule: "Heavy with fatha/damma, or sukoon preceded by fatha/damma (or by an incidental kasra); light with kasra, or sukoon preceded by an original kasra, unless an isti'la letter with fatha/damma follows in the same word (قِرطَاس), which makes it heavy."
    ),

    LetterData(id: LetterID.next(), letter: "ز", forms: ["ـز", "ـز", "ز"], name: "زَاي", transliteration: "Zāy", showTashkeel: true, sound: "z", englishSound: "Like the z in “zebra”.", weight: .light),
    LetterData(id: LetterID.next(), letter: "س", forms: ["ـس", "ـسـ", "سـ"], name: "سِين", transliteration: "Sīn", showTashkeel: true, sound: "s", englishSound: "Like the s in “sun”.", weight: .light),
    LetterData(id: LetterID.next(), letter: "ش", forms: ["ـش", "ـشـ", "شـ"], name: "شِين", transliteration: "Shīn", showTashkeel: true, sound: "sh", englishSound: "Like the sh in “ship”.", weight: .light),

    LetterData(id: LetterID.next(), letter: "ص", forms: ["ـص", "ـصـ", "صـ"], name: "صَاد", transliteration: "Ṣād", showTashkeel: true, sound: "ṣ", englishSound: "A heavy s: the s in “sun” said with the tongue low and the mouth full, closer to the s in “saw”.", weight: .heavy),
    LetterData(id: LetterID.next(), letter: "ض", forms: ["ـض", "ـضـ", "ضـ"], name: "ضَاد", transliteration: "Ḍād", showTashkeel: true, sound: "ḍ", englishSound: "No English equivalent: a heavy d made along the side of the tongue. The Arabic language is named after it, “the language of the Daad”.", weight: .heavy),
    LetterData(id: LetterID.next(), letter: "ط", forms: ["ـط", "ـطـ", "طـ"], name: "طَاء", transliteration: "Ṭāʾ", showTashkeel: true, sound: "ṭ", englishSound: "A heavy t: the t in “table” said with the tongue low and the mouth full, closer to the t in “tall”.", weight: .heavy),
    LetterData(id: LetterID.next(), letter: "ظ", forms: ["ـظ", "ـظـ", "ظـ"], name: "ظَاء", transliteration: "Ẓāʾ", showTashkeel: true, sound: "ẓ", englishSound: "A heavy version of the th in “this”: the same voiced th, said with the tongue low and the mouth full.", weight: .heavy),

    LetterData(id: LetterID.next(), letter: "ع", forms: ["ـع", "ـعـ", "عـ"], name: "عَين", transliteration: "ʿAyn", showTashkeel: true, sound: "ʿ", englishSound: "No English equivalent: a voiced squeeze from deep in the throat. It is a sound, not a silence, and not the same as a hamza.", weight: .light),
    LetterData(id: LetterID.next(), letter: "غ", forms: ["ـغ", "ـغـ", "غـ"], name: "غَين", transliteration: "Ghayn", showTashkeel: true, sound: "gh", englishSound: "Close to the French r in “Paris”: a gargle at the back of the mouth, the voiced partner of khaa.", weight: .heavy),
    LetterData(id: LetterID.next(), letter: "ف", forms: ["ـف", "ـفـ", "فـ"], name: "فَاء", transliteration: "Fāʾ", showTashkeel: true, sound: "f", englishSound: "Like the f in “fan”.", weight: .light),
    LetterData(id: LetterID.next(), letter: "ق", forms: ["ـق", "ـقـ", "قـ"], name: "قَاف", transliteration: "Qāf", showTashkeel: true, sound: "q", englishSound: "No English equivalent: a k made far back, where the tongue meets the very back of the roof of the mouth. Deeper than the k in “king”.", weight: .heavy),
    LetterData(id: LetterID.next(), letter: "ك", forms: ["ـك", "ـكـ", "كـ"], name: "كَاف", transliteration: "Kāf", showTashkeel: true, sound: "k", englishSound: "Like the k in “king”.", weight: .light),

    LetterData(
        id: LetterID.next(),
        letter: "ل",
        forms: ["ـل", "ـلـ", "لـ"],
        name: "لَام",
        transliteration: "Lām",
        showTashkeel: true,
        sound: "l",
        englishSound: "Like the l in “lamp”.",
        weight: .conditional,
        weightRule: "Heavy only in the Name of Allah when preceded by fatha or damma; otherwise light."
    ),

    LetterData(id: LetterID.next(), letter: "م", forms: ["ـم", "ـمـ", "مـ"], name: "مِيم", transliteration: "Mīm", showTashkeel: true, sound: "m", englishSound: "Like the m in “moon”.", weight: .light),
    LetterData(id: LetterID.next(), letter: "ن", forms: ["ـن", "ـنـ", "نـ"], name: "نُون", transliteration: "Nūn", showTashkeel: true, sound: "n", englishSound: "Like the n in “noon”.", weight: .light),
    LetterData(id: LetterID.next(), letter: "ه", forms: ["ـه", "ـهـ", "هـ"], name: "هَاء", transliteration: "Hāʾ", showTashkeel: true, sound: "h", englishSound: "Like the h in “hat”, a soft breath (haa, not the deep Haa).", weight: .light),

    LetterData(
        id: LetterID.next(),
        letter: "و",
        forms: ["ـو", "ـو", "و"],
        name: "وَاو",
        transliteration: "Wāw",
        showTashkeel: true,
        sound: "w",
        englishSound: "Like the w in “water” as a consonant; as a vowel it is the “oo” of “food”.",
        weight: .light
        // No `weightRule`: waaw is unconditionally light, and `ArabicView.alwaysWeightRule` now says so for
        // every unconditional letter in one shared sentence. Spelling it out only here made waaw and yaa look
        // like special cases.
    ),

    LetterData(
        id: LetterID.next(),
        letter: "ي",
        forms: ["ـي", "ـيـ", "يـ"],
        name: "يَاء",
        transliteration: "Yāʾ",
        showTashkeel: true,
        sound: "y",
        englishSound: "Like the y in “yes” as a consonant; as a vowel it is the “ee” of “see”.",
        weight: .light
    )
]

let otherArabicLetters: [LetterData] = {
    // The table before this one first (see `LetterID`): the ids come out in one order however
    // the tables are first touched.
    _ = standardArabicLetters.count
    return [
    LetterData(id: LetterID.next(), letter: "ة", forms: ["ـة", "", ""], name: "تَاء مَربُوطَة", transliteration: "Tāʾ Marbūṭah", showTashkeel: false, sound: ""),
    LetterData(id: LetterID.next(), letter: "ء", forms: ["ء", "ء", "ء"], name: "هَمزَة", transliteration: "Hamzah", showTashkeel: false, sound: ""),
    LetterData(id: LetterID.next(), letter: "أ", forms: ["ـأ", "ـأ", "أ"], name: "هَمزَة عَلَى أَلِف", transliteration: "Hamzah on Alif", showTashkeel: false, sound: ""),
    LetterData(id: LetterID.next(), letter: "إ", forms: ["ـإ", "ـإ", "إ"], name: "هَمزَة تَحتَ أَلِف", transliteration: "Hamzah under Alif", showTashkeel: false, sound: ""),
    LetterData(id: LetterID.next(), letter: "ئ", forms: ["ـئ", "ـئـ", "ئـ"], name: "هَمزَة عَلَى يَاء", transliteration: "Hamzah on Yāʾ", showTashkeel: false, sound: ""),
    LetterData(id: LetterID.next(), letter: "ؤ", forms: ["ـؤ", "ـؤ", "ؤ"], name: "هَمزَة عَلَى وَاو", transliteration: "Hamzah on Wāw", showTashkeel: false, sound: ""),
    LetterData(id: LetterID.next(), letter: "ٱ", forms: ["", "", "ٱ"], name: "هَمزَة الوَصل", transliteration: "Hamzat al-Waṣl", showTashkeel: false, sound: ""),
    LetterData(id: LetterID.next(), letter: "آ", forms: ["ـآ", "ـآ", "آ"], name: "أَلِف مَدّ", transliteration: "Alif Madd", showTashkeel: false, sound: ""),
    LetterData(id: LetterID.next(), letter: "يٓ", forms: ["ـيٓ", "ـيٓـ", "يٓـ"], name: "يَاء مَدّ", transliteration: "Yāʾ Madd", showTashkeel: false, sound: ""),
    LetterData(id: LetterID.next(), letter: "وٓ", forms: ["ـوٓ", "ـوٓ", "وٓ"], name: "وَاو مَدّ", transliteration: "Wāw Madd", showTashkeel: false, sound: ""),
    LetterData(id: LetterID.next(), letter: "ى", forms: ["ـى", "", ""], name: "أَلِف مَقصُورَة", transliteration: "Alif Maqṣūrah", showTashkeel: false, sound: ""),
    LetterData(id: LetterID.next(), letter: "ل ا - لا", forms: ["ـلا", "ـلا", "لا"], name: "لَام أَلِف", transliteration: "Lām Alif", showTashkeel: false, sound: ""),
    ]
}()

let nonArabicArabicScriptLetters: [LetterData] = {
    // The table before this one first (see `LetterID`): the ids come out in one order however
    // the tables are first touched.
    _ = otherArabicLetters.count
    return [
    LetterData(id: LetterID.next(), letter: "پ", forms: ["ـپ", "ـپـ", "پـ"], name: "پے", transliteration: "Pe", showTashkeel: false, sound: ""),
    LetterData(id: LetterID.next(), letter: "چ", forms: ["ـچ", "ـچـ", "چـ"], name: "چے", transliteration: "Che", showTashkeel: false, sound: ""),
    LetterData(id: LetterID.next(), letter: "ڤ", forms: ["ـڤ", "ـڤـ", "ڤـ"], name: "ڤے", transliteration: "Ve", showTashkeel: false, sound: ""),
    LetterData(id: LetterID.next(), letter: "گ", forms: ["ـگ", "ـگـ", "گـ"], name: "گَاف", transliteration: "Gāf", showTashkeel: false, sound: ""),
    LetterData(id: LetterID.next(), letter: "ڭ", forms: ["ـڭ", "ـڭـ", "ڭـ"], name: "ڭَاف", transliteration: "Ngāf", showTashkeel: false, sound: ""),
    LetterData(id: LetterID.next(), letter: "ژ", forms: ["ـژ", "ـژ", "ژ"], name: "ژے", transliteration: "Zhe", showTashkeel: false, sound: ""),
    // Urdu's own six (Abu, 2026-12-25: "some Urdu and Farsi letters that aren't included like a tiny Taa on a
    // taa"). Added at the END, so the six above keep ids 41-46. ں and ے are written only at a word's end.
    LetterData(id: LetterID.next(), letter: "ٹ", forms: ["ـٹ", "ـٹـ", "ٹـ"], name: "ٹے", transliteration: "Ṭe", showTashkeel: false, sound: ""),
    LetterData(id: LetterID.next(), letter: "ڈ", forms: ["ـڈ", "ـڈ", "ڈ"], name: "ڈَال", transliteration: "Ḍāl", showTashkeel: false, sound: ""),
    LetterData(id: LetterID.next(), letter: "ڑ", forms: ["ـڑ", "ـڑ", "ڑ"], name: "ڑے", transliteration: "Ṛe", showTashkeel: false, sound: ""),
    LetterData(id: LetterID.next(), letter: "ں", forms: ["ـں", "", ""], name: "نُون غُنَّہ", transliteration: "Nūn Ghunnah", showTashkeel: false, sound: ""),
    LetterData(id: LetterID.next(), letter: "ھ", forms: ["ـھ", "ـھـ", "ھـ"], name: "دو چَشمی ہے", transliteration: "Do-Chashmī He", showTashkeel: false, sound: ""),
    LetterData(id: LetterID.next(), letter: "ے", forms: ["ـے", "", ""], name: "بَڑی یے", transliteration: "Baṛī Ye", showTashkeel: false, sound: "")
    ]
}()

/// Where a non-Arabic letter comes from: the languages that added it to the Arabic script, and the sound
/// they added it for. Keyed by the letter. Shown on the letter's page and under the alphabet's NON-ARABIC LETTERS section:
/// "used in non-Arabic languages" named no language (user rule, 2026-09-15).
struct NonArabicLetterOrigin {
    /// The languages that write the letter, the most familiar first.
    let languages: String
    /// The sound it stands for, described by an English word that has it.
    let sound: String
}

let nonArabicLetterOrigins: [String: NonArabicLetterOrigin] = [
    "پ": NonArabicLetterOrigin(
        languages: "Persian, Urdu, Kurdish and Pashto",
        sound: "the \"p\" sound, which Arabic does not have: Arabic spells borrowed words with a baa instead, as in بَاكِسْتَان (Pakistan)"
    ),
    "چ": NonArabicLetterOrigin(
        languages: "Persian, Urdu, Kurdish and Pashto",
        sound: "the \"ch\" sound, as in \"church\""
    ),
    "ڤ": NonArabicLetterOrigin(
        languages: "Kurdish, and Arabic dialect writing in Iraq and the Maghreb",
        sound: "the \"v\" sound, as in \"van\" (Malay and Indonesian Jawi write the same shape for \"p\")"
    ),
    "گ": NonArabicLetterOrigin(
        languages: "Persian, Urdu, Kurdish and Pashto",
        sound: "the hard \"g\" sound, as in \"go\""
    ),
    "ڭ": NonArabicLetterOrigin(
        languages: "Uyghur, Kazakh and Kyrgyz, and Ottoman Turkish before it moved to the Latin alphabet",
        sound: "the \"ng\" sound, as in \"sing\" (Moroccan Arabic writes the same letter for a hard \"g\", as in أڭادير, Agadir)"
    ),
    "ژ": NonArabicLetterOrigin(
        languages: "Persian, Urdu, Kurdish and Pashto",
        sound: "the \"zh\" sound, the \"s\" of \"measure\""
    ),
    "ٹ": NonArabicLetterOrigin(
        languages: "Urdu and Punjabi",
        sound: "a \"t\" said with the tip of the tongue curled back against the roof of the mouth, close to the English t of \"top\". The small ط written over it marks that curl"
    ),
    "ڈ": NonArabicLetterOrigin(
        languages: "Urdu and Punjabi",
        sound: "a \"d\" said with the tip of the tongue curled back against the roof of the mouth, close to the English d of \"dog\". The small ط written over it marks that curl"
    ),
    "ڑ": NonArabicLetterOrigin(
        languages: "Urdu and Punjabi",
        sound: "an \"r\" flapped once with the tongue curled back, as in لڑکا (laṛkā, boy). The small ط written over it marks that curl"
    ),
    "ں": NonArabicLetterOrigin(
        languages: "Urdu and Punjabi",
        sound: "a nasal ending with no \"n\" in it: the vowel before it is said through the nose, as in ماں (mother). It is a noon without its dot, written only at the end of a word"
    ),
    "ھ": NonArabicLetterOrigin(
        languages: "Urdu and Punjabi",
        sound: "a puff of breath after the letter before it, which turns b into bh and k into kh, as in بھائی (bhāʾī, brother). Urdu writes its plain \"h\" with another shape, ہ"
    ),
    "ے": NonArabicLetterOrigin(
        languages: "Urdu and Punjabi",
        sound: "the long \"e\" or \"ai\" that ends a word, as in ہے (hai, is). A yāʾ swept back to the right, written only at the end of a word"
    ),
]

/// Something Arabic does not say, spelled for the voices that do (Abu, 2026-12-29: "Put pronunciation audio for non
/// Arabic letters"). The Arabic voice has no p, ch, v, g, ng or zh: it read پے as "be". The first language the
/// device has a voice for says it; Hindi's says Urdu's sounds, which are the same ones, from its own spelling.
struct ForeignSound: Equatable {
    /// The words as the page writes them: what marks the row that is speaking.
    let shown: String
    /// The same sound in each voice's own spelling, the closest voice first.
    let spellings: [Spelling]

    struct Spelling: Equatable {
        /// The language's code, "hi".
        let language: String
        let text: String
    }

    init(_ shown: String, hindi: String? = nil, turkish: String? = nil, malay: String? = nil, english: String? = nil) {
        self.shown = shown
        spellings = [("hi", hindi), ("tr", turkish), ("ms", malay), ("en", english)].compactMap { language, text in
            text.map { Spelling(language: language, text: $0) }
        }
    }

    /// The languages any sound here is spelled for, English aside (the speech engine keeps that voice already).
    static let languages = ["hi", "tr", "ms"]
}

/// How a non-Arabic letter is heard: its name, the letter with each short vowel, and a word that has it.
struct NonArabicLetterSound {
    let name: ForeignSound
    /// With fatha, kasra and damma, in that order. Empty for the three that never carry a vowel (ں ھ ے).
    let vowels: [ForeignSound]
    let word: Word

    struct Word {
        let sound: ForeignSound
        let transliteration: String
        let meaning: String
        let language: String
    }
}

/// Keyed by the letter, like `nonArabicLetterOrigins`.
let nonArabicLetterSounds: [String: NonArabicLetterSound] = {
    func vowels(_ letter: String, hindi: [String]? = nil, turkish: [String]? = nil, malay: [String]? = nil,
                english: [String]? = nil) -> [ForeignSound] {
        ["\u{064E}", "\u{0650}", "\u{064F}"].enumerated().map { index, mark in
            ForeignSound(letter + mark, hindi: hindi?[index], turkish: turkish?[index], malay: malay?[index], english: english?[index])
        }
    }
    let urdu = String(localized: "Urdu")
    return [
        "پ": NonArabicLetterSound(
            name: ForeignSound("پے", hindi: "पे", english: "pay"),
            vowels: vowels("پ", hindi: ["प", "पि", "पु"], english: ["pah", "pih", "poo"]),
            word: .init(sound: ForeignSound("پانی", hindi: "पानी", english: "pahnee"),
                        transliteration: "pānī", meaning: String(localized: "water"), language: urdu)),
        "چ": NonArabicLetterSound(
            name: ForeignSound("چے", hindi: "चे", english: "chay"),
            vowels: vowels("چ", hindi: ["च", "चि", "चु"], english: ["chah", "chih", "choo"]),
            word: .init(sound: ForeignSound("چار", hindi: "चार", english: "char"),
                        transliteration: "chār", meaning: String(localized: "four"), language: urdu)),
        "ڤ": NonArabicLetterSound(
            name: ForeignSound("ڤے", turkish: "ve", english: "vay"),
            vowels: vowels("ڤ", turkish: ["va", "vi", "vu"], english: ["vah", "vih", "voo"]),
            word: .init(sound: ForeignSound("مرۆڤ", turkish: "mirov", english: "mirov"),
                        transliteration: "mirov", meaning: String(localized: "human being"), language: String(localized: "Kurdish"))),
        "گ": NonArabicLetterSound(
            name: ForeignSound("گَاف", hindi: "गाफ़", english: "gahf"),
            vowels: vowels("گ", hindi: ["ग", "गि", "गु"], english: ["gah", "gih", "goo"]),
            word: .init(sound: ForeignSound("گانا", hindi: "गाना", english: "gahna"),
                        transliteration: "gānā", meaning: String(localized: "song"), language: urdu)),
        "ڭ": NonArabicLetterSound(
            name: ForeignSound("ڭَاف", malay: "ngaf"),
            vowels: vowels("ڭ", malay: ["nga", "ngi", "ngu"]),
            word: .init(sound: ForeignSound("جاڭا", malay: "janga"),
                        transliteration: "janga", meaning: String(localized: "new"), language: String(localized: "Kazakh"))),
        "ژ": NonArabicLetterSound(
            name: ForeignSound("ژے", turkish: "je"),
            vowels: vowels("ژ", turkish: ["ja", "ji", "ju"]),
            word: .init(sound: ForeignSound("ژاله", turkish: "jale"),
                        transliteration: "zhāla", meaning: String(localized: "dew"), language: String(localized: "Persian"))),
        "ٹ": NonArabicLetterSound(
            name: ForeignSound("ٹے", hindi: "टे"),
            vowels: vowels("ٹ", hindi: ["ट", "टि", "टु"]),
            word: .init(sound: ForeignSound("ٹماٹر", hindi: "टमाटर"),
                        transliteration: "ṭamāṭar", meaning: String(localized: "tomato"), language: urdu)),
        "ڈ": NonArabicLetterSound(
            name: ForeignSound("ڈَال", hindi: "डाल"),
            vowels: vowels("ڈ", hindi: ["ड", "डि", "डु"]),
            word: .init(sound: ForeignSound("ڈاک", hindi: "डाक"),
                        transliteration: "ḍāk", meaning: String(localized: "mail"), language: urdu)),
        "ڑ": NonArabicLetterSound(
            name: ForeignSound("ڑے", hindi: "ड़े"),
            vowels: vowels("ڑ", hindi: ["ड़", "ड़ि", "ड़ु"]),
            word: .init(sound: ForeignSound("لڑکا", hindi: "लड़का"),
                        transliteration: "laṛkā", meaning: String(localized: "boy"), language: urdu)),
        "ں": NonArabicLetterSound(
            name: ForeignSound("نُون غُنَّہ", hindi: "नून ग़ुन्ना"),
            vowels: [],
            word: .init(sound: ForeignSound("ماں", hindi: "माँ"),
                        transliteration: "māṉ", meaning: String(localized: "mother"), language: urdu)),
        "ھ": NonArabicLetterSound(
            name: ForeignSound("دو چَشمی ہے", hindi: "दो चश्मी हे"),
            vowels: [],
            word: .init(sound: ForeignSound("بھائی", hindi: "भाई"),
                        transliteration: "bhāʾī", meaning: String(localized: "brother"), language: urdu)),
        "ے": NonArabicLetterSound(
            name: ForeignSound("بَڑی یے", hindi: "बड़ी ये"),
            vowels: [],
            word: .init(sound: ForeignSound("ہے", hindi: "है"),
                        transliteration: "hai", meaning: String(localized: "is"), language: urdu)),
    ]
}()

let numbers = [
    (number: "٠", name: "صِفر", transliteration: "ṣifr", englishNumber: "0"),
    (number: "١", name: "وَاحِد", transliteration: "wāḥid", englishNumber: "1"),
    (number: "٢", name: "اِثنَان", transliteration: "ithnān", englishNumber: "2"),
    (number: "٣", name: "ثَلَاثَة", transliteration: "thalāthah", englishNumber: "3"),
    (number: "٤", name: "أَربَعَة", transliteration: "arbaʿah", englishNumber: "4"),
    (number: "٥", name: "خَمسَة", transliteration: "khamsah", englishNumber: "5"),
    (number: "٦", name: "سِتَّة", transliteration: "sittah", englishNumber: "6"),
    (number: "٧", name: "سَبعَة", transliteration: "sabʿah", englishNumber: "7"),
    (number: "٨", name: "ثَمَانِيَة", transliteration: "thamāniyah", englishNumber: "8"),
    (number: "٩", name: "تِسعَة", transliteration: "tisʿah", englishNumber: "9"),
    (number: "١٠", name: "عَشَرَة", transliteration: "ʿasharah", englishNumber: "10")
]

/// Eleven and up, for the Arabic Numbers page's second section (2026-12-25): the two that are built
/// differently, the tens, a hundred and a thousand. An array of its own, so the alphabet's section and
/// everything that counts `numbers` stay the eleven numerals.
let largerNumbers = [
    (number: "١١", name: "أَحَدَ عَشَر", transliteration: "aḥada ʿashar", englishNumber: "11"),
    (number: "١٢", name: "اِثنَا عَشَر", transliteration: "ithnā ʿashar", englishNumber: "12"),
    (number: "٢٠", name: "عِشرُون", transliteration: "ʿishrūn", englishNumber: "20"),
    (number: "٣٠", name: "ثَلَاثُون", transliteration: "thalāthūn", englishNumber: "30"),
    (number: "٤٠", name: "أَربَعُون", transliteration: "arbaʿūn", englishNumber: "40"),
    (number: "٥٠", name: "خَمسُون", transliteration: "khamsūn", englishNumber: "50"),
    (number: "٦٠", name: "سِتُّون", transliteration: "sittūn", englishNumber: "60"),
    (number: "٧٠", name: "سَبعُون", transliteration: "sabʿūn", englishNumber: "70"),
    (number: "٨٠", name: "ثَمَانُون", transliteration: "thamānūn", englishNumber: "80"),
    (number: "٩٠", name: "تِسعُون", transliteration: "tisʿūn", englishNumber: "90"),
    (number: "١٠٠", name: "مِئَة", transliteration: "miʾah", englishNumber: "100"),
    (number: "١٠٠٠", name: "أَلف", transliteration: "alf", englishNumber: "1000")
]

/// Ordered a → i → u (fatha, kasra, damma) - the order these are taught in - and grouped in threes, which is
/// how `ArabicLetterView` chunks them into rows: short vowels, then tanween, then the long vowels and their
/// madd forms, each triple following the same a/i/u sequence.
///
/// Every mark carries its own root, because the root *is* the instruction: fatḥah is from "to open" (you open
/// your mouth), kasrah from "to break" (you break the jaw downward), ḍammah from "to gather" (you gather the
/// lips forward). Lengths are in ḥarakāt: a short vowel is 1 count, its long partner is 2, and a madd marked
/// with the squiggle (ٓ) is longer still.
let tashkeels: [Tashkeel] = [
    Tashkeel(
        english: "Fatha", arabic: "فَتحَة", tashkeelMark: "َ", transliteration: "a",
        root: "ف ت ح", rootMeaning: "to open",
        howTo: "Open your mouth and let out a short \"a\", as in \"cup\". The name says what to do: you open.",
        length: "1 count"
    ),
    Tashkeel(
        english: "Kasra", arabic: "كَسرَة", tashkeelMark: "ِ", transliteration: "i",
        root: "ك س ر", rootMeaning: "to break",
        howTo: "Break your jaw downward and lower the sound to a short \"i\", as in \"sit\". The mark is written below the letter, and the sound drops below too.",
        length: "1 count"
    ),
    Tashkeel(
        english: "Damma", arabic: "ضَمَّة", tashkeelMark: "ُ", transliteration: "u",
        root: "ض م م", rootMeaning: "to gather, to join together",
        howTo: "Gather your lips and point them forward into a short \"u\", as in \"put\".",
        length: "1 count"
    ),
    Tashkeel(
        english: "Alif", arabic: "أَلِف", tashkeelMark: "َا", transliteration: "ā",
        root: "ف ت ح", rootMeaning: "the stretched fatha",
        howTo: "A fatha followed by alif. Same open mouth, simply held: the stronger, extended version of the fatha.",
        length: "2 counts"
    ),
    Tashkeel(
        english: "Yaa", arabic: "يَاء", tashkeelMark: "ِي", transliteration: "ī",
        root: "ك س ر", rootMeaning: "the stretched kasra",
        howTo: "A kasra followed by yaa. The extended version of the kasra: \"ee\" as in \"see\".",
        length: "2 counts"
    ),
    Tashkeel(
        english: "Waaw", arabic: "وَاو", tashkeelMark: "ُو", transliteration: "ū",
        root: "ض م م", rootMeaning: "the stretched damma",
        howTo: "A damma followed by waaw. The extended version of the damma: \"oo\" as in \"moon\".",
        length: "2 counts"
    ),
    // Row order of the per-letter table (three marks to a row): the short vowels, then the long vowels
    // that stretch them, then the tanween that close them with a noon (user rule, 2026-09-15: the
    // tanween used to sit between the two, splitting the a/aa, i/ii, u/uu pairs across a row).
    Tashkeel(
        english: "Fathatayn", arabic: "فَتحَتَين", tashkeelMark: "ًا", transliteration: "an",
        root: "ف ت ح", rootMeaning: "two fathas",
        howTo: "Two fathas stacked. Say the fatha, then close it with an \"n\" sound: \"an\". The \"n\" is pronounced but never written as a letter.",
        length: "1 count, then the noon"
    ),
    Tashkeel(
        english: "Kasratayn", arabic: "كَسرَتَين", tashkeelMark: "ٍ", transliteration: "in",
        root: "ك س ر", rootMeaning: "two kasras",
        howTo: "Two kasras stacked. Say the kasra, then close it with an \"n\": \"in\".",
        length: "1 count, then the noon"
    ),
    Tashkeel(
        english: "Dammatayn", arabic: "ضَمَّتَين", tashkeelMark: "ٌ", transliteration: "un",
        root: "ض م م", rootMeaning: "two dammas",
        howTo: "Two dammas stacked. Say the damma, then close it with an \"n\": \"un\".",
        length: "1 count, then the noon"
    ),
    Tashkeel(
        english: "Dagger Alif", arabic: "أَلِف خَنجَرِيَّة", tashkeelMark: "\u{064E}\u{0670}\u{0640}", transliteration: "ā",
        root: "خ ن ج ر", rootMeaning: "dagger, for the small blade-like stroke",
        howTo: "A small vertical stroke standing in for a full alif. It sounds exactly like a long alif; only the writing is shorter.",
        length: "2 counts"
    ),
    Tashkeel(
        english: "Miniature Yaa", arabic: "يَاء صَغِيرَة", tashkeelMark: "ِۦ", transliteration: "ī",
        root: "ص غ ر", rootMeaning: "to be small",
        howTo: "A small yaa written above the line. It sounds exactly like a long yaa.",
        length: "2 counts"
    ),
    Tashkeel(
        english: "Miniature Waaw", arabic: "وَاو صَغِيرَة", tashkeelMark: "ُۥ", transliteration: "ū",
        root: "ص غ ر", rootMeaning: "to be small",
        howTo: "A small waaw written above the line. It sounds exactly like a long waaw.",
        length: "2 counts"
    ),
    // Alif + a COMBINING maddah (U+0653), exactly like the yaa and waaw madds below it. It used to be the
    // precomposed ALEF WITH MADDA ABOVE (U+0622), which the Quranic fonts draw in its isolated form - so it sat
    // detached from the letter it belongs to (شَ آ instead of شَآ).
    Tashkeel(
        english: "Alif Madd", arabic: "أَلِف مَدّ", tashkeelMark: "\u{064E}\u{0627}\u{0653}", transliteration: "āā",
        root: "م د د", rootMeaning: "to stretch, to extend",
        howTo: "The squiggle (ٓ) over the alif tells you to hold it well past the ordinary two counts. How long depends on which madd rule applies.",
        length: "4 to 6 counts"
    ),
    Tashkeel(
        english: "Yaa Madd", arabic: "يَاء مَدّ", tashkeelMark: "ِيٓ", transliteration: "īī",
        root: "م د د", rootMeaning: "to stretch, to extend",
        howTo: "The squiggle over the long yaa. Hold the \"ee\" well past two counts.",
        length: "4 to 6 counts"
    ),
    Tashkeel(
        english: "Waaw Madd", arabic: "وَاو مَدّ", tashkeelMark: "ُوٓ", transliteration: "ūū",
        root: "م د د", rootMeaning: "to stretch, to extend",
        howTo: "The squiggle over the long waaw. Hold the \"oo\" well past two counts.",
        length: "4 to 6 counts"
    ),
    // The small (superscript) forms, in the same a/i/u order. The dagger alif takes a maddah just as the
    // miniature yaa and waaw do - it was the one missing from the set. Like the plain dagger alif above, it
    // rides on a tatweel (ـ) rather than sitting on the letter, which is how it's shown in isolation.
    Tashkeel(
        english: "Small Alif Madd", arabic: "أَلِف خَنجَرِيَّة مَدّ", tashkeelMark: "\u{064E}\u{0670}\u{0653}\u{0640}", transliteration: "āā",
        root: "م د د", rootMeaning: "to stretch, to extend",
        howTo: "A dagger alif carrying the madd squiggle. Same sound as the full alif madd, written small.",
        length: "4 to 6 counts"
    ),
    Tashkeel(
        english: "Small Yaa Madd", arabic: "يَاء مَدّ صَغِيرَة", tashkeelMark: "ِۦٓ", transliteration: "īī",
        root: "م د د", rootMeaning: "to stretch, to extend",
        howTo: "A miniature yaa carrying the madd squiggle. Same sound as the full yaa madd, written small.",
        length: "4 to 6 counts"
    ),
    Tashkeel(
        english: "Small Waaw Madd", arabic: "وَاو مَدّ صَغِيرَة", tashkeelMark: "ُۥٓ", transliteration: "ūū",
        root: "م د د", rootMeaning: "to stretch, to extend",
        howTo: "A miniature waaw carrying the madd squiggle. Same sound as the full waaw madd, written small.",
        length: "4 to 6 counts"
    ),
    // The three alif maqsuurah forms, a → i → u order not applying here: they are one vowel written three ways,
    // bare, with the small alif above it, and with the small alif carrying the madd squiggle.
    Tashkeel(
        english: "Alif MaqSuurah", arabic: "أَلِف مَقصُورَة", tashkeelMark: "َى", transliteration: "ā",
        root: "ق ص ر", rootMeaning: "to shorten",
        howTo: "A yaa without dots doing the job of an alif at the end of a word. It is \"shortened\" only in how it is written; it still sounds like a long alif.",
        length: "2 counts"
    ),
    Tashkeel(
        english: "Alif MaqSuurah 2", arabic: "أَلِف مَقصُورَة بِأَلِف صَغِيرَة", tashkeelMark: "\u{0649}\u{0670}", transliteration: "ā",
        root: "ق ص ر", rootMeaning: "to shorten",
        howTo: "An alif maqsuurah with a small alif written above it, spelling out the long \"aa\" the dotless yaa is standing in for.",
        length: "2 counts"
    ),
    Tashkeel(
        english: "Alif MaqSuurah Madd", arabic: "أَلِف مَقصُورَة مَدّ", tashkeelMark: "\u{0649}\u{0670}\u{0653}", transliteration: "āā",
        root: "م د د", rootMeaning: "to stretch, to extend",
        howTo: "The same alif maqsuurah with the madd squiggle on top, so it is held well past two counts.",
        length: "4 to 6 counts"
    ),
    // Not vowel lengths at all: one doubles a letter, the other takes its vowel away.
    Tashkeel(
        english: "Shaddah", arabic: "شَدَّة", tashkeelMark: "ّ", transliteration: "",
        root: "ش د د", rootMeaning: "to make strong, to intensify",
        howTo: "Doubles the letter. Land on it and hold it, as in the double \"n\" of \"unnatural\". It is not a vowel, so it rides on top of one.",
        length: nil
    ),
    Tashkeel(
        english: "Sukuun 1", arabic: "سُكُون", tashkeelMark: "ْ", transliteration: "",
        root: "س ك ن", rootMeaning: "to be still, to be silent",
        howTo: "Marks a letter with no vowel after it. The mouth stops still on the letter: \"ab\", not \"aba\".",
        length: nil
    ),
    Tashkeel(
        english: "Sukuun 2", arabic: "سُكُون عُثمَانِيّ", tashkeelMark: "ۡ", transliteration: "",
        root: "س ك ن", rootMeaning: "to be still, to be silent",
        howTo: "The same sukuun, in the Uthmani script of the mushaf. Identical meaning, different shape.",
        length: nil
    )
]

// The favorite-letters accessor lives next to `LetterData` (not in Settings.swift) so the core settings
// file names no letter model type - it keeps only the raw `Data` @AppStorage backing. Same seam as the
// Quran accessors in SettingsQuran.swift.
extension Settings {
    /// Memoized: the alphabet rows call `isLetterFavorite` per row per render.
    private static var favoriteLettersCache: (data: Data, value: [LetterData])?
    /// A saved favorite is matched to this launch's table entry by its LETTER: the stored copy carries
    /// the id of the launch that saved it, and ids used to depend on which table was touched first,
    /// so a saved ب could render as پ and a second ب could be saved beside it (Quality Guide C8).
    var favoriteLetters: [LetterData] {
        get {
            if let cached = Self.favoriteLettersCache, cached.data == favoriteLetterData {
                return cached.value
            }
            let stored = UserDataRescue.decodeList(LetterData.self, from: favoriteLetterData,
                                                   key: "favoriteLetterData", decoder: Self.decoder) ?? []
            var seen = Set<String>()
            let decoded = stored.compactMap { saved -> LetterData? in
                guard seen.insert(saved.letter).inserted else { return nil }
                return Self.canonicalLetter(saved.letter) ?? saved
            }
            Self.favoriteLettersCache = (favoriteLetterData, decoded)
            return decoded
        }
        set {
            let encoded = (try? Self.encoder.encode(newValue)) ?? Data()
            Self.favoriteLettersCache = (encoded, newValue)
            favoriteLetterData = encoded
        }
    }

    func toggleLetterFavorite(letterData: LetterData) {
        withAnimation {
            if isLetterFavorite(letterData: letterData) {
                favoriteLetters.removeAll(where: { $0.letter == letterData.letter })
            } else {
                favoriteLetters.append(letterData)
            }
        }
    }

    func isLetterFavorite(letterData: LetterData) -> Bool {
        favoriteLetters.contains { $0.letter == letterData.letter }
    }

    /// This launch's table entry for a letter, from any of the three tables.
    private static func canonicalLetter(_ letter: String) -> LetterData? {
        standardArabicLetters.first { $0.letter == letter }
            ?? otherArabicLetters.first { $0.letter == letter }
            ?? nonArabicArabicScriptLetters.first { $0.letter == letter }
    }
}
