import SwiftUI

/// A term of the graders' in a hadith's grade line, and what it means (Abu, 2026-12-24: "Explain what lighayri
/// means and all the other terms when I click on it"). The grade card lists the ones its hadith's verdicts use
/// (`HadithTermCard`), so "Ṣaḥīḥ li-ghayrihi" or "Isnād Ḥasan" is explained where it is read.
///
/// The meanings are the Science of Hadith article's (its glossary, and "The Words of the Verdict"), each in a
/// sentence or two. Jayyid is IslamQA's (126978: the scholars use it at times for the ḥasan), and "Ḥasan Ṣaḥīḥ"
/// is Ibn Ḥajar's reading (Nukhbat al-Fikar), which the article quotes.
enum HadithGradeTerm: Hashable {
    /// One of the four grades alone, in the words of the scale (`HadithVerdictTier`).
    case rung(HadithVerdictTier)
    case sahihThroughOthers, hasanThroughOthers, hasanSahih, veryDaif, batil, noBasis, qawi, jayyid
    /// Where else it stands: a verdict that names the two Ṣaḥīḥs, or their standard.
    case agreedUpon, bothSahihs, inBukhari, inMuslim, conditions
    /// Its wording against others'.
    case shadh, munkar, preserved
    /// Whose words it is.
    case marfoo, mawqoof, maqtoo, forceOfMarfoo
    /// Its chain.
    case isnad, matn, mutawaatir, connected, mursal, interrupted, muallaq, malool, unknown, reliable
    case corroborating, abridged

    var title: String {
        switch self {
        case .rung(let tier): return tier.title
        case .sahihThroughOthers: return String(localized: "Ṣaḥīḥ li-ghayrihi")
        case .hasanThroughOthers: return String(localized: "Ḥasan li-ghayrihi")
        case .hasanSahih: return String(localized: "Ḥasan Ṣaḥīḥ")
        case .veryDaif: return String(localized: "Very Ḍaʿīf")
        case .batil: return String(localized: "Bāṭil")
        case .noBasis: return String(localized: "No Basis")
        case .qawi: return String(localized: "Qawī")
        case .jayyid: return String(localized: "Jayyid")
        case .agreedUpon: return String(localized: "Agreed Upon")
        case .bothSahihs: return String(localized: "Al-Bukhārī and Muslim")
        case .inBukhari: return String(localized: "Sahih al-Bukhari")
        case .inMuslim: return String(localized: "Sahih Muslim")
        case .conditions: return String(localized: "The Conditions of al-Bukhārī and Muslim")
        case .shadh: return String(localized: "Shādh")
        case .munkar: return String(localized: "Munkar")
        case .preserved: return String(localized: "Preserved")
        case .marfoo: return HadithAttribution.marfoo.title
        case .mawqoof: return HadithAttribution.mawqoof.title
        case .maqtoo: return HadithAttribution.maqtoo.title
        case .forceOfMarfoo: return String(localized: "The Force of Marfūʿ")
        case .isnad: return String(localized: "Isnād")
        case .matn: return String(localized: "Matn")
        case .mutawaatir: return HadithNarrowness.mutawaatir.title
        case .connected: return String(localized: "Continuous")
        case .mursal: return String(localized: "Mursal")
        case .interrupted: return String(localized: "Munqaṭiʿ")
        case .muallaq: return String(localized: "Muʿallaq")
        case .malool: return String(localized: "Maʿlūl")
        case .unknown: return String(localized: "Unknown")
        case .reliable: return String(localized: "Thiqāt")
        case .corroborating: return String(localized: "Corroborating Evidence")
        case .abridged: return String(localized: "Mukhtaṣar")
        }
    }

    var arabic: String {
        switch self {
        case .rung(let tier): return tier.arabic
        case .sahihThroughOthers: return "صَحِيح لِغَيرِهِ"
        case .hasanThroughOthers: return "حَسَن لِغَيرِهِ"
        case .hasanSahih: return "حَسَن صَحِيح"
        case .veryDaif: return "ضَعِيف جِدًّا"
        case .batil: return "بَاطِل"
        case .noBasis: return "لَا أَصلَ لَهُ"
        case .qawi: return "قَوِيّ"
        case .jayyid: return "جَيِّد"
        case .agreedUpon: return "مُتَّفَقٌ عَلَيْهِ"
        case .bothSahihs: return "البُخَارِيّ وَمُسلِم"
        case .inBukhari: return "صَحِيح البُخَارِيّ"
        case .inMuslim: return "صَحِيح مُسلِم"
        case .conditions: return "شَرط الشَّيخَين"
        case .shadh: return "شَاذّ"
        case .munkar: return "مُنكَر"
        case .preserved: return "مَحفُوظ"
        case .marfoo: return HadithAttribution.marfoo.arabic
        case .mawqoof: return HadithAttribution.mawqoof.arabic
        case .maqtoo: return HadithAttribution.maqtoo.arabic
        case .forceOfMarfoo: return "لَهُ حُكمُ الرَّفع"
        case .isnad: return "إِسنَاد"
        case .matn: return "مَتن"
        case .mutawaatir: return HadithNarrowness.mutawaatir.arabic
        case .connected: return "مُتَّصِل"
        case .mursal: return "مُرسَل"
        case .interrupted: return "مُنقَطِع"
        case .muallaq: return "مُعَلَّق"
        case .malool: return "مَعلُول"
        case .unknown: return "مَجهُول"
        case .reliable: return "ثِقَات"
        case .corroborating: return "شَوَاهِد"
        case .abridged: return "مُختَصَر"
        }
    }

    var meaning: String {
        switch self {
        case .rung(let tier): return tier.meaning
        case .sahihThroughOthers: return String(localized: "“Authentic through others”: its own chain falls a little short of Ṣaḥīḥ, and other chains raise it.")
        case .hasanThroughOthers: return String(localized: "“Good through others”: its own chain is mildly weak, and other chains like it raise it to Ḥasan. Accepted.")
        case .hasanSahih: return String(localized: "Above Ḥasan alone: one of its chains is Ḥasan and another Ṣaḥīḥ, or its one chain stands between the two.")
        case .veryDaif: return String(localized: "“Very weak”, jiddan in Arabic: the fault is severe, so other chains do not raise it.")
        case .batil: return String(localized: "“False”: rejected outright, as severely weak or made up.")
        case .noBasis: return String(localized: "The scholars know of no chain for it.")
        case .qawi: return String(localized: "“Strong”: the grader accepts it, though the word is not one of the four grades.")
        case .jayyid: return String(localized: "“Good”: accepted. Scholars use the word at times for the Ḥasan.")
        case .agreedUpon: return String(localized: "Muttafaqun ʿalayh: al-Bukhārī and Muslim both narrated it, from the same Companion. The highest rank of the Ṣaḥīḥ.")
        case .bothSahihs: return String(localized: "It is in both of their books, whose connected hadiths the scholars accept as Ṣaḥīḥ. A number beside a name is its place there.")
        case .inBukhari: return String(localized: "It is in al-Bukhārī’s book, whose connected hadiths the scholars accept as Ṣaḥīḥ. A number beside the name is its place there.")
        case .inMuslim: return String(localized: "It is in Muslim’s book, whose connected hadiths the scholars accept as Ṣaḥīḥ. A number beside the name is its place there.")
        case .conditions: return String(localized: "Its narrators meet the standard the two set for their books. It does not say that the hadith is in them.")
        case .shadh: return String(localized: "“Irregular”: a reliable narrator contradicts one more reliable, or several.")
        case .munkar: return String(localized: "“Denounced”: a weak narrator contradicts reliable ones, or is alone with what he cannot be relied on for.")
        case .preserved: return String(localized: "Maḥfūẓ: the stronger wording, kept over the one that contradicts it.")
        case .marfoo: return HadithAttribution.marfoo.meaning
        case .mawqoof: return HadithAttribution.mawqoof.meaning
        case .maqtoo: return HadithAttribution.maqtoo.meaning
        case .forceOfMarfoo: return String(localized: "A Companion said it, but of something known only from the Prophet ﷺ, so it counts as his.")
        case .isnad: return String(localized: "The chain of narrators, also called the sanad. A grade given to it is for this one chain, not yet for the hadith as a whole.")
        case .matn: return String(localized: "The text of the hadith: the words the chain carries. A grade given to it is for the words.")
        case .mutawaatir: return HadithNarrowness.mutawaatir.definition
        case .connected: return String(localized: "Every narrator heard it from the one before, with no one missing between them.")
        case .mursal: return String(localized: "A Successor, of the generation after the Companions, tells it of the Prophet ﷺ without naming who told him.")
        case .interrupted: return String(localized: "“Interrupted”: a narrator is missing from its chain.")
        case .muallaq: return String(localized: "“Suspended”: the start of its chain, at the compiler’s end, is left out.")
        case .malool: return String(localized: "It has a hidden defect, found only by comparing its chains.")
        case .unknown: return String(localized: "Majhūl: the scholars do not know who the narrator was, or whether he can be relied on.")
        case .reliable: return String(localized: "“Trustworthy”: its narrators are upright and precise.")
        case .corroborating: return String(localized: "Other chains (ṭuruq) or other Companions’ narrations (shawāhid) with the same meaning, which support this one.")
        case .abridged: return String(localized: "“Abridged”: only part of the hadith is given there.")
        }
    }

    /// The grade a term belongs to, for its colour; nil for one that says nothing of strength.
    var tier: HadithVerdictTier? {
        switch self {
        case .rung(let tier): return tier
        case .sahihThroughOthers, .hasanSahih, .agreedUpon, .bothSahihs, .inBukhari, .inMuslim: return .sahih
        case .hasanThroughOthers: return .hasan
        case .veryDaif, .shadh, .munkar: return .daif
        case .batil, .noBasis: return .mawdoo
        default: return nil
        }
    }

    // MARK: Reading them off the verdicts

    /// What a hadith's verdicts leave to explain, in the order they are read, each once. `explained` is the grade
    /// the card has explained already, in its heading.
    static func terms(in verdicts: [String], explained: HadithVerdictTier? = nil) -> [HadithGradeTerm] {
        var seen: Set<HadithGradeTerm> = explained.map { [.rung($0)] } ?? []
        return verdicts.flatMap(read).filter { seen.insert($0).inserted }
    }

    /// The terms one verdict uses, its grade first. The packs' own letters are read ("Mauquf Sahih Lighairihi",
    /// "Sahih Isnaad Maqtu'"), as `HadithVerdictTier` reads them; `HadithGradeTermTests` holds this to every
    /// verdict on the shelf.
    static func read(_ verdict: String) -> [HadithGradeTerm] {
        let folded = verdict.foldingLatinDiacritics.lowercased().filter { !"'\u{2018}\u{2019}`\u{02BB}\u{02BC}".contains($0) }
        var text = " " + folded.split(whereSeparator: { !$0.isLetter }).joined(separator: " ") + " "
        func has(_ words: String) -> Bool { text.contains(" \(words) ") }
        /// Whether the words are there, and out of the text if so: "Sahih Muslim" is a book and no grade, and a
        /// man called Hasan or Muslim is neither.
        func take(_ phrases: String...) -> Bool {
            var found = false
            for phrase in phrases {
                // Twice in a row the two share a space, so the second is found on the next pass.
                while has(phrase) {
                    text = text.replacingOccurrences(of: " \(phrase) ", with: " | ")
                    found = true
                }
            }
            return found
        }
        func write(_ spellings: [String], as word: String) {
            for spelling in spellings { text = text.replacingOccurrences(of: " \(spelling) ", with: " \(word) ") }
        }
        write(["al bukhari", "albukhari", "bukhaari"], as: "bukhari")
        write(["lighairihi", "li ghairihi", "li ghairih", "li ghayrihi"], as: "lighayrihi")
        _ = take("al hasan", "hasan bin", "hasan ibn", "muslim bin", "muslim ibn")

        var grades: [HadithGradeTerm] = [], rest: [HadithGradeTerm] = []
        func add(_ term: HadithGradeTerm, if found: Bool) { if found { rest.append(term) } }

        let conditions = take("conditions of bukhari and muslim", "conditions of bukhari", "conditions of muslim")
        let agreed = take("agreed upon", "muttafaqun alayh", "muttafaqun alay")
        let bukhari = has("bukhari"), muslim = has("muslim")
        // "Sahih Muslim" is his book; in "Sahih, Muslim (627)" the first word is the grade.
        if folded.contains("sahih bukhari") { _ = take("sahih bukhari") }
        if folded.contains("sahih muslim") { _ = take("sahih muslim") }

        if take("sahih lighayrihi") { grades.append(.sahihThroughOthers) }
        if take("hasan lighayrihi") { grades.append(.hasanThroughOthers) }
        if folded.contains("hasan sahih"), take("hasan sahih") { grades.append(.hasanSahih) }
        let veryDaif = take("very daif", "very weak", "daif jiddan", "jiddan")
        if veryDaif { grades.append(.veryDaif) }
        if has("batil") { grades.append(.batil) }
        if has("no basis") || has("la asla") { grades.append(.noBasis) }
        if has("sahih") { grades.append(.rung(.sahih)) }
        if has("hasan") { grades.append(.rung(.hasan)) }
        if !veryDaif, has("daif") || has("deef") || has("daeef") || has("weak") { grades.append(.rung(.daif)) }
        if ["mawdu", "maudu", "mawdoo", "fabricat"].contains(where: { text.contains(" \($0)") }) { grades.append(.rung(.mawdoo)) }
        if has("qawi") { grades.append(.qawi) }
        if has("jayyid") { grades.append(.jayyid) }

        add(.agreedUpon, if: agreed)
        add(.bothSahihs, if: bukhari && muslim && !agreed)
        add(.inBukhari, if: bukhari && !muslim)
        add(.inMuslim, if: muslim && !bukhari)
        add(.conditions, if: conditions)
        add(.shadh, if: has("shadh"))
        add(.munkar, if: has("munkar"))
        add(.preserved, if: has("preserved"))
        let force = take("force of marfu")
        add(.mawqoof, if: has("mauquf") || has("mawquf") || has("mawqoof"))
        add(.maqtoo, if: has("maqtu"))
        add(.marfoo, if: has("marfu") || has("marfoo"))
        add(.forceOfMarfoo, if: force)
        add(.isnad, if: ["isnaad", "isnad", "isnads", "sanad", "chain"].contains(where: has))
        add(.matn, if: has("matn"))
        add(.mutawaatir, if: has("mutawatir"))
        add(.connected, if: has("continuous"))
        add(.mursal, if: has("mursal"))
        add(.interrupted, if: has("munqati") || has("interrupted"))
        add(.muallaq, if: has("muallaq"))
        add(.malool, if: has("malool") || has("defected"))
        add(.unknown, if: has("unknown") || has("not known"))
        add(.reliable, if: has("thiqat"))
        add(.corroborating, if: has("corroborating") || has("supporting reports") || has("other reports") || has("other isnads")
            || text.contains("shawahid") || text.contains("bituruq"))
        add(.abridged, if: has("mukhtasar"))
        return grades + rest
    }
}
