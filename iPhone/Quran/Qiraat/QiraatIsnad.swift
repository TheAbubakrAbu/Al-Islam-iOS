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

    /// An approximate year: "d. c. 70 AH (c. 689 CE)", the CE the larger part of that AH year.
    static func diedAbout(_ ah: Int, _ ce: String) -> String {
        String(localized: "d. c. \(String(ah).localizedDigits) AH (c. \(ce.localizedDigits) CE)")
    }

    // MARK: - The people

    static let prophet = IsnadNode(name: "Prophet Muhammad ﷺ", arabic: "رَسُولُ اللَّهِ ﷺ", detail: died(11, "632"), role: .prophet)

    enum Companion: String, CaseIterable {
        case ubayy, zayd, uthman, ali, ibnMasud, ibnAbbas, abuHurayrah, ibnAyyash, ibnSaib, umar, abuMusa, abuDarda, husayn

        var node: IsnadNode {
            switch self {
            case .ubayy: return IsnadNode(name: "Ubayy ibn Ka'b", arabic: "أُبَيُّ بنُ كَعبٍ", detail: died(30, "650–51"), role: .companion)
            case .zayd: return IsnadNode(name: "Zayd ibn Thabit", arabic: "زَيدُ بنُ ثَابِتٍ", detail: died(45, "665"), role: .companion)
            case .uthman: return IsnadNode(name: "Uthman ibn Affan", arabic: "عُثمَانُ بنُ عَفَّانَ", detail: died(35, "656"), role: .companion)
            case .ali: return IsnadNode(name: "Ali ibn Abi Talib", arabic: "عَلِيُّ بنُ أَبِي طَالِبٍ", detail: died(40, "661"), role: .companion)
            case .ibnMasud: return IsnadNode(name: "Abdullah ibn Mas'ud", arabic: "عَبدُ اللَّهِ بنُ مَسعُودٍ", detail: died(32, "653"), role: .companion)
            case .ibnAbbas: return IsnadNode(name: "Abdullah ibn Abbas", arabic: "عَبدُ اللَّهِ بنُ عَبَّاسٍ", detail: died(68, "687"), role: .companion)
            case .abuHurayrah: return IsnadNode(name: "Abu Hurayrah", arabic: "أَبُو هُرَيرَةَ", detail: died(59, "679"), role: .companion)
            case .ibnAyyash: return IsnadNode(name: "Abdullah ibn Ayyash", arabic: "عَبدُ اللَّهِ بنُ عَيَّاشٍ", detail: died(64, "683–84"), role: .companion)
            case .ibnSaib: return IsnadNode(name: "Abdullah ibn as-Sa'ib", arabic: "عَبدُ اللَّهِ بنُ السَّائِبِ", detail: diedAbout(70, "689"), role: .companion)
            case .umar: return IsnadNode(name: "Umar ibn al-Khattab", arabic: "عُمَرُ بنُ الخَطَّابِ", detail: died(23, "644"), role: .companion)
            case .abuMusa: return IsnadNode(name: "Abu Musa al-Ash'ari", arabic: "أَبُو مُوسَى الأَشعَرِيُّ", detail: died(44, "664–65"), role: .companion)
            case .abuDarda: return IsnadNode(name: "Abu ad-Darda", arabic: "أَبُو الدَّردَاءِ", detail: died(32, "652–53"), role: .companion)
            case .husayn: return IsnadNode(name: "al-Husayn ibn Ali", arabic: "الحُسَينُ بنُ عَلِيٍّ", detail: died(61, "680"), role: .companion)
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

    private static func successor(_ name: String, _ arabic: String, _ died: String) -> IsnadNode {
        IsnadNode(name: name, arabic: arabic, detail: died, role: .successor)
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
                successor("Abu Ja'far Yazid ibn al-Qa'qa'", "أَبُو جَعفَرٍ يَزِيدُ بنُ القَعقَاعِ", died(130, "748")),
                successor("Abd ar-Rahman al-A'raj", "عَبدُ الرَّحمَنِ الأَعرَجُ", died(117, "735–36")),
                successor("Shaybah ibn Nisah", "شَيبَةُ بنُ نِصَاحٍ", died(130, "747–48")),
                successor("Muslim ibn Jundub", "مُسلِمُ بنُ جُندُبٍ", died(106, "724–25")),
                successor("Yazid ibn Ruman", "يَزِيدُ بنُ رُومَانَ", died(130, "747–48")),
            ],
            companions: [.ubayy, .zayd, .umar, .ibnAbbas, .abuHurayrah, .ibnAyyash]
        ),
        Settings.Riwayah.ibnKathirTeacher: ImamChain(
            teachers: [
                successor("Mujahid ibn Jabr", "مُجَاهِدُ بنُ جَبرٍ", died(104, "722")),
                successor("Dirbas, mawla of Ibn Abbas", "دِربَاسٌ مَولَى ابنِ عَبَّاسٍ", diedAbout(100, "719")),
            ],
            companions: [.ibnSaib, .ibnAbbas, .ubayy, .zayd, .umar]
        ),
        Settings.Riwayah.abiAmrTeacher: ImamChain(
            teachers: [
                successor("Mujahid ibn Jabr", "مُجَاهِدُ بنُ جَبرٍ", died(104, "722")),
                successor("Sa'id ibn Jubayr", "سَعِيدُ بنُ جُبَيرٍ", died(95, "714")),
                successor("Abu Ja'far al-Madani", "أَبُو جَعفَرٍ المَدَنِيُّ", died(130, "748")),
                successor("al-Hasan al-Basri", "الحَسَنُ البَصرِيُّ", died(110, "728")),
                successor("Yahya ibn Ya'mar", "يَحيَى بنُ يَعمَرَ", died(129, "746–47")),
                successor("Nasr ibn Asim", "نَصرُ بنُ عَاصِمٍ", died(89, "707–08")),
            ],
            companions: [.umar, .uthman, .ali, .ibnMasud, .abuMusa, .ibnAbbas, .ubayy, .zayd, .abuHurayrah]
        ),
        Settings.Riwayah.ibnAmirTeacher: ImamChain(
            teachers: [
                successor("al-Mughirah ibn Abi Shihab", "المُغِيرَةُ بنُ أَبِي شِهَابٍ", died(91, "709–10")),
            ],
            companions: [.abuDarda, .uthman]
        ),
        Settings.Riwayah.asimTeacher: ImamChain(
            teachers: [
                successor("Abu Abd ar-Rahman as-Sulami", "أَبُو عَبدِ الرَّحمَنِ السُّلَمِيُّ", died(74, "693–94")),
                successor("Zirr ibn Hubaysh", "زِرُّ بنُ حُبَيشٍ", died(82, "701–02")),
                successor("Abu Amr ash-Shaybani", "أَبُو عَمرٍو الشَّيبَانِيُّ", died(95, "713–14")),
            ],
            companions: [.uthman, .ali, .ibnMasud, .ubayy, .zayd]
        ),
        Settings.Riwayah.hamzahTeacher: ImamChain(
            teachers: [
                successor("Sulayman al-A'mash", "سُلَيمَانُ الأَعمَشُ", died(148, "765–66")),
                successor("Humran ibn A'yan", "حُمرَانُ بنُ أَعيَنَ", died(130, "747–48")),
                successor("Ibn Abi Layla", "مُحَمَّدُ بنُ أَبِي لَيلَى", died(148, "765–66")),
                successor("Ja'far as-Sadiq", "جَعفَرٌ الصَّادِقُ", died(148, "765")),
            ],
            companions: [.uthman, .ali, .ubayy, .zayd, .ibnMasud, .husayn]
        ),
        Settings.Riwayah.kisaiTeacher: ImamChain(
            teachers: [
                successor("Hamzah az-Zayyat", "حَمزَةُ الزَّيَّاتُ", died(156, "773")),
                successor("Isa ibn Umar al-Hamadani", "عِيسَى بنُ عُمَرَ الهَمَدَانِيُّ", died(156, "772–73")),
                successor("Ibn Abi Layla", "مُحَمَّدُ بنُ أَبِي لَيلَى", died(148, "765–66")),
                successor("Abu Bakr ibn Ayyash (Shu'bah)", "أَبُو بَكرِ بنُ عَيَّاشٍ", died(193, "808–09")),
            ],
            companions: [.umar, .uthman, .ali, .ubayy, .zayd, .ibnMasud, .ibnAbbas, .abuHurayrah, .husayn]
        ),
        Settings.Riwayah.abiJafarTeacher: ImamChain(
            teachers: [],
            companions: [.ibnAyyash, .ibnAbbas, .abuHurayrah, .ubayy, .zayd]
        ),
        Settings.Riwayah.yaqubTeacher: ImamChain(
            teachers: [
                successor("Sallam ibn Sulayman at-Tawil", "سَلَّامُ بنُ سُلَيمَانَ الطَّوِيلُ", died(171, "787–88")),
                successor("Shihab ibn Shurnufah", "شِهَابُ بنُ شُرنُفَةَ", died(162, "778–79")),
                successor("Mahdi ibn Maymun", "مَهدِيُّ بنُ مَيمُونٍ", died(171, "787–88")),
            ],
            companions: [.umar, .uthman, .ali, .ubayy, .zayd, .ibnMasud, .abuMusa, .ibnAbbas, .abuHurayrah]
        ),
        Settings.Riwayah.khalafAshirTeacher: ImamChain(
            teachers: [
                // Khalaf read on Sulaym, al-A'sha and Abu Zayd al-Ansari; Shu'bah's reading reached him
                // through al-A'sha and Yahya ibn Adam, not by reading on Shu'bah (Ghayat an-Nihayah, his entry).
                successor("Sulaym ibn Isa", "سُلَيمُ بنُ عِيسَى", died(188, "803–04")),
                successor("Ya'qub ibn Khalifah al-A'sha", "يَعقُوبُ بنُ خَلِيفَةَ الأَعشَى", diedAbout(200, "816")),
                successor("Abu Zayd Sa'id ibn Aws al-Ansari", "أَبُو زَيدٍ سَعِيدُ بنُ أَوسٍ الأَنصَارِيُّ", died(215, "830–31")),
            ],
            companions: [.uthman, .ali, .ibnMasud, .zayd, .ubayy, .husayn]
        ),
    ]

    static let narratorChains: [String: NarratorChain] = [
        // Asim
        Settings.Riwayah.hafsTag: NarratorChain(links: [], students: [
            student("Ubayd ibn as-Sabbah", "عُبَيدُ بنُ الصَّبَّاحِ", died(235, "849–50")),
            student("Amr ibn as-Sabbah", "عَمرُو بنُ الصَّبَّاحِ", died(221, "836")),
        ]),
        Settings.Riwayah.shubah: NarratorChain(links: [], students: [
            student("Yahya ibn Adam", "يَحيَى بنُ آدَمَ", died(203, "818–19")),
            student("Yahya al-Ulaymi", "يَحيَى العُلَيمِيُّ", died(243, "857–58")),
        ]),
        // Nafi
        Settings.Riwayah.warsh: NarratorChain(links: [], students: [
            student("Abu Ya'qub al-Azraq", "أَبُو يَعقُوبَ الأَزرَقُ", died(240, "854–55")),
            // A student who read on Warsh himself; al-Asbahani (d. 296) took the riwayah from Warsh's students.
            student("Yunus ibn Abd al-A'la", "يُونُسُ بنُ عَبدِ الأَعلَى", died(264, "877–78")),
        ]),
        Settings.Riwayah.qaloon: NarratorChain(links: [], students: [
            student("Abu Nashit Muhammad ibn Harun", "أَبُو نَشِيطٍ مُحَمَّدُ بنُ هَارُونَ", died(258, "871–72")),
            student("Ahmad al-Hulwani", "أَحمَدُ الحُلوَانِيُّ", died(250, "864–65")),
        ]),
        // Ibn Kathir
        Settings.Riwayah.buzzi: NarratorChain(links: [
            link("Ikrimah ibn Sulayman", "عِكرِمَةُ بنُ سُلَيمَانَ", diedAbout(200, "816")),
            link("Isma'il al-Qust and Shibl ibn Abbad", "إِسمَاعِيلُ القُسطُ وَشِبلُ بنُ عَبَّادٍ", diedText("170 / 148", "786–87 / 765–66")),
        ], students: [
            student("Abu Rabi'ah Muhammad ibn Ishaq", "أَبُو رَبِيعَةَ مُحَمَّدُ بنُ إِسحَاقَ", died(294, "906–07")),
            student("Ibn al-Habbab", "ابنُ الحُبَابِ", died(301, "913–14")),
        ]),
        Settings.Riwayah.qunbul: NarratorChain(links: [
            link("Ahmad al-Qawwas", "أَحمَدُ القَوَّاسُ", died(240, "854–55")),
            link("Abu al-Ikhrit Wahb ibn Wadih", "أَبُو الإِخرِيطِ وَهبُ بنُ وَاضِحٍ", died(190, "805–06")),
            link("Isma'il al-Qust", "إِسمَاعِيلُ القُسطُ", died(170, "786–87")),
        ], students: [
            student("Ibn Mujahid", "ابنُ مُجَاهِدٍ", died(324, "936")),
            student("Ibn Shanabudh", "ابنُ شَنَبُوذَ", died(328, "939–40")),
        ]),
        // Abu Amr
        Settings.Riwayah.duri: NarratorChain(links: [
            link("Yahya al-Yazidi", "يَحيَى اليَزِيدِيُّ", died(202, "817–18")),
        ], students: [
            student("Abu az-Za'ra ibn Abdus", "أَبُو الزَّعرَاءِ ابنُ عَبدُوسٍ", diedAbout(280, "893")),
            student("Abu Ja'far ibn Farah", "أَبُو جَعفَرٍ ابنُ فَرَحٍ", died(303, "915–16")),
        ]),
        Settings.Riwayah.susi: NarratorChain(links: [
            link("Yahya al-Yazidi", "يَحيَى اليَزِيدِيُّ", died(202, "817–18")),
        ], students: [
            student("Abu Imran Musa ibn Jarir", "أَبُو عِمرَانَ مُوسَى بنُ جَرِيرٍ", died(316, "928–29")),
            student("Ibn Jumhur", "ابنُ جُمهُورٍ", diedAbout(300, "913")),
        ]),
        // Ibn Amir
        Settings.Riwayah.hisham: NarratorChain(links: [
            link("Ayyub ibn Tamim", "أَيُّوبُ بنُ تَمِيمٍ", died(198, "813–14")),
            link("Yahya adh-Dhimari", "يَحيَى الذِّمَارِيُّ", died(145, "762–63")),
        ], students: [
            student("Ahmad al-Hulwani", "أَحمَدُ الحُلوَانِيُّ", died(250, "864–65")),
        ]),
        Settings.Riwayah.ibnDhakwan: NarratorChain(links: [
            link("Ayyub ibn Tamim", "أَيُّوبُ بنُ تَمِيمٍ", died(198, "813–14")),
            link("Yahya adh-Dhimari", "يَحيَى الذِّمَارِيُّ", died(145, "762–63")),
        ], students: [
            student("Harun al-Akhfash", "هَارُونُ الأَخفَشُ", died(292, "904–05")),
            student("as-Suri", "الصُّورِيُّ", died(307, "919–20")),
        ]),
        // Hamzah
        Settings.Riwayah.khalaf: NarratorChain(links: [
            link("Sulaym ibn Isa", "سُلَيمُ بنُ عِيسَى", died(188, "803–04")),
        ], students: [
            student("Idris al-Haddad", "إِدرِيسُ الحَدَّادُ", died(292, "904–05")),
        ]),
        Settings.Riwayah.khallad: NarratorChain(links: [
            link("Sulaym ibn Isa", "سُلَيمُ بنُ عِيسَى", died(188, "803–04")),
        ], students: [
            student("Ibn Shadhan al-Jawhari", "ابنُ شَاذَانَ الجَوهَرِيُّ", died(286, "899")),
            student("al-Qasim al-Wazzan", "القَاسِمُ الوَزَّانُ", diedAbout(290, "903")),
        ]),
        // al-Kisai
        Settings.Riwayah.abuHarith: NarratorChain(links: [], students: [
            student("Muhammad ibn Yahya al-Kisa'i", "مُحَمَّدُ بنُ يَحيَى الكِسَائِيُّ", died(288, "901")),
            student("Salamah ibn Asim", "سَلَمَةُ بنُ عَاصِمٍ", diedAbout(270, "884")),
        ]),
        Settings.Riwayah.duriKisai: NarratorChain(links: [], students: [
            student("Ja'far an-Nasibi", "جَعفَرٌ النَّصِيبِيُّ", died(307, "919–20")),
            student("Abu Uthman ad-Darir", "أَبُو عُثمَانَ الضَّرِيرُ", diedAbout(290, "903")),
        ]),
        // Abu Ja'far
        // The Durrah's routes (al-Fadl ibn Shadhan and Hibat Allah for Ibn Wardan, al-Hashimi and
        // ad-Duri for Ibn Jammaz) reach the narrator through these students, a generation or two
        // down, so the students drawn are the ones who read on the narrator himself.
        Settings.Riwayah.ibnWardan: NarratorChain(links: [], students: [
            student("Qalun", "قَالُون", died(220, "835")),
        ]),
        Settings.Riwayah.ibnJammaz: NarratorChain(links: [], students: [
            student("Isma'il ibn Ja'far", "إِسمَاعِيلُ بنُ جَعفَرٍ", died(180, "796–97")),
        ]),
        // Ya'qub
        Settings.Riwayah.ruways: NarratorChain(links: [], students: [
            student("at-Tammar", "التَّمَّارُ", diedAbout(310, "922")),
        ]),
        Settings.Riwayah.rawh: NarratorChain(links: [], students: [
            student("Ibn Wahb", "ابنُ وَهبٍ", diedAbout(300, "913")),
            student("az-Zubayri", "الزُّبَيرِيُّ", diedAbout(300, "913")),
        ]),
        // Khalaf al-Ashir
        Settings.Riwayah.ishaq: NarratorChain(links: [], students: []),
        Settings.Riwayah.idris: NarratorChain(links: [], students: [
            student("ash-Shatti", "الشَّطِّيُّ", died(370, "980–81")),
            student("al-Mutawwi'i", "المُطَّوِّعِيُّ", died(371, "981–82")),
            student("al-Qati'i", "القَطِيعِيُّ", died(368, "978–79")),
        ]),
    ]

    // MARK: - The chains as layers

    private static func imamNode(_ master: QiraahMasterProfile) -> IsnadNode {
        IsnadNode(name: master.id, arabic: master.arabic, detail: master.city.localizedDisplay + JoinSeparator.dot + died(master.diedAH, String(master.diedCE)), role: .imam)
    }

    private static func narratorNode(_ narrator: RiwayahNarratorProfile, highlighted: Bool) -> IsnadNode {
        IsnadNode(name: narrator.name, arabic: narrator.arabic, detail: narrator.city.localizedDisplay + JoinSeparator.dot + died(narrator.diedAH, narrator.diedCE),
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
                }

                ForEach(QiraatProfiles.masters(in: QiraatProfiles.sevenIDs + QiraatProfiles.threeIDs)) { master in
                    Section(header: Text("\(master.id.localizedDisplay.localizedUppercase) · \(master.arabic)")) {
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
#endif
