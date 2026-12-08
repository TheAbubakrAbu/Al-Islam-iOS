import SwiftUI

enum TajweedLegendCategory: String, CaseIterable, Identifiable {
    case lamShamsiyah
    case droppedLetter
    case hamzatWaslSilent
    case idghamBilaGhunnah
    
    case idghamGhunnah
    case generalGhunnah
    case ikhfaaLight
    case ikhfaaHeavy
    case iqlaab
    
    case qalqalah
    case tafkhim
    
    case maddNatural
    case maddNaturalMiniature
    case maddSukoon
    case maddSeparated
    case maddConnected
    case maddNecessary

    enum Section: String, CaseIterable, Identifiable {
        case silents
        case ghunnah
        case sifaat
        case madd

        var id: String { rawValue }

        var title: String {
            switch self {
            case .silents: return String(localized: "Sukn (Silent)")
            case .ghunnah: return String(localized: "Ghunnah (Nasal)")
            case .sifaat: return String(localized: "Sifaat (Articulation)")
            case .madd: return String(localized: "Madd (Elongation)")
            }
        }
    }

    var id: String { rawValue }

    var englishTitle: String {
        switch self {
        case .lamShamsiyah: return String(localized: "Solar Lam")
        case .droppedLetter: return String(localized: "Written but Not Pronounced")
        case .hamzatWaslSilent: return String(localized: "Joining Hamzah")
        case .idghamBilaGhunnah: return String(localized: "Merge Without Ghunnah")
            
        case .idghamGhunnah: return String(localized: "Merge with Ghunnah")
        case .generalGhunnah: return String(localized: "Shaddah Ghunnah")
        case .ikhfaaLight: return String(localized: "Hidden Letter (Light)")
        case .ikhfaaHeavy: return String(localized: "Hidden Letter (Heavy)")
        case .iqlaab: return String(localized: "Noon into Meem")
            
        case .qalqalah: return String(localized: "Bounce Letter")
        case .tafkhim: return String(localized: "Heavy Letter")
            
        case .maddNatural: return String(localized: "Madd Letters (2 Counts)")
        case .maddNaturalMiniature: return String(localized: "Tiny Madd Marks")
        case .maddSukoon: return String(localized: "Ending Madd")
        case .maddSeparated: return String(localized: "Madd Munfasil")
        case .maddConnected: return String(localized: "Madd Muttasil")
        case .maddNecessary: return String(localized: "Madd Lazim")
            
        @unknown default: return rawValue
        }
    }

    var arabicTitle: String {

        switch self {
        case .lamShamsiyah: return "لَامٌ شَمسِيَّة"
        case .droppedLetter: return "حَرفٌ غَيرُ مَنطُوق"
        case .hamzatWaslSilent: return "هَمزَةُ الوَصل"
        case .idghamBilaGhunnah: return "إِدغَامٌ بِلَا غُنَّة"
            
        case .idghamGhunnah: return "إِدغَامٌ بِغُنَّةٍ"
        case .generalGhunnah: return "غُنَّة عَامَّة"
        case .ikhfaaLight: return "إِخفَاء مُرَقَّق"
        case .ikhfaaHeavy: return "إِخفَاء مُفَخَّم"
        case .iqlaab: return "إِقلَاب"
            
        case .qalqalah: return "قَلقَلَة"
        case .tafkhim: return "تَفخِيم"
            
        case .maddNatural: return "مَدٌّ طَبِيعِي"
        case .maddNaturalMiniature: return "مَدٌّ طَبِيعِي صَغِير"
        case .maddSukoon: return "مَدّ الوَقف"
        case .maddSeparated: return "مَدٌّ مُنفَصِل"
        case .maddConnected: return "مَدٌّ مُتَّصِل"
        case .maddNecessary: return "مَدٌّ لَازِم"

        @unknown default: return rawValue

        }

    }

    var transliteration: String {
        switch self {
        case .lamShamsiyah: return "Laam Shamiyyah"
        case .droppedLetter: return "Harf Ghayr Mantuq"
        case .hamzatWaslSilent: return "Hamzat al-Wasl"
        case .idghamBilaGhunnah: return "Idgham Bilaa Ghunnah"
            
        case .idghamGhunnah: return "Idgham Bighunnah"
        case .generalGhunnah: return "Ghunnah Aammah"
        case .ikhfaaLight: return "Ikhfaa (Light)"
        case .ikhfaaHeavy: return "Ikhfaa (Heavy)"
        case .iqlaab: return "Iqlaab"
            
        case .qalqalah: return "Qalqalah"
        case .tafkhim: return "Tafkheem"
            
        case .maddNatural: return "Madd Tabee Letters"
        case .maddNaturalMiniature: return "Madd Tabee Tiny Marks"
        case .maddSukoon: return "Ending Madd"
        case .maddSeparated: return "Madd Munfasil"
        case .maddConnected: return "Madd Muttasil"
        case .maddNecessary: return "Madd Laazim"
            
        @unknown default: return rawValue
        }
    }

    var exactEnglishTranslation: String {
        switch self {
        case .lamShamsiyah: return String(localized: "Solar Lam")
        case .droppedLetter: return String(localized: "Unpronounced letter")
        case .hamzatWaslSilent: return String(localized: "Connecting Hamzah")
        case .idghamBilaGhunnah: return String(localized: "Merging without nasal")
            
        case .idghamGhunnah: return String(localized: "Merging with nasal")
        case .generalGhunnah: return String(localized: "Shaddah nasalization")
        case .ikhfaaLight: return String(localized: "Light Concealment")
        case .ikhfaaHeavy: return String(localized: "Heavy Concealment")
        case .iqlaab: return String(localized: "Conversion")
            
        case .qalqalah: return String(localized: "Echoing bounce")
        case .tafkhim: return String(localized: "Heavy articulation")
            
        case .maddNatural: return String(localized: "Natural elongation letters")
        case .maddNaturalMiniature: return String(localized: "Tiny natural elongation marks")
        case .maddSukoon: return String(localized: "Elongation due to end")
        case .maddSeparated: return String(localized: "Separated elongation")
        case .maddConnected: return String(localized: "Connected elongation")
        case .maddNecessary: return String(localized: "Necessary elongation")
            
        @unknown default: return rawValue
        }
    }

    var englishMeaning: String {
        switch self {
        case .lamShamsiyah:
            return String(localized: "Solar lam: the lam in al- is absorbed into the following sun letter, so that next letter is emphasized.")
        case .droppedLetter:
            return String(localized: "A letter is written in the mushaf but not fully pronounced in recitation.")
        case .hamzatWaslSilent:
            return String(localized: "Hamzat al-wasl is heard only when starting a word and dropped when reading continuously from before it.")
        case .idghamBilaGhunnah:
            return String(localized: "Idgham bilaa ghunnah merges noon/tanween directly into the next letter without nasalization. The same grey marks a noon or tanween merged WITH ghunnah into م، ي، و: the noon itself is not heard, and its ghunnah is colored on the next letter.")
            
        case .idghamGhunnah:
            return String(localized: "Idgham with ghunnah merges a letter into the next one with a nasal sound. This color marks a meem sakin merged into a meem. When noon or tanween merges into ي، ن، م، و, its ghunnah is colored on the next letter.")
        case .generalGhunnah:
            return String(localized: "This is the two-count nasal sound on noon or meem with shaddah. It also marks the letter a noon or tanween merges into with ghunnah, where the nasal sound is heard.")
        case .ikhfaaLight:
            return String(localized: "Light Ikhfaa partially hides noon or tanween before certain letters with a lighter nasal ghunnah.")
        case .ikhfaaHeavy:
            return String(localized: "Heavy Ikhfaa partially hides noon or tanween before heavy letters with a stronger, fuller nasal ghunnah.")
        case .iqlaab:
            return String(localized: "Iqlaab changes noon/tanween to a meem-like sound before baa, with ghunnah. The same color marks a meem sakin hidden before baa (ikhfaa shafawi), the same lip-closed nasal.")
            
        case .qalqalah:
            return String(localized: "Qalqalah is a brief bounce on the Qutb Jad letters when they are sakin or when stopping on them.")
        case .tafkhim:
            return String(localized: "Tafkhim is a heavy, fuller articulation where the sound is pronounced with depth and thickness. The seven isti'la letters are always heavy; raa and the laam of the name of Allah are heavy or light depending on the vowel before them.")
            
        case .maddNatural:
            return String(localized: "Madd tabi'i is the baseline natural stretch of 2 counts on alif, waw, or ya after matching vowels.")
        case .maddNaturalMiniature:
            return String(localized: "Tiny madd marks such as small alif, small waw, and small ya indicate a natural two-count vowel sound written as miniature tashkeel.")
        case .maddSukoon:
            return String(localized: "Ending madd covers stop-based madd, including madd aarid lis-sukoon and madd leen. It is read as 2, 4, or 6 counts when stopping.")
        case .maddSeparated:
            return String(localized: "Madd munfasil is when a word ends with madd and the next word begins with hamzah, so the stretch carries across words.")
        case .maddConnected:
            return String(localized: "Madd muttasil is when a madd letter is followed by hamzah in the same word, so it is lengthened beyond natural madd.")
        case .maddNecessary:
            return String(localized: "Madd lazim is an obligatory fixed stretch of 6 counts due to a shaddah after madd.")

        @unknown default:
            return String(localized: "Tajweed rule meaning")
        }
    }

    /// The ayah the legend shows this rule in (Hafs an Asim's text): short, familiar, and carrying
    /// the rule where the engine colors it; `TajweedLegendExampleTests` holds each to that. Several rules
    /// share al-Fatihah on purpose, the surah every reader knows by heart.
    var exampleAyah: (surah: Int, ayah: Int) {
        switch self {
        case .lamShamsiyah: return (91, 1)          // وَٱلشَّمْسِ
        case .droppedLetter: return (2, 5)          // أُولَـٰئِكَ, the silent waw
        case .hamzatWaslSilent: return (1, 2)       // لِلَّهِ رَبِّ ٱلْعَـٰلَمِينَ
        case .idghamBilaGhunnah: return (2, 2)      // هُدًى لِّلْمُتَّقِينَ
        case .idghamGhunnah: return (104, 8)        // عَلَيۡهِم مُّؤۡصَدَةٞ (the engine's ghunnah merge: the meem into meem)
        case .generalGhunnah: return (114, 1)       // ٱلنَّاسِ
        case .ikhfaaLight: return (2, 3)            // يُنفِقُونَ
        case .ikhfaaHeavy: return (2, 4)            // مِن قَبْلِكَ
        case .iqlaab: return (96, 15)               // لَنَسْفَعًا بِٱلنَّاصِيَةِ
        case .qalqalah: return (85, 1)              // ٱلْبُرُوجِ
        case .tafkhim: return (1, 1)                // ٱلرَّحْمَـٰنِ
        case .maddNatural: return (1, 5)            // إِيَّاكَ (1:2's ٱلۡعَـٰلَمِينَ writes its alif as a dagger: a tiny mark)
        case .maddNaturalMiniature: return (1, 1)   // the dagger alif of ٱلرَّحْمَـٰنِ
        case .maddSukoon: return (1, 5)             // نَسْتَعِينُ
        case .maddSeparated: return (108, 1)        // إِنَّآ أَعْطَيْنَـٰكَ
        case .maddConnected: return (110, 1)        // جَآءَ
        case .maddNecessary: return (1, 7)          // ٱلضَّآلِّينَ
        @unknown default: return (1, 1)
        }
    }

    var countLabel: String? {
        switch self {
        case .maddNatural, .maddNaturalMiniature, .idghamGhunnah, .generalGhunnah, .ikhfaaLight, .ikhfaaHeavy, .iqlaab:
            return String(localized: "2 counts")
        case .maddSukoon:
            return String(localized: "2, 4, or 6 counts")
        case .maddSeparated:
            return String(localized: "2, 4, or 5 counts")
        case .maddConnected:
            return String(localized: "4 or 5 counts")
        case .maddNecessary:
            return String(localized: "6 counts")
        default:
            return nil
        }
    }

    var applicableLettersDetail: String? {
        switch self {
        case .idghamBilaGhunnah:
            return String(localized: "When noon (ن) or tanween comes before: ل، ر. Also the noon or tanween before م، ي، و, a merge with ghunnah whose ghunnah is colored on the next letter")
            
        case .idghamGhunnah:
            return String(localized: "When meem sakin comes before: م. A noon sound (ن or tanween) before ي، ن، م، و is also a merge with ghunnah; its ghunnah is colored on the next letter")
        case .generalGhunnah:
            return String(localized: "Noon or meem with shaddah. Also ي or و when a noon or tanween merges into it with ghunnah")
        case .ikhfaaLight:
            return String(localized: "When a noon sound (ن or tanween) comes before lighter letters: ت، ث، ج، د، ذ، ز، س، ش، ف، ك")
        case .ikhfaaHeavy:
            return String(localized: "When a noon sound (ن or tanween) comes before heavier letters: ص، ض، ط، ظ، ق")
        case .iqlaab:
            return String(localized: "When noon (ن) or tanween comes before: ب (changes to meem sound). Also meem sakin before ب (ikhfaa shafawi)")
            
        case .qalqalah:
            return String(localized: "Letters that bounce when they have sukoon or are stopped on: ق، ط، ب، ج، د")
        case .tafkhim:
            return String(localized: "Letters pronounced heavily (elevated tongue): خ، ص، ض، غ، ط، ق، ظ. Also raa, and the laam of ٱللَّه after a fatha or damma (ٱللَّهُ) - it is light after a kasra (بِٱللَّهِ)")
            
        case .maddNatural:
            return String(localized: "Occurs on madd letters: ا، و، ي (normal 2-count elongation)")
        case .maddNaturalMiniature:
            return String(localized: "Occurs on miniature madd marks: alif sagheerah, waw sagheerah, ya sagheerah")
        case .maddSukoon:
            return String(localized: "When stopping creates madd aarid lis-sukoon after ا، و، ي, or madd leen after َ + وۡ / َ + يۡ")
        case .maddSeparated:
            return String(localized: "When madd letters (ا، و، ي) are followed by hamzah in the next word")
        case .maddConnected:
            return String(localized: "When madd letters (ا، و، ي) are followed by hamzah in the same word")
        case .maddNecessary:
            return String(localized: "When madd letters (ا، و، ي) are followed by a permanent sukoon or shaddah")
            
        default:
            return nil
        }
    }

    /// The color this rule paints in everywhere in the app: the reader's own pick when there is one
    /// (`TajweedColorOverrides`, chosen on the rule's long-description card in the legend), else the
    /// canonical one.
    var color: Color {
        TajweedColorOverrides.shared.color(forKey: TajweedColorOverrides.key(for: self)) ?? defaultColor
    }

    /// Canonical color for this rule, before any custom pick.
    var defaultColor: Color {
        switch self {
        case .lamShamsiyah: return Color(red: 0.7059, green: 0.7059, blue: 0.7059) // B4B4B4
        case .hamzatWaslSilent: return Color(red: 0.7059, green: 0.7059, blue: 0.7059) // B4B4B4
        case .droppedLetter: return Color(red: 0.7059, green: 0.7059, blue: 0.7059) // B4B4B4
        case .idghamBilaGhunnah: return Color(red: 0.7059, green: 0.7059, blue: 0.7059) // B4B4B4
            
        case .idghamGhunnah: return Color(red: 0.2706, green: 0.7373, blue: 0.4510) // 45BC73
        case .generalGhunnah: return Color(red: 0.2706, green: 0.7373, blue: 0.4510) // same as idgham bighunnah
        case .ikhfaaLight: return Color(red: 0.2706, green: 0.7373, blue: 0.4510) // 45BC73 light green
        case .ikhfaaHeavy: return Color(red: 0.1216, green: 0.6667, blue: 0.5804) // 1FAA94 teal-accent green
        case .iqlaab: return Color(red: 0.4588, green: 0.6980, blue: 0.2000) // 75B233 olive-green
            
        case .tafkhim: return Color(red: 0.2314, green: 0.5216, blue: 0.7608) // 3B85C2
        case .qalqalah: return Color(red: 0.4706, green: 0.8000, blue: 0.9765) // 78CCF9
            
        case .maddNatural: return Color(red: 0.7255, green: 0.5490, blue: 0.1843) // B98C2F
        case .maddNaturalMiniature: return Color(red: 0.7255, green: 0.5490, blue: 0.1843) // B98C2F
        case .maddSukoon: return Color(red: 0.8902, green: 0.4745, blue: 0.2078) // E37935
        case .maddSeparated: return Color(red: 0.9216, green: 0.3176, blue: 0.6667) // EB51AA
        case .maddConnected: return Color(red: 0.8510, green: 0.2706, blue: 0.2431) // D9453E
        case .maddNecessary: return Color(red: 0.6824, green: 0.1451, blue: 0.0902) // AE2517
            
        @unknown default: return Color.secondary
        }
    }

    var section: Section {
        switch self {
        case .lamShamsiyah, .droppedLetter, .hamzatWaslSilent, .idghamBilaGhunnah:
            return .silents
        case .tafkhim, .qalqalah:
            return .sifaat
        case .maddNatural, .maddNaturalMiniature, .maddSukoon, .maddConnected, .maddSeparated, .maddNecessary:
            return .madd
        case .idghamGhunnah, .generalGhunnah, .ikhfaaLight, .ikhfaaHeavy, .iqlaab:
            return .ghunnah
        }
    }

    var sortRank: Int {
        switch self {
        case .lamShamsiyah: return 0
        case .droppedLetter: return 1
        case .hamzatWaslSilent: return 2
        case .idghamBilaGhunnah: return 3
            
        case .generalGhunnah: return 4
        case .idghamGhunnah: return 5
        case .ikhfaaLight: return 6
        case .ikhfaaHeavy: return 7
        case .iqlaab: return 8
            
        case .qalqalah: return 9
        case .tafkhim: return 10
            
        case .maddNatural: return 11
        case .maddNaturalMiniature: return 12
        case .maddSukoon: return 13
        case .maddNecessary: return 14
        case .maddSeparated: return 15
        case .maddConnected: return 16
        }
    }

    var shortDescription: String {
        switch self {
        case .lamShamsiyah:
            return String(localized: "Lam of al- is silent before sun letters.")
        case .droppedLetter:
            return String(localized: "Letter written in the script but dropped in recitation.")
        case .hamzatWaslSilent:
            return String(localized: "Start-only hamzah; dropped when connecting.")
        case .idghamBilaGhunnah:
            return String(localized: "Silent-style merge into next without nasal sound.")
            
        case .idghamGhunnah:
            return String(localized: "Merge into the next letter with nasal.")
        case .generalGhunnah:
            return String(localized: "Noon/meem with shaddah nasal sound.")
        case .ikhfaaLight:
            return String(localized: "Lightly hide noon or tanween with nasal.")
        case .ikhfaaHeavy:
            return String(localized: "Heavily hide noon or tanween with nasal.")
        case .iqlaab:
            return String(localized: "Noon/tanween turns to meem before baa.")
            
        case .qalqalah:
            return String(localized: "Qutb jad letters bounce on sukoon/stop.")
        case .tafkhim:
            return String(localized: "Heavy, full-mouth pronunciation.")
            
        case .maddNatural:
            return String(localized: "From full vowel letters: alif, waw, or yaa.")
        case .maddNaturalMiniature:
            return String(localized: "From tiny vowel diacritics: small alif, waw, or yaa.")
        case .maddSukoon:
            return String(localized: "Stop-based madd, including aarid and leen.")
        case .maddSeparated:
            return String(localized: "Madd at word end before next hamzah.")
        case .maddConnected:
            return String(localized: "Madd letter + hamzah in one word.")
        case .maddNecessary:
            return String(localized: "Fixed required madd due to shaddah after madd.")
            
        @unknown default:
            return String(localized: "Tajweed rule")
        }
    }

    var longDescription: String {
        switch self {
        case .lamShamsiyah:
            return String(localized: "In connected recitation, this appears most clearly in words beginning with al- followed by sun letters (like ta, daal, seen, sheen). The lam remains in writing but is absorbed into the next consonant, which is heard with emphasis/doubling.")
        case .droppedLetter:
            return String(localized: "This is a practical reading aid for orthographic letters preserved in the Uthmani script while the transmitted recitation does not fully sound them. Examples can include dropped alif, dropped yaa, or similar written forms that remain visible for script fidelity.")
        case .hamzatWaslSilent:
            return String(localized: "Its role is to allow smooth word-initial pronunciation when starting, but to avoid extra breaks mid-flow when linking words. In practice, students should test both states: start from the word (hear hamzah), then connect from before it (hamzah drops).")
        case .idghamBilaGhunnah:
            return String(localized: "Unlike ghunnah-based merges, no nasal hold is maintained here; the sound moves straight into the target letter. This makes timing cleaner and shorter, so avoid adding extra nasal color by habit.")
            
        case .idghamGhunnah:
            return String(localized: "The first letter blends fully into the following letter with a gentle nasal ghunnah, while keeping clear timing and resonance. In the text this color sits on the first meem when meem meets meem (idgham shafawi). When noon or tanween merges with ghunnah, the noon itself is not heard, so the color goes on the letter that carries the ghunnah.")
        case .generalGhunnah:
            return String(localized: "Use this for explicit noon or meem with shaddah. It is also painted on the letter that receives a merge with ghunnah (ي، ن، م، و after noon or tanween, and م after meem sakin), so the nasal sound is colored where it is heard.")
        case .ikhfaaLight:
            return String(localized: "This is a light concealment, where the noon or tanween is partially hidden with a soft nasal ghunnah. The sound remains subtle, balancing clarity and smooth transition without fully merging. A meem sakin before baa (ikhfaa shafawi) is hidden in a similar way; it takes iqlab's color, the same lip-closed nasal.")
        case .ikhfaaHeavy:
            return String(localized: "This is a heavier concealment, where the noon or tanween is partially hidden with a stronger nasal ghunnah. The tongue prepares for the next letter while the ghunnah carries the sound, requiring careful control and balance.")
        case .iqlaab:
            return String(localized: "The practical cue is the following baa: articulation shifts toward the lips with a meem-quality nasal sound before entering baa. Done correctly, the transition sounds natural and connected rather than abrupt.")
            
        case .qalqalah:
            return String(localized: "The effect is a quick release, not an added harakah and not a long vowel. Strength can vary by position, but the principle stays the same: keep it crisp and brief so the consonant remains clear without over-bouncing.")
        case .tafkhim:
            return String(localized: "A useful way to hear it is contrast: read the same syllable lightly, then with tafkhim, and notice the darker resonance. It is strongest on isti'la letters and should stay controlled so heaviness does not spread into nearby vowels or letters.")
        
        case .maddNatural:
            return String(localized: "Because it is the reference madd length, mastering its steady two-count rhythm helps calibrate all longer madd forms. The stretch should sound even and relaxed, not clipped and not drifting longer than intended.")
        case .maddNaturalMiniature:
            return String(localized: "These tiny written signs carry the same two-count natural vowel sound but are controlled separately so you can hide or show miniature Uthmani madd marks independently from normal madd letters.")
        case .maddSukoon:
            return String(localized: "The key condition is pausing at the word ending. This includes madd aarid lis-sukoon, where the final letter becomes temporarily sakin after a normal madd letter, and madd leen, where a sakin waaw or yaa follows a fathah and is stretched softly when stopping. Use 2, 4, or 6 counts consistently, and keep madd leen no longer than the madd aarid length chosen in the same recitation.")
        case .maddSeparated:
            return String(localized: "Because the hamzah is in the following word, scholars classify this separately from muttasil. Allowed lengths vary by riwayah, so learners should follow one taught pattern and avoid switching counts randomly in the same recitation. This color also marks Madd Munfasil Hukmi (\"ruled\" separated). In a handful of words, the vocative يَٰٓ (\"O…\") and demonstrative هَٰٓ (\"these…\") particles are written joined to a following hamzah, such as يَٰٓأَيُّهَا and هَٰٓؤُلَآءِ; there, only that superscript-particle sequence is treated as separated even though it sits inside one written word.")
        case .maddConnected:
            return String(localized: "Since both elements occur inside one word, this is treated as a stronger extension than natural madd. Keep the elongation measured and stable according to your riwayah so the hamzah after it remains clear and not swallowed. Note one exception: in the يَٰٓ/هَٰٓ particle words (e.g. يَٰٓأَيُّهَا, هَٰٓؤُلَآءِ) the superscript madd before the hamzah is recited as Madd Munfasil Hukmi instead, but any real madd letter + hamzah elsewhere in those same words (e.g. لَآءِ in هَٰٓؤُلَآءِ) stays muttasil.")
        case .maddNecessary:
            return String(localized: "This category is fixed and not flexible like optional madd forms, so it should be given its full required length whenever encountered. Its consistency is one of the easiest ways to stabilize rhythm and accuracy in longer passages.")
            
        @unknown default:
            return String(localized: "Tajweed rule")
        }
    }
}

// MARK: - Rules painted in another rule's color

/// A rule that is painted in another rule's color by design, under its own name.
///
/// Two rules borrow a color. A noon or tanween merged WITH ghunnah into م ي و is not itself heard,
/// so it is drawn grey like a merge without ghunnah, and its ghunnah is drawn on the next letter.
/// A meem sakin hidden before ب (ikhfa shafawi) is the same lip-closed nasal as iqlab, and takes
/// iqlab's color. The colors were right; the word card named them by the color, calling 3,664
/// merges with ghunnah "Merge Without Ghunnah" and 496 hidden meems "Noon into Meem" (2026-10-05).
enum TajweedRuleAlias: String, CaseIterable {
    case idghamWithGhunnah
    case ikhfaaShafawi

    var englishTitle: String {
        switch self {
        case .idghamWithGhunnah: return TajweedLegendCategory.idghamGhunnah.englishTitle
        case .ikhfaaShafawi: return String(localized: "Hidden Meem")
        }
    }

    var arabicTitle: String {
        switch self {
        case .idghamWithGhunnah: return TajweedLegendCategory.idghamGhunnah.arabicTitle
        case .ikhfaaShafawi: return "إِخفَاءٌ شَفَوِيّ"
        }
    }

    var transliteration: String {
        switch self {
        case .idghamWithGhunnah: return TajweedLegendCategory.idghamGhunnah.transliteration
        case .ikhfaaShafawi: return "Ikhfaa Shafawi"
        }
    }
}

/// One rule as the word card lists it: the color painted on the letters, under the rule's own name.
struct TajweedWordRule: Identifiable, Hashable {
    /// The legend category whose color is painted (and whose switch hides it).
    let category: TajweedLegendCategory
    /// Set when the rule is not the one the color is named for.
    let alias: TajweedRuleAlias?

    var id: String { alias.map { "\(category.rawValue).\($0.rawValue)" } ?? category.rawValue }
    var color: Color { category.color }
    var englishTitle: String { alias?.englishTitle ?? category.englishTitle }
    var arabicTitle: String { alias?.arabicTitle ?? category.arabicTitle }
    var transliteration: String { alias?.transliteration ?? category.transliteration }
}

/// One letter of a tapped word whose weight is a question, and how heavy it is read there
/// (`TajweedStore.letterWeights`): the seven isti'la letters, every raa, the laam of Allah's name.
struct TajweedLetterWeight: Identifiable, Hashable {
    enum Kind: Hashable {
        /// A heavy letter at its full weight.
        case heavy
        /// One of the four that clamp (ص ض ط ظ) under a kasra: lighter, still clearly heavy.
        case heavyLighter
        /// ق غ خ under a kasra: the lightest heavy sound there is, still never light.
        case heavyLightest
        case light
    }

    /// The letter as written in the word, its marks included.
    let letter: String
    /// The bare letter: ر, ق, ل...
    let base: Character
    let kind: Kind
    /// Why, in one sentence.
    let reason: String
    /// Its place in the word (utf16), which keeps two of the same letter apart.
    let offset: Int

    var id: Int { offset }

    var title: String {
        switch kind {
        case .heavy: return String(localized: "Heavy")
        case .heavyLighter: return String(localized: "Heavy, a little lighter")
        case .heavyLightest: return String(localized: "Heavy, at its lightest")
        case .light: return String(localized: "Light")
        }
    }
}

/// One thing about how a tapped word is read that the tajweed colors do not say
/// (`TajweedStore.readingNotes`; Abu, 2026-12-07: "it doesn't change the color but if I double tap a
/// word it can mention that"). A note paints nothing and is not in the legend. It names a rule that has
/// no color of its own (a clear noon or meem, a moon-letter laam), says more about a letter a broad
/// color already covers (which qalqalah, which merge, why a long vowel is grey), or says how the word
/// starts and stops.
struct TajweedReadingNote: Identifiable, Hashable {
    enum Kind: String, CaseIterable {
        case clearNoon, clearNoonOneWord, clearMeem, moonLetter
        case lesserQalqalah, greaterQalqalah
        case softLetter, heavyAlif, maddBadal
        case mergedSame, mergedSameExit, mergedClose, mergedIncomplete
        case tanweenJoined, longVowelDropped, alifAtStop
        case startFatha, startKasra, startDamma
        case stopTaaMarbootah, stopIwad, stopMadd, stopLeen, stopQalqalah
    }

    /// The card a note is listed in.
    enum Group {
        case reading, starting, stopping
    }

    let kind: Kind
    /// The letter as written in the word, its marks included (pause signs left off).
    let letter: String
    /// What to do, in a sentence or two.
    let detail: String
    /// Its place in the word (utf16), which keeps two notes of one kind apart.
    let offset: Int

    var id: String { "\(kind.rawValue).\(offset)" }

    var group: Group {
        switch kind {
        case .startFatha, .startKasra, .startDamma: return .starting
        case .stopTaaMarbootah, .stopIwad, .stopMadd, .stopLeen, .stopQalqalah: return .stopping
        default: return .reading
        }
    }

    var title: String {
        switch kind {
        case .clearNoon, .clearNoonOneWord: return String(localized: "Clear Noon")
        case .clearMeem: return String(localized: "Clear Meem")
        case .moonLetter: return String(localized: "Moon Letter")
        case .lesserQalqalah: return String(localized: "Lesser Qalqalah")
        case .greaterQalqalah, .stopQalqalah: return String(localized: "Greater Qalqalah")
        case .softLetter: return String(localized: "Soft Letter")
        case .heavyAlif: return String(localized: "Heavy Alif")
        case .maddBadal: return String(localized: "Hamzah Before the Madd")
        case .mergedSame, .mergedSameExit, .mergedClose, .mergedIncomplete: return String(localized: "Two Letters Merged")
        case .tanweenJoined: return String(localized: "Tanween Joined with a Kasra")
        case .longVowelDropped: return String(localized: "Long Vowel Dropped")
        case .alifAtStop: return String(localized: "Alif Read Only at a Stop")
        case .startFatha: return String(localized: "Start with a Fatha")
        case .startKasra: return String(localized: "Start with a Kasra")
        case .startDamma: return String(localized: "Start with a Damma")
        case .stopTaaMarbootah: return String(localized: "Read as Haa")
        case .stopIwad: return String(localized: "Tanween Becomes Alif")
        case .stopMadd: return TajweedLegendCategory.maddSukoon.englishTitle
        case .stopLeen: return String(localized: "Madd Leen")
        }
    }

    /// The rule's Arabic name in Latin letters, in the app's spelling. Empty when the title says it all.
    var term: String {
        switch kind {
        case .clearNoon: return "Idhaar Halqi"
        case .clearNoonOneWord: return "Idhaar Mutlaq"
        case .clearMeem: return "Idhaar Shafawi"
        case .moonLetter: return "Laam Qamariyyah"
        case .lesserQalqalah: return "Qalqalah Sughra"
        case .greaterQalqalah, .stopQalqalah: return "Qalqalah Kubra"
        case .softLetter: return "Leen"
        case .heavyAlif: return "Tafkheem"
        case .maddBadal: return "Madd Badal"
        case .mergedSame: return "Idghaam Mutamaathilayn"
        case .mergedSameExit: return "Idghaam Mutajaanisayn"
        case .mergedClose: return "Idghaam Mutaqaaribayn"
        case .mergedIncomplete: return "Idghaam NaaqiS"
        case .tanweenJoined, .longVowelDropped: return "Iltiqaa as-Saakinayn"
        case .alifAtStop: return ""
        case .startFatha, .startKasra, .startDamma: return "Hamzatul WaSl"
        case .stopTaaMarbootah: return "Taa MarbuuTah"
        case .stopIwad: return "Madd Iwad"
        case .stopMadd: return "Madd AariD lis-Sukoon"
        case .stopLeen: return ""
        }
    }

    var arabicTerm: String {
        switch kind {
        case .clearNoon: return "إِظهَار حَلقِيّ"
        case .clearNoonOneWord: return "إِظهَار مُطلَق"
        case .clearMeem: return "إِظهَار شَفَوِيّ"
        case .moonLetter: return "لَام قَمَرِيَّة"
        case .lesserQalqalah: return "قَلقَلَة صُغرَى"
        case .greaterQalqalah, .stopQalqalah: return "قَلقَلَة كُبرَى"
        case .softLetter: return "حَرف لِين"
        case .heavyAlif: return "تَفخِيم"
        case .maddBadal: return "مَدّ البَدَل"
        case .mergedSame: return "إِدغَام مُتَمَاثِلَين"
        case .mergedSameExit: return "إِدغَام مُتَجَانِسَين"
        case .mergedClose: return "إِدغَام مُتَقَارِبَين"
        case .mergedIncomplete: return "إِدغَام نَاقِص"
        case .tanweenJoined, .longVowelDropped: return "اِلتِقَاء السَّاكِنَين"
        case .alifAtStop: return ""
        case .startFatha, .startKasra, .startDamma: return "هَمزَةُ الوَصل"
        case .stopTaaMarbootah: return "تَاء مَربُوطَة"
        case .stopIwad: return "مَدّ العِوَض"
        case .stopMadd: return "مَدّ عَارِض لِلسُّكُون"
        case .stopLeen: return "مَدّ اللِّين"
        }
    }
}

/// One letter a word's tajweed rule is painted on (`TajweedStore.wordRuleLetters`): the letter with its
/// marks, and which of its scalars the rule paints (the dagger alif of رَٰ, not the raa under it).
struct TajweedRuleLetter: Hashable {
    let text: String
    /// Indices into `text.unicodeScalars`.
    let painted: Set<Int>
}

// MARK: - Custom rule colors

/// The reader's own color for a tajweed rule, replacing the canonical one wherever that rule paints:
/// both readers, the word cards, the quick peek, and the legend itself. It is chosen in ONE place, the
/// rule's long-description card in the Tajweed Legend (Abu, 2026-09-20), for Hafs and every riwayah.
///
/// Keys. A Hafs category is "hafs.<rawValue>". A print-derived riwayah rule is "riwayah.<rule key>",
/// and a rule key is meaning-stable across the 19 packs (the property the legend's show/hide already
/// rides on), so recoloring "idgham" recolors it in every riwayah that marks it. "khilaf_word" and
/// "khilaf_harf" are one rule under two printed captions and share a color.
///
/// Storage: `Settings.tajweedCustomColors`, "key=RRGGBB" comma-joined and key-sorted, so the string
/// is also a stable signature. Every render-invalidation signature that bakes tajweed colors in folds
/// `signature` in; reading it re-syncs the parsed table with the stored string, which is how a value
/// that arrived from outside (the Watch sync, a DEBUG seed) takes effect without a call to `adopt`.
///
/// The painters run on the prewarm queues as well as on main, so the table sits behind a lock.
final class TajweedColorOverrides: @unchecked Sendable {
    static let shared = TajweedColorOverrides()
    static let storageKey = "tajweedCustomColors"

    private struct RGB {
        let red: Double
        let green: Double
        let blue: Double
    }

    private let lock = NSLock()
    private var raw = ""
    private var table: [String: RGB] = [:]

    private init() {
        adopt(raw: UserDefaults.standard.string(forKey: Self.storageKey) ?? "")
    }

    // MARK: Keys

    static func key(for category: TajweedLegendCategory) -> String {
        "hafs.\(category.rawValue)"
    }

    /// The two khilaf captions ("the word / the letter differing from Hafs") fold onto one key: the
    /// same magenta marking the same thing, whichever wording that riwayah's print chose.
    static func key(forRiwayahRule rule: String) -> String {
        "riwayah.\(rule == "khilaf_word" ? "khilaf_harf" : rule)"
    }

    // MARK: Reading

    /// The stored string, re-synced first: fold this into any cache key or Equatable signature whose
    /// output bakes tajweed colors in.
    var signature: String {
        let stored = UserDefaults.standard.string(forKey: Self.storageKey) ?? ""
        lock.lock()
        let stale = stored != raw
        lock.unlock()
        if stale { adopt(raw: stored) }
        return stored
    }

    var isEmpty: Bool {
        lock.lock(); defer { lock.unlock() }
        return table.isEmpty
    }

    func isCustomized(_ key: String) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return table[key] != nil
    }

    func color(forKey key: String) -> Color? {
        lock.lock()
        let rgb = table.isEmpty ? nil : table[key]
        lock.unlock()
        return rgb.map { Color(red: $0.red, green: $0.green, blue: $0.blue) }
    }

    #if canImport(UIKit)
    func uiColor(forKey key: String) -> UIColor? {
        lock.lock()
        let rgb = table.isEmpty ? nil : table[key]
        lock.unlock()
        return rgb.map { UIColor(red: $0.red, green: $0.green, blue: $0.blue, alpha: 1) }
    }
    #endif

    // MARK: Writing

    /// The stored string with `key` set to `hex` ("RRGGBB"), or cleared when `hex` is nil or not a
    /// color. Pure: the caller writes it to `Settings.tajweedCustomColors` (which publishes) and
    /// then calls `adopt`.
    func encoded(setting hex: String?, forKey key: String) -> String {
        lock.lock()
        var entries = Self.parse(raw)
        lock.unlock()
        if let hex, let normalized = Self.normalizedHex(hex) {
            entries[key] = normalized
        } else {
            entries.removeValue(forKey: key)
        }
        return Self.encode(entries)
    }

    /// The stored string without any of `keys`.
    func encoded(clearing keys: [String]) -> String {
        lock.lock()
        var entries = Self.parse(raw)
        lock.unlock()
        for key in keys { entries.removeValue(forKey: key) }
        return Self.encode(entries)
    }

    /// Makes `raw` the table the painters read.
    func adopt(raw newRaw: String) {
        var parsed: [String: RGB] = [:]
        for (key, hex) in Self.parse(newRaw) {
            guard let value = UInt64(hex, radix: 16) else { continue }
            parsed[key] = RGB(
                red: Double((value >> 16) & 0xFF) / 255,
                green: Double((value >> 8) & 0xFF) / 255,
                blue: Double(value & 0xFF) / 255
            )
        }
        lock.lock()
        raw = newRaw
        table = parsed
        lock.unlock()
    }

    // MARK: Format

    private static func parse(_ raw: String) -> [String: String] {
        var entries: [String: String] = [:]
        for pair in raw.split(separator: ",") {
            let parts = pair.split(separator: "=", maxSplits: 1)
            guard parts.count == 2, let hex = normalizedHex(String(parts[1])) else { continue }
            entries[String(parts[0])] = hex
        }
        return entries
    }

    private static func encode(_ entries: [String: String]) -> String {
        entries.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: ",")
    }

    private static func normalizedHex(_ hex: String) -> String? {
        var text = hex.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if text.hasPrefix("#") { text.removeFirst() }
        guard text.count == 6, UInt64(text, radix: 16) != nil else { return nil }
        return text
    }
}

/// Single source of truth for tajweed coloring constants and rule-group metadata.
///
/// Keep the rule engine in one place so Quran rendering, legend labels, and future color tweaks
/// all read from the same definitions instead of duplicating sets and maps across files.
///
/// ============================================================================================
/// TAJWEED ENGINE REFERENCE
/// ============================================================================================
/// This is the full specification of how the app classifies and colors tajweed, written so a future
/// standalone engine can be rebuilt from it. `TajweedLegendCategory` (above) is the public rule set and
/// owns the canonical color + copy for each rule; the per-letter DETECTION lives in `QuranData`
/// (`collectMaddAndWaslPaintOps`, `appendExplicitMaddahPaintOps`, `appendTreeDrivenPaintOps`, and the
/// `append…PaintOps` helpers). This comment ties the two together and enumerates every exception.
///
/// --------------------------------------------------------------------------------------------
/// 1. PIPELINE (how a colored ayah is produced)
/// --------------------------------------------------------------------------------------------
///   a. The ayah's `textArabic` is split into GRAPHEME CLUSTERS (`CharacterClusterInfo`): one base
///      Arabic letter plus its trailing combining marks (harakat, shadda, maddah, dagger alif, small
///      high marks, etc.). Word boundaries are whitespace clusters (`wordClusterRanges`).
///   b. Two independent producers emit `PaintOp`s (a UTF-16 range + category + integer priority):
///        • TREE-DRIVEN: precomputed annotations decoded from the bundled tajweed JSON, keyed by
///          (surah, ayah), mapped to categories via `treeDrivenRuleMap`. Used mainly for the
///          ghunnah / ikhfaa / iqlaab / idgham / qalqalah / silent families.
///        • HEURISTIC: per-cluster scanning for madd, tafkhim, qalqalah, lam shamsiyyah, hamzat wasl,
///          and the madd EXCEPTIONS below. This is authoritative for madd.
///   c. All ops are sorted ascending by priority and applied per UTF-16 unit, so the HIGHEST priority
///      wins on any overlap (see `PaintPriority` in `QuranData`). Waqf ornaments are skipped.
///   d. A category is only painted if the user has it enabled (`isTajweedCategoryVisible`) and it is not
///      in `stopBasedCategories` (stop-only madds are computed but intentionally not painted yet).
///
/// --------------------------------------------------------------------------------------------
/// 2. KEY UNICODE SCALARS (the engine is scalar-driven, never glyph-driven)
/// --------------------------------------------------------------------------------------------
///   Madd letters (full):        alif U+0627, waw U+0648, yaa U+064A; alif-maqsura U+0649; alif-madda U+0622
///   Madd letters (superscript): dagger alif U+0670, small waw U+06E5, small yaa U+06E6, small high yaa U+06E7
///   Maddah (explicit madd):     U+0653  (turns a carrier into an explicit muttasil/munfasil/lazim madd)
///   Hamza (base letters):       U+0621 ء, U+0623 أ, U+0624 ؤ, U+0625 إ, U+0626 ئ
///   Hamza (combining, on seat): U+0654 (above), U+0655 (below) - e.g. tatweel+ٔ
///   Hamzat al-wasl:             U+0671 ٱ  (silent when connecting)
///   Harakat / shadda / sukoon:  fatha U+064E, damma U+064F, kasra U+0650, shadda U+0651, sukoon U+0652
///   Tanwin:                     fathatayn U+064B, dammatayn U+064C, kasratayn U+064D (+ Uthmani variants)
///   Iqlaab/ikhfaa tiny marks:   small high meem U+06E2, small low meem U+06ED (silent tanwin carriers)
///   Waqf ornaments:             U+06D6…U+06ED skipped for coloring EXCEPT {U+06E1, U+06E2, U+06E5,
///                               U+06E6, U+06E7, U+06ED} which are parts of letters, not stop symbols.
///
/// --------------------------------------------------------------------------------------------
/// 3. RULE TAXONOMY (category · trigger · length)
/// --------------------------------------------------------------------------------------------
///   MADD - elongation
///     • maddNatural (Tabi'i) ......... full madd letter preceded by its matching vowel, with NO maddah,
///                                      NO sukoon after, and not before hamza/hamzat-wasl. 2 counts.
///     • maddNaturalMiniature ......... a superscript madd mark (dagger alif / small waw / small yaa)
///                                      that does NOT itself carry a maddah. Still 2 counts.
///     • maddConnected (Muttasil) ..... madd letter + hamza in the SAME word. 4–5 counts (obligatory).
///     • maddSeparated (Munfasil) ..... madd letter ending a word + hamza starting the NEXT word.
///                                      2/4/5 counts. ALSO carries Munfasil Hukmi (see exceptions).
///     • maddSukoon (Aarid/Leen) ...... only when STOPPING: a madd letter (aarid) or leen (sakin
///                                      waw/yaa after fatha) before the final letter. 2/4/6 counts.
///                                      In `stopBasedCategories` → computed but not painted by default.
///     • maddNecessary (Lazim) ........ madd + permanent sukoon or shadda. 6 counts. Includes Lazim
///                                      Harfi (muqatta'at letter names) and Lazim Kalimi (e.g. ٱلضَّآلِّينَ).
///   GHUNNAH / NASAL (2-count nasal)
///     • idghamGhunnah, idghamBilaGhunnah, generalGhunnah, ikhfaaLight, ikhfaaHeavy, iqlaab - driven by
///       noon/tanwin + following letter (see the noon/tanwin sets below) and by tree annotations.
///   SIFAAT / ARTICULATION
///     • qalqalah ..... qutb-jad letters (ق ط ب ج د) on sukoon or when stopped. Verse-final too.
///     • tafkhim ...... isti'la letters (خ ص ض ط ظ غ ق); final ر has its own higher-priority case.
///   SILENT / JOINING (gray)
///     • hamzatWaslSilent, droppedLetter, lamShamsiyah, idghamBilaGhunnah.
///
/// --------------------------------------------------------------------------------------------
/// 4. NOON / TANWIN & MEEM TABLES (used by the ghunnah family)
/// --------------------------------------------------------------------------------------------
///   After noon-sakin / tanwin:
///     ن only ........... idgham WITH ghunnah          (`noonTanweenTargetOnlyIdghamLetters`)
///     م ي و ............ split idgham handling         (`noonTanweenSplitIdghamLetters`)
///     ل ر .............. idgham WITHOUT ghunnah        (`noonTanweenSourceOnlyIdghamLetters`)
///     ب ................ iqlaab (noon → meem sound)
///     ص ض ط ظ ق ........ ikhfaa HEAVY                  (`ikhfaaHeavyLetters`)
///     ت ث ج د ذ ز س ش ف ك  ikhfaa LIGHT               (`ikhfaaLightLetters`)
///   After meem-sakin: ب → iqlaab(shafawi-style), م → idgham ghunnah.
///   Helper alif/alif-maqsura after fathatayn is skipped to find the governed letter
///   (`fathataynFollowerSkipLetters`).
///
/// --------------------------------------------------------------------------------------------
/// 5. EXPLICIT-MADDAH CLASSIFIER (the core madd decision) - `explicitMaddahCategory`
/// --------------------------------------------------------------------------------------------
///   For any cluster carrying a maddah (U+0653) that is NOT a final-aarid carrier and NOT a tiny mark:
///     1. If the NEXT non-space cluster has a shadda → Lazim (maddNecessary).
///     2. Else scan forward, skipping transparent marks (tatweel, harakat) and hamzat-wasl:
///          • first hamza found  → with a word break before it = Munfasil, else = Muttasil.
///          • EXCEPTION (Hukmi)  → if this is one of the proper_words AND the carrier is a SUPERSCRIPT
///            madd letter, force Munfasil even though it is in the same word (see §6.1).
///     3. Else, if the carrier is a superscript mark → miniature natural madd.
///     4. Else → Lazim catch-all (explicit maddah that is none of the above).
///
/// --------------------------------------------------------------------------------------------
/// 6. EXCEPTIONS & SPECIAL CASES (the part a naive engine gets wrong)
/// --------------------------------------------------------------------------------------------
///   6.1  MADD MUNFASIL HUKMI ("ruled" separated). The vocative يَا and demonstrative هَا particles are
///        written joined to a following hamzah, so a superscript carrier (dagger alif / small waw / small
///        yaa) + maddah + hamza sits inside ONE written word yet is recited as Munfasil. The 21 exact
///        words are `QuranData.hukmiMunfasilProperWords` (NFC-normalized). Only that superscript-particle
///        sequence is overridden; a real madd letter + hamza elsewhere in the SAME word stays Muttasil
///        (e.g. هَٰٓؤُلَآءِ = هَٰٓؤُ munfasil-hukmi + لَآءِ muttasil).
///   6.2  GENUINE MUTTASIL WRITTEN WITH A DAGGER ALIF. A dagger alif + hamza inside one true morpheme
///        (no joined يَا/هَا) is ordinary Muttasil and must NOT be reclassified - أُوْلَٰٓئِكَ, مَلَٰٓئِكَة,
///        إِسۡرَٰٓءِيل. This is why the override is gated by the exact-word set, not by the dagger alif alone.
///   6.3  AYAH-FINAL LONE MADD. A lone madd letter ending the ayah is read as natural madd at waqf, not
///        as the Lazim catch-all (`ayahFinalMaddNaturalIndex`).
///   6.4  MADD 'IWAD. A word ending in tanwin-fath has a SILENT final alif; at waqf it is a 2-count 'iwad,
///        never aarid lis-sukoon. The final-aarid scan skips this silent alif (`finalWordMaddAaridCarrierIndex`).
///   6.5  MINIATURE MARK CARRYING A MADDAH. A dagger alif / small waw / small yaa is normally a 2-count
///        natural madd, but if it ALSO carries an explicit maddah it is handled by the explicit-maddah
///        classifier instead (so it can become muttasil/munfasil/lazim). See `hasMiniatureMaddMark`.
///   6.6  MUQATTA'AT (disconnected opening letters). Three buckets:
///          • `surahsOpeningMuqattaat` - letter names with a madd+sukoon are Lazim Harfi (6 counts);
///            in ayah 1 an explicit maddah forces Lazim.
///          • `completeAyahMuqattaatSurahs` - the letters fill the whole first ayah.
///          • `firstWordOnlyMuqattaatSurahs` - only the first WORD of ayah 1 is muqatta'at; the rest of
///            that ayah uses normal rules. (Ash-Shura's letters span the first TWO ayahs - handled apart.)
///   6.7  LAZIM KALIMI. A madd letter immediately before a shadda/permanent sukoon inside a word →
///        6 counts: combined alif+shadda clusters (ٱلضَّآلِّينَ) and waw-then-alif-sukoon sequences.
///   6.8  HAMZAT AL-WASL. Silent (gray) when connecting from a previous word; pronounced only when the
///        word is the start of recitation. The hamzat-wasl that opens the FIRST letter of an ayah is not
///        painted silent.
///   6.9  IQLAAB / IKHFAA TINY MARKS. A small high/low meem (U+06E2 / U+06ED) marks a tanwin that becomes
///        a hidden meem; the alif that follows is a silent tanwin carrier, NOT natural madd
///        (`clusterHasTinyMeemIqlaabMark`).
///   6.10 FINAL RAA TAFKHIM. A word-final ر carrying tafkhim uses a dedicated higher priority so it wins
///        over generic tafkhim on overlap.
///   6.11 STOP-BASED MADD NOT PAINTED. `maddSukoon` (aarid + leen) is fully detected but kept out of the
///        painted text for now (`stopBasedCategories`); the legend still documents it.
///   6.12 WAQF ORNAMENTS. Pause symbols in U+06D6…U+06ED are not colored, except the six exception
///        scalars that are letter components (`waqfScalarExceptions`).
///
/// --------------------------------------------------------------------------------------------
/// 7. PRIORITIES (highest wins; see `PaintPriority` in QuranData)
/// --------------------------------------------------------------------------------------------
///   Lowest: tafkhim/silent/ghunnah families → natural madd → aarid → lazim → explicit muttasil →
///   explicit munfasil(22) → explicit lazim(23) → hamzat-wasl-silent(50) → tiny-meem-iqlaab(51) →
///   final-raa-tafkhim(52). The Hukmi-munfasil override emits at the explicit-munfasil tier (22), the
///   highest madd tier, so it always beats any competing muttasil op for the same letters.
///
/// --------------------------------------------------------------------------------------------
/// 8. LENGTH SUMMARY (harakat / counts)
/// --------------------------------------------------------------------------------------------
///   Natural & miniature, Badal, 'Iwad, Tamkin, Silah-sughra ... 2
///   Munfasil & Munfasil-Hukmi & Silah-kubra ................... 2 / 4 / 5 (consistent within a recitation)
///   Muttasil ................................................. 4 / 5
///   Aarid lis-sukoon / Leen .................................. 2 / 4 / 6 (leen ≤ chosen aarid length)
///   Lazim (Harfi & Kalimi) ................................... 6 (fixed)
/// ============================================================================================
struct TajweedRules {
    /// Seven heavy letters used by tafkhim detection.
    static let heavyBaseLetters: Set<Character> = ["خ", "ص", "ض", "ط", "ظ", "غ", "ق"]

    /// Qalqalah letters (Qutb Jad).
    static let qalqalahLetters: Set<Character> = ["ق", "ط", "ب", "ج", "د"]

    /// Sun letters for lam shamsiyyah detection.
    static let sunLetters: Set<Character> = ["ت", "ث", "د", "ذ", "ر", "ز", "س", "ش", "ص", "ض", "ط", "ظ", "ل", "ن"]

    /// Alif-like followers used in madd/wasl heuristics.
    static let alifFollowerLetters: Set<Character> = ["ا", "ى"]

    /// Surahs whose first ayah opens with disconnected letters (حروف مقطعة).
    static let surahsOpeningMuqattaat: Set<Int> = [
        2, 3, 7, 10, 11, 12, 13, 14, 15, 19, 26, 27, 28, 29, 30, 31, 32,
        20, 36, 38, 40, 41, 42, 43, 44, 45, 46, 50, 68,
    ]

    /// Muqatta'at that form a complete opening ayah in Hafs. Ash-Shura is handled separately because
    /// its muqatta'at occupy the first two ayahs.
    static let completeAyahMuqattaatSurahs: Set<Int> = [
        2, 3, 7, 19, 20, 26, 28, 29, 30, 31, 32, 36, 40, 41, 43, 44, 45, 46,
    ]

    /// Muqatta'at that are only the first word of ayah 1; later words in that ayah use normal rules.
    static let firstWordOnlyMuqattaatSurahs: Set<Int> = [
        10, 11, 12, 13, 14, 15, 27, 38, 50, 68,
    ]

    /// Quranic pause / ornamental marks. These are reading symbols, not tajweed colors.
    static let waqfScalarSkipColorLower: UInt32 = 0x06D6
    static let waqfScalarSkipColorUpper: UInt32 = 0x06ED

    /// The STOP-SIGN ornaments proper: the six waqf ligature marks that ride on a word's last letter
    /// (ۖ ۗ ۘ ۙ ۚ ۛ), plus the standalone hizb ۞ and sajdah ۩ symbols. Narrower than the skip band
    /// above on purpose - the other scalars in 06D6…06ED are letter components in the riwayah texts
    /// (the qunbul small seen, wasl/silence zeros, iqlab meems), which their packs legitimately color.
    /// Every word-level wash (riwayah tajweed, khilaf words, the diff tint) must paint AROUND these:
    /// a stop sign is punctuation, never part of the highlighted word.
    static let stopSignScalars: Set<UInt32> = [
        0x06D6, 0x06D7, 0x06D8, 0x06D9, 0x06DA, 0x06DB, 0x06DE, 0x06E9,
    ]

    /// The same set as UTF-16 units (all BMP, one unit each) for painters that walk UTF-16 buffers.
    static let stopSignUTF16: Set<UInt16> = Set(stopSignScalars.map { UInt16($0) })

    /// A few Uthmani marks in the same block must stay paintable because they are part of letters, not stop symbols.
    /// The small high yeh (U+06E7, the ـۧ of إِبۡرَٰهِـۧمَ, 38 places) was missing until 2026-10-14, so its
    /// madd painted only the tatweel under it and the yeh itself stayed in the text color.
    static let waqfScalarExceptions: Set<UInt32> = [0x06E1, 0x06E2, 0x06E5, 0x06E6, 0x06E7, 0x06ED]

    /// Tree-driven annotations decoded from JSON, mapped to the public legend categories.
    static let treeDrivenRuleMap: [String: TajweedLegendCategory] = [
        "madd_2": .maddNatural,
        "madd_munfasil": .maddSeparated,
        "madd_muttasil": .maddConnected,
        "madd_6": .maddNecessary,
        "madd_246": .maddSukoon,
        "qalqalah": .qalqalah,
        "silent": .hamzatWaslSilent,
        "idghaam_ghunnah": .idghamGhunnah,
        "idghaam_shafawi": .idghamGhunnah,
        "idghaam_no_ghunnah": .idghamBilaGhunnah,
        "idghaam_mutajanisayn": .idghamGhunnah,
        "idghaam_mutaqaribayn": .idghamGhunnah,
        "ikhfa": .ikhfaaLight,
        "ikhfa_shafawi": .ikhfaaLight,
        "iqlaab": .iqlaab,
    ]

    /// Categories that require special tanween handling instead of a simple flat color fill.
    static let specialTanweenCategories: Set<TajweedLegendCategory> = [
        .idghamGhunnah,
        .generalGhunnah,
        .ikhfaaLight,
        .ikhfaaHeavy,
        .iqlaab,
        .idghamBilaGhunnah,
    ]

    /// Arabic combining marks treated as tashkeel for heuristic checks.
    static let tashkeelScalars: Set<UInt32> = [
        0x064B, 0x064C, 0x064D, 0x064E, 0x064F, 0x0650, 0x0651, 0x0652,
        0x0653, 0x0654, 0x0655, 0x0656, 0x0657, 0x0658, 0x0659, 0x065A,
        0x065B, 0x065C, 0x065D, 0x065E, 0x065F, 0x0670, 0x06E1, 0x06E5, 0x06E6, 0x06E7,
    ]

    /// The three special non-standard marks requested for next-letter heuristic handling.
    static let specialNextLetterTriggerScalars: Set<UInt32> = [0x0657, 0x065E, 0x0656]

    /// Noon/tanween idgham split requested by app behavior.
    static let noonTanweenTargetOnlyIdghamLetters: Set<Character> = ["ن"]
    static let noonTanweenSplitIdghamLetters: Set<Character> = ["م", "ي", "و"]
    static let noonTanweenSourceOnlyIdghamLetters: Set<Character> = ["ل", "ر"]

    /// Fathatayn is often followed by helper alif/alif maqsurah; skip these to find next governed letter.
    static let fathataynFollowerSkipLetters: Set<Character> = ["ا", "ى"]

    /// Noon/tanween ikhfaa split for app coloring.
    static let ikhfaaHeavyLetters: Set<Character> = ["ص", "ض", "ط", "ظ", "ق"]
    static let ikhfaaLightLetters: Set<Character> = ["ت", "ث", "ج", "د", "ذ", "ز", "س", "ش", "ف", "ك"]

    static func categoryForNoTashkeelNoonOrProxy(nextLetter: Character) -> TajweedLegendCategory? {
        if noonTanweenTargetOnlyIdghamLetters.contains(nextLetter) { return .idghamGhunnah }
        if noonTanweenSplitIdghamLetters.contains(nextLetter) { return .idghamBilaGhunnah }
        if noonTanweenSourceOnlyIdghamLetters.contains(nextLetter) { return .idghamBilaGhunnah }
        if ikhfaaHeavyLetters.contains(nextLetter) { return .ikhfaaHeavy }
        if ikhfaaLightLetters.contains(nextLetter) { return .ikhfaaLight }
        if nextLetter == "ب" { return .iqlaab }
        return nil
    }

    static func categoryForNoTashkeelMeem(nextLetter: Character) -> TajweedLegendCategory? {
        if nextLetter == "ب" { return .iqlaab }
        if nextLetter == "م" { return .idghamGhunnah }
        return nil
    }

    /// Stop-based categories are intentionally kept out of the painted Quran text for now.
    /// We can revisit waqf styling later without changing the underlying rule definitions.
    static let stopBasedCategories: Set<TajweedLegendCategory> = [.maddSukoon]

    static func shouldSkipWaqfColoring(_ scalar: UnicodeScalar) -> Bool {
        let value = scalar.value
        guard value >= waqfScalarSkipColorLower, value <= waqfScalarSkipColorUpper else { return false }
        return !waqfScalarExceptions.contains(value)
    }

    static func shouldPaintCategory(_ category: TajweedLegendCategory) -> Bool {
        !stopBasedCategories.contains(category)
    }
}
