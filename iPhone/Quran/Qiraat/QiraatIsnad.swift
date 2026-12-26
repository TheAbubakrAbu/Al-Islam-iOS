#if os(iOS)
import SwiftUI

// The chains of transmission (isnad) of the ten readings: from the Prophet ﷺ down through the
// Companions, the Successors who taught each imam, the imam himself, the links between him and his
// two narrators, the narrators, and the students who carried each narration on (the turuq of
// al-Shatibiyyah and al-Durrah). Drawn as a diagram on the narrator and imam pages and on the
// Qiraat guide, and rendered to a shareable image.
//
// SOURCING. The links are the standard ones of the classical record (Ibn al-Jazari's al-Nashr and
// Ghayat al-Nihayah, al-Dani's al-Taysir, and the turuq of al-Shatibiyyah and al-Durrah), kept
// consistent with the death years the app already ships in `Settings.Riwayah` and `QiraatProfiles`.
// Where a narrator's students are not listed with confidence, the layer is simply left out.

// The model (IsnadNode, IsnadLayer, IsnadBranch, IsnadChain), the diagram and the share button
// live in Islam/Content/IsnadDiagram.swift, which the articles share (2026-10-27).

enum QiraatIsnad {
    // MARK: - Dates

    // Every death year in both calendars (Abu, 2026-11-30: "mention dates too both CE AND AH"), as the
    // profiles write theirs: "d. 130 AH (748 CE)". An AH year runs 354 days and nearly always straddles two
    // CE years, so `ce` names one year only where the app already gives one for the man (QiraatProfiles,
    // the Sahabah and Salaf library), where his death month is well documented, or where the AH year lies
    // within a week of one CE year; otherwise both ("747–48").

    /// "d. 130 AH (747–48 CE)".
    static func died(_ ah: Int, _ ce: String) -> String {
        diedText(String(ah), ce)
    }

    /// The same for text that is not one year: two men's years side by side ("170 / 148").
    static func diedText(_ ah: String, _ ce: String) -> String {
        String(localized: "d. \(ah.localizedDigits) AH (\(ce.localizedDigits) CE)")
    }

    /// A group's deaths, the earliest to the latest (Abu, 2026-12-01: "if theres multiple people provide a
    /// range of dates for them"): "d. 30–61 AH (650–680 CE)", the CE from the first year the earliest
    /// could have died in to the last the latest could. One year where they all died in it; "" where
    /// none has a year.
    static func diedRange(_ people: [IsnadNode]) -> String {
        let years = people.compactMap { person in person.diedAH.map { (ah: $0, ce: person.diedCE ?? "") } }
        guard let first = years.min(by: { $0.ah < $1.ah }), let last = years.max(by: { $0.ah < $1.ah }) else { return "" }
        guard first.ah != last.ah else { return died(first.ah, first.ce) }
        let ah = (String(first.ah).localizedDigits, String(last.ah).localizedDigits)
        guard let earliest = years.compactMap({ ceBounds($0.ce)?.lower }).min(),
              let latest = years.compactMap({ ceBounds($0.ce)?.upper }).max() else {
            return String(localized: "d. \(ah.0)–\(ah.1) AH")
        }
        return String(localized: "d. \(ah.0)–\(ah.1) AH (\(String(earliest).localizedDigits)–\(String(latest).localizedDigits) CE)")
    }

    /// The years a CE string spans: "747–48" is 747 to 748, "899" is 899 alone.
    static func ceBounds(_ ce: String) -> (lower: Int, upper: Int)? {
        let parts = ce.split(separator: "–")
        guard let first = parts.first, let lower = Int(first) else { return nil }
        guard parts.count > 1, let tail = Int(parts[1]) else { return (lower, lower) }
        var scale = 1
        for _ in parts[1] { scale *= 10 }
        var upper = lower - lower % scale + tail
        if upper < lower { upper += scale }
        return (lower, upper)
    }

    /// An approximate year: "d. c. 70 AH (c. 689 CE)", the CE the larger part of that AH year.
    static func diedAbout(_ ah: Int, _ ce: String) -> String {
        String(localized: "d. c. \(String(ah).localizedDigits) AH (c. \(ce.localizedDigits) CE)")
    }

    // MARK: - The people

    static let prophet = IsnadNode(name: "Prophet Muḥammad ﷺ", arabic: "رَسُولُ اللَّهِ ﷺ", detail: died(11, "632"), role: .prophet)

    enum Companion: String, CaseIterable {
        case ubayy, zayd, uthman, ali, ibnMasud, ibnAbbas, abuHurayrah, ibnAyyash, ibnSaib, umar, abuMusa, abuDarda, husayn

        var node: IsnadNode {
            switch self {
            case .ubayy: return IsnadNode(name: "Ubayy ibn Kaʿb", arabic: "أُبَيُّ بنُ كَعبٍ", detail: died(30, "650–51"), role: .companion, diedAH: 30, diedCE: "650–51")
            case .zayd: return IsnadNode(name: "Zayd ibn Thābit", arabic: "زَيدُ بنُ ثَابِتٍ", detail: died(45, "665"), role: .companion, diedAH: 45, diedCE: "665")
            case .uthman: return IsnadNode(name: "ʿUthmān ibn ʿAffān", arabic: "عُثمَانُ بنُ عَفَّانَ", detail: died(35, "656"), role: .companion, diedAH: 35, diedCE: "656")
            case .ali: return IsnadNode(name: "ʿAlī ibn Abī Ṭālib", arabic: "عَلِيُّ بنُ أَبِي طَالِبٍ", detail: died(40, "661"), role: .companion, diedAH: 40, diedCE: "661")
            case .ibnMasud: return IsnadNode(name: "ʿAbdullāh ibn Masʿūd", arabic: "عَبدُ اللَّهِ بنُ مَسعُودٍ", detail: died(32, "653"), role: .companion, diedAH: 32, diedCE: "653")
            case .ibnAbbas: return IsnadNode(name: "ʿAbdullāh ibn ʿAbbās", arabic: "عَبدُ اللَّهِ بنُ عَبَّاسٍ", detail: died(68, "687"), role: .companion, diedAH: 68, diedCE: "687")
            case .abuHurayrah: return IsnadNode(name: "Abū Hurayrah", arabic: "أَبُو هُرَيرَةَ", detail: died(59, "679"), role: .companion, diedAH: 59, diedCE: "679")
            case .ibnAyyash: return IsnadNode(name: "ʿAbdullāh ibn ʿAyyāsh", arabic: "عَبدُ اللَّهِ بنُ عَيَّاشٍ", detail: died(64, "683–84"), role: .companion, diedAH: 64, diedCE: "683–84")
            case .ibnSaib: return IsnadNode(name: "ʿAbdullāh ibn as-Sāʾib", arabic: "عَبدُ اللَّهِ بنُ السَّائِبِ", detail: diedAbout(70, "689"), role: .companion, diedAH: 70, diedCE: "689")
            case .umar: return IsnadNode(name: "ʿUmar ibn al-Khaṭṭāb", arabic: "عُمَرُ بنُ الخَطَّابِ", detail: died(23, "644"), role: .companion, diedAH: 23, diedCE: "644")
            case .abuMusa: return IsnadNode(name: "Abū Mūsā al-Ashʿarī", arabic: "أَبُو مُوسَى الأَشعَرِيُّ", detail: died(44, "664–65"), role: .companion, diedAH: 44, diedCE: "664–65")
            case .abuDarda: return IsnadNode(name: "Abū ad-Dardāʾ", arabic: "أَبُو الدَّردَاءِ", detail: died(32, "652–53"), role: .companion, diedAH: 32, diedCE: "652–53")
            case .husayn: return IsnadNode(name: "al-Ḥusayn ibn ʿAlī", arabic: "الحُسَينُ بنُ عَلِيٍّ", detail: died(61, "680"), role: .companion, diedAH: 61, diedCE: "680")
            }
        }

        /// The name the tree of the ten writes in a group's list ("Ubayy", "Ibn Mas'ud").
        var short: String {
            switch self {
            case .ubayy: return "Ubayy"
            case .zayd: return "Zayd"
            case .uthman: return "ʿUthmān"
            case .ali: return "ʿAlī"
            case .ibnMasud: return "Ibn Masʿūd"
            case .ibnAbbas: return "Ibn ʿAbbās"
            case .abuHurayrah: return "Abū Hurayrah"
            case .ibnAyyash: return "Ibn ʿAyyāsh"
            case .ibnSaib: return "Ibn as-Sāʾib"
            case .umar: return "ʿUmar"
            case .abuMusa: return "Abū Mūsā"
            case .abuDarda: return "Abū ad-Dardāʾ"
            case .husayn: return "al-Ḥusayn"
            }
        }
    }

    /// An imam's side of the chain: the Successors he read on, and the Companions they read on.
    struct ImamChain {
        let teachers: [IsnadNode]
        let companions: [Companion]
    }

    /// A narrator's side: the links between him and the imam (empty when he read on the imam
    /// himself), and the students who carried his narration on.
    struct NarratorChain {
        let links: [IsnadNode]
        let students: [IsnadNode]
    }

    private static func successor(_ name: String, _ arabic: String, _ ah: Int, _ ce: String, about: Bool = false) -> IsnadNode {
        IsnadNode(name: name, arabic: arabic, detail: about ? diedAbout(ah, ce) : died(ah, ce), role: .successor,
                  diedAH: ah, diedCE: ce)
    }

    private static func link(_ name: String, _ arabic: String, _ died: String) -> IsnadNode {
        IsnadNode(name: name, arabic: arabic, detail: died, role: .link)
    }

    private static func student(_ name: String, _ arabic: String, _ died: String) -> IsnadNode {
        IsnadNode(name: name, arabic: arabic, detail: died, role: .student)
    }

    static let imamChains: [String: ImamChain] = [
        Settings.Riwayah.nafiTeacher: ImamChain(
            teachers: [
                successor("Abū Jaʿfar Yazīd ibn al-Qaʿqāʿ", "أَبُو جَعفَرٍ يَزِيدُ بنُ القَعقَاعِ", 130, "748"),
                successor("ʿAbd ar-Raḥmān al-Aʿraj", "عَبدُ الرَّحمَنِ الأَعرَجُ", 117, "735–36"),
                successor("Shaybah ibn Niṣāḥ", "شَيبَةُ بنُ نِصَاحٍ", 130, "747–48"),
                successor("Muslim ibn Jundub", "مُسلِمُ بنُ جُندُبٍ", 106, "724–25"),
                successor("Yazīd ibn Rūmān", "يَزِيدُ بنُ رُومَانَ", 130, "747–48"),
            ],
            companions: [.ubayy, .zayd, .umar, .ibnAbbas, .abuHurayrah, .ibnAyyash]
        ),
        Settings.Riwayah.ibnKathirTeacher: ImamChain(
            teachers: [
                successor("Mujāhid ibn Jabr", "مُجَاهِدُ بنُ جَبرٍ", 104, "722"),
                successor("Dirbās, mawlā of Ibn ʿAbbās", "دِربَاسٌ مَولَى ابنِ عَبَّاسٍ", 100, "719", about: true),
            ],
            companions: [.ibnSaib, .ibnAbbas, .ubayy, .zayd, .umar]
        ),
        Settings.Riwayah.abiAmrTeacher: ImamChain(
            teachers: [
                successor("Mujāhid ibn Jabr", "مُجَاهِدُ بنُ جَبرٍ", 104, "722"),
                successor("Saʿīd ibn Jubayr", "سَعِيدُ بنُ جُبَيرٍ", 95, "714"),
                successor("Abū Jaʿfar al-Madanī", "أَبُو جَعفَرٍ المَدَنِيُّ", 130, "748"),
                successor("al-Ḥasan al-Baṣrī", "الحَسَنُ البَصرِيُّ", 110, "728"),
                successor("Yaḥyā ibn Yaʿmar", "يَحيَى بنُ يَعمَرَ", 129, "746–47"),
                successor("Naṣr ibn ʿĀṣim", "نَصرُ بنُ عَاصِمٍ", 89, "707–08"),
            ],
            companions: [.umar, .uthman, .ali, .ibnMasud, .abuMusa, .ibnAbbas, .ubayy, .zayd, .abuHurayrah]
        ),
        Settings.Riwayah.ibnAmirTeacher: ImamChain(
            teachers: [
                successor("al-Mughīrah ibn Abī Shihāb", "المُغِيرَةُ بنُ أَبِي شِهَابٍ", 91, "709–10"),
            ],
            companions: [.abuDarda, .uthman]
        ),
        Settings.Riwayah.asimTeacher: ImamChain(
            teachers: [
                successor("Abū ʿAbd ar-Raḥmān as-Sulamī", "أَبُو عَبدِ الرَّحمَنِ السُّلَمِيُّ", 74, "693–94"),
                successor("Zirr ibn Ḥubaysh", "زِرُّ بنُ حُبَيشٍ", 82, "701–02"),
                successor("Abū ʿAmr ash-Shaybānī", "أَبُو عَمرٍو الشَّيبَانِيُّ", 95, "713–14"),
            ],
            companions: [.uthman, .ali, .ibnMasud, .ubayy, .zayd]
        ),
        Settings.Riwayah.hamzahTeacher: ImamChain(
            teachers: [
                successor("Sulaymān al-Aʿmash", "سُلَيمَانُ الأَعمَشُ", 148, "765–66"),
                successor("Ḥumrān ibn Aʿyan", "حُمرَانُ بنُ أَعيَنَ", 130, "747–48"),
                successor("Ibn Abī Laylā", "مُحَمَّدُ بنُ أَبِي لَيلَى", 148, "765–66"),
                successor("Jaʿfar aṣ-Ṣādiq", "جَعفَرٌ الصَّادِقُ", 148, "765"),
            ],
            companions: [.uthman, .ali, .ubayy, .zayd, .ibnMasud, .husayn]
        ),
        Settings.Riwayah.kisaiTeacher: ImamChain(
            teachers: [
                successor("Ḥamzah az-Zayyāt", "حَمزَةُ الزَّيَّاتُ", 156, "773"),
                successor("ʿĪsā ibn ʿUmar al-Hamadānī", "عِيسَى بنُ عُمَرَ الهَمَدَانِيُّ", 156, "772–73"),
                successor("Ibn Abī Laylā", "مُحَمَّدُ بنُ أَبِي لَيلَى", 148, "765–66"),
                successor("Abū Bakr ibn ʿAyyāsh (Shuʿbah)", "أَبُو بَكرِ بنُ عَيَّاشٍ", 193, "808–09"),
            ],
            companions: [.umar, .uthman, .ali, .ubayy, .zayd, .ibnMasud, .ibnAbbas, .abuHurayrah, .husayn]
        ),
        Settings.Riwayah.abiJafarTeacher: ImamChain(
            teachers: [],
            companions: [.ibnAyyash, .ibnAbbas, .abuHurayrah, .ubayy, .zayd]
        ),
        Settings.Riwayah.yaqubTeacher: ImamChain(
            teachers: [
                successor("Sallām ibn Sulaymān aṭ-Ṭawīl", "سَلَّامُ بنُ سُلَيمَانَ الطَّوِيلُ", 171, "787–88"),
                successor("Shihāb ibn Shurnufah", "شِهَابُ بنُ شُرنُفَةَ", 162, "778–79"),
                successor("Mahdī ibn Maymūn", "مَهدِيُّ بنُ مَيمُونٍ", 171, "787–88"),
            ],
            companions: [.umar, .uthman, .ali, .ubayy, .zayd, .ibnMasud, .abuMusa, .ibnAbbas, .abuHurayrah]
        ),
        Settings.Riwayah.khalafAshirTeacher: ImamChain(
            teachers: [
                // Khalaf read on Sulaym, al-A'sha and Abu Zayd al-Ansari; Shu'bah's reading reached him
                // through al-A'sha and Yahya ibn Adam, not by reading on Shu'bah (Ghayat an-Nihayah, his entry).
                successor("Sulaym ibn ʿĪsā", "سُلَيمُ بنُ عِيسَى", 188, "803–04"),
                successor("Yaʿqūb ibn Khalīfah al-Aʿshā", "يَعقُوبُ بنُ خَلِيفَةَ الأَعشَى", 200, "816", about: true),
                successor("Abū Zayd Saʿīd ibn Aws al-Anṣārī", "أَبُو زَيدٍ سَعِيدُ بنُ أَوسٍ الأَنصَارِيُّ", 215, "830–31"),
            ],
            companions: [.uthman, .ali, .ibnMasud, .zayd, .ubayy, .husayn]
        ),
    ]

    static let narratorChains: [String: NarratorChain] = [
        // Asim
        Settings.Riwayah.hafsTag: NarratorChain(links: [], students: [
            student("ʿUbayd ibn aṣ-Ṣabbāḥ", "عُبَيدُ بنُ الصَّبَّاحِ", died(235, "849–50")),
            student("ʿAmr ibn aṣ-Ṣabbāḥ", "عَمرُو بنُ الصَّبَّاحِ", died(221, "836")),
        ]),
        Settings.Riwayah.shubah: NarratorChain(links: [], students: [
            student("Yaḥyā ibn Ādam", "يَحيَى بنُ آدَمَ", died(203, "818–19")),
            student("Yaḥyā al-ʿUlaymī", "يَحيَى العُلَيمِيُّ", died(243, "857–58")),
        ]),
        // Nafi
        Settings.Riwayah.warsh: NarratorChain(links: [], students: [
            student("Abū Yaʿqūb al-Azraq", "أَبُو يَعقُوبَ الأَزرَقُ", died(240, "854–55")),
            // A student who read on Warsh himself; al-Asbahani (d. 296) took the riwayah from Warsh's students.
            student("Yūnus ibn ʿAbd al-Aʿlā", "يُونُسُ بنُ عَبدِ الأَعلَى", died(264, "877–78")),
        ]),
        Settings.Riwayah.qaloon: NarratorChain(links: [], students: [
            student("Abū Nashīṭ Muḥammad ibn Hārūn", "أَبُو نَشِيطٍ مُحَمَّدُ بنُ هَارُونَ", died(258, "871–72")),
            student("Aḥmad al-Ḥulwānī", "أَحمَدُ الحُلوَانِيُّ", died(250, "864–65")),
        ]),
        // Ibn Kathir
        Settings.Riwayah.buzzi: NarratorChain(links: [
            link("ʿIkrimah ibn Sulaymān", "عِكرِمَةُ بنُ سُلَيمَانَ", diedAbout(200, "816")),
            link("Ismāʿīl al-Qusṭ and Shibl ibn ʿAbbād", "إِسمَاعِيلُ القُسطُ وَشِبلُ بنُ عَبَّادٍ", diedText("170 / 148", "786–87 / 765–66")),
        ], students: [
            student("Abū Rabīʿah Muḥammad ibn Isḥāq", "أَبُو رَبِيعَةَ مُحَمَّدُ بنُ إِسحَاقَ", died(294, "906–07")),
            student("Ibn al-Ḥubāb", "ابنُ الحُبَابِ", died(301, "913–14")),
        ]),
        Settings.Riwayah.qunbul: NarratorChain(links: [
            link("Aḥmad al-Qawwās", "أَحمَدُ القَوَّاسُ", died(240, "854–55")),
            link("Abū al-Ikhrīṭ Wahb ibn Wāḍiḥ", "أَبُو الإِخرِيطِ وَهبُ بنُ وَاضِحٍ", died(190, "805–06")),
            link("Ismāʿīl al-Qusṭ", "إِسمَاعِيلُ القُسطُ", died(170, "786–87")),
        ], students: [
            student("Ibn Mujāhid", "ابنُ مُجَاهِدٍ", died(324, "936")),
            student("Ibn Shanabūdh", "ابنُ شَنَبُوذَ", died(328, "939–40")),
        ]),
        // Abu Amr
        Settings.Riwayah.duri: NarratorChain(links: [
            link("Yaḥyā al-Yazīdī", "يَحيَى اليَزِيدِيُّ", died(202, "817–18")),
        ], students: [
            student("Abū az-Zaʿrāʾ ibn ʿAbdūs", "أَبُو الزَّعرَاءِ ابنُ عَبدُوسٍ", diedAbout(280, "893")),
            student("Abū Jaʿfar ibn Faraḥ", "أَبُو جَعفَرٍ ابنُ فَرَحٍ", died(303, "915–16")),
        ]),
        Settings.Riwayah.susi: NarratorChain(links: [
            link("Yaḥyā al-Yazīdī", "يَحيَى اليَزِيدِيُّ", died(202, "817–18")),
        ], students: [
            student("Abū ʿImrān Mūsā ibn Jarīr", "أَبُو عِمرَانَ مُوسَى بنُ جَرِيرٍ", died(316, "928–29")),
            student("Ibn Jumhūr", "ابنُ جُمهُورٍ", diedAbout(300, "913")),
        ]),
        // Ibn Amir
        Settings.Riwayah.hisham: NarratorChain(links: [
            link("Ayyūb ibn Tamīm", "أَيُّوبُ بنُ تَمِيمٍ", died(198, "813–14")),
            link("Yaḥyā adh-Dhimārī", "يَحيَى الذِّمَارِيُّ", died(145, "762–63")),
        ], students: [
            student("Aḥmad al-Ḥulwānī", "أَحمَدُ الحُلوَانِيُّ", died(250, "864–65")),
        ]),
        Settings.Riwayah.ibnDhakwan: NarratorChain(links: [
            link("Ayyūb ibn Tamīm", "أَيُّوبُ بنُ تَمِيمٍ", died(198, "813–14")),
            link("Yaḥyā adh-Dhimārī", "يَحيَى الذِّمَارِيُّ", died(145, "762–63")),
        ], students: [
            student("Hārūn al-Akhfash", "هَارُونُ الأَخفَشُ", died(292, "904–05")),
            student("aṣ-Ṣūrī", "الصُّورِيُّ", died(307, "919–20")),
        ]),
        // Hamzah
        Settings.Riwayah.khalaf: NarratorChain(links: [
            link("Sulaym ibn ʿĪsā", "سُلَيمُ بنُ عِيسَى", died(188, "803–04")),
        ], students: [
            student("Idrīs al-Ḥaddād", "إِدرِيسُ الحَدَّادُ", died(292, "904–05")),
        ]),
        Settings.Riwayah.khallad: NarratorChain(links: [
            link("Sulaym ibn ʿĪsā", "سُلَيمُ بنُ عِيسَى", died(188, "803–04")),
        ], students: [
            student("Ibn Shādhān al-Jawharī", "ابنُ شَاذَانَ الجَوهَرِيُّ", died(286, "899")),
            student("al-Qāsim al-Wazzān", "القَاسِمُ الوَزَّانُ", diedAbout(290, "903")),
        ]),
        // al-Kisai
        Settings.Riwayah.abuHarith: NarratorChain(links: [], students: [
            student("Muḥammad ibn Yaḥyā al-Kisāʾī", "مُحَمَّدُ بنُ يَحيَى الكِسَائِيُّ", died(288, "901")),
            student("Salamah ibn ʿĀṣim", "سَلَمَةُ بنُ عَاصِمٍ", diedAbout(270, "884")),
        ]),
        Settings.Riwayah.duriKisai: NarratorChain(links: [], students: [
            student("Jaʿfar an-Naṣībī", "جَعفَرٌ النَّصِيبِيُّ", died(307, "919–20")),
            student("Abū ʿUthmān aḍ-Ḍarīr", "أَبُو عُثمَانَ الضَّرِيرُ", diedAbout(290, "903")),
        ]),
        // Abu Ja'far
        // The Durrah's routes (al-Fadl ibn Shadhan and Hibat Allah for Ibn Wardan, al-Hashimi and
        // ad-Duri for Ibn Jammaz) reach the narrator through these students, a generation or two
        // down, so the students drawn are the ones who read on the narrator himself.
        Settings.Riwayah.ibnWardan: NarratorChain(links: [], students: [
            student("Qālūn", "قَالُون", died(220, "835")),
        ]),
        Settings.Riwayah.ibnJammaz: NarratorChain(links: [], students: [
            student("Ismāʿīl ibn Jaʿfar", "إِسمَاعِيلُ بنُ جَعفَرٍ", died(180, "796–97")),
        ]),
        // Ya'qub
        Settings.Riwayah.ruways: NarratorChain(links: [], students: [
            student("at-Tammār", "التَّمَّارُ", diedAbout(310, "922")),
        ]),
        Settings.Riwayah.rawh: NarratorChain(links: [], students: [
            student("Ibn Wahb", "ابنُ وَهبٍ", diedAbout(300, "913")),
            student("az-Zubayrī", "الزُّبَيرِيُّ", diedAbout(300, "913")),
        ]),
        // Khalaf al-Ashir
        Settings.Riwayah.ishaq: NarratorChain(links: [], students: []),
        Settings.Riwayah.idris: NarratorChain(links: [], students: [
            student("ash-Shaṭṭī", "الشَّطِّيُّ", died(370, "980–81")),
            student("al-Muṭṭawwiʿī", "المُطَّوِّعِيُّ", died(371, "981–82")),
            student("al-Qaṭīʿī", "القَطِيعِيُّ", died(368, "978–79")),
        ]),
    ]

    // MARK: - The chains as layers

    private static func imamNode(_ master: QiraahMasterProfile) -> IsnadNode {
        IsnadNode(name: master.id.localizedDisplay, arabic: master.arabic, detail: master.city.localizedDisplay + JoinSeparator.dot + died(master.diedAH, String(master.diedCE)), role: .imam)
    }

    private static func narratorNode(_ narrator: RiwayahNarratorProfile, highlighted: Bool) -> IsnadNode {
        IsnadNode(name: narrator.name.localizedDisplay, arabic: narrator.arabic, detail: narrator.city.localizedDisplay + JoinSeparator.dot + died(narrator.diedAH, narrator.diedCE),
                  role: highlighted ? .narrator : .student)
    }

    /// The Prophet ﷺ, the Companions and the imam's teachers: shared by every chain of one reading.
    private static func topLayers(master: QiraahMasterProfile) -> [IsnadLayer] {
        guard let chain = imamChains[master.id] else { return [] }
        var layers = [
            IsnadLayer(title: String(localized: "THE PROPHET ﷺ"), nodes: [prophet]),
            IsnadLayer(title: String(localized: "THE COMPANIONS"), nodes: chain.companions.map(\.node)),
        ]
        if !chain.teachers.isEmpty {
            layers.append(IsnadLayer(title: String(localized: "THE IMAM'S TEACHERS"), nodes: chain.teachers))
        }
        layers.append(IsnadLayer(title: String(localized: "THE IMAM"), nodes: [imamNode(master)]))
        return layers
    }

    /// The chain as a narrator's page shows it: the whole reading, with his branch highlighted and
    /// his fellow narrator's beside it.
    static func chain(narrator tag: String) -> IsnadChain {
        let canonical = Settings.Riwayah.canonicalTag(tag)
        guard let narrator = QiraatProfiles.narrator(tag: canonical) else { return IsnadChain(top: [], branches: []) }
        return chain(master: narrator.masterID, highlighting: canonical)
    }

    /// The chain of a reading: the Prophet ﷺ down to the imam, then his two narrators, each with the
    /// road the reading took to him. `highlighting` fills one narrator's branch; nil fills both.
    static func chain(master id: String, highlighting tag: String? = nil) -> IsnadChain {
        guard let master = QiraatProfiles.master(id: id) else { return IsnadChain(top: [], branches: []) }
        let branches = QiraatProfiles.narrators(ofMaster: id).map { narrator -> IsnadBranch in
            let canonical = Settings.Riwayah.canonicalTag(narrator.id)
            let highlighted = tag == nil || tag == canonical
            let road = narratorChains[canonical] ?? NarratorChain(links: [], students: [])
            var layers: [IsnadLayer] = []
            if !road.links.isEmpty {
                // Stored narrator-side first ("through A and then B"); a column reads top-down, from
                // the imam, so it runs the other way.
                layers.append(IsnadLayer(title: road.links.count == 1 ? String(localized: "THE LINK") : String(localized: "THE LINKS"),
                                         nodes: road.links.reversed()))
            }
            layers.append(IsnadLayer(title: String(localized: "THE NARRATOR"), nodes: [narratorNode(narrator, highlighted: highlighted)]))
            if !road.students.isEmpty {
                layers.append(IsnadLayer(title: String(localized: "HIS STUDENTS"), nodes: road.students))
            }
            return IsnadBranch(id: canonical, highlighted: highlighted, layers: layers)
        }
        return IsnadChain(top: topLayers(master: master), branches: branches)
    }

    /// How the reading reached both narrators, in one paragraph: the page's own narrator first.
    static func sentence(master id: String, highlighting tag: String? = nil) -> String {
        guard let master = QiraatProfiles.master(id: id) else { return "" }
        var narrators = QiraatProfiles.narrators(ofMaster: id)
        if let tag, let index = narrators.firstIndex(where: { Settings.Riwayah.canonicalTag($0.id) == Settings.Riwayah.canonicalTag(tag) }) {
            narrators.insert(narrators.remove(at: index), at: 0)
        }
        let links = narrators.map { (narratorChains[Settings.Riwayah.canonicalTag($0.id)]?.links ?? []).map(\.name) }
        func path(_ names: [String]) -> String {
            let shown = names.map(\.localizedDisplay)
            // Arabic lists take its own comma ("، "), never the Latin one.
            let comma = AppLanguage.isArabicScript ? "\u{060C} " : ", "
            return shown.count == 1 ? shown[0] : String(localized: "\(shown.dropLast().joined(separator: comma)) and then \(shown.last!)")
        }
        let above = " " + String(localized: "Above \(master.id.localizedDisplay) the chain is one, running through his teachers to the Companions and to the Prophet ﷺ.")
        let names = narrators.count == 2
            ? String(localized: "\(narrators[0].name.localizedDisplay) and \(narrators[1].name.localizedDisplay)")
            : narrators.map { $0.name.localizedDisplay }.sentenceList { $0.joined(separator: " and ") }
        // The same road twice reads as a stutter: Ibn Amir's two narrators both received it through
        // Ayyub ibn Tamim and Yahya adh-Dhimari, so say it once.
        if narrators.count == 2, links[0] == links[1] {
            if links[0].isEmpty { return String(localized: "Both of its narrators, \(names), read on \(master.id.localizedDisplay) himself.") + above }
            return String(localized: "Neither of its narrators met \(master.id.localizedDisplay): \(names) both received the reading through \(path(links[0])).") + above
        }
        let roads = zip(narrators, links).map { narrator, names -> String in
            names.isEmpty ? String(localized: "\(narrator.name.localizedDisplay) read on \(master.id.localizedDisplay) himself")
                : String(localized: "\(narrator.name.localizedDisplay) did not meet him, and received it through \(path(names))")
        }
        let roadList = roads.joined(separator: AppLanguage.isArabicScript ? "\u{061B} " : "; ")
        return String(localized: "The reading of \(master.id.localizedDisplay) reached its two narrators by two roads: \(roadList).") + above
    }

    /// Whether a narrator read on the imam himself (no link between them).
    static func readsDirectly(narrator tag: String) -> Bool {
        (narratorChains[Settings.Riwayah.canonicalTag(tag)]?.links ?? []).isEmpty
    }

}

/// The chain section on a narrator's or an imam's page: the sentence, the diagram, and the way to
/// share it as an image (iOS 16+, one tap: `IsnadShareButton`).
struct QiraatIsnadSection: View {
    let title: String
    let subtitle: String
    let sentence: String?
    let chain: IsnadChain

    var body: some View {
        Section {
            if let sentence, !sentence.isEmpty {
                Text(sentence)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            IsnadDiagram(chain: chain)
                .padding(.vertical, 4)

            if #available(iOS 16.0, *) {
                IsnadShareButton(label: String(localized: "Share the Chain as an Image"), title: title, subtitle: subtitle,
                                 footer: String(localized: "\(AppIdentifiers.displayName) · The Ten Qiraat"), chain: chain)
                    // The chain's last row: `-scrollToChainEnd` lands here, where the chain forks.
                    .id("isnad-chain-end")
            }
        } header: {
            Text("THE CHAIN TO THE PROPHET ﷺ")
        } footer: {
            Text("From the Prophet ﷺ down through the Companions and the imam's own teachers (for the later imams, the generations between those teachers and the Companions are not drawn) to the imam himself, where the chain divides: his two narrators side by side, each with the link between them where there is one, and the students who carried each narration on. The isnad as the classical record gives it (al-Nashr, Ghayat al-Nihayah, and the turuq of al-Shatibiyyah and al-Durrah).")
        }
    }
}

/// Every chain at once: the ten readings, each opening its diagram, from the Qiraat guide.
struct QiraatIsnadIndexView: View {
    @Environment(\.appearance) private var appearance

    var body: some View {
        List {
            Group {
                Section {
                    Text("Every one of the ten readings reaches the Prophet ﷺ through an unbroken chain: the narrator read on the imam (or on his students), the imam read on his teachers, they on theirs back to the Successors, the Successors on the Companions, and the Companions on the Prophet ﷺ himself. For the later imams the diagram shows the imam's own teachers and then the Companions, without the generation or two between them. Tap a reading for its chain, or a narrator for his.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    QiraatTreeDoor()
                }

                ForEach(QiraatProfiles.masters(in: QiraatProfiles.sevenIDs + QiraatProfiles.threeIDs)) { master in
                    Section(header: HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(verbatim: master.id.localizedDisplay.localizedUppercase)
                        Text(verbatim: Surah.arabicLabel(master.arabic)).arabicName(.footnote)
                    }) {
                        NavigationLink(destination: LazyDestination { QiraatIsnadPage(masterID: master.id) }) {
                            QiraatProfileRow(title: String(localized: "The reading of \(master.id.localizedDisplay)"), arabic: master.arabic,
                                             detail: master.city.localizedDisplay + JoinSeparator.dot + QiraatIsnad.died(master.diedAH, String(master.diedCE)), ordinal: nil, systemImage: "point.3.connected.trianglepath.dotted")
                        }
                        ForEach(QiraatProfiles.narrators(ofMaster: master.id)) { narrator in
                            NavigationLink(destination: LazyDestination { QiraatIsnadPage(narratorTag: narrator.id) }) {
                                QiraatProfileRow(title: String(localized: "\(narrator.name.localizedDisplay) an \(master.id.localizedDisplay)"), arabic: narrator.arabic,
                                                 detail: QiraatIsnad.readsDirectly(narrator: narrator.id)
                                                     ? String(localized: "Read on \(master.id.localizedDisplay) himself · d. \(String(narrator.diedAH).localizedDigits) AH (\(narrator.diedCE.localizedDigits) CE)")
                                                     : String(localized: "Through the students of \(master.id.localizedDisplay) · d. \(String(narrator.diedAH).localizedDigits) AH (\(narrator.diedCE.localizedDigits) CE)"),
                                                 ordinal: nil, systemImage: "link")
                            }
                        }
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .compactListSectionSpacing()
        .navigationTitle("Chains to the Prophet ﷺ")
        .openScreen(.qiraatIsnadIndex)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// One chain on its own page (from the index).
struct QiraatIsnadPage: View {
    var masterID: String? = nil
    var narratorTag: String? = nil

    private var title: String {
        if let narratorTag, let narrator = QiraatProfiles.narrator(tag: narratorTag),
           let master = QiraatProfiles.master(id: narrator.masterID) {
            return String(localized: "\(narrator.name.localizedDisplay) an \(master.id.localizedDisplay)")
        }
        if let masterID { return String(localized: "The reading of \(masterID.localizedDisplay)") }
        return String(localized: "Chain")
    }

    private var subtitle: String {
        if let narratorTag, let narrator = QiraatProfiles.narrator(tag: narratorTag) {
            return String(localized: "\(narrator.arabic) · the chain of the narration to the Prophet ﷺ")
        }
        if let masterID, let master = QiraatProfiles.master(id: masterID) {
            return String(localized: "\(master.arabic) · the chain of the reading to the Prophet ﷺ")
        }
        return ""
    }

    private var chain: IsnadChain {
        if let narratorTag { return QiraatIsnad.chain(narrator: narratorTag) }
        if let masterID { return QiraatIsnad.chain(master: masterID) }
        return IsnadChain(top: [], branches: [])
    }

    /// How the reading reached both narrators, the page's own first.
    private var sentence: String? {
        if let narratorTag, let narrator = QiraatProfiles.narrator(tag: narratorTag) {
            return QiraatIsnad.sentence(master: narrator.masterID, highlighting: narratorTag)
        }
        if let masterID { return QiraatIsnad.sentence(master: masterID) }
        return nil
    }

    var body: some View {
        List {
            QiraatIsnadSection(title: title, subtitle: subtitle, sentence: sentence, chain: chain)
                .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .compactListSectionSpacing()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - The tree of the ten

/// Every reading's chain in one tree (Abu, 2026-12-01: "would be fire if I could also share qiraah
/// chains and if I could share one huge tree of narrators showing all 20 qiraat", "Also show the huge
/// tree of qiraah in qiraat explorer somewhere"): the Prophet ﷺ at the top, then for each of the ten
/// imams the Companions and the Successors his reading reached him through, the imam, the links to his
/// narrators (one where two narrators share it: al-Yazidi under Abu Amr), and his two narrators. One
/// riwayah's road runs straight down the middle (`SpineTreeColumns`), the rest branch off it to
/// either side ("have the prophet ﷺ be in the middle ... and just make the middle which is the current
/// Hadith or riwayah"). The Companions and the Successors of one imam are one chip each: they are
/// the classical record's lists of whom he read on, not a single line, and the same Companion stands
/// under several imams. Drawn on its page in the Explorer, and on a shared ayah's card for one imam.
struct QiraatTree {
    enum Kind { case prophet, companions, successors, imam, link, narrator }

    struct Node {
        var kind: Kind
        var arabic: String
        var english: String
        var detail: String = ""
        /// A group's people (the Companions, the Successors), in English.
        var names: [String] = []
        /// The imam whose reading this node belongs to (every node below the Prophet ﷺ).
        var masterID: String? = nil
        var narratorTag: String? = nil
        var children: [Int] = []
        var parent: Int? = nil
        /// Its row down the tree: the Prophet ﷺ 0, the Companions 1, the Successors 2, the imams 3,
        /// the links after, the narrators last, so each generation reads across as one line.
        var row = 0
        var isGroup: Bool { kind == .companions || kind == .successors }
    }

    private(set) var nodes: [Node] = []
    /// The road of the riwayah down the middle, the Prophet ﷺ to its narrator.
    private(set) var highlighted: Set<Int> = []
    /// The narrator's row.
    private(set) var lastRow = 4
    /// The riwayah down the middle, canonical.
    let middle: String

    /// `masters`: whose readings are drawn, the ten in their classical order by default (a shared
    /// ayah's card draws its own imam's alone). `highlighting`: the riwayah down the middle.
    init(masters ids: [String] = QiraatProfiles.sevenIDs + QiraatProfiles.threeIDs, highlighting tag: String) {
        let canonical = Settings.Riwayah.canonicalTag(tag)
        middle = canonical
        let prophet = QiraatIsnad.prophet
        nodes.append(Node(kind: .prophet, arabic: prophet.arabic, english: prophet.name, detail: prophet.detail ?? ""))
        var deepestLink = 0
        var leaf: Int?
        for master in QiraatProfiles.masters(in: ids) {
            guard let chain = QiraatIsnad.imamChains[master.id] else { continue }
            // A group's years run from the first of them to die to the last.
            var above = add(Node(kind: .companions, arabic: "الصَّحَابَةُ", english: String(localized: "The Companions"),
                                 detail: QiraatIsnad.diedRange(chain.companions.map(\.node)),
                                 names: chain.companions.map(\.short), masterID: master.id, row: 1), under: 0)
            if !chain.teachers.isEmpty {
                above = add(Node(kind: .successors, arabic: "التَّابِعُونَ", english: String(localized: "The Successors"),
                                 detail: QiraatIsnad.diedRange(chain.teachers),
                                 names: chain.teachers.map(\.name), masterID: master.id, row: 2), under: above)
            }
            let imam = add(Node(kind: .imam, arabic: master.arabic, english: master.id.localizedDisplay,
                                detail: master.city.localizedDisplay + JoinSeparator.dot + QiraatIsnad.died(master.diedAH, String(master.diedCE)),
                                masterID: master.id, row: 3), under: above)
            // The links from the imam down, a link two narrators share drawn once.
            var links: [String: Int] = [:]
            for narrator in QiraatProfiles.narrators(ofMaster: master.id) {
                let narratorTag = Settings.Riwayah.canonicalTag(narrator.id)
                var at = imam
                var key = ""
                for (depth, link) in (QiraatIsnad.narratorChains[narratorTag]?.links ?? []).reversed().enumerated() {
                    key += "|" + link.name
                    if let known = links[key] {
                        at = known
                    } else {
                        at = add(Node(kind: .link, arabic: link.arabic, english: link.name, detail: link.detail ?? "",
                                      masterID: master.id, row: 4 + depth), under: at)
                        links[key] = at
                    }
                    deepestLink = max(deepestLink, depth + 1)
                }
                let node = add(Node(kind: .narrator, arabic: narrator.arabic, english: narrator.name.localizedDisplay,
                                    detail: QiraatIsnad.died(narrator.diedAH, narrator.diedCE), masterID: master.id,
                                    narratorTag: narratorTag), under: at)
                if narratorTag == canonical { leaf = node }
            }
        }
        lastRow = 4 + deepestLink
        for index in nodes.indices where nodes[index].kind == .narrator { nodes[index].row = lastRow }
        var at = leaf
        while let index = at, highlighted.insert(index).inserted { at = nodes[index].parent }
    }

    private mutating func add(_ node: Node, under parent: Int) -> Int {
        var node = node
        node.parent = parent
        nodes.append(node)
        nodes[parent].children.append(nodes.count - 1)
        return nodes.count - 1
    }

    /// The road down the middle, in words: "The Prophet ﷺ → the Companions (Uthman, Ali, ...) → the
    /// Successors (...) → Asim → Hafs". The shared ayah's text carries it.
    var middleLine: String {
        let road = nodes.indices.filter { highlighted.contains($0) }.sorted { nodes[$0].row < nodes[$1].row }
        return road.map { index -> String in
            let node = nodes[index]
            return node.isGroup ? "\(node.english) (\(node.names.joined(separator: ", ")))" : node.english
        }.joined(separator: " → ")
    }
}

/// Where the chips of `QiraatTree` stand: a row a generation, a column a road, the middle road
/// straight down from the Prophet ﷺ (`SpineTreeColumns`), each row's count of people in a pill in the
/// rail beside it. Shared by the page and the shared images.
struct QiraatTreeLayout {
    static let chipWidth: CGFloat = 138
    static let pitch: CGFloat = 150
    static let inset: CGFloat = 12
    static let rail: CGFloat = 40
    static let gap: CGFloat = 30
    static let chipHeight: CGFloat = 70
    /// The Arabic, up to four lines of names, and the years from the first to die to the last.
    static let groupHeight: CGFloat = 114
    static let corner: CGFloat = 12

    struct Row {
        let center: CGFloat
        let count: Int
    }

    let tree: QiraatTree
    /// By node.
    let frames: [CGRect]
    let size: CGSize
    let spineX: CGFloat
    let rows: [Row]

    init(tree: QiraatTree) {
        self.tree = tree
        let columns = SpineTreeColumns(children: tree.nodes.map(\.children), highlighted: tree.highlighted)
        func x(_ column: CGFloat) -> CGFloat { column > 0 ? Self.rail + column * Self.pitch : column * Self.pitch }
        let xs = tree.nodes.indices.map { x(columns.column[$0]) }
        let left = (xs.min() ?? 0) - Self.pitch / 2
        let right = max((xs.max() ?? 0) + Self.pitch / 2, Self.pitch / 2 + Self.rail)
        // The two sides equally wide, so the root stands in the middle of the whole (Abu, 2026-12-01:
        // "have the prophet ﷺ be in the middle").
        let half = max(-left, right)
        let lowest = -half, highest = half
        let shift = Self.inset - lowest
        // Each row as tall as its tallest chip.
        var heights = [CGFloat](repeating: Self.chipHeight, count: tree.lastRow + 1)
        for node in tree.nodes where node.isGroup { heights[node.row] = Self.groupHeight }
        var tops: [CGFloat] = []
        var y = Self.inset
        for height in heights {
            tops.append(y)
            y += height + Self.gap
        }
        frames = tree.nodes.indices.map { index in
            let node = tree.nodes[index]
            let height = node.isGroup ? Self.groupHeight : Self.chipHeight
            let top = tops[node.row] + (heights[node.row] - height) / 2
            return CGRect(x: xs[index] + shift - Self.chipWidth / 2, y: top, width: Self.chipWidth, height: height)
        }
        size = CGSize(width: highest - lowest + 2 * Self.inset, height: y - Self.gap + Self.inset)
        spineX = shift
        // The people on each row, a man counted once however many imams he stands under.
        var people: [Int: Set<String>] = [:]
        for node in tree.nodes where node.kind != .prophet {
            for name in node.isGroup ? node.names : [node.english] { people[node.row, default: []].insert(name) }
        }
        rows = people.keys.sorted().map { row in Row(center: tops[row] + heights[row] / 2, count: people[row]?.count ?? 0) }
    }

    var railX: CGFloat { spineX + (Self.pitch + Self.rail) / 2 }

    func node(at point: CGPoint) -> Int? {
        frames.indices.first { frames[$0].contains(point) }
    }

    /// The links: the middle road strong, the rest faint. A fork runs across just under the chip it
    /// leaves, so a bar never passes a chip lower down; a road with fewer links than the deepest
    /// drops straight to its narrator's row.
    var links: (strong: CGPath, faint: CGPath) {
        let strong = CGMutablePath(), faint = CGMutablePath()
        for (index, node) in tree.nodes.enumerated() {
            guard let parent = node.parent else { continue }
            let above = frames[parent], below = frames[index]
            let path = tree.highlighted.contains(index) && tree.highlighted.contains(parent) ? strong : faint
            let start = CGPoint(x: above.midX, y: above.maxY)
            let end = CGPoint(x: below.midX, y: below.minY)
            path.move(to: start)
            if abs(start.x - end.x) > 0.5 {
                let bar = start.y + Self.gap / 2
                path.addLine(to: CGPoint(x: start.x, y: bar))
                path.addLine(to: CGPoint(x: end.x, y: bar))
            }
            path.addLine(to: end)
        }
        return (strong, faint)
    }
}

/// The tree drawn: a chip per node at its frame (the links are the canvas's strokes, or drawn here
/// for an image), each row's count in the rail.
struct QiraatTreeDiagram: View {
    @Environment(\.appearance) private var appearance
    let layout: QiraatTreeLayout
    var forImage = false

    private var accent: Color { appearance.accent }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if forImage {
                Canvas { context, _ in
                    let links = layout.links
                    context.stroke(Path(links.faint), with: .color(accent.opacity(0.4)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                    context.stroke(Path(links.strong), with: .color(accent.opacity(0.9)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                }
            }
            ForEach(layout.tree.nodes.indices, id: \.self) { index in
                chip(index)
                    .position(x: layout.frames[index].midX, y: layout.frames[index].midY)
            }
            ForEach(layout.rows.indices, id: \.self) { row in
                count(layout.rows[row].count)
                    .position(x: layout.railX, y: layout.rows[row].center)
            }
        }
        .frame(width: layout.size.width, height: layout.size.height)
        .environment(\.layoutDirection, .leftToRight)
    }

    private func chip(_ index: Int) -> some View {
        let node = layout.tree.nodes[index]
        let filled = layout.tree.highlighted.contains(index)
        let frame = layout.frames[index]
        let primaryText: Color = forImage ? .black : .primary
        return VStack(spacing: 2) {
            Text(node.arabic)
                .font(appearance.islamArabicFont(base: node.kind == .prophet ? 18 : (node.isGroup ? 14 : 15), relativeTo: .body))
                .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                .foregroundColor(filled ? .white : accent)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            if node.isGroup {
                Text(node.names.joined(separator: ", "))
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundColor(filled ? Color.white.opacity(0.92) : primaryText)
                    .multilineTextAlignment(.center)
                    .lineLimit(4)
                    .minimumScaleFactor(0.75)
                if !node.detail.isEmpty {
                    Text(node.detail)
                        .font(.system(size: 9.5, design: .rounded))
                        .foregroundColor(filled ? Color.white.opacity(0.85) : primaryText.opacity(0.7))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            } else {
                Text(node.english)
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(filled ? Color.white.opacity(0.92) : primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if !node.detail.isEmpty {
                    Text(node.detail)
                        .font(.system(size: 9.5, design: .rounded))
                        .foregroundColor(filled ? Color.white.opacity(0.85) : primaryText.opacity(0.7))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .frame(width: frame.width, height: frame.height)
        .background(
            RoundedRectangle(cornerRadius: QiraatTreeLayout.corner, style: .continuous)
                .fill(filled
                      ? AnyShapeStyle(LinearGradient(colors: [accent, accent.opacity(0.75)], startPoint: .topLeading, endPoint: .bottomTrailing))
                      : AnyShapeStyle(accent.opacity(forImage ? 0.12 : 0.1)))
        )
        .overlay(
            RoundedRectangle(cornerRadius: QiraatTreeLayout.corner, style: .continuous)
                .strokeBorder(accent.opacity(node.kind == .narrator && !filled ? 0.55 : 0), lineWidth: 1.5)
        )
        .accessibilityElement(children: .combine)
    }

    private func count(_ value: Int) -> some View {
        Text(verbatim: value.formatted())
            .font(.caption.weight(.bold))
            .monospacedDigit()
            .foregroundColor(accent)
            .padding(.horizontal, 6)
            .frame(minWidth: 26, minHeight: 22)
            .background(Capsule().fill(accent.opacity(0.16)))
            .overlay(Capsule().strokeBorder(accent.opacity(0.45), lineWidth: 1))
            .accessibilityLabel(Text(value == 1 ? String(localized: "1 person at this level") : String(localized: "\(value) people at this level")))
    }
}

/// The tree framed for sharing as an image, on paper.
struct QiraatTreeShareCard: View {
    let layout: QiraatTreeLayout

    static func width(for layout: QiraatTreeLayout) -> CGFloat { max(layout.size.width, 320) + 48 }

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 4) {
                Text("The Ten Qiraat and Their Twenty Riwayat")
                    .font(.title3.weight(.bold))
                    .foregroundColor(.black)
                Text(verbatim: "شَجَرَةُ أَسَانِيدِ القِرَاءَاتِ العَشرِ")
                    .arabicName(.footnote)
                    .foregroundColor(Color.black.opacity(0.6))
            }
            .multilineTextAlignment(.center)

            QiraatTreeDiagram(layout: layout, forImage: true)

            Text(verbatim: AppIdentifiers.displayName)
                .font(.caption2.weight(.semibold))
                .foregroundColor(Color.black.opacity(0.45))
        }
        .padding(24)
        .frame(width: Self.width(for: layout))
        .background(Color(red: 0.99, green: 0.98, blue: 0.95))
    }
}

/// The page of the tree of the ten: what it shows and the share, then the tree on its canvas, the
/// reader's riwayah down the middle until another is picked from the toolbar. A tap on a chip opens
/// that reading's chain, or the narrator's.
struct QiraatTreeView: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.colorScheme) private var colorScheme
    @State private var zoom = HadithTreeZoom()
    @State private var middle: String
    @State private var opened: Opened?
    /// The chip whose qiraah card is up, and whether it is (kept while the card fades out).
    @State private var card: Card?
    @State private var showsCard = false
    @State private var profile: QiraahMasterProfile?

    private struct Opened: Identifiable, Hashable {
        let masterID: String?
        let narratorTag: String?
        var id: String { (masterID ?? "") + "|" + (narratorTag ?? "") }
    }

    /// A tapped chip: where it stands on the canvas, and the qiraah card it raises (Abu, 2026-12-01:
    /// "Yes do all of that", of the Explorer's card shown again wherever a qiraah is named). A
    /// narrator's chip picks his riwayah out; any other chip of an imam's branch picks out the
    /// riwayah down the middle where it is his. The chain the chip used to open is the card's door.
    private struct Card {
        let anchor: CGRect
        let qiraah: QiraatReaderNames.Qiraah
        let badge: String?
        let opens: Opened
    }

    private struct CanvasKey: Equatable {
        let middle: String
        let appearance: AppearanceEnvironment
        let colorScheme: ColorScheme
    }

    init(highlighting tag: String? = nil) {
        _middle = State(initialValue: Settings.Riwayah.canonicalTag(tag ?? Settings.normalizeLegacyRiwayahTag(Settings.shared.displayQiraah)))
    }

    var body: some View {
        let layout = QiraatTreeLayout(tree: QiraatTree(highlighting: middle))
        VStack(spacing: 0) {
            header(layout)
            canvas(layout)
        }
        .accentWashedBackground()
        .navigationTitle("Tree of the Qiraat")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) { middleMenu }
        }
        .pushDestination(item: $opened) { opened in
            if let tag = opened.narratorTag {
                QiraatIsnadPage(narratorTag: tag)
            } else {
                QiraatIsnadPage(masterID: opened.masterID)
            }
        }
        .pushDestination(item: $profile) { profile in
            QiraahMasterDetailView(profile: profile)
        }
    }

    private func header(_ layout: QiraatTreeLayout) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Every one of the twenty riwayat traced to the Prophet ﷺ: the Companions and the Successors each imam read through, the imam, and his two narrators with the links between. \(Settings.Riwayah.option(for: middle).displayLabel(omitsDefaultSuffix: true)) runs down the middle; the numbers beside it count the people on each row. Tap a chip for its chain.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if #available(iOS 16.0, *) {
                let width = QiraatTreeShareCard.width(for: layout)
                IsnadShareButton(label: String(localized: "Share the Tree as an Image"),
                                 title: String(localized: "Tree of the Qiraat"), salt: middle, width: width,
                                 scale: min(2, 8192 / max(width, layout.size.height + 140)),
                                 debugArgument: "-shareQiraatTree") {
                    QiraatTreeShareCard(layout: layout)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 10)
    }

    private func canvas(_ layout: QiraatTreeLayout) -> some View {
        let accent = UIColor(appearance.accent)
        let links = layout.links
        return HadithZoomableCanvas(
            contentSize: layout.size,
            focusX: layout.spineX,
            key: CanvasKey(middle: middle, appearance: appearance, colorScheme: colorScheme),
            zoom: zoom,
            strokes: [HadithCanvasStroke(path: links.faint, color: accent.withAlphaComponent(0.4), width: 1.5),
                      HadithCanvasStroke(path: links.strong, color: accent.withAlphaComponent(0.9), width: 2.5)],
            target: { point in target(at: point, in: layout) }
        ) {
            QiraatTreeDiagram(layout: layout)
                .environment(\.injectedAppearance, appearance)
        }
        // Another riwayah down the middle: a canvas of its own, opened on it.
        .id(middle)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // The card's arrow at the chip, where it stands on the canvas when tapped.
        .popover(isPresented: $showsCard, attachmentAnchor: .rect(.rect(card?.anchor ?? .zero))) {
            if let card {
                QiraahCard(qiraah: card.qiraah, accent: appearance.accent, focus: .picked(line: nil, badge: card.badge),
                           openProfile: { profile in
                               showsCard = false
                               DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { self.profile = profile }
                           },
                           openChain: {
                               showsCard = false
                               DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { opened = card.opens }
                           })
                    .qiraahCardPresentation()
            }
        }
        .overlay(alignment: .bottomTrailing) { HadithTreeZoomControls(zoom: zoom) }
        .overlay(alignment: .top) { Divider() }
    }

    private func target(at point: CGPoint, in layout: QiraatTreeLayout) -> HadithCanvasTarget? {
        guard let index = layout.node(at: point) else { return nil }
        let node = layout.tree.nodes[index]
        guard node.kind != .prophet, let masterID = node.masterID else { return nil }
        let narratorTag = node.kind == .narrator ? node.narratorTag : nil
        let next = Opened(masterID: masterID, narratorTag: narratorTag)
        // A narrator picks himself out; any other chip, the riwayah down the middle if it is this imam's.
        let middleIsHis = Settings.Riwayah.option(for: middle).teacher == masterID
        let picked = narratorTag ?? (middleIsHis ? middle : nil)
        let qiraah = QiraatReaderNames.Qiraah(teacher: masterID, tags: picked.map { [$0] } ?? [], whole: false,
                                              beta: picked.map { Settings.Riwayah.option(for: $0).beta } ?? false)
        let badge = picked == middle ? String(localized: "Down the middle") : nil
        return HadithCanvasTarget(frame: layout.frames[index], cornerRadius: QiraatTreeLayout.corner, open: {
            Settings.shared.hapticFeedback()
            opened = next
        }, anchored: { anchor in
            Settings.shared.hapticFeedback()
            card = Card(anchor: anchor, qiraah: qiraah, badge: badge, opens: next)
            showsCard = true
        })
    }

    /// Which riwayah runs down the middle.
    private var middleMenu: some View {
        Menu {
            Picker("Down the Middle", selection: Binding(get: { middle }, set: { tag in
                Settings.shared.hapticFeedback()
                middle = tag
            })) {
                ForEach(QiraatProfiles.masters(in: QiraatProfiles.sevenIDs + QiraatProfiles.threeIDs)) { master in
                    Section(master.id.localizedDisplay) {
                        ForEach(QiraatProfiles.narrators(ofMaster: master.id)) { narrator in
                            Text(narrator.name.localizedDisplay).tag(Settings.Riwayah.canonicalTag(narrator.id))
                        }
                    }
                }
            }
        } label: {
            Image(systemName: "slider.horizontal.3")
        }
        .accessibilityLabel("Riwayah down the middle")
    }
}

/// The door to the tree, beside the chains' index wherever the qiraat are studied.
struct QiraatTreeDoor: View {
    var body: some View {
        NavigationLink(destination: LazyDestination { QiraatTreeView() }) {
            QiraatDoorRow(systemImage: "arrow.triangle.branch", title: "Tree of the Qirāʾāt",
                          subtitle: "All twenty riwāyāt in one tree, from the Prophet ﷺ through the Companions to the ten imāms and their narrators")
        }
    }
}
#endif
