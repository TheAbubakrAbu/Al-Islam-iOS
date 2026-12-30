#if os(iOS) && HAS_QURAN
import SwiftUI

// What the Legend says about a riwayah besides its colors (Abu, 2026-12-28: "mention unique qiraah stuff in
// tajweed legend like basmallah and whatnot", and "when explaining what a unique rule is can u then explain what
// it is compared to hafs cause im a little confused by some of the rules").

// Hafs has the same section (Abu, 2026-12-30: "lists its own ways. Keep this for hafs alone too"): the words he reads
// against his own rules, each beside what the others do there. With the qiraat switched off his page names no other
// reader, as everywhere else in the app.

/// Something a riwayah does that no color on the page can show, and what is done there elsewhere.
struct QiraahOwnWay: Identifiable {
    let id: String
    let title: String
    let detail: String
    /// Hafs's way at the same place; nil where the two are alike.
    var hafs: String? = nil
    /// On Hafs's own page, what the others do at the same place.
    var others: String? = nil

    /// The ways of one riwayah, from what the qiraat guide's profiles say of it (`QiraatProfiles`).
    static func ways(of tag: String) -> [QiraahOwnWay] {
        let tag = Settings.Riwayah.canonicalTag(tag)
        guard tag != Settings.Riwayah.hafsTag else { return ofHafs }
        guard QiraatRoster.voice(tag) != nil else { return [] }
        return [betweenSurahs(tag), fatihah(tag), restingHamzah(tag), movedVowel(tag), twoHamzahs(tag), joinedMeem(tag),
                stopping(tag), openingLetters(tag), takbir(tag), ayahCount(tag)].compactMap { $0 }
    }

    private typealias R = Settings.Riwayah
    private static let abuJafar = [R.ibnWardan, R.ibnJammaz]
    private static let yaqub = [R.ruways, R.rawh]

    private static func betweenSurahs(_ tag: String) -> QiraahOwnWay? {
        let title = String(localized: "Between Two Surahs")
        let hafs = String(localized: "The basmalah, every time.")
        if QiraatSurahBridges.straight.contains(tag) {
            return .init(id: "surahs", title: title, detail: String(localized: "One surah runs straight into the next, with no basmalah. To begin a surah, it is read as everyone reads it."), hafs: hafs)
        }
        if QiraatSurahBridges.free.contains(tag) {
            return .init(id: "surahs", title: title, detail: String(localized: "Three ways are transmitted: the basmalah, a short pause without a breath, or running straight on."), hafs: hafs)
        }
        return .init(id: "surahs", title: title, detail: String(localized: "The basmalah, every time, as Hafs."), hafs: nil)
    }

    /// The Kufan and the Makkan counts number the basmalah of al-Fatihah; the others end an ayah after
    /// أَنعَمتَ عَلَيهِم instead (ad-Dani, al-Bayan).
    private static let numbersFatihah = [R.hafsTag, R.shubah, R.khalaf, R.khallad, R.abuHarith, R.duriKisai, R.ishaq, R.idris, R.buzzi, R.qunbul]

    private static func fatihah(_ tag: String) -> QiraahOwnWay? {
        let title = String(localized: "The Basmalah of al-Fatihah")
        if numbersFatihah.contains(tag) {
            return .init(id: "fatihah", title: title, detail: String(localized: "Numbered as the first ayah, as in Hafs."), hafs: nil)
        }
        return .init(id: "fatihah", title: title,
                     detail: String(localized: "Written without a number: the first ayah is ٱلۡحَمۡدُ لِلَّهِ, and an ayah ends after أَنۡعَمۡتَ عَلَيۡهِمۡ, so the surah still has seven."),
                     hafs: String(localized: "The basmalah is ayah 1."))
    }

    private static func restingHamzah(_ tag: String) -> QiraahOwnWay? {
        guard ([R.warsh, R.susi] + abuJafar).contains(tag) else { return nil }
        return .init(id: "hamzah", title: String(localized: "A Resting Hamzah"),
                     detail: String(localized: "Turned into a long vowel, يُومِنُونَ, in most such words."),
                     hafs: String(localized: "Sounded: يُؤۡمِنُونَ."))
    }

    private static func movedVowel(_ tag: String) -> QiraahOwnWay? {
        guard tag == R.warsh else { return nil }
        return .init(id: "naql", title: String(localized: "The Letter Before a Hamzah"),
                     detail: String(localized: "The resting letter before a hamzah takes its vowel, and the hamzah goes: قَدَ اَفۡلَحَ."),
                     hafs: String(localized: "Both are sounded: قَدۡ أَفۡلَحَ."))
    }

    private static func twoHamzahs(_ tag: String) -> QiraahOwnWay? {
        let title = String(localized: "Two Hamzahs That Meet")
        let hafs = String(localized: "Both are sounded in full: جَآءَ أَحَدٞ.")
        if [R.qaloon, R.buzzi, R.duri, R.susi].contains(tag) {
            return .init(id: "hamzahs", title: title, detail: String(localized: "Between two words, the first of two with a fathah is dropped: جَا أَحَدٞ."), hafs: hafs)
        }
        if ([R.warsh, R.qunbul, R.ruways] + abuJafar).contains(tag) {
            return .init(id: "hamzahs", title: title, detail: String(localized: "Between two words with the same vowel, the second is softened."), hafs: hafs)
        }
        return nil
    }

    private static func joinedMeem(_ tag: String) -> QiraahOwnWay? {
        guard tag == R.qaloon else { return nil }
        return .init(id: "meem", title: String(localized: "The Plural Meem"),
                     detail: String(localized: "It may rest or be joined with a waw: both are transmitted, and his mushaf prints it resting."),
                     hafs: String(localized: "It always rests: عَلَيۡهِمۡ."))
    }

    private static func stopping(_ tag: String) -> QiraahOwnWay? {
        let title = String(localized: "When You Stop")
        switch tag {
        case R.khalaf, R.khallad:
            return .init(id: "stop", title: title, detail: String(localized: "A hamzah in the word you stop on is eased: ٱلۡمُؤۡمِنُونَ is heard as al-muuminoon. The page still writes it."),
                         hafs: String(localized: "The hamzah is sounded at a stop too."))
        case R.hisham:
            return .init(id: "stop", title: title, detail: String(localized: "A hamzah at the very end of the word is eased. The page still writes it."),
                         hafs: String(localized: "The hamzah is sounded at a stop too."))
        case R.abuHarith, R.duriKisai:
            return .init(id: "stop", title: title, detail: String(localized: "The round ta tilts: ٱلۡجَنَّةَ is heard as al-jannih. No mark on the page shows it."),
                         hafs: String(localized: "A plain ha: al-jannah."))
        case R.ruways, R.rawh:
            return .init(id: "stop", title: title, detail: String(localized: "A soft ha is added to هُوَ and هِيَ, هُوَهۡ and هِيَهۡ, so that the vowel is heard."),
                         hafs: String(localized: "Nothing is added."))
        default: return nil
        }
    }

    private static func openingLetters(_ tag: String) -> QiraahOwnWay? {
        guard abuJafar.contains(tag) else { return nil }
        return .init(id: "letters", title: String(localized: "The Letters That Open a Surah"),
                     detail: String(localized: "A short pause without a breath after each letter: الٓمٓ is three letters set apart."),
                     hafs: String(localized: "The letters are read on, one into the next."))
    }

    private static func takbir(_ tag: String) -> QiraahOwnWay? {
        guard tag == R.buzzi else { return nil }
        return .init(id: "takbir", title: String(localized: "The Takbir at the End of the Quran"),
                     detail: String(localized: "Allahu Akbar between the surahs, from the end of ad-Duha to the end of the Quran, is transmitted through him."),
                     hafs: String(localized: "None, by the route this app follows."))
    }

    private static func ayahCount(_ tag: String) -> QiraahOwnWay? {
        guard let at = QiraatCountNumbers.rowTags.firstIndex(of: tag) else { return nil }
        let ayahs = QiraatTextAnalysis.rows[at].ayahs
        guard ayahs != QiraatTextAnalysis.hafsAyahs else { return nil }
        return .init(id: "ayahs", title: String(localized: "The Number of Ayahs"),
                     detail: String(localized: "\(ayahs.formatted()), ending some ayahs at other places. The words are the same."),
                     hafs: String(localized: "\(QiraatTextAnalysis.hafsAyahs.formatted())."))
    }

    // MARK: Hafs

    /// Who reads each of Hafs's words another way, by their own texts (`QiraatWordCountsTests` holds every list here to
    /// all twenty). The two ways he has himself, and what he does at a stop, are what the notes at the back of the
    /// Madinah mushaf and the Special Rules pages (`SpecialRule`) teach.
    enum OfTheOthers {
        /// Two hamzahs in full at 41:44, أَأَعجمي.
        static let bothHamzahs = [R.shubah, R.khalaf, R.khallad, R.abuHarith, R.duriKisai, R.rawh, R.ishaq, R.idris]
        /// A saad in both 2:245 and 7:69.
        static let saad = [R.qaloon, R.warsh, R.buzzi, R.shubah, R.abuHarith, R.duriKisai] + abuJafar + [R.rawh]
        /// A fathah on the daad of ضَعف (30:54); the rest have a dammah.
        static let fathah = [R.shubah, R.khalaf, R.khallad]
        /// The haa held long in فيه مهانا (25:69).
        static let longHaa = [R.buzzi, R.qunbul]
        /// More than a hundred words tilted, fully or slightly, as their texts were counted.
        static let tilt: [String] = {
            var words = [Int](repeating: 0, count: QiraatRoster.voices.count)
            for row in QiraatRuleCounts.rows where row.kind == QiraatRuleKind.lean.rawValue {
                for (index, count) in row.words.enumerated() where words.indices.contains(index) { words[index] += count }
            }
            return QiraatRoster.voices.filter { words[$0.index] >= 100 }.map(\.tag)
        }()
    }

    private static let ofHafs: [QiraahOwnWay] = {
        let readers = QiraatRoster.readers
        let unnumbered = QiraatRoster.voices.map(\.tag).filter { !numbersFatihah.contains($0) }
        let counts = QiraatTextAnalysis.rows.map(\.ayahs)
        return [
            .init(id: "surahs", title: String(localized: "Between Two Surahs"),
                  detail: String(localized: "The basmalah, every time. Only at-Tawbah opens without one."),
                  others: String(localized: "\(readers(QiraatSurahBridges.straight)) read straight on. \(readers(QiraatSurahBridges.free)) have three ways: the basmalah, a short pause, or straight on.")),
            .init(id: "fatihah", title: String(localized: "The Basmalah of al-Fatihah"),
                  detail: String(localized: "It is the first of the seven ayahs, and has its number."),
                  others: String(localized: "\(readers(unnumbered)) do not number it. Their first ayah is ٱلۡحَمۡدُ لِلَّهِ.")),
            .init(id: "sakt", title: String(localized: "A Pause Without a Breath"),
                  detail: String(localized: "In four places: عِوَجَاۜ (18:1), مَّرۡقَدِنَاۜ (36:52), مَنۡۜ رَاقٖ (75:27) and بَلۡۜ رَانَ (83:14)."),
                  others: String(localized: "No one else pauses there. They merge the last two: مَن رَّاقٖ, بَل رَّانَ.")),
            .init(id: "tilt", title: String(localized: "One Tilted Vowel"),
                  detail: String(localized: "The aa of مَجۡر۪ىٰهَا (11:41) leans toward ee. No other word of his does."),
                  others: String(localized: "\(readers(OfTheOthers.tilt)) tilt hundreds of words.")),
            .init(id: "eased", title: String(localized: "One Softened Hamzah"),
                  detail: String(localized: "The second hamzah of ءَا۬عۡجَمِيّٞ (41:44) is said lightly, between a hamzah and an alif."),
                  others: String(localized: "\(readers(OfTheOthers.bothHamzahs)) sound it in full.")),
            .init(id: "waw", title: String(localized: "A Waw for a Hamzah"),
                  detail: String(localized: "In كُفُوًا (112:4), and in هُزُوٗا wherever it comes."),
                  others: String(localized: "He is alone in this. The rest have a hamzah, as in كُفُؤًا.")),
            .init(id: "haa", title: String(localized: "The Haa of Three Words"),
                  detail: String(localized: "Held long in فِيهِۦ مُهَانًا (25:69), and with a dammah in أَنسَىٰنِيهُ (18:63) and عَلَيۡهُ ٱللَّهَ (48:10)."),
                  others: String(localized: "Only \(readers(OfTheOthers.longHaa)) holds the first one too. No one else has the dammah.")),
            .init(id: "lips", title: String(localized: "Rounded Lips"),
                  detail: String(localized: "On the noon of تَأۡمَ۬نَّا (12:11) the lips round for a dammah that is not heard, or a part of it is sounded."),
                  others: String(localized: "All do the same but \(readers(abuJafar)), who says a plain doubled noon.")),
            .init(id: "seen", title: String(localized: "Read as a Seen"),
                  detail: String(localized: "He says a seen, not a saad, in وَيَبۡصُۜطُ (2:245) and بَصۜۡطَةٗ (7:69). In ٱلۡمُصَۜيۡطِرُونَ (52:37) he may say either."),
                  others: String(localized: "\(readers(OfTheOthers.saad)) read the first two with a saad.")),
            .init(id: "vowels", title: String(localized: "One Word, Two Vowels"),
                  detail: String(localized: "The word ضَعۡفٖ comes three times in 30:54, and may be read with a fathah or a dammah."),
                  others: String(localized: "\(readers(OfTheOthers.fathah)) have the fathah, the rest the dammah.")),
            .init(id: "stop", title: String(localized: "When You Stop"),
                  detail: String(localized: "The word سَلَٰسِلَاْ (76:4) may end on its alif or on its laam, and ءَاتَىٰنِۦَ (27:36) on a long ee or on its noon.")),
            .init(id: "ayahs", title: String(localized: "The Number of Ayahs"),
                  detail: String(localized: "\(QiraatTextAnalysis.hafsAyahs.formatted())."),
                  others: String(localized: "From \((counts.min() ?? 0).formatted()) to \((counts.max() ?? 0).formatted()), ending some ayahs at other places. The words are the same.")),
        ]
    }()
}

/// A riwayah's own ways as rows of one card, for the foot of its page in the Legend.
struct QiraahOwnWaysCard: View {
    let tag: String
    /// Whether Hafs's rows say what the others do: only with the qiraat shown.
    var namesOthers = true

    var body: some View {
        let ways = QiraahOwnWay.ways(of: tag)
        VStack(alignment: .leading, spacing: 0) {
            ForEach(ways) { way in
                VStack(alignment: .leading, spacing: 4) {
                    Text(way.title)
                        .font(.subheadline.weight(.semibold))
                    QuotedArabicText(way.detail, .subheadline)
                    if let hafs = way.hafs { QiraahHafsLine(text: hafs) }
                    if namesOthers, let others = way.others { QiraahHafsLine(text: others, others: true) }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 11)
                .padding(.horizontal, 14)
                .accessibilityElement(children: .combine)
                if way.id != ways.last?.id { Divider().padding(.leading, 14) }
            }
        }
        .legendLeadSurface()
    }
}

/// The riwayah a page of the Legend is about, as the pill that names it everywhere: a tap opens its card.
struct LegendRiwayahPill: View {
    @Environment(\.appearance) private var appearance
    let tag: String

    var body: some View {
        QiraatReadersFlow(tags: [tag], accent: appearance.accent, compact: true)
            .fixedSize()
            .foregroundStyle(Color.primary)
            .textCase(nil)
    }
}

/// "Hafs" as a small pill, then what he does: under a rule another riwayah has of its own. On his own page the same
/// line says "Others", and what they do.
struct QiraahHafsLine: View {
    @Environment(\.appearance) private var appearance
    let text: String
    var others = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(others ? "Others" : "Hafs")
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(appearance.accent.opacity(0.14)))
            QuotedArabicText(text, .footnote)
                .foregroundStyle(Color.secondaryOnGlass)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

extension QiraahTajweedStore {
    /// What Hafs does where a print's rule stands, by the rule's key: the other half of `longDescriptions`.
    static let hafsBeside: [String: String] = [
        "khilaf_word": String(localized: "Another form of the word stands here. Tap a word in the reader, then Qiraat, to see both with their English."),
        "khilaf_harf": String(localized: "Another letter, dot or vowel stands here. Tap a word in the reader, then Qiraat, to see both with their English."),
        "idgham": String(localized: "Sounds the two letters apart: قَالَ رَبُّكَ, هَلۡ ثُوِّبَ. He merges only a few pairs, as in قَد تَّبَيَّنَ."),
        "imalah": String(localized: "A full aa. He tilts one word in the whole Quran, مَجۡر۪ىٰهَا (11:41)."),
        "imalah_taqlil": String(localized: "A full aa. He tilts one word in the whole Quran, مَجۡر۪ىٰهَا (11:41)."),
        "taqlil": String(localized: "A full aa: he never reads this slight tilt."),
        "silah_meem": String(localized: "The meem rests, with no waw after it: عَلَيۡهِمۡ."),
        "ha_dhamir": String(localized: "A kasrah in عَلَيۡهِمۡ, and the ha drawn out only between two vowelled letters, بِهِۦ: after a resting letter it is short, فِيهِ, but for فِيهِۦ مُهَانًا (25:69)."),
        "sakt": String(localized: "No pause here. He has four of his own: 18:1, 36:52, 75:27 and 83:14."),
        "ishmam_sad": String(localized: "A plain, heavy sad: ٱلصِّرَٰطَ."),
        "ghunnah_kha_ghayn": String(localized: "The noon is sounded clearly before these two letters, with no hum."),
        "madd_badal": String(localized: "Two counts, like any natural madd."),
        "madd_leen": String(localized: "Not stretched when reading on. Only stopping on the word lets him hold it."),
        "raa_muraqqaqah": String(localized: "Heavy, since the ra has a fathah or a dammah."),
        "lam_mughallazah": String(localized: "Light: his lam is heavy only in the name of Allah."),
        "tashdid_ta": String(localized: "One ta, not doubled: وَلَا تَيَمَّمُواْ."),
        "ibtida_wasl": String(localized: "Begins these words the same way. His mushaf only does not mark them."),
    ]
}
#endif
