import SwiftUI
import Combine
import WidgetKit
import os

// [Al-Quran] This entire file is the Al-Quran domain - copy it into that companion app whole,
// and delete it from companions that do not ship this domain.

extension Settings {
    enum QuranSortMode: String, CaseIterable, Identifiable {
        case surah
        case juz
        /// Each surah once, under the juz it opens in, every juz a header (Abu, 2026-10-27: "add a
        /// simple juz mode thats similar to tarteel's version"). `.juz` lists every surah a juz runs
        /// through, with the ayah it starts or ends at.
        case simpleJuz
        case revelation
        case khatm
        case page
        case ayahs
        case pages
        case sajdah
        case muqattaat
        case words
        case letters

        var id: String { rawValue }

        var title: String {
            switch self {
            case .surah: return String(localized: "Surah")
            case .ayahs: return String(localized: "Ayah Count")
            case .juz: return String(localized: "Juz")
            case .simpleJuz: return String(localized: "Simple Juz")
            case .page: return String(localized: "Page Count")
            case .pages: return String(localized: "Pages")
            case .revelation: return String(localized: "Revelation")
            case .khatm: return String(localized: "Khatm")
            case .sajdah: return String(localized: "Sajdahs")
            case .muqattaat: return String(localized: "Broken Letters")
            case .words: return String(localized: "Words")
            case .letters: return String(localized: "Letters")
            }
        }

        var systemImage: String {
            switch self {
            case .surah: return "list.number"
            case .ayahs: return "number"
            case .juz: return "square.grid.3x3"
            case .simpleJuz: return "list.bullet.rectangle"
            case .page: return "doc.text"
            case .pages: return "doc.text.fill"
            case .revelation: return "sparkles"
            case .khatm: return "checkmark.seal"
            case .sajdah: return "moon.stars.fill"
            case .muqattaat: return "character.book.closed.fill.ar"
            case .words: return "textformat.abc"
            case .letters: return "textformat"
            }
        }
    }

    enum QuranSortDirection: String, CaseIterable, Identifiable {
        case surahOrder = "surah"
        case ascending
        case descending

        var id: String { rawValue }

        var title: String {
            switch self {
            case .surahOrder: return String(localized: "Surah")
            case .ascending: return String(localized: "Asc")
            case .descending: return String(localized: "Desc")
            }
        }

        var accessibilityTitle: String {
            switch self {
            case .surahOrder: return String(localized: "Surah order")
            case .ascending: return String(localized: "Ascending")
            case .descending: return String(localized: "Descending")
            }
        }
    }

    enum Riwayah {
        struct Option: Identifiable, Hashable {
            let label: String
            let tag: String
            let arabic: String
            let teacher: String
            let teacherArabic: String
            let order: Int
            /// Machine-extracted text pending scholarly verification (the 12 riwayat
            /// beyond the eight the app ships from the King Fahd Complex data).
            var beta: Bool = false
            /// The rawi's (narrator's) own death year, Hijri - the pickers' secondary line.
            var narratorDiedAH: Int? = nil

            var id: String { tag.isEmpty ? "Hafs" : tag }

            /// "d. 180 AH" - secondary text under the rawi's name in the qiraah menus.
            var narratorDetail: String? {
                narratorDiedAH.map { String(localized: "d. \($0) AH") }
            }

            /// The riwayah's name as the reader sees it. The Arabic interface shows the Arabic name
            /// (Hafs with a translated "(default)"); English shows `label`, which stays the stored and
            /// matched value either way. `omitsDefaultSuffix` drops the "(default)" in both languages.
            func displayLabel(omitsDefaultSuffix: Bool = false) -> String {
                let isDefault = tag == Riwayah.hafsTag
                if AppLanguage.isArabicScript {
                    guard isDefault, !omitsDefaultSuffix else { return arabic }
                    return "\(arabic) \(String(localized: "(default)"))"
                }
                if omitsDefaultSuffix, label.hasSuffix(" (default)") {
                    return String(label.dropLast(" (default)".count)).markedName
                }
                return label.markedName
            }
        }

        struct Group: Identifiable, Hashable {
            let teacher: String
            let teacherArabic: String
            let options: [Option]

            var id: String { teacher }

            /// Every riwayah of this teacher is a beta text (the twelve machine-extracted ones): the
            /// riwayah picker keeps these six teachers under its note on beta text.
            var isBeta: Bool { options.allSatisfy(\.beta) }
        }

        static let hafsTag = ""
        static let hafsLabel = "Hafs an Asim (default)"

        static let shubah = "Shubah an Asim"
        static let khalaf = "Khalaf an Hamzah"
        static let buzzi = "al-Bazzi an Ibn Kathir"
        static let qunbul = "Qunbul an Ibn Kathir"
        static let warsh = "Warsh an Nafi"
        static let qaloon = "Qalun an Nafi"
        static let duri = "ad-Duri an Abi Amr"
        static let susi = "as-Susi an Abi Amr"

        // The 12 remaining riwayat of the Ten Qiraat, extracted from the Islamweb
        // mushaf set (see `BetaQiraatStore`). BETA: machine-extracted, not yet
        // scholar-verified - always gated behind `Settings.betaQiraatEnabled`.
        static let hisham = "Hisham an Ibn Amir"
        static let ibnDhakwan = "Ibn Dhakwan an Ibn Amir"
        static let khallad = "Khallad an Hamzah"
        static let abuHarith = "Abu al-Harith an al-Kisai"
        static let duriKisai = "ad-Duri an al-Kisai"
        static let ibnWardan = "Ibn Wardan an Abi Jafar"
        static let ibnJammaz = "Ibn Jammaz an Abi Jafar"
        static let ruways = "Ruways an Yaqub"
        static let rawh = "Rawh an Yaqub"
        static let ishaq = "Ishaq an Khalaf al-Ashir"
        static let idris = "Idris an Khalaf al-Ashir"

        static let asimTeacher = "Asim"
        static let nafiTeacher = "Nafi"
        static let ibnKathirTeacher = "Ibn Kathir"
        static let abiAmrTeacher = "Abu Amr"
        static let hamzahTeacher = "Hamzah"
        static let ibnAmirTeacher = "Ibn Amir"
        static let kisaiTeacher = "al-Kisai"
        static let abiJafarTeacher = "Abu Jafar"
        static let yaqubTeacher = "Yaqub"
        static let khalafAshirTeacher = "Khalaf al-Ashir"

        static let asimTeacherArabic = "عَاصِم"
        static let nafiTeacherArabic = "نَافِع"
        static let ibnKathirTeacherArabic = "ابنِ كَثِير"
        static let abiAmrTeacherArabic = "أَبُو عَمرٍو"
        static let hamzahTeacherArabic = "حَمزَة"
        static let ibnAmirTeacherArabic = "ابنُ عَامِر"
        static let kisaiTeacherArabic = "الكِسَائِي"
        static let abiJafarTeacherArabic = "أَبُو جَعفَر"
        static let yaqubTeacherArabic = "يَعقُوب"
        static let khalafAshirTeacherArabic = "خَلَفٌ العَاشِر"

        // Where each qiraah imam taught, and when he died (Hijri) - the pickers' secondary line and
        // the Qiraat guide's facts. Cities match the "Companions behind each Qiraah" section.
        static let teacherCity: [String: String] = [
            asimTeacher: "Kufa", nafiTeacher: "Madinah", ibnKathirTeacher: "Makkah",
            abiAmrTeacher: "Basra", hamzahTeacher: "Kufa", ibnAmirTeacher: "Damascus",
            kisaiTeacher: "Kufa", abiJafarTeacher: "Madinah", yaqubTeacher: "Basra",
            khalafAshirTeacher: "Baghdad",
        ]

        static let teacherDiedAH: [String: Int] = [
            asimTeacher: 127, nafiTeacher: 169, ibnKathirTeacher: 120, abiAmrTeacher: 154,
            hamzahTeacher: 156, ibnAmirTeacher: 118, kisaiTeacher: 189, abiJafarTeacher: 130,
            yaqubTeacher: 205, khalafAshirTeacher: 229,
        ]

        /// "Kufa, d. 127 AH" - the qiraah submenus' secondary line for an imam.
        static func teacherDetail(_ teacher: String) -> String? {
            guard let city = teacherCity[teacher], let died = teacherDiedAH[teacher] else { return nil }
            return String(localized: "\(city.localizedDisplay), d. \(died) AH")
        }

        static let hafsArabic = "حَفص عَن عَاصِم"
        static let warshArabic = "وَرش عَن نَافِع"
        static let qaloonArabic = "قَالُون عَن نَافِع"
        static let duriArabic = "الدُّورِي عَن أَبِي عَمرٍو"
        static let susiArabic = "السُّوسِي عَن أَبِي عَمرٍو"
        static let buzziArabic = "البَزِّي عَن ابنِ كَثِير"
        static let qunbulArabic = "قُنبُل عَن ابنِ كَثِير"
        static let shubahArabic = "شُعبَة عَن عَاصِم"
        static let khalafArabic = "خَلَف عَن حَمزَة"
        static let hishamArabic = "هِشَام عَن ابنِ عَامِر"
        static let ibnDhakwanArabic = "ابنُ ذَكوَان عَن ابنِ عَامِر"
        static let khalladArabic = "خَلَّاد عَن حَمزَة"
        static let abuHarithArabic = "أَبُو الحَارِث عَنِ الكِسَائِي"
        static let duriKisaiArabic = "الدُّورِي عَنِ الكِسَائِي"
        static let ibnWardanArabic = "ابنُ وَردَان عَن أَبِي جَعفَر"
        static let ibnJammazArabic = "ابنُ جَمَّاز عَن أَبِي جَعفَر"
        static let ruwaysArabic = "رُوَيس عَن يَعقُوب"
        static let rawhArabic = "رَوح عَن يَعقُوب"
        static let ishaqArabic = "إِسحَاق عَن خَلَفٍ العَاشِر"
        static let idrisArabic = "إِدرِيس عَن خَلَفٍ العَاشِر"

        /// Every riwayah the app can display. `beta` ones need `Settings.betaQiraatEnabled`
        /// AND ship their text from `BetaQiraatStore` rather than the bundled pack.
        static let allOptions: [Option] = [
            // Asim
            Option(label: hafsLabel, tag: hafsTag, arabic: hafsArabic, teacher: asimTeacher, teacherArabic: asimTeacherArabic, order: 0, narratorDiedAH: 180),
            Option(label: shubah, tag: shubah, arabic: shubahArabic, teacher: asimTeacher, teacherArabic: asimTeacherArabic, order: 1, narratorDiedAH: 193),
            // Nafi
            Option(label: warsh, tag: warsh, arabic: warshArabic, teacher: nafiTeacher, teacherArabic: nafiTeacherArabic, order: 2, narratorDiedAH: 197),
            Option(label: qaloon, tag: qaloon, arabic: qaloonArabic, teacher: nafiTeacher, teacherArabic: nafiTeacherArabic, order: 3, narratorDiedAH: 220),
            // Ibn Kathir
            Option(label: buzzi, tag: buzzi, arabic: buzziArabic, teacher: ibnKathirTeacher, teacherArabic: ibnKathirTeacherArabic, order: 4, narratorDiedAH: 250),
            Option(label: qunbul, tag: qunbul, arabic: qunbulArabic, teacher: ibnKathirTeacher, teacherArabic: ibnKathirTeacherArabic, order: 5, narratorDiedAH: 291),
            // Abu Amr
            Option(label: duri, tag: duri, arabic: duriArabic, teacher: abiAmrTeacher, teacherArabic: abiAmrTeacherArabic, order: 6, narratorDiedAH: 246),
            Option(label: susi, tag: susi, arabic: susiArabic, teacher: abiAmrTeacher, teacherArabic: abiAmrTeacherArabic, order: 7, narratorDiedAH: 261),
            // Ibn Amir (beta)
            Option(label: hisham, tag: hisham, arabic: hishamArabic, teacher: ibnAmirTeacher, teacherArabic: ibnAmirTeacherArabic, order: 8, beta: true, narratorDiedAH: 245),
            Option(label: ibnDhakwan, tag: ibnDhakwan, arabic: ibnDhakwanArabic, teacher: ibnAmirTeacher, teacherArabic: ibnAmirTeacherArabic, order: 9, beta: true, narratorDiedAH: 242),
            // Hamzah (beta)
            Option(label: khalaf, tag: khalaf, arabic: khalafArabic, teacher: hamzahTeacher, teacherArabic: hamzahTeacherArabic, order: 10, beta: true, narratorDiedAH: 229),
            Option(label: khallad, tag: khallad, arabic: khalladArabic, teacher: hamzahTeacher, teacherArabic: hamzahTeacherArabic, order: 11, beta: true, narratorDiedAH: 220),
            // al-Kisai (beta)
            Option(label: abuHarith, tag: abuHarith, arabic: abuHarithArabic, teacher: kisaiTeacher, teacherArabic: kisaiTeacherArabic, order: 12, beta: true, narratorDiedAH: 240),
            Option(label: duriKisai, tag: duriKisai, arabic: duriKisaiArabic, teacher: kisaiTeacher, teacherArabic: kisaiTeacherArabic, order: 13, beta: true, narratorDiedAH: 246),
            // Abu Jafar (beta)
            Option(label: ibnWardan, tag: ibnWardan, arabic: ibnWardanArabic, teacher: abiJafarTeacher, teacherArabic: abiJafarTeacherArabic, order: 14, beta: true, narratorDiedAH: 160),
            Option(label: ibnJammaz, tag: ibnJammaz, arabic: ibnJammazArabic, teacher: abiJafarTeacher, teacherArabic: abiJafarTeacherArabic, order: 15, beta: true, narratorDiedAH: 170),
            // Yaqub (beta)
            Option(label: ruways, tag: ruways, arabic: ruwaysArabic, teacher: yaqubTeacher, teacherArabic: yaqubTeacherArabic, order: 16, beta: true, narratorDiedAH: 238),
            Option(label: rawh, tag: rawh, arabic: rawhArabic, teacher: yaqubTeacher, teacherArabic: yaqubTeacherArabic, order: 17, beta: true, narratorDiedAH: 234),
            // Khalaf al-Ashir (beta)
            Option(label: ishaq, tag: ishaq, arabic: ishaqArabic, teacher: khalafAshirTeacher, teacherArabic: khalafAshirTeacherArabic, order: 18, beta: true, narratorDiedAH: 286),
            Option(label: idris, tag: idris, arabic: idrisArabic, teacher: khalafAshirTeacher, teacherArabic: khalafAshirTeacherArabic, order: 19, beta: true, narratorDiedAH: 292),
        ]

        /// Every riwayah is always offered: the printed mushaf (PDF) of each is exact
        /// regardless of `betaQiraatEnabled`, which now gates only whether the 12
        /// machine-extracted TEXTS may render (see `BetaTextConsentCard`).
        static var options: [Option] { allOptions }

        /// Riwayat whose TEXT may render right now - surfaces that can only show
        /// composed text (comparison columns, text pickers with no facsimile
        /// fallback) list these, so unaccepted beta text never renders as a
        /// silent Hafs stand-in.
        static var textOptions: [Option] {
            #if os(watchOS)
            // Beta text is phone-only, so the watch never offers a beta riwayah (A8).
            return allOptions.filter { !$0.beta }
            #else
            return Settings.shared.betaQiraatEnabled ? allOptions : allOptions.filter { !$0.beta }
            #endif
        }

        static let betaTags: Set<String> = Set(allOptions.filter(\.beta).map(\.tag))

        static func isBeta(_ tag: String) -> Bool { betaTags.contains(canonicalTag(tag)) }

        /// Teacher order for the qiraah menus - the classical order of the Ten.
        static let teacherOrder: [String] = [
            nafiTeacher, ibnKathirTeacher, abiAmrTeacher, ibnAmirTeacher,
            asimTeacher, hamzahTeacher, kisaiTeacher,
            abiJafarTeacher, yaqubTeacher, khalafAshirTeacher,
        ]

        /// How the riwayah picker orders the riwayat (Abu, 2026-11-01: "sort by default, alphabetical,
        /// most common, date, and 7 + 3"). Remembered under "riwayahPickerSort" by the picker itself.
        enum PickerSort: String, CaseIterable, Identifiable {
            /// Hafs first, then one submenu per qiraah with the imams alphabetical: the menu as it was.
            case classical
            /// Every riwayah in one list, by the narrator's name.
            case alphabetical
            /// Every riwayah in one list, the ones recited most widely first.
            case mostCommon
            /// One submenu per qiraah, the imams by the year each died, the earliest first.
            case date
            /// By date, but the Seven before the Three: the seven qiraat of Ibn Mujahid's canon in
            /// date order, then Abu Jafar, Yaqub and Khalaf al-Ashir, the three Ibn al-Jazari added.
            case sevenPlusThree

            var id: String { rawValue }

            var title: String {
                switch self {
                case .classical: return String(localized: "Default")
                case .alphabetical: return String(localized: "Alphabetical")
                case .mostCommon: return String(localized: "Most Common")
                case .date: return String(localized: "Date")
                case .sevenPlusThree: return String(localized: "7 + 3").localizedDigits
                }
            }

            /// The flat sorts list every riwayah in one list; the others keep a submenu per qiraah.
            var isFlat: Bool { self == .alphabetical || self == .mostCommon }
        }

        /// The three qiraat beyond the Seven, Ibn al-Jazari's additions (`PickerSort.sevenPlusThree`).
        static let threeBeyondTheSeven: Set<String> = [abiJafarTeacher, yaqubTeacher, khalafAshirTeacher]

        /// How widely each riwayah is recited today, most first: Hafs nearly everywhere; Warsh across
        /// the Maghrib and West Africa; Qalun in Libya and Tunisia; ad-Duri an Abi Amr in Sudan, Somalia
        /// and Hadramawt; then the riwayat kept alive in study rather than in the mosques: the second
        /// narrator of each of those qiraat, the rest of the Seven, then the Three. An editorial ranking
        /// (no census exists), used only to order a menu.
        static let mostCommonOrder: [String] = [
            hafsTag, warsh, qaloon, duri, susi, shubah, buzzi, qunbul,
            hisham, ibnDhakwan, khalaf, khallad, abuHarith, duriKisai,
            ibnWardan, ibnJammaz, ruways, rawh, ishaq, idris,
        ]

        private static func mostCommonRank(_ option: Option) -> Int {
            mostCommonOrder.firstIndex(of: option.tag) ?? mostCommonOrder.count
        }

        /// The narrator's name alone ("Warsh" of "Warsh an Nafi", in the interface's script), the key
        /// `alphabetical` sorts by; the article ("al-", "ad-", "as-", "ال") is ignored the way the
        /// teacher list ignores it.
        static func narratorSortKey(_ option: Option) -> String {
            let label = option.displayLabel(omitsDefaultSuffix: true)
            var narrator = label
            for separator in [" \u{02BF}an ", " an ", " \u{0639}\u{064E}\u{0646}"] {
                if let range = label.range(of: separator) {
                    narrator = String(label[..<range.lowerBound])
                    break
                }
            }
            let lower = narrator.foldingLatinDiacritics.lowercased()
            for prefix in ["al-", "ad-", "as-", "\u{0627}\u{0644}"] where lower.hasPrefix(prefix) {
                return String(lower.dropFirst(prefix.count))
            }
            return lower
        }

        /// `narratorSortKey` of every riwayah, made once: each is a name spelled, searched and folded, and sorting
        /// asked for two of them at every comparison. The riwayah picker sorts whenever the reader redraws, and that
        /// was its largest cost there (2026-12-29).
        private static let narratorSortKeys: [String: String] =
            Dictionary(allOptions.map { ($0.tag, narratorSortKey($0)) }, uniquingKeysWith: { first, _ in first })

        /// `live` in `sort`'s order: the flat sorts' one list, and the order within a qiraah's submenu
        /// for the grouped ones (its narrators by the year each died).
        static func sortedOptions(_ live: [Option], by sort: PickerSort) -> [Option] {
            switch sort {
            case .classical:
                return live.sorted { $0.order < $1.order }
            case .alphabetical:
                return live.sorted { (narratorSortKeys[$0.tag] ?? "") < (narratorSortKeys[$1.tag] ?? "") }
            case .mostCommon:
                return live.sorted { mostCommonRank($0) < mostCommonRank($1) }
            case .date, .sevenPlusThree:
                return live.sorted {
                    ($0.narratorDiedAH ?? .max, $0.order) < ($1.narratorDiedAH ?? .max, $1.order)
                }
            }
        }

        /// The qiraah groups of `live` in `sort`'s order: the imams alphabetical (`classical`, and the
        /// flat sorts for a caller that still groups, the watch's picker), by the year each died
        /// (`date`), or by date with the Three after the Seven (`sevenPlusThree`).
        static func groups(_ live: [Option], sortedBy sort: PickerSort) -> [Group] {
            let base = grouped(live)
            switch sort {
            case .classical, .alphabetical, .mostCommon:
                return base
            case .date, .sevenPlusThree:
                return base
                    .map { Group(teacher: $0.teacher, teacherArabic: $0.teacherArabic,
                                 options: sortedOptions($0.options, by: sort)) }
                    .sorted { a, b in
                        if sort == .sevenPlusThree {
                            let aThree = threeBeyondTheSeven.contains(a.teacher)
                            let bThree = threeBeyondTheSeven.contains(b.teacher)
                            if aThree != bThree { return !aThree }
                        }
                        return (teacherDiedAH[a.teacher] ?? .max) < (teacherDiedAH[b.teacher] ?? .max)
                    }
            }
        }

        static var groups: [Group] {
            grouped(options)
        }

        /// The riwayah PICKER's groups: the 4 verified qiraat (8 riwayat) always, the beta 12
        /// only once beta text is unlocked (they then carry a "(Beta)" marker in the menu).
        static var textGroups: [Group] {
            grouped(textOptions)
        }

        private static func grouped(_ live: [Option]) -> [Group] {
            var result = teacherOrder.compactMap { teacher -> Group? in
                let opts = live.filter { $0.teacher == teacher }
                guard let first = opts.first else { return nil }
                return Group(teacher: teacher, teacherArabic: first.teacherArabic, options: opts)
            }
            // The classical ordering reads as arbitrary in a menu - alphabetical
            // (ignoring "al-") scans better.
            result.sort { alphaKey($0.teacher) < alphaKey($1.teacher) }
            return result
        }

        private static func alphaKey(_ teacher: String) -> String {
            let lower = teacher.lowercased()
            return lower.hasPrefix("al-") ? String(lower.dropFirst(3)) : lower
        }

        static var menuOptions: [(label: String, tag: String)] {
            options.map { ($0.label, $0.tag) }
        }

        static let arabicCaptionByTag: [String: String] = Dictionary(
            uniqueKeysWithValues: allOptions.map { ($0.tag, $0.arabic) }
        )

        static let optionByTag: [String: Option] = Dictionary(uniqueKeysWithValues: allOptions.map { ($0.tag, $0) })

        static func option(for tag: String) -> Option {
            let key = canonicalTag(tag)
            return optionByTag[key] ?? allOptions[0]
        }

        static func canonicalTag(_ stored: String) -> String {
            let raw = stored.trimmingCharacters(in: .whitespacesAndNewlines)
            switch raw {
            case "", "Hafs", "Hafs an Asim", hafsLabel: return hafsTag
            case warsh, "Warsh An Nafi": return warsh
            case qaloon, "Qaloon an Nafi", "Qaloon An Nafi": return qaloon
            case duri, "Ad-Duri an Abi Amr": return duri
            case susi, "As-Susi an Abi Amr": return susi
            case buzzi, "Al-Buzzi an Ibn Kathir": return buzzi
            case qunbul, "Qumbul an Ibn Kathir": return qunbul
            case shubah, "Shu'bah an Asim", "Shu'bah an Aasim", "Shouba an Asim": return shubah
            case khalaf: return khalaf
            default: return raw
            }
        }
    }

    // MARK: - Quran migrations and reciter selection

    /// Consolidated startup migrations for Quran sort mode and reciter persistence.
    func runQuranStartupMigrations() {
        let defaults = appGroupUserDefaults

        if fontArabic == Self.legacyQiraatFontName {
            fontArabic = Self.hafsUthmaniFontName
        }

        // The IndoPak face changed from "Al_Mushaf" to the King Fahd Complex Nastaleeq, so the
        // PostScript name it is stored under changed too. Without this, a reader who had IndoPak
        // selected keeps a name no installed font answers to and silently drops to the system face.
        if Self.legacyIndopakFontNames.contains(fontArabic) {
            fontArabic = Self.indopakFontName
        }

        // "Hijazi 1" of the 2026-08-26 comparison builds (the upstream face as drawn, so no
        // tashkeel at all) was dropped before release; a reader who had it selected lands on the
        // light-mark style, the same letters with marks.
        if fontArabic == "AlIslamHijazi1-Regular" {
            fontArabic = Self.hijaziFontName
        }

        seedOneArabicFont()

        // 4.6.4 and 4.6.5 kept the riwayah the Qiraat Explorer compares with under a key of its own; it is the
        // second side of Compare Two now, which went back to Warsh (2026-12-26).
        if UserDefaults.standard.object(forKey: "qiraatExplorerDuelB") == nil,
           let compared = UserDefaults.standard.string(forKey: "qiraatExplorerRiwayah") {
            UserDefaults.standard.set(compared, forKey: "qiraatExplorerDuelB")
        }

        // The comparison sheet's Compare Two kept a pair of its own until 2026-12-30: it is the Explorer's now, and
        // one picked only on the sheet is carried over.
        for (old, new) in [("qiraahDuelATag", "qiraatExplorerDuelA"), ("qiraahDuelBTag", "qiraatExplorerDuelB")] {
            if UserDefaults.standard.object(forKey: new) == nil,
               let picked = UserDefaults.standard.string(forKey: old), picked != "__unset__" {
                UserDefaults.standard.set(picked, forKey: new)
            }
        }

        if defaults?.object(forKey: "quranSortMode") == nil,
           let legacyGroupBySurah = defaults?.object(forKey: "groupBySurah") as? Bool {
            quranSortModeRaw = legacyGroupBySurah ? QuranSortMode.surah.rawValue : QuranSortMode.juz.rawValue
        }

        if reciter == Self.randomReciterName {
            // Keep the saved random-reciter preference as-is.
        } else if reciter.starts(with: "ar") {
            if let match = reciters.first(where: { $0.ayahIdentifier == reciter }) {
                reciter = match.name
            } else {
                reciter = "Muhammad Al-Minshawi (Murattal)"
            }
        } else if reciter.isEmpty {
            reciter = "Muhammad Al-Minshawi (Murattal)"
        }

        migrateLegacyReciterIdIfNeeded()
        if reciter != Self.randomReciterName,
           let resolved = resolvedSelectedReciterIgnoringRandom(),
           reciterId != resolved.id {
            reciterId = resolved.id
        }
        revertToDefaultReciterIfMissing()
    }

    /// A saved reciter that is no longer in the catalog (retired, renamed, or removed in an update)
    /// falls back to the default one (Abu, 2026-09-20). Without this the stale name kept showing in
    /// every "who is reciting" caption and pressing play failed with "could not be found" until the
    /// reader happened to open the reciter list. Runs at launch, when the list opens, and from the
    /// player just before it would have failed. Returns whether it had to revert.
    @discardableResult
    func revertToDefaultReciterIfMissing() -> Bool {
        guard reciter != Self.randomReciterName else { return false }
        guard reciter.isEmpty || resolvedSelectedReciterIgnoringRandom() == nil else { return false }
        applyDefaultReciterSelection()
        return true
    }

    /// If the user has a legacy name-only save, attach a stable id. When several rows share the same display name (e.g. Ahmad Deban in multiple riwayat), prefer the Hafs / default surah feed (`qiraah == nil`).
    func migrateLegacyReciterIdIfNeeded() {
        guard reciter != Self.randomReciterName else { return }
        guard reciterId.isEmpty else { return }
        let matches = reciters.filter { $0.name == reciter }
        guard let r = Self.disambiguateReciters(sharingDisplayName: matches) else { return }
        reciterId = r.id
    }

    /// Picks one row when several share the same `name` (e.g. multiple qiraat). Prefers Hafs surah URL (`qiraah == nil`).
    static func disambiguateReciters(sharingDisplayName matches: [Reciter]) -> Reciter? {
        guard !matches.isEmpty else { return nil }
        if matches.count == 1 { return matches.first }
        return matches.first(where: { $0.qiraah == nil }) ?? matches.first
    }

    func setSelectedReciter(_ r: Reciter) {
        reciterId = r.id
        reciter = r.name
    }

    func setRandomReciterMode() {
        reciterId = ""
        reciter = Self.randomReciterName
    }

    func applyDefaultReciterSelection() {
        let defaultName = "Muhammad Al-Minshawi (Murattal)"
        if let r = reciters.first(where: { $0.name == defaultName }) {
            setSelectedReciter(r)
        } else {
            reciterId = ""
            reciter = defaultName
        }
    }

    /// When not using Random Reciter: resolve by stored id first, then by legacy display name (disambiguated when multiple rows share a name).
    /// The chosen reciter's name for a label: the resolved row's name plus its riwayah when it has
    /// one, the raw stored string when nothing matches, and Random Reciter in the app's language. Every
    /// "who is reciting right now" caption in the app goes through this (Abu, 2026-09-19).
    var currentReciterDisplayName: String {
        if reciter == Self.randomReciterName { return Self.randomReciterDisplayName }
        return resolvedSelectedReciterIgnoringRandom()?.displayNameWithEnglishQiraah ?? reciter
    }

    func resolvedSelectedReciterIgnoringRandom() -> Reciter? {
        guard reciter != Self.randomReciterName else { return nil }
        if !reciterId.isEmpty, let match = reciters.first(where: { $0.id == reciterId }) {
            return match
        }
        let matches = reciters.filter { $0.name == reciter }
        return Self.disambiguateReciters(sharingDisplayName: matches)
    }

    /// Normalizes older saved `displayQiraah` tags to canonical Unicode transliteration (matches on-screen riwayah names).
    static func normalizeLegacyRiwayahTag(_ stored: String) -> String {
        Riwayah.canonicalTag(stored)
    }

    /// One string folding every Settings field that changes how an ayah row draws. Rows that conform to
    /// `Equatable` but read these fields in their bodies include this signature in `==`, so a settings change
    /// still re-renders them (the whole point of the user-visible appearance staying live) while unchanged
    /// data keeps skipping body evaluation.
    var ayahRenderSettingsSignature: String {
        // Memoized until the next publish (any Settings write clears `renderSignatureCache`, see init):
        // ~47 @AppStorage reads per call, and every reader body pass calls it.
        if Thread.isMainThread, let cached = renderSignatureCache { return cached }
        let signature = computeAyahRenderSettingsSignature()
        if Thread.isMainThread { renderSignatureCache = signature }
        return signature
    }

    private func computeAyahRenderSettingsSignature() -> String {
        [
            showArabicText ? "1" : "0",
            highlightAllahNames ? "1" : "0",
            showTajweedColors ? "1" : "0",
            cleanArabicText ? "1" : "0",
            removeArabicDots ? "1" : "0",
            westernAyahNumbers ? "1" : "0",
            beginnerMode ? "1" : "0",
            showTransliteration ? "1" : "0",
            showEnglishSaheeh ? "1" : "0",
            showEnglishMustafa ? "1" : "0",
            showTranslationFootnotes ? "1" : "0",
            // Both: the choice, and the arrival of its text (fetched, so it can land while rows are up).
            quranTranslationID,
            quranTranslationStamp,
            displayQiraah,
            arabicScriptStyleRaw,
            waslSignRaw,
            fontArabic,
            useFontArabic ? "1" : "0",
            "\(fontArabicSize)",
            "\(englishFontSize)",
            // Was missing: per-category tajweed visibility and the accent color. Equatable rows skipped
            // their bodies when these changed, so toggling one legend category (or the app accent) left
            // every VISIBLE row on its old colors until it scrolled off screen and back.
            tajweedCategoryVisibilitySignature,
            accentColor.rawValue,
            customAccentColorHex,
            // Also previously missing (same class of bug, audited 2026-08-17): every remaining Settings
            // field an equatable ayah row reads in its body. Word-by-word drives the tappable-word
            // overlay, the hidden-rules list feeds the tajweed builder (the mushaf page cache already
            // keyed on it - the two signatures now agree), the muqattaat helper adds its disclosure row,
            // the khatm pair drives the checkmark/mark button, defaultView picks the selection tint
            // opacity, and showFullSurahRow adds the page/juz line under search results.
            wordByWordMeanings ? "1" : "0",
            wordByWordInline ? "1" : "0",
            wordByWordInlineTranslation ? "1" : "0",
            wordByWordInlineTransliteration ? "1" : "0",
            riwayahTajweedHiddenRules,
            showMuqattaatHelper ? "1" : "0",
            showSimilarAyahCounts ? "1" : "0",
            // Simple Mode trims the row's own buttons (the play menu, the short ayah menu, the
            // translation's name): an Equatable row has to see the flip to redraw.
            simpleMode ? "1" : "0",
            quranSortModeRaw,
            automaticKhatmCompletion ? "1" : "0",
            defaultView ? "1" : "0",
            showFullSurahRow ? "1" : "0"
        ].joined(separator: "|")
    }

    /// One character per legend category, "1"/"0" for visible/hidden - the per-category slice of the
    /// tajweed configuration, shared by every render-invalidation signature that bakes colors in. The
    /// reader's custom rule colors (Hafs and riwayah alike) ride along: a recolored rule has to repaint
    /// every equatable row and every composed page exactly as a hidden one does.
    var tajweedCategoryVisibilitySignature: String {
        // Memoized until the next publish like `ayahRenderSettingsSignature` (Phase 10.3): 17 `@AppStorage`
        // reads plus a UserDefaults read per call, and every ayah row's body read it twice per pass.
        if Thread.isMainThread, let cached = tajweedSignatureCache { return cached }
        let signature = TajweedLegendCategory.allCases
            .map { isTajweedCategoryVisible($0) ? "1" : "0" }
            .joined() + "#" + TajweedColorOverrides.shared.signature
            // A riwayah's Reading Rules ride along too, and how strongly they are drawn: flipping either
            // repaints every surface this signature already repaints for a hidden rule. Appended, so the
            // 17 flags stay in front.
            + (showRiwayahReadingRules ? (riwayahReadingRulesFullColor ? "#rf" : "#r") : "")
        if Thread.isMainThread { tajweedSignatureCache = signature }
        return signature
    }

    /// The categories the memoized signature says are visible, without re-reading the 17 toggles.
    func tajweedVisibleCategories(fromSignature signature: String) -> Set<TajweedLegendCategory> {
        var visible = Set<TajweedLegendCategory>()
        for (category, flag) in zip(TajweedLegendCategory.allCases, signature.utf8) where flag == UInt8(ascii: "1") {
            visible.insert(category)
        }
        return visible
    }

    // MARK: - Last listened (typed accessors)
    // Moved here from Settings.swift: they name Quran model types, and the core file stays free of
    // Quran types so it ports to sibling apps without the Quran module. The raw `Data` @AppStorage
    // backing remains in the class body (stored properties can't live in extensions).

    /// Decoded memos keyed on the bytes: every visible ayah row read `lastListenedAyah` per body pass
    /// (a JSON decode each), and playback republishes it on every ayah advance.
    private static var lastListenedAyahCache: (data: Data, value: LastListenedAyah?)?
    private static var lastListenedSurahCache: (data: Data, value: LastListenedSurah?)?

    var lastListenedAyah: LastListenedAyah? {
        get { lastListenedAyahRecord }
        set { setLastListenedAyah(newValue, publish: true) }
    }

    /// The typed write, with the publish under the caller's control (see `lastListenedAyahData`).
    func setLastListenedAyah(_ newValue: LastListenedAyah?, publish: Bool) {
        if let newValue {
            do {
                let encoded = try Self.encoder.encode(newValue)
                setLastListenedAyahData(encoded, publish: publish)
                appGroupUserDefaults?.set(encoded, forKey: "lastListenedAyahData")
                if Thread.isMainThread { Self.lastListenedAyahCache = (encoded, newValue) }
            } catch {
                logger.debug("Failed to encode last listened ayah: \(error)")
            }
        } else {
            setLastListenedAyahData(nil, publish: publish)
            appGroupUserDefaults?.removeObject(forKey: "lastListenedAyahData")
        }
    }

    private var lastListenedAyahRecord: LastListenedAyah? {
        get {
            // Fall back to the App Group suite so Siri/AppIntents can resolve this even when they run
            // outside the main app's standard UserDefaults domain (which caused "no last listened").
            guard let data = lastListenedAyahData ?? appGroupUserDefaults?.data(forKey: "lastListenedAyahData") else { return nil }
            if Thread.isMainThread, let cached = Self.lastListenedAyahCache, cached.data == data { return cached.value }
            do {
                let decoded = try Self.decoder.decode(LastListenedAyah.self, from: data)
                if Thread.isMainThread { Self.lastListenedAyahCache = (data, decoded) }
                return decoded
            } catch {
                logger.debug("Failed to decode last listened ayah: \(error)")
                return nil
            }
        }
    }

    var lastListenedSurah: LastListenedSurah? {
        get {
            // Fall back to the App Group suite so Siri/AppIntents can resolve this even when they run
            // outside the main app's standard UserDefaults domain (which caused "no last listened").
            guard let data = lastListenedSurahData ?? appGroupUserDefaults?.data(forKey: "lastListenedSurahData") else { return nil }
            if Thread.isMainThread, let cached = Self.lastListenedSurahCache, cached.data == data { return cached.value }
            do {
                let decoded = try Self.decoder.decode(LastListenedSurah.self, from: data)
                if Thread.isMainThread { Self.lastListenedSurahCache = (data, decoded) }
                return decoded
            } catch {
                logger.debug("Failed to decode last listened surah: \(error)")
                return nil
            }
        }
        set {
            if let newValue = newValue {
                do {
                    let encoded = try Self.encoder.encode(newValue)
                    lastListenedSurahData = encoded
                    appGroupUserDefaults?.set(encoded, forKey: "lastListenedSurahData")
                } catch {
                    logger.debug("Failed to encode last listened surah: \(error)")
                }
            } else {
                lastListenedSurahData = nil
                appGroupUserDefaults?.removeObject(forKey: "lastListenedSurahData")
                // The widget's card goes with it: cleared from the history list, the Last Listened
                // widget kept showing the surah (and resuming it) until something else was played.
                refreshQuranWidgets(.lastListenedSurah)
            }
        }
    }

    // MARK: - Quran sort + bookmarks (typed accessors)
    // Moved here from Settings.swift for the same reason as the last-listened accessors above: they name
    // Quran-only types (the sort enums, `BookmarkedAyah`), and the core file stays free of Quran types so it
    // ports to sibling apps without the Quran module. The raw `String`/`Data` @AppStorage backing stays in
    // the class body (stored properties can't live in extensions).

    var quranSortMode: QuranSortMode {
        get { QuranSortMode(rawValue: quranSortModeRaw) ?? .surah }
        set { quranSortModeRaw = newValue.rawValue }
    }

    var quranSortDirection: QuranSortDirection {
        get { QuranSortDirection(rawValue: quranSortDirectionRaw) ?? .ascending }
        set { quranSortDirectionRaw = newValue.rawValue }
    }

    var groupBySurah: Bool { quranSortMode == .surah }

    /// The bookmarks as they are stored: each by the count of the riwayah it was made in
    /// (`BookmarkedAyah.qiraah`). Everything that shows or asks about a bookmark reads `bookmarkedAyahs`.
    ///
    /// Same memo shape as `favoriteSurahs` - `SurahAyahRow.isBookmarked` reads this per row body.
    private static var storedBookmarksCache: (data: Data, value: [BookmarkedAyah])?
    private(set) var storedBookmarks: [BookmarkedAyah] {
        get {
            if let cached = Self.storedBookmarksCache, cached.data == bookmarkedAyahsData {
                return cached.value
            }
            // Entry by entry, the blob kept aside if any of it is unreadable: a failed decode read as
            // "no bookmarks", and the next bookmark saved over every note (`UserDataRescue`).
            let decoded = UserDataRescue.decodeList(BookmarkedAyah.self, from: bookmarkedAyahsData,
                                                    key: "bookmarkedAyahsData", decoder: Self.decoder) ?? []
            Self.storedBookmarksCache = (bookmarkedAyahsData, decoded)
            return decoded
        }
        set {
            let encoded = (try? Self.encoder.encode(newValue)) ?? Data()
            Self.storedBookmarksCache = (encoded, newValue)
            bookmarkedAyahsData = encoded
            // The Chosen Ayah widget's picker lists the bookmarks (debounced, see the function).
            scheduleBookmarkWidgetRefresh()
        }
    }

    /// The bookmarks by the numbers of the riwayah on screen, in the order they were made.
    ///
    /// Two of them can be one ayah here: Warsh ends an ayah inside Hafs's 2:255, so its 2:253 and 2:254 are both
    /// that one ayah for a Hafs reader. They show as one, with both notes, and whatever is done to it is done to both.
    struct BookmarkShelf {
        var list: [BookmarkedAyah] = []
        /// `"surah-ayah"` → position in `list`.
        var positions: [String: Int] = [:]
        /// The ids alone, made once: the search rows take them as a set.
        var ids: Set<String> = []
        /// For each entry of `list`, the positions it stands for in `storedBookmarks`.
        var stored: [[Int]] = []

        /// - Parameter number: a stored bookmark's number in the count `tag`.
        init(_ bookmarks: [BookmarkedAyah], tag: String, number: (BookmarkedAyah) -> Int) {
            list.reserveCapacity(bookmarks.count)
            for (index, bookmark) in bookmarks.enumerated() {
                var shown = bookmark
                shown.ayah = number(bookmark)
                shown.qiraah = tag
                guard let position = positions[shown.id] else {
                    positions[shown.id] = list.count
                    list.append(shown)
                    stored.append([index])
                    continue
                }
                let notes = [list[position], shown].filter(\.hasNote).compactMap(\.note)
                if notes.count == 2, notes[0] != notes[1] {
                    list[position].note = notes.joined(separator: "\n\n")
                } else {
                    list[position].note = notes.first
                }
                if list[position].highlight == nil { list[position].highlightRaw = shown.highlightRaw }
                list[position].createdAt = [list[position].createdAt, shown.createdAt].compactMap { $0 }.min()
                stored[position].append(index)
            }
            ids = Set(positions.keys)
        }
    }

    /// Memoized on the stored bytes and the riwayah: the reader asks several times per row per body pass (is it
    /// bookmarked, what tint does its badge take, does it carry a note, what highlight is on it), so the answer
    /// is a dictionary hit and never a walk over the list.
    private static var bookmarkShelfCache: (data: Data, tag: String, value: BookmarkShelf)?
    private var bookmarkShelf: BookmarkShelf {
        let tag = numberingTag
        if let cached = Self.bookmarkShelfCache, cached.data == bookmarkedAyahsData, cached.tag == tag {
            return cached.value
        }
        let bookmarks = storedBookmarks
        let moves = bookmarks.contains { ($0.qiraah ?? tag) != tag }
        // The two counts are aligned by their texts. Until those are here every bookmark keeps its own number,
        // and the answer is not kept.
        let isReady = !moves || QuranData.shared.quran.count == 114
        let shelf = BookmarkShelf(bookmarks, tag: tag) { bookmark in
            guard isReady, let own = bookmark.qiraah, own != tag else { return bookmark.ayah }
            return QiraahComparison.number(bookmark.ayah, surahID: bookmark.surah, from: own, to: tag)
        }
        if isReady { Self.bookmarkShelfCache = (bookmarkedAyahsData, tag, shelf) }
        return shelf
    }

    var bookmarkedAyahs: [BookmarkedAyah] { bookmarkShelf.list }
    var bookmarkedAyahIDs: Set<String> { bookmarkShelf.ids }

    /// The count the reader's ayah numbers are in: the riwayah on screen, "" for Hafs.
    var numberingTag: String { displayQiraahForArabic ?? "" }

    /// The count a stored `displayQiraah` numbers by on this device: a beta riwayah has no text on the Watch,
    /// which shows Hafs in its place (`displayQiraahForArabic`).
    static func numberingTag(for riwayah: String) -> String {
        let tag = Riwayah.canonicalTag(riwayah)
        #if os(watchOS)
        if Riwayah.isBeta(tag) { return "" }
        #endif
        return tag
    }

    /// Gives every bookmark from before `BookmarkedAyah.qiraah` the riwayah it was made in: `riwayah`, the one on
    /// screen until now. Called where that is about to stop being true (a switch, a reset, the Watch's settings).
    func settleBookmarkCounts(_ riwayah: String) {
        guard let settled = Self.settled(storedBookmarks, riwayah: riwayah) else { return }
        storedBookmarks = settled
    }

    /// The same for the bookmarks inside a backup, whose own `displayQiraah` says which riwayah that was. Nil when
    /// there is nothing to give.
    static func settledBookmarks(_ data: Data, riwayah: String) -> Data? {
        guard let bookmarks = try? decoder.decode([BookmarkedAyah].self, from: data),
              let settled = settled(bookmarks, riwayah: riwayah) else { return nil }
        return try? encoder.encode(settled)
    }

    private static func settled(_ bookmarks: [BookmarkedAyah], riwayah: String) -> [BookmarkedAyah]? {
        guard bookmarks.contains(where: { $0.qiraah == nil }) else { return nil }
        let tag = numberingTag(for: riwayah)
        return bookmarks.map { bookmark in
            var bookmark = bookmark
            if bookmark.qiraah == nil { bookmark.qiraah = tag }
            return bookmark
        }
    }

    /// The bookmarks in mushaf order, memoized on the same bytes. Every list that shows bookmarks wants
    /// this order and each was sorting the array itself, inside a view body - so the Quran tab re-sorted
    /// the whole list on every render pass, which during recitation is once per player tick.
    private static var bookmarksInOrderCache: (data: Data, tag: String, value: [BookmarkedAyah])?
    var bookmarkedAyahsInMushafOrder: [BookmarkedAyah] {
        let tag = numberingTag
        if let cached = Self.bookmarksInOrderCache, cached.data == bookmarkedAyahsData, cached.tag == tag {
            return cached.value
        }
        let sorted = bookmarkedAyahs.sorted {
            $0.surah == $1.surah ? ($0.ayah < $1.ayah) : ($0.surah < $1.surah)
        }
        // Only what the shelf itself kept: before the texts are in, its numbers are not the last word.
        if Self.bookmarkShelfCache?.data == bookmarkedAyahsData, Self.bookmarkShelfCache?.tag == tag {
            Self.bookmarksInOrderCache = (bookmarkedAyahsData, tag, sorted)
        }
        return sorted
    }

    static func normalizedArabicFontName(_ fontName: String) -> String {
        fontName == legacyQiraatFontName ? hafsUthmaniFontName : fontName
    }

    /// The face behind a Quran font name (`fontArabic`), for the history caption under the Quran
    /// font picker. The Warsh face is the same KFGQPC Naskh family as Hafs (the Maghribi script has
    /// its own captions on the script-style row); every Hijazi mark style is the Hijazi face.
    static func arabicFace(forQuranFontName fontName: String) -> IslamArabicFace? {
        switch normalizedArabicFontName(fontName) {
        case hafsUthmaniFontName, hafsUthmaniProseFontName, warshUthmaniFontName: return .uthmani
        case indopakFontName: return .indopak
        case kufiFontName: return .kufi
        case systemArabicFontName: return .basic
        default: return isHijaziFontName(fontName) ? .hijazi : nil
        }
    }

    static func isUthmaniArabicFont(_ fontName: String) -> Bool {
        let trimmed = fontName.trimmingCharacters(in: .whitespacesAndNewlines)
        // The prose twin is the same Uthmani face with the dots under a word's last yaa.
        return trimmed == hafsUthmaniFontName || trimmed == hafsUthmaniProseFontName || trimmed == legacyQiraatFontName
    }

    static func isNonHafsQiraah(_ qiraah: String?) -> Bool {
        let normalizedQiraah = normalizeLegacyRiwayahTag(qiraah ?? Riwayah.hafsTag)
        return Riwayah.options.contains { !$0.tag.isEmpty && $0.tag == normalizedQiraah }
    }

    // Three KFGQPC faces, picked by what a riwayah's text actually needs.
    //
    // WARSH - the North African script. Used only where the reader has asked for it: the Maghribi
    // style outright, or Automatic on Nafi's two readings, whose printed mushaf really is that
    // script. Never more broadly than that: it has no glyph for up to 2,695 codepoints in a single
    // riwayah's text (U+06DA, U+06ED, U+06DB - the waqf marks - and U+0671), which is exactly what
    // shows up on the page as missing letters.
    static let warshUthmaniFontName = "KFGQPCWarshUthmanicScript-Regul"

    /// SOUSI - the Basri script, formerly the face for the dot-wasl readings. Retired from the
    /// bundle: the Hafs face now carries everything those texts need - the bare-alef wasl-dot
    /// cluster ligatures (b8-b24, ported from this face), a proper filled dot below (U+065C,
    /// imaalah kubra) and hollow ring below (U+06EA, taqlil/tashil) as zero-width marks. The
    /// name stays declared so an old stored font preference can still be normalized.
    static let susiUthmaniFontName = "KFGQPCSousiUthmanicScript-Regul"

    /// The riwayat that mark hamzatul wasl with the round DOT (U+06EC over a bare alef) rather than
    /// the Hafs saad-topped alef (U+0671): both of Nafi's, Abu Amr's, Abu Jafar's, and Yaqub's.
    ///
    /// Measured, not assumed - and the split across the twenty shipped texts is total, with no
    /// riwayah mixing the conventions: these eight carry 9,755-10,088 dots and at most one saad,
    /// the other twelve ~13,470 saads and at most a handful of dots.
    static let dotWaslRiwayahTags: Set<String> = [
        Riwayah.warsh, Riwayah.qaloon, Riwayah.duri, Riwayah.susi,
        Riwayah.ibnWardan, Riwayah.ibnJammaz, Riwayah.ruways, Riwayah.rawh,
    ]

    /// Nafi's pair - the only two whose printed mushaf really is the Maghribi script, and so the
    /// only two Automatic puts on the Warsh face. Under Madani they follow the dot rule like every
    /// other reading, because Madani is a request for a script, not for a riwayah's own printing.
    static let nafiRiwayahTags: Set<String> = [Riwayah.warsh, Riwayah.qaloon]

    /// The caption under the script picker, for readers who have the qiraat on screen. Named by the
    /// TEN, not the twenty: a qiraah's two riwayat never disagree about this (checked across all
    /// twenty shipped texts), so the riwayah always follows its qiraah here.
    /// Four lines at `.caption` on a phone - checked, not guessed. The one Arabic sample is a bare
    /// ص: the composed اَ۬ cluster this describes does NOT survive being dropped into a Latin
    /// caption (it shapes as garbage in the system face), which is why the marks are named in words.
    static let waslNotationNote = String(localized: """
        Hamzatul wasl, the silent alef a joined reading slides over, is marked two ways: a small \
        circle over a bare alef in Nafi, Abu Amr, Abu Jafar and Yaqub; a ص on the alef in Asim, \
        Ibn Kathir, Ibn Amir, Hamzah, al-Kisai and Khalaf al-Ashir.
        """)

    /// Which Uthmani script the Quran draws in. `.madani` is the default - the script all but
    /// one reader has ever seen. `.automatic` follows the riwayah's own notation family (the
    /// printed convention each reading is set in) and is only offered to readers who have the
    /// riwayat on screen at all; `.maghribi` sets everything in the North African script.
    enum ArabicScriptStyle: String, CaseIterable, Identifiable {
        case automatic, madani, maghribi
        var id: String { rawValue }

        /// What the picker offers. Automatic has nothing to follow for a reader who never sees
        /// the riwayat, so it isn't offered there - just the two scripts themselves.
        static func options(showQiraah: Bool) -> [ArabicScriptStyle] {
            showQiraah ? allCases : [.madani, .maghribi]
        }

        /// Dotted keys: a bare "Madani" is also the surah filter (the Medinan surahs, مدنية), and
        /// "Maghribi" the font picker's face name, so the scripts' own names need keys of their own
        /// (المدني beside المغربي, Мединский beside Магрибский).
        var label: String {
            switch self {
            case .automatic: return String(localized: "Automatic")
            case .madani: return String(localized: "script.madani", defaultValue: "Madani")
            case .maghribi: return String(localized: "script.maghribi", defaultValue: "Maghribi")
            }
        }

        /// Caption under the picker. `namingRiwayat` matches the picker's own gating: with the
        /// riwayat hidden, naming Hafs or Warsh would mean nothing to that reader, so the
        /// captions describe the scripts on their own terms.
        func detail(namingRiwayat: Bool) -> String {
            switch self {
            case .automatic: return String(localized: "Each riwayah in the script its printed mushaf uses.")
            case .madani:
                return namingRiwayat ? String(localized: "The Madinah mushaf script (Hafs an Asim).") : String(localized: "The Madinah mushaf script.")
            case .maghribi:
                return namingRiwayat ? String(localized: "The North African mushaf script (Warsh an Nafi).") : String(localized: "The North African mushaf script.")
            }
        }

        /// The face this style forces regardless of riwayah, or nil when the riwayah decides.
        /// Madani is nil too: it pins the SCRIPT, but a dot-wasl reading still has to be set in a
        /// face that has the dot's companion marks - see `quranArabicFontName`.
        var forcedFontName: String? {
            switch self {
            case .automatic, .madani: return nil
            case .maghribi: return Settings.warshUthmaniFontName
            }
        }
    }

    /// The one choke point every consumer reads, so the picker, the reader, and sharing can
    /// never disagree. Two corrections live here rather than in the storage:
    /// - no stored value at all (the raw string is empty) means the reader never chose, and the
    ///   effective default is Madani, not Automatic;
    /// - a stored `.automatic` while the riwayat are hidden resolves to Madani, because Automatic
    ///   isn't among the options offered in that state (see `ArabicScriptStyle.options`). The
    ///   stored value survives untouched, so turning the riwayat back on restores Automatic.
    var arabicScriptStyle: ArabicScriptStyle {
        get {
            let stored = ArabicScriptStyle(rawValue: arabicScriptStyleRaw) ?? .madani
            if stored == .automatic && !showQiraahDetails { return .madani }
            return stored
        }
        set { arabicScriptStyleRaw = newValue.rawValue }
    }

    static func quranArabicFontName(selectedFontName: String, qiraah: String?,
                                    style: ArabicScriptStyle = .automatic) -> String {
        guard isUthmaniArabicFont(selectedFontName) else {
            return normalizedArabicFontName(selectedFontName)
        }
        // Maghribi is the one style that overrides the riwayah outright: it means "set the whole
        // Quran in the North African script". A custom font pick (IndoPak/Basic) never reaches
        // this branch at all, so the reader's own font choice always survives.
        if let forced = style.forcedFontName { return forced }

        let riwayahTag = normalizeLegacyRiwayahTag(qiraah ?? Riwayah.hafsTag)

        // Automatic sets Nafi's two readings in the script their mushaf is actually printed in.
        // Everything else falls through to the Madani rule below - which is what Automatic means
        // for a reading whose printing is not Maghribi.
        if style == .automatic, nafiRiwayahTags.contains(riwayahTag) {
            return warshUthmaniFontName
        }

        // Madani (and Automatic on a non-Nafi reading): everything is set in the Hafs face. It
        // carries both wasl notations now - the saad-topped alef AND the Sousi bare-alef dot
        // clusters (ported ligatures) - plus the filled/hollow imaalah marks, so the dot readings
        // no longer need the separate Basri face. "Dots under the last yaa" picks the same face with
        // the dots (`UthmaniProse.ttf`), where this process ships it.
        if selectedFontName.trimmingCharacters(in: .whitespacesAndNewlines) == hafsUthmaniProseFontName {
            return drawableArabicFontName(hafsUthmaniProseFontName)
        }
        return hafsUthmaniFontName
    }

    var normalizedArabicFontName: String {
        Self.normalizedArabicFontName(fontArabic)
    }

    // MARK: Quran Arabic display cleaning (Hide Tashkeel / Hide Dots, applied app-wide)

    /// The reader's Hide-Tashkeel / Hide-Dots choices applied to ANY Quranic Arabic string - surah
    /// names, the title picker, share headers - so every corner of the app matches the reading view.
    /// Hafs-only, exactly like the reading text itself.
    /// The KFGQPC faces (Uthmani/IndoPak) DROP contextual shaping when a single Text lays out a very
    /// long string - every letter renders in isolated form, the "shattered Arabic" bug on the longest
    /// narrations (verified: Muslim's ~7,800-char Ifk hadith shatters in the custom face and shapes
    /// perfectly in the system face; short hadiths are fine in both). The ~30 hadiths past this limit
    /// fall back to the system Arabic face instead. 4,000 leaves margin under the smallest observed
    /// failure; the longest KNOWN-GOOD custom-face render is ~3k.
    static let arabicShapingCharacterLimit = 4_000

    /// The hadith-surface Arabic font for `text`: the user's chosen face, unless the text is long
    /// enough to hit the custom faces' shaping cliff (see `arabicShapingCharacterLimit`).
    func hadithArabicFont(for text: String, size: CGFloat) -> Font {
        hadithArabicUsesCustomFace(for: text)
            ? Font.arabic(nonQuranArabicFontName, size: size)
            : .system(size: size)
    }

    /// Whether `text` renders in a bundled custom face (drives `arabicFontDesign(custom:)` and the
    /// comma re-fonting, which only classical faces need).
    func hadithArabicUsesCustomFace(for text: String) -> Bool {
        useFontArabic && islamUsesCustomArabicFace && text.count < Self.arabicShapingCharacterLimit
    }

    /// The face decision with no length cliff: the reading surfaces now render a long narration as
    /// several `Text`s of at most `hadithArabicChunkLimit` characters each, every one of them in the
    /// chosen face, instead of dropping the whole hadith to the system face (Abu, 2026-09-07: the
    /// fallback "doesn't help", keep the hadith font). See `HadithArabicChunks`.
    var hadithArabicWantsCustomFace: Bool {
        useFontArabic && islamUsesCustomArabicFace
    }

    /// The longest single `Text` a custom face is trusted with; the longest known-good render was
    /// about 3,000 characters, so a chunk stops well before the cliff.
    static let hadithArabicChunkLimit = 2_600

    func cleanedQuranArabic(_ text: String) -> String {
        var out = text
        if cleanArabicText { out = out.removingArabicDiacriticsAndSigns }
        if removeArabicDots { out = out.removingArabicDots }
        return out
    }

    /// The face for Quran Arabic outside the main reader (summary tiles, bookmarks, surah names).
    /// "Hide Arabic Dots" no longer forces the system face: the bundled ttfs carry real dotless
    /// skeleton glyphs with full joining forms now (`Scripts/patch_dotless_glyphs.py`).
    /// On the watch a face synced from the phone that it does not ship (Kufi, Hijazi) is the Uthmani one:
    /// every surah name there fell back to the system font (2026-12-15).
    var quranDisplayFontName: String {
        #if os(watchOS)
        return Self.drawableArabicFontName(fontArabic)
        #else
        return fontArabic
        #endif
    }

    /// The reader's Arabic and English as this device draws them: the sizes the reader chose, fitted to
    /// the wrist on the watch (`WatchScreen.arabicScale`). The sliders keep the phone's numbers.
    var readerArabicSize: Double {
        #if os(watchOS)
        return (fontArabicSize * WatchScreen.arabicScale).rounded()
        #else
        return fontArabicSize
        #endif
    }

    /// The English size slider's range. An iPad and a Mac start at 20, read from further away
    /// (`readerDefaultScale`), which was also where the slider ended: there it could only go smaller.
    /// Opened further where the device's own text size asks for more (`textSizeRange`).
    static var quranEnglishSizeRange: ClosedRange<Double> {
        #if os(iOS)
        return textSizeRange(UIDevice.current.userInterfaceIdiom == .phone ? 10...20 : 10...32)
        #else
        return 10...20
        #endif
    }

    var readerEnglishSize: Double {
        #if os(watchOS)
        return max(12, (englishFontSize * WatchScreen.englishScale).rounded())
        #else
        return englishFontSize
        #endif
    }

    /// Whether `quranDisplayFontName` resolves to a real bundled face (for `arabicFontDesign(custom:)`).
    var quranDisplayUsesCustomArabicFace: Bool {
        quranDisplayFontName != Settings.systemArabicFontName
    }

    var usesUthmaniArabicFont: Bool {
        Self.isUthmaniArabicFont(fontArabic)
    }

    func quranArabicFontName(for qiraah: String?) -> String {
        let name = Self.quranArabicFontName(selectedFontName: fontArabic, qiraah: qiraah, style: arabicScriptStyle)
        #if os(watchOS)
        // A face synced from the phone that the watch bundle lacks (Hijazi, Kufi): the Uthmani face,
        // not the system font (A9).
        return Self.drawableArabicFontName(name)
        #else
        return name
        #endif
    }

    func toggleSurahFavorite(surah: Int) {
        withAnimation {
            if isSurahFavorite(surah: surah) {
                favoriteSurahs.removeAll(where: { $0 == surah })
            } else {
                favoriteSurahs.append(surah)
            }
        }
    }

    func isSurahFavorite(surah: Int) -> Bool {
        return favoriteSurahs.contains(surah)
    }

    func toggleQiraahFavorite(tag: String) {
        let normalizedTag = Self.normalizeLegacyRiwayahTag(tag)
        withAnimation {
            if isQiraahFavorite(tag: normalizedTag) {
                favoriteQiraahTags.removeAll { Self.normalizeLegacyRiwayahTag($0) == normalizedTag }
            } else {
                favoriteQiraahTags.append(normalizedTag)
            }
        }
    }

    func isQiraahFavorite(tag: String) -> Bool {
        let normalizedTag = Self.normalizeLegacyRiwayahTag(tag)
        return favoriteQiraahTags.contains { Self.normalizeLegacyRiwayahTag($0) == normalizedTag }
    }

    func toggleEnglishTranslationFavorite(id: String) {
        withAnimation {
            if isEnglishTranslationFavorite(id: id) {
                favoriteEnglishTranslationIDs.removeAll { $0 == id }
            } else {
                favoriteEnglishTranslationIDs.append(id)
            }
        }
    }

    func isEnglishTranslationFavorite(id: String) -> Bool {
        favoriteEnglishTranslationIDs.contains(id)
    }

    private func khatmKey(surah: Int, ayah: Int) -> String {
        "\(surah):\(ayah)"
    }

    /// The Int mirror's key: surah * 1000 + ayah (max ayah 286, so no collisions).
    private static func khatmIntKey(surah: Int, ayah: Int) -> Int {
        surah &* 1000 &+ ayah
    }

    private static func khatmIntKeys(from keys: Set<String>) -> Set<Int> {
        var result = Set<Int>(minimumCapacity: keys.count)
        for key in keys {
            guard let separator = key.firstIndex(of: ":"),
                  let surah = Int(key[..<separator]),
                  let ayah = Int(key[key.index(after: separator)...]) else { continue }
            result.insert(khatmIntKey(surah: surah, ayah: ayah))
        }
        return result
    }

    /// Loads the khatm caches on their first use. Every reader of `khatmCompletedAyahSetCache`, its
    /// Int mirror and the per-surah counts calls this first (F12: they used to load in `Settings.init`).
    func ensureKhatmCacheLoaded() {
        if !khatmCacheLoaded { loadKhatmProgressCacheFromStorage() }
    }

    /// The number of completed ayahs, whatever the display riwayah (the planner's pace).
    var khatmCompletedAyahCount: Int {
        ensureKhatmCacheLoaded()
        return khatmCompletedAyahSetCache.count
    }

    func loadKhatmProgressCacheFromStorage() {
        let savedKeys = UserDataRescue.decode([String].self, from: khatmCompletedAyahsData,
                                              key: "khatmCompletedAyahsData", decoder: Self.decoder) ?? []
        applyKhatmCompletedAyahKeys(savedKeys, persistImmediately: false)
    }

    func applyKhatmCompletedAyahKeys(_ keys: [String], persistImmediately: Bool) {
        khatmProgressSaveTask?.cancel()
        khatmProgressSaveTask = nil
        khatmProgressRefreshPending = false
        khatmCacheLoaded = true
        khatmCompletedAyahSetCache = Set(keys)
        khatmCompletedAyahIntCache = Self.khatmIntKeys(from: khatmCompletedAyahSetCache)
        khatmCompletedSurahCountsCache = Self.khatmSurahCounts(from: khatmCompletedAyahSetCache)

        if persistImmediately {
            persistKhatmProgressNow()
            settingWillChange("khatmCompletedAyahsData")
        }
    }

    private static func khatmSurahCounts(from keys: Set<String>) -> [Int: Int] {
        var counts: [Int: Int] = [:]
        counts.reserveCapacity(114)

        for key in keys {
            guard let separator = key.firstIndex(of: ":"),
                  let surah = Int(key[..<separator]) else { continue }
            counts[surah, default: 0] += 1
        }

        return counts
    }

    private func persistKhatmProgressNow() {
        ensureKhatmCacheLoaded()
        let keys = Array(khatmCompletedAyahSetCache)
        khatmCompletedAyahsData = (try? Self.encoder.encode(keys)) ?? Data()
    }

    /// Debounces the expensive work of a khatm mark. The disk write (encode + UserDefaults) is always
    /// coalesced onto a 250ms trailing timer so rapid marks - e.g. auto-marking while scrolling - never
    /// hit storage per ayah. `refresh` controls whether this task is also responsible for the UI update:
    /// auto-marking passes `true` so the checkmark/progress snap in once scrolling settles; a manual tap
    /// passes `false` because it already fired `objectWillChange` synchronously for instant feedback.
    private func scheduleKhatmProgressSaveAndRefresh(refresh: Bool = true) {
        if refresh { khatmProgressRefreshPending = true }
        // Re-arm the existing debounce instead of churning a fresh Task per ayah. Auto-marking while
        // scrolling can fire this many times a second; allocating/cancelling a main-actor Task each time
        // is exactly the overhead that made scrolling stutter.
        khatmSaveGeneration &+= 1
        guard khatmProgressSaveTask == nil else { return }
        khatmProgressSaveTask = Task { @MainActor [weak self] in
            var lastSeen = -1
            while true {
                guard let self else { return }
                // Cancellation only comes from applyKhatmCompletedAyahKeys, which frees the slot itself,
                // so just bail - don't touch the shared task handle (it may already hold a newer task).
                if Task.isCancelled { return }
                if self.khatmSaveGeneration == lastSeen { break }   // no new marks in the last window
                lastSeen = self.khatmSaveGeneration
                // A longer settle on the reduced tier: each flush is a JSON encode of every khatm key.
                try? await Task.sleep(nanoseconds: PerformanceProfile.shared.tier == .reduced ? 1_000_000_000 : 250_000_000)
            }
            guard let self else { return }
            self.khatmProgressSaveTask = nil
            // No withAnimation here: animating objectWillChange animates every khatm view observing
            // `settings` at once, which makes the checkmark appear laggy. Let it snap in.
            self.persistKhatmProgressNow()
            if self.khatmProgressRefreshPending {
                self.khatmProgressRefreshPending = false
                self.settingWillChange("khatmCompletedAyahsData")
            }
        }
    }

    /// Writes any debounced khatm marks to storage right now. The 250ms debounce means a mark made just
    /// before the app is backgrounded (or killed by the system) would otherwise never reach disk - the
    /// same failure `flushPendingLastRead` exists for. Call this from the scenePhase background handler.
    func flushPendingKhatmProgress() {
        guard khatmProgressSaveTask != nil else { return }
        khatmProgressSaveTask?.cancel()
        khatmProgressSaveTask = nil
        persistKhatmProgressNow()
        if khatmProgressRefreshPending {
            khatmProgressRefreshPending = false
            settingWillChange("khatmCompletedAyahsData")
        }
    }

    // MARK: Revision plan progress (the plan itself is in QuranRevisionPlan.swift, iOS only)

    /// Loads the revision plan's revised set on its first use (the khatm set loads the same way).
    func ensureRevisionCacheLoaded() {
        guard !revisionCacheLoaded else { return }
        let keys = UserDataRescue.decode([Int].self, from: quranRevisionRevisedData,
                                         key: "quranRevisionRevisedData", decoder: Self.decoder) ?? []
        revisionCacheLoaded = true
        revisionRevisedCache = Set(keys)
    }

    /// Re-reads the revised set after the stored bytes were replaced behind the cache (an iCloud
    /// restore or merge, `storedContentWasReplaced`), the way the khatm set reloads on that path. A
    /// debounced save still pending is dropped first: landing it would write the stale set back over
    /// the bytes that were just restored.
    func reloadRevisionProgressCacheFromStorage() {
        revisionSaveTask?.cancel()
        revisionSaveTask = nil
        revisionRefreshPending = false
        revisionCacheLoaded = false
        ensureRevisionCacheLoaded()
    }

    /// The revised set's key: surah * 1000 + ayah, like the khatm Int mirror.
    static func revisionKey(surah: Int, ayah: Int) -> Int { surah &* 1000 &+ ayah }

    var revisionRevisedCount: Int {
        ensureRevisionCacheLoaded()
        return revisionRevisedCache.count
    }

    func isRevisionAyahRevised(surah: Int, ayah: Int) -> Bool {
        ensureRevisionCacheLoaded()
        return revisionRevisedCache.contains(Self.revisionKey(surah: surah, ayah: ayah))
    }

    func persistRevisionProgressNow() {
        ensureRevisionCacheLoaded()
        quranRevisionRevisedData = (try? Self.encoder.encode(Array(revisionRevisedCache))) ?? Data()
    }

    /// Empties the cycle's revised set (a closed cycle, or the plan ending), written at once.
    func resetRevisionProgress() {
        ensureRevisionCacheLoaded()
        revisionRevisedCache.removeAll(keepingCapacity: true)
        revisionSaveTask?.cancel()
        revisionSaveTask = nil
        revisionRefreshPending = false
        persistRevisionProgressNow()
        settingWillChange("quranRevisionRevisedData")
    }

    /// Lands a debounced revision mark before the app is backgrounded (`flushAllPendingWrites`).
    func flushPendingRevisionProgress() {
        guard revisionSaveTask != nil else { return }
        revisionSaveTask?.cancel()
        revisionSaveTask = nil
        persistRevisionProgressNow()
        if revisionRefreshPending {
            revisionRefreshPending = false
            settingWillChange("quranRevisionRevisedData")
        }
    }

    func isKhatmAyahComplete(surah: Int, ayah: Int) -> Bool {
        guard isHafsDisplay else { return false }
        ensureKhatmCacheLoaded()
        return khatmCompletedAyahIntCache.contains(Self.khatmIntKey(surah: surah, ayah: ayah))
    }

    /// - Parameter immediate: pass `true` for a deliberate user tap so the checkmark appears at once;
    ///   leave `false` for automatic marking while scrolling so the UI update is coalesced with the
    ///   debounced disk write and never stutters the scroll.
    func markKhatmAyahComplete(surah: Int, ayah: Int, immediate: Bool = false) {
        guard isHafsDisplay else { return }
        ensureKhatmCacheLoaded()
        let key = khatmKey(surah: surah, ayah: ayah)
        guard khatmCompletedAyahSetCache.insert(key).inserted else { return }
        ActivityLog.shared.record(.read)
        khatmCompletedAyahIntCache.insert(Self.khatmIntKey(surah: surah, ayah: ayah))
        khatmCompletedSurahCountsCache[surah, default: 0] += 1
        if immediate { settingWillChange("khatmCompletedAyahsData") }
        scheduleKhatmProgressSaveAndRefresh(refresh: !immediate)
    }

    /// A whole surah read away from the app, or before the khatm was kept.
    func markKhatmSurahComplete(_ surah: Surah) {
        let left = surah.ayahs.filter { $0.existsInQiraah(nil, surahID: surah.id) && !isKhatmAyahComplete(surah: surah.id, ayah: $0.id) }
        for ayah in left { markKhatmAyahComplete(surah: surah.id, ayah: ayah.id, immediate: ayah.id == left.last?.id) }
    }

    func khatmCompletedCount(for surah: Surah) -> Int {
        guard isHafsDisplay else { return 0 }
        ensureKhatmCacheLoaded()
        return min(khatmCompletedSurahCountsCache[surah.id, default: 0], surah.numberOfAyahs)
    }

    func resetKhatmProgress(for surah: Surah) {
        ensureKhatmCacheLoaded()
        let keys = Set(surah.ayahs.map { khatmKey(surah: surah.id, ayah: $0.id) })
        khatmCompletedAyahSetCache.subtract(keys)
        khatmCompletedAyahIntCache.subtract(surah.ayahs.map { Self.khatmIntKey(surah: surah.id, ayah: $0.id) })
        khatmCompletedSurahCountsCache[surah.id] = nil
        persistKhatmProgressNow()
        settingWillChange("khatmCompletedAyahsData")
    }

    /// Takes these ayahs (`revisionKey`) back out of the khatm, and says which of them were in it.
    @discardableResult
    func unmarkKhatmAyahs(_ keys: Set<Int>) -> Set<Int> {
        ensureKhatmCacheLoaded()
        let gone = khatmCompletedAyahIntCache.intersection(keys)
        guard !gone.isEmpty else { return [] }
        khatmCompletedAyahIntCache.subtract(gone)
        khatmCompletedAyahSetCache.subtract(gone.map { khatmKey(surah: $0 / 1000, ayah: $0 % 1000) })
        khatmCompletedSurahCountsCache = Self.khatmSurahCounts(from: khatmCompletedAyahSetCache)
        persistKhatmProgressNow()
        settingWillChange("khatmCompletedAyahsData")
        return gone
    }

    func resetAllKhatmProgress() {
        ensureKhatmCacheLoaded()
        khatmCompletedAyahSetCache.removeAll(keepingCapacity: true)
        khatmCompletedAyahIntCache.removeAll(keepingCapacity: true)
        khatmCompletedSurahCountsCache.removeAll(keepingCapacity: true)
        persistKhatmProgressNow()
        settingWillChange("khatmCompletedAyahsData")
    }

    func khatmTotalCompleted(in surahs: [Surah]) -> Int {
        guard isHafsDisplay else { return 0 }
        return khatmCompletedAyahCount
    }

    /// Every bookmark call from here down takes the reader's numbers, the ones on screen.
    func bookmarkIndex(surah: Int, ayah: Int) -> Int? {
        bookmarkShelf.positions["\(surah)-\(ayah)"]
    }

    /// The bookmarks an ayah on screen stands for, as positions in `storedBookmarks` (`BookmarkShelf`).
    private func storedBookmarkIndexes(surah: Int, ayah: Int) -> [Int] {
        let shelf = bookmarkShelf
        return shelf.positions["\(surah)-\(ayah)"].map { shelf.stored[$0] } ?? []
    }

    /// Takes the bookmarks of these ayahs away (`BookmarkedAyah.id`, the reader's numbers), notes and all.
    func removeBookmarks(_ ids: Set<String>) {
        let shelf = bookmarkShelf
        let gone = Set(ids.compactMap { shelf.positions[$0] }.flatMap { shelf.stored[$0] })
        guard !gone.isEmpty else { return }
        storedBookmarks = storedBookmarks.enumerated().filter { !gone.contains($0.offset) }.map(\.element)
    }

    func removeAllBookmarks() { storedBookmarks = [] }

    func bookmarkedAyah(surah: Int, ayah: Int) -> BookmarkedAyah? {
        bookmarkIndex(surah: surah, ayah: ayah).map { bookmarkedAyahs[$0] }
    }

    func bookmarkHasNote(surah: Int, ayah: Int) -> Bool {
        bookmarkedAyah(surah: surah, ayah: ayah)?.hasNote ?? false
    }

    func bookmarkNoteText(surah: Int, ayah: Int) -> String {
        bookmarkedAyah(surah: surah, ayah: ayah)?
            .note?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    func toggleBookmark(surah: Int, ayah: Int) {
        withAnimation {
            if isBookmarked(surah: surah, ayah: ayah) {
                removeBookmarks(["\(surah)-\(ayah)"])
            } else {
                storedBookmarks.append(BookmarkedAyah(surah: surah, ayah: ayah, createdAt: Date(), qiraah: numberingTag))
            }
        }
    }

    func isBookmarked(surah: Int, ayah: Int) -> Bool {
        bookmarkIndex(surah: surah, ayah: ayah) != nil
    }

    func ensureBookmarkExists(surah: Int, ayah: Int) {
        guard !isBookmarked(surah: surah, ayah: ayah) else { return }
        toggleBookmark(surah: surah, ayah: ayah)
    }

    func setBookmarkNote(surah: Int, ayah: Int, note: String?) {
        withAnimation {
            let normalized = note?.trimmingCharacters(in: .whitespacesAndNewlines)
            let storedNote = (normalized?.isEmpty == true) ? nil : normalized

            let indexes = storedBookmarkIndexes(surah: surah, ayah: ayah)
            if indexes.isEmpty {
                storedBookmarks.append(BookmarkedAyah(surah: surah, ayah: ayah, note: storedNote, createdAt: Date(), qiraah: numberingTag))
            } else {
                // The note shown is every note of the ayah (`BookmarkShelf`), so the one saved takes the place of all.
                var bookmarks = storedBookmarks
                for index in indexes { bookmarks[index].note = index == indexes[0] ? storedNote : nil }
                storedBookmarks = bookmarks
            }
        }
    }

    // MARK: - Highlights
    // A highlight is a color ON a bookmark, never a record of its own. Highlighting an ayah that isn't
    // bookmarked bookmarks it first (that is the whole point: you highlighted it, so you saved it), and
    // the bookmark then renders in the highlight's color instead of the accent. Clearing the highlight
    // deliberately KEEPS the bookmark - the user asked for a color, not for the ayah to be forgotten.

    func bookmarkHighlight(surah: Int, ayah: Int) -> AyahHighlightColor? {
        bookmarkedAyah(surah: surah, ayah: ayah)?.highlight
    }

    func isAyahHighlighted(surah: Int, ayah: Int) -> Bool {
        bookmarkHighlight(surah: surah, ayah: ayah) != nil
    }

    /// Sets (or with `nil`, clears) the highlight. Creating the bookmark when one is missing is the
    /// bookmark-on-highlight rule; clearing on an ayah that isn't bookmarked is a no-op rather than an
    /// empty bookmark.
    func setBookmarkHighlight(surah: Int, ayah: Int, color: AyahHighlightColor?) {
        withAnimation {
            let indexes = storedBookmarkIndexes(surah: surah, ayah: ayah)
            if !indexes.isEmpty {
                var bookmarks = storedBookmarks
                for index in indexes { bookmarks[index].highlight = color }
                storedBookmarks = bookmarks
            } else if let color {
                storedBookmarks.append(BookmarkedAyah(surah: surah, ayah: ayah, highlightRaw: color.rawValue, createdAt: Date(),
                                                      qiraah: numberingTag))
            }
        }
    }

    /// The one-tap path: highlight in the last color used (or the default), or lift the highlight if the
    /// ayah already wears that same color. A different color replaces the existing one.
    func toggleBookmarkHighlight(surah: Int, ayah: Int, color: AyahHighlightColor) {
        if bookmarkHighlight(surah: surah, ayah: ayah) == color {
            setBookmarkHighlight(surah: surah, ayah: ayah, color: nil)
        } else {
            setBookmarkHighlight(surah: surah, ayah: ayah, color: color)
        }
    }

    func removeBookmarkNote(surah: Int, ayah: Int) {
        guard isBookmarked(surah: surah, ayah: ayah) else { return }
        setBookmarkNote(surah: surah, ayah: ayah, note: nil)
    }

    func isTajweedCategoryVisible(_ category: TajweedLegendCategory) -> Bool {
        switch category {
        case .tafkhim: return showTajweedTafkhim
        case .qalqalah: return showTajweedQalqalah
        case .lamShamsiyah: return showTajweedLamShamsiyah
        case .droppedLetter: return showTajweedDroppedLetter
        case .idghamGhunnah: return showTajweedIdghamBiGhunnahHeavy
        case .generalGhunnah: return showTajweedGeneralGhunnah
        case .ikhfaaLight: return showTajweedIdghamBiGhunnahLight
        case .ikhfaaHeavy: return showTajweedIkhfaa
        case .iqlaab: return showTajweedIqlab
        case .idghamBilaGhunnah: return showTajweedIdghamBilaGhunnah
        case .hamzatWaslSilent: return showTajweedHamzatWaslSilent
        case .maddNatural: return showTajweedMaddNatural2
        case .maddNaturalMiniature: return showTajweedMaddNaturalMiniature
        case .maddSukoon: return showTajweedMaddAaridLisSukoon
        case .maddNecessary: return showTajweedMaddNecessary6
        case .maddSeparated: return showTajweedMaddSeparated
        case .maddConnected: return showTajweedMaddConnected
        }
    }

    func setTajweedCategory(_ category: TajweedLegendCategory, visible: Bool) {
        switch category {
        case .tafkhim: showTajweedTafkhim = visible
        case .qalqalah: showTajweedQalqalah = visible
        case .lamShamsiyah: showTajweedLamShamsiyah = visible
        case .droppedLetter: showTajweedDroppedLetter = visible
        case .idghamGhunnah: showTajweedIdghamBiGhunnahHeavy = visible
        case .generalGhunnah: showTajweedGeneralGhunnah = visible
        case .ikhfaaLight: showTajweedIdghamBiGhunnahLight = visible
        case .ikhfaaHeavy: showTajweedIkhfaa = visible
        case .iqlaab: showTajweedIqlab = visible
        case .idghamBilaGhunnah: showTajweedIdghamBilaGhunnah = visible
        case .hamzatWaslSilent: showTajweedHamzatWaslSilent = visible
        case .maddNatural: showTajweedMaddNatural2 = visible
        case .maddNaturalMiniature: showTajweedMaddNaturalMiniature = visible
        case .maddSukoon: showTajweedMaddAaridLisSukoon = visible
        case .maddNecessary: showTajweedMaddNecessary6 = visible
        case .maddSeparated: showTajweedMaddSeparated = visible
        case .maddConnected: showTajweedMaddConnected = visible
        }
    }

    func addQuranSearchHistory(_ query: String) {
        UsageLog.count(.searches)
        quranSearchHistory = Self.searchHistory(quranSearchHistory, adding: query)
    }

    /// Recent searches keep what was SEARCHED, not what was typed on the way there: "mer", "merc"
    /// and "mercy" are one search, so a new entry retires every older one it finishes the last word
    /// of (an older, longer one it is a prefix of stays, because that was a search of its own).
    static func searchHistory(_ history: [String], adding query: String) -> [String] {
        let added = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !added.isEmpty else { return history }
        let folded = added.lowercased()
        var kept = history.filter { entry in
            let old = entry.lowercased()
            guard old != folded else { return false }
            // Only a HALF-TYPED older entry goes ("merc" once "mercy" is searched). "mercy" stays when
            // "mercy of Allah" is searched: the new text continues after a finished word, so the
            // older one was a search in its own right.
            guard folded.hasPrefix(old) else { return true }
            return folded[folded.index(folded.startIndex, offsetBy: old.count)].isWhitespace
        }
        kept.insert(added, at: 0)
        return Array(kept.prefix(10))
    }

    func removeQuranSearchHistory(_ query: String) {
        quranSearchHistory.removeAll { $0.caseInsensitiveCompare(query) == .orderedSame }
    }

    // MARK: - Quran favorites

    func toggleReciterFavorite(reciterID: String) {
        let trimmed = reciterID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        withAnimation {
            if isReciterFavorite(reciterID: trimmed) {
                favoriteReciterIDs.removeAll(where: { $0 == trimmed })
            } else {
                favoriteReciterIDs.append(trimmed)
            }
        }
    }

    func isReciterFavorite(reciterID: String) -> Bool {
        let trimmed = reciterID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        return favoriteReciterIDs.contains(trimmed)
    }
}

// MARK: - Quran logic moved out of Settings.swift
//
// Behavior that operates on Quran data lives here so Settings.swift holds (mostly) just the stored
// settings. Only the @Setting/@Published *storage* must stay in the main class - Swift forbids stored
// property wrappers in extensions - but methods and `static` caches are free to live here.
extension Settings {

    // MARK: Saved sajdah / muqatta'at ayahs

    func toggleSavedSajdah(surah: Int, ayah: Int) {
        let key = "\(surah)-\(ayah)"
        var s = savedSajdahAyahIDs
        if s.contains(key) { s.remove(key) } else { s.insert(key) }
        savedSajdahAyahIDs = s
    }

    func toggleSavedBrokenLetter(surah: Int, ayah: Int) {
        let key = "\(surah)-\(ayah)"
        var s = savedBrokenLetterAyahIDs
        if s.contains(key) { s.remove(key) } else { s.insert(key) }
        savedBrokenLetterAyahIDs = s
    }

    // MARK: Ayah of the Day

    // `dayKey(_:)` is in Settings.swift: the daily boundary and the activity log key on it in every app.

    /// True when the user tapped "Hide for Today" on the Ayah of the Day card for the current day.
    var isAyahOfTheDayHiddenToday: Bool {
        ayahOfTheDayHiddenDate == dailyDayKey()
    }

    /// The same, for the Hadith of the Day tile on the Hadith tab.
    var isHadithOfTheDayHiddenToday: Bool {
        hadithOfTheDayHiddenDate == dailyDayKey()
    }

    /// Words that keep an ayah/hadith out of the daily rotations - not because anything is wrong with
    /// them, just to keep the daily cards gentle/uplifting. ONE canonical list, shared with the Hadith
    /// of the Day filter. Explicit word FORMS matched as whole tokens, never substrings: "hit" as a
    /// substring would block every "white", "war" every "warner".
    static let dailyCardBlockedWords: Set<String> = [
        "kill", "killed", "killing", "kills", "killer",
        "fight", "fights", "fighting", "fought",
        "violence", "violent", "violently",
        "murder", "murdered", "murderer", "murders",
        "slay", "slays", "slain", "slaying", "slew",
        "slaughter", "slaughtered", "slaughtering",
        "battle", "battles", "war", "wars", "warfare",
        "slave", "slaves", "slavery", "enslave", "enslaved", "slavegirl", "slavegirls",
        "captive", "captives",
        "hit", "hits", "hitting",
        "beat", "beats", "beaten", "beating",
        "strike", "strikes", "struck", "striking",
        "smite", "smote", "smitten",
        "whip", "whips", "whipped", "lash", "lashes", "lashed",
        "stoned", "stoning", "flog", "flogged", "flogging",
        "wounded", "bloodshed",
    ]

    /// Whole-word check against `dailyCardBlockedWords` - tokens, not substrings.
    ///
    /// The exact rule is the split below, but most texts never reach it: `mayContainDailyBlockedWord`
    /// clears them from their bytes first. The split lower-cases the text and walks its graphemes,
    /// and reading both translations of every ayah that way, on the main actor when the day's ayah is
    /// picked, cost an Apple Watch Series 5 more than the 2 s of CPU watchOS allows a background
    /// launch: the watchdog killed the app there in 4.6.2 and 4.6.4 (the precomputed flags ship with
    /// the phone app alone, so the watch reads the texts).
    static func containsDailyBlockedWord(_ text: String) -> Bool {
        guard mayContainDailyBlockedWord(text) else { return false }
        return text.lowercased()
            .split(whereSeparator: { !$0.isLetter })
            .contains { dailyCardBlockedWords.contains(String($0)) }
    }

    /// The blocked words as `mayContainDailyBlockedWord` spells a run: five bits a letter (a = 1 ...
    /// z = 26), so a word of up to `dailyCardBlockedMaxLetters` letters is one UInt64. Nil when a word
    /// is anything else (a hyphen, an apostrophe, a 13th letter): the scan then clears nothing and every
    /// text goes to the split. `testDailyBlockedWordsFitTheByteScan` keeps the list scannable.
    static let dailyCardBlockedKeys: Set<UInt64>? = {
        var keys = Set<UInt64>()
        for word in dailyCardBlockedWords {
            let bytes = Array(word.utf8)
            guard !bytes.isEmpty, bytes.count <= dailyCardBlockedMaxLetters,
                  bytes.allSatisfy({ $0 >= 0x61 && $0 <= 0x7A }) else { return nil }
            keys.insert(bytes.reduce(UInt64(0)) { $0 << 5 | UInt64($1 - 0x60) })
        }
        return keys
    }()

    /// 12 letters fill 60 of a key's 64 bits.
    static let dailyCardBlockedMaxLetters = 12

    /// Whether `text` might hold a blocked word, from its UTF-8 bytes alone: some run of ASCII letters,
    /// either case, spells one. False means the split cannot find one either. Every blocked word is
    /// lower-case ASCII, so a match is a token of single ASCII letters. Of every scalar outside ASCII
    /// (checked over all of Unicode, 2026-10-13), two lower-case into an ASCII letter: U+0130, whose
    /// "i" keeps a combining dot and so never matches, and the KELVIN SIGN U+212A, which sends the
    /// text to the split. And 27 prepended signs such as U+06DD join the letter after them into their
    /// own grapheme, one letter each, so a run right after a non-ASCII byte is also tried without its
    /// first letter. A false alarm costs only the split.
    static func mayContainDailyBlockedWord(_ text: String) -> Bool {
        guard let keys = dailyCardBlockedKeys else { return true }
        var key: UInt64 = 0
        var letters = 0
        var afterNonASCII = false
        var previous1: UInt8 = 0
        var previous2: UInt8 = 0
        for byte in text.utf8 {
            let lower = byte | 0x20
            if lower >= 0x61 && lower <= 0x7A {
                key = key << 5 | UInt64(lower - 0x60)
                letters += 1
            } else {
                if letters > 0 {
                    if runIsBlocked(key: key, letters: letters, afterNonASCII: afterNonASCII, in: keys) { return true }
                    key = 0
                    letters = 0
                }
                afterNonASCII = byte >= 0x80
                if byte == 0xAA && previous1 == 0x84 && previous2 == 0xE2 { return true }   // U+212A
            }
            previous2 = previous1
            previous1 = byte
        }
        return letters > 0 && runIsBlocked(key: key, letters: letters, afterNonASCII: afterNonASCII, in: keys)
    }

    /// One run of `letters` letters (the last 12 in `key`); after a non-ASCII byte its first letter may
    /// belong to the grapheme before it, so the run without that letter is tried too.
    private static func runIsBlocked(key: UInt64, letters: Int, afterNonASCII: Bool, in keys: Set<UInt64>) -> Bool {
        if letters <= dailyCardBlockedMaxLetters, keys.contains(key) { return true }
        guard afterNonASCII, letters >= 2, letters - 1 <= dailyCardBlockedMaxLetters else { return false }
        return keys.contains(key & ((1 << UInt64(5 * (letters - 1))) - 1))
    }

    private static func isAyahGentle(_ ayah: Ayah) -> Bool {
        // Each translation is scanned in place; only an ayah the scan flags pays for the joined text and
        // the split (the bytes of the joined text are both texts' runs, the space between them a break).
        guard mayContainDailyBlockedWord(ayah.textEnglishSaheeh) || mayContainDailyBlockedWord(ayah.textEnglishMustafa) else {
            return true
        }
        let combined = [ayah.textEnglishSaheeh, ayah.textEnglishMustafa]
            .joined(separator: " ")
        return !containsDailyBlockedWord(combined)
    }

    /// Keeps the daily card to roughly two lines by skipping long ayahs. Caps are approximate - tuned so
    /// both the Arabic and the English translation fit a compact card without overflowing.
    private static func isAyahShort(_ ayah: Ayah) -> Bool {
        ayah.textHafs.count <= 120 && ayah.textEnglishSaheeh.count <= 150
    }

    private static var gentleAyahRefsCache: [(surahID: Int, ayahID: Int)]? = nil

    /// The two daily-card decisions for one ayah as the search pack's flag bits (`VerseSearchPack.Flag`),
    /// for the export and the Caches write; `gentleAyahRefs` reads them back.
    static func dailyCardFlags(for ayah: Ayah) -> UInt16 {
        (isAyahGentle(ayah) ? VerseSearchPack.Flag.gentle : 0) | (isAyahShort(ayah) ? VerseSearchPack.Flag.short : 0)
    }

    /// All (surahID, ayahID) pairs eligible for Ayah of the Day, filtered to gentle ayahs. Built once.
    ///
    /// The decision for each ayah comes out of the shipped search pack when that pack was stamped with
    /// this build's blocked-word list (Phase 10.15): lower-casing and word-splitting both translations
    /// of 6,236 ayahs ran on the MAIN thread inside the Quran tab's first body, 200 ms of the launch.
    /// An ayah the pack has no record for (one only another riwayah numbers) is still read live, so
    /// the list is the one the texts give in every case. The Watch has no pack and reads every ayah
    /// live, inside the 2 s of CPU a background launch gets: see `containsDailyBlockedWord`.
    private static func gentleAyahRefs(_ data: QuranData) -> [(surahID: Int, ayahID: Int)] {
        if let cached = gentleAyahRefsCache { return cached }
        let pack = VerseSearchPack.dailyFlagsPack()
        let both = VerseSearchPack.Flag.gentle | VerseSearchPack.Flag.short
        var refs: [(surahID: Int, ayahID: Int)] = []
        for surah in data.quran {
            for ayah in surah.ayahs {
                // A row only another riwayah numbers has no Hafs text and no translation: empty, it
                // passed both tests ("short", no blocked word) and could be the day's ayah, a blank
                // card. Leaving it out also keeps the pool the same size whether or not the riwayah
                // overlay is loaded, which is what makes the day's pick the same everywhere.
                guard !ayah.textHafs.isEmpty else { continue }
                let eligible: Bool
                if let pack, let index = pack.recordIndex(surah: surah.id, ayah: ayah.id) {
                    eligible = pack.record(at: index).flags & both == both
                } else {
                    // Short first: the long ayahs, most of the text, drop out before the word scan.
                    eligible = isAyahShort(ayah) && isAyahGentle(ayah)
                }
                if eligible { refs.append((surah.id, ayah.id)) }
            }
        }
        guard !refs.isEmpty else { return [] }   // don't cache before Quran data is loaded
        gentleAyahRefsCache = refs
        return refs
    }

    /// Deterministic (surahID, ayahID) for the Ayah of the Day on the given day. Same input day always
    /// yields the same ayah, so the in-app card and the widget agree. Picks from the gentle-ayah pool
    /// using a day-seeded multiplicative hash - unless the user shuffled today, in which case the
    /// stored override wins for that day only.
    func ayahOfTheDayReference(for date: Date = Date(), data: QuranData = .shared) -> (surahID: Int, ayahID: Int)? {
        if let override = ayahOfTheDayOverrideRef(for: date) { return override }

        let refs = Self.gentleAyahRefs(data)
        guard !refs.isEmpty else { return nil }

        // The daily-rollover day (Fajr by default), shared with every other "of the day" feature.
        let day = UInt64(bitPattern: Int64(dailyDayIndex(for: date)))
        // Knuth multiplicative hash (UInt64 to stay valid on 32-bit Int platforms like older watchOS).
        let index = Int((day &* 2_654_435_761) % UInt64(refs.count))
        return refs[index]
    }

    /// The stored shuffle override, if it belongs to `date`'s day. Any other day's override is stale
    /// and ignored.
    private func ayahOfTheDayOverrideRef(for date: Date) -> (surahID: Int, ayahID: Int)? {
        let parts = ayahOfTheDayOverride.split(separator: "|")
        guard parts.count == 3, String(parts[0]) == dailyDayKey(for: date),
              let surahID = Int(parts[1]), let ayahID = Int(parts[2]) else { return nil }
        return (surahID, ayahID)
    }

    /// Replaces TODAY's Ayah of the Day with a fresh random pick from the same gentle pool - the shuffle
    /// button on the daily card. Everything that reads `ayahOfTheDayReference` (the card, the summary
    /// tile, the history's "Today" row, the widget snapshot) follows automatically.
    func shuffleAyahOfTheDay(data: QuranData = .shared) {
        let refs = Self.gentleAyahRefs(data)
        guard refs.count > 1 else { return }

        let current = ayahOfTheDayReference(data: data)
        var pick = refs.randomElement()
        // A same-as-current pick would make the button feel broken; retry a few times.
        var attempts = 0
        while let p = pick, let c = current, p.surahID == c.surahID, p.ayahID == c.ayahID, attempts < 8 {
            pick = refs.randomElement()
            attempts += 1
        }
        guard let pick else { return }

        ayahOfTheDayOverride = "\(dailyDayKey())|\(pick.surahID)|\(pick.ayahID)"
        refreshQuranWidgets(.ayahOfTheDay)
    }

    // MARK: Quran widgets

    /// Which card changed, so the snapshot rebuild and the timeline reload stay scoped to it. WidgetKit
    /// budgets reloads per placed widget; rebuilding all four cards and reloading all four kinds on
    /// every last-read write charged the listen widgets for a reading session and vice versa.
    enum QuranWidgetRefresh: Equatable {
        case lastRead, lastListenedSurah, lastListenedAyah, ayahOfTheDay
        /// The Chosen Ayah widget's two feeds (2026-09-28): the bookmark list its picker shows (which
        /// also moves its "newest bookmark" default, so this re-renders the chosen cards too), and
        /// the pre-rendered cards of the ayahs the placed widgets asked for.
        case bookmarks, chosenAyahs
        /// Every card and every kind: a stale pool, an accent or styling change.
        case all
        /// Leaving the foreground (the widgets are about to be visible): every card rebuilt, but a
        /// kind reloads only when its card actually changed, and the bookmark mirror and the chosen
        /// cards (a card per bookmark, typeset ayahs with tajweed runs) only when what they are
        /// built from moved. Every backgrounding used to rebuild and reload all of it, and a pull of
        /// Notification Center did too, which drained the per-widget reload budget by evening.
        case backgrounding
    }

    /// The Chosen Ayah widget's kind string (ChosenAyahWidget.swift).
    static let chosenAyahWidgetKind = "ChosenAyahWidget"

    /// What the placed Chosen Ayah widgets are configured with, as WidgetKit last reported it
    /// (`refreshChosenAyahWidgets`). `wantsDefault`: at least one placed copy has no choice yet and
    /// shows the newest bookmark. `known` is false until the first answer, in which case the default
    /// is rendered anyway (one card) so a freshly placed widget gets the reader's styling at once.
    struct ChosenAyahRequest: Hashable {
        let surah: Int
        let ayah: Int
    }
    private static var chosenAyahRequests: [ChosenAyahRequest] = []
    #if os(iOS)
    /// The placed widgets that take turns (Ayahs You Pick, Random Bookmark, Random Ayah, 2026-11-17):
    /// their upcoming picks are pre-rendered like a chosen ayah (`ChosenAyahPlan.schedule`).
    private static var chosenAyahPlans: [ChosenAyahPlan] = []
    #endif
    private static var chosenAyahWantsDefault = false
    private static var chosenAyahRequestsKnown = false
    private static var bookmarkWidgetRefreshWork: DispatchWorkItem?
    /// What the bookmark mirror and the chosen cards were last built from (`widgetCardsSignature`).
    private static var lastWidgetCardsSignature: Int?

    /// Everything the bookmark mirror and the chosen cards depend on: the bookmarks and their
    /// notes, the ayahs the placed widgets asked for, and the reader's text styling.
    private func widgetCardsSignature() -> Int {
        var hasher = Hasher()
        for bookmark in bookmarkedAyahsInMushafOrder {
            hasher.combine(bookmark.surah)
            hasher.combine(bookmark.ayah)
            hasher.combine(bookmark.hasNote ? bookmark.note : nil)
            hasher.combine(bookmark.createdAt)
        }
        hasher.combine(Self.chosenAyahRequests)
        #if os(iOS)
        hasher.combine(Self.chosenAyahPlans)
        #endif
        hasher.combine(Self.chosenAyahWantsDefault)
        hasher.combine(Self.chosenAyahRequestsKnown)
        hasher.combine(fontArabic)
        hasher.combine(cleanArabicText)
        hasher.combine(removeArabicDots)
        hasher.combine(showTajweedColors)
        hasher.combine(showArabicText)
        hasher.combine(displayQiraah)
        hasher.combine(quranTranslationStamp)
        return hasher.finalize()
    }

    /// Rebuilds the App Group payload the Quran widgets read (last read ayah, last listened surah, and a
    /// pool of safe random ayahs) and reloads their timelines. Runs only in the main app - the widget
    /// extension just consumes the snapshot. Cheap to call from lifecycle/save hooks.
    func refreshQuranWidgets(_ reason: QuranWidgetRefresh = .all) {
        guard Self.isAppProcess else { return }
        let data = QuranData.shared
        guard !data.quran.isEmpty else { return }

        // Preserve the existing random pool so this stays cheap when called frequently (e.g. on every
        // surah navigation) - the widget rotates through the pool over time for variety.
        let previous = QuranWidgetStore.load()
        var snapshot = previous ?? QuranWidgetSnapshot()
        var kinds: [String] = []
        let everyCard = reason == .all || reason == .backgrounding
        let cardsSignature = widgetCardsSignature()
        let cardsChanged = cardsSignature != Self.lastWidgetCardsSignature || previous?.bookmarks == nil

        if everyCard || reason == .lastRead {
            snapshot.lastRead = nil
            if lastReadSurah > 0, lastReadAyah > 0,
               let surah = data.quran.first(where: { $0.id == lastReadSurah }),
               let ayah = surah.ayahs.first(where: { $0.id == lastReadAyah }) {
                snapshot.lastRead = quranWidgetAyahCard(surah: surah, ayah: ayah)
            }
            kinds.append("LastReadSurahWidget")
        }

        if everyCard || reason == .lastListenedSurah {
            snapshot.lastListened = nil
            if let listened = lastListenedSurah {
                snapshot.lastListened = QuranWidgetSnapshot.ListenCard(
                    name: listened.displaySurahName,
                    reciter: listened.reciter.displayNameForNowPlaying,
                    current: listened.currentDuration,
                    full: listened.fullDuration
                )
            }
            kinds.append("LastListenedSurahWidget")
        }

        if everyCard || reason == .lastListenedAyah {
            snapshot.lastListenedAyah = nil
            if saveLastListenedAyah,
               let listenedAyah = lastListenedAyah,
               let surah = data.quran.first(where: { $0.id == listenedAyah.surahNumber }),
               // Heard by its Hafs number, drawn as the reader's ayah that carries it (2026-12-25).
               let ayah = data.ayah(surah: listenedAyah.surahNumber,
                                    ayah: QiraahComparison.readerNumber(forHafs: listenedAyah.ayahNumber, surahID: listenedAyah.surahNumber)) {
                snapshot.lastListenedAyah = quranWidgetAyahCard(surah: surah, ayah: ayah)
            }
            kinds.append("LastListenedAyahWidget")
        }

        if everyCard || reason == .ayahOfTheDay {
            snapshot.ayahOfTheDay = nil
            snapshot.ayahOfTheDayDay = nil
            if showAyahOfTheDay,
               let ref = ayahOfTheDayReference(data: data),
               let surah = data.quran.first(where: { $0.id == ref.surahID }),
               let ayah = data.ayah(surah: ref.surahID, ayah: QiraahComparison.readerNumber(forHafs: ref.ayahID, surahID: ref.surahID)) {
                snapshot.ayahOfTheDay = quranWidgetAyahCard(surah: surah, ayah: ayah)
                // Stamp which day this card is for, so the widget stops showing it once the day rolls over
                // and falls back to its own daily rotation instead of a days-old "Ayah of the Day".
                snapshot.ayahOfTheDayDay = dailyDayIndex()
            }
            // The week after it too, typeset once a day (and again when the reader's styling changes).
            let tomorrow = dailyDayIndex() + 1
            if !showAyahOfTheDay {
                snapshot.upcomingAyahsOfTheDay = nil
            } else if cardsChanged || reason == .all || snapshot.upcomingAyahsOfTheDay?.first?.day != tomorrow {
                snapshot.upcomingAyahsOfTheDay = upcomingAyahOfTheDayCards(from: data)
            }
            kinds.append("RandomAyahWidget")
        }

        // Rebuild the pool when it's empty or built by an older app version (cards missing the font tag,
        // or the ayah a tap opens, added 2026-09-28), so the ayah-of-the-day widget can fall back to it. And when
        // the reader took another font: the cards carry theirs.
        if Self.randomPoolIsStale(snapshot.randomPool) || snapshot.randomPool.contains(where: { $0.fontName != fontArabic }) {
            snapshot.randomPool = buildQuranWidgetRandomPool(from: data)
            if !kinds.contains("RandomAyahWidget") { kinds.append("RandomAyahWidget") }
        }

        // The Chosen Ayah widget (iOS 17): its picker lists the bookmarks, and the widget draws
        // whichever ayah each placed copy asked for, pre-rendered HERE with the reader's own font,
        // tajweed colors and clean-text setting so it matches the reader. The bookmark list carries
        // no Arabic (a picker row needs a name and a note, not a typeset ayah), so mirroring even
        // hundreds of bookmarks is a few string copies; the rendered cards are only the handful of
        // ayahs actually on a widget.
        let rebuildsCards = reason == .all || (reason == .backgrounding && cardsChanged)
        if rebuildsCards || reason == .bookmarks {
            snapshot.bookmarks = quranWidgetBookmarkCards(from: data)
        }
        // The Random Ayah feed's pool: the Ayah of the Day's own (short, gentle), as refs.
        if snapshot.randomRefs == nil || reason == .all {
            let refs = Self.gentleAyahRefs(data).map { $0.surahID * 1000 + $0.ayahID }
            if !refs.isEmpty { snapshot.randomRefs = refs }
        }
        #if os(iOS)
        if rebuildsCards || reason == .bookmarks || reason == .chosenAyahs {
            // Only which ayahs are wanted moved (the placed widgets, the clock, a bookmark): the
            // cards already rendered are still in the reader's styling, since a styling change comes
            // through `.all` or a backgrounding rebuild, so they are kept rather than re-typeset.
            snapshot.chosenAyahs = quranWidgetChosenCards(from: data, snapshot: snapshot,
                                                          previous: snapshot.chosenAyahs,
                                                          reusePrevious: reason == .chosenAyahs || reason == .bookmarks)
            kinds.append(Self.chosenAyahWidgetKind)
            Self.lastWidgetCardsSignature = cardsSignature
        }
        #endif
        snapshot.arabicFontName = fontArabic

        snapshot.fajrByDay = fajrTable()
        if reason != .all, let previous {
            // Only the kinds whose card changed since the last write: an unchanged widget needs no
            // reload (and every reload counts against its budget). For every reason but `.all`, not only a
            // leave of the app: a loaded recitation saves its place at each of the four steps of leaving and
            // coming back, and each asked the Last Listened widget to reload over the same card (2026-12-26).
            let fontOrDayMoved = previous.arabicFontName != snapshot.arabicFontName || previous.fajrByDay != snapshot.fajrByDay
            kinds.removeAll { kind in
                guard !fontOrDayMoved else { return false }
                switch kind {
                case "LastReadSurahWidget": return previous.lastRead == snapshot.lastRead
                case "LastListenedSurahWidget": return previous.lastListened == snapshot.lastListened
                case "LastListenedAyahWidget": return previous.lastListenedAyah == snapshot.lastListenedAyah
                case "RandomAyahWidget":
                    return previous.ayahOfTheDay == snapshot.ayahOfTheDay && previous.ayahOfTheDayDay == snapshot.ayahOfTheDayDay
                        && previous.upcomingAyahsOfTheDay == snapshot.upcomingAyahsOfTheDay
                        && previous.randomPool == snapshot.randomPool
                default: return false
                }
            }
        }
        // The same cards as the last write: nothing to encode or store again (2026-12-26). Every leave
        // of the app encoded the pool, the week ahead, the chosen cards and every bookmark on the main
        // thread and wrote them to the shared group, changed or not.
        if snapshot != previous { QuranWidgetStore.save(snapshot) }
        // Only the kinds whose card changed (and only the placed ones): this runs on every settled
        // surah change, and reloading the Adhan widgets too (reloadAllTimelines) burned their WidgetKit
        // refresh budget on reading sessions.
        Self.reloadWidgetKinds(kinds)
    }

    /// The launch-time write. The snapshot is rebuilt only when the widgets could be showing something
    /// wrong: none exists yet, the pool predates the font tag, or the Ayah of the Day card is from an
    /// earlier day. Every launch used to decode, rebuild, re-encode and reload all four kinds even when
    /// nothing had changed since the last backgrounding flush.
    func refreshQuranWidgetsIfStale() {
        guard Self.isAppProcess else { return }
        guard let snapshot = QuranWidgetStore.load() else {
            refreshQuranWidgets(.all)
            return
        }
        if Self.randomPoolIsStale(snapshot.randomPool) || snapshot.bookmarks == nil || snapshot.randomRefs == nil {
            refreshQuranWidgets(.all)
        } else if showAyahOfTheDay, snapshot.ayahOfTheDayDay != dailyDayIndex() {
            refreshQuranWidgets(.ayahOfTheDay)
        }
    }

    /// A pool built by an older version: cards without the font tag, or (before 2026-09-28) without
    /// the ayah a tap opens, whose fallback card then had no deep link.
    private static func randomPoolIsStale(_ pool: [QuranWidgetSnapshot.AyahCard]) -> Bool {
        pool.isEmpty || pool.contains(where: { $0.fontName == nil || $0.surah == nil || $0.ayah == nil })
    }

    /// The Chosen Ayah widget's picker feed: every bookmark in mushaf order with its note and a
    /// translation snippet. See `QuranWidgetSnapshot.BookmarkCard`. A note is clipped for the picker
    /// row: notes are unlimited, and the widget decodes the whole snapshot on every timeline and on
    /// every keystroke in Edit Widget.
    private func quranWidgetBookmarkCards(from data: QuranData) -> [QuranWidgetSnapshot.BookmarkCard] {
        bookmarkedAyahsInMushafOrder.compactMap { bookmark in
            guard let surah = data.surah(bookmark.surah),
                  let ayah = surah.ayahs.first(where: { $0.id == bookmark.ayah }) else { return nil }
            return QuranWidgetSnapshot.BookmarkCard(
                surah: bookmark.surah,
                ayah: bookmark.ayah,
                note: bookmark.hasNote ? bookmark.note.map { Self.quranWidgetSnippet($0, maxLength: 150) } : nil,
                english: Self.quranWidgetSnippet(widgetMeaning(surah: surah, ayah: ayah) { $0.textEnglishSaheeh }),
                createdAt: bookmark.createdAt
            )
        }
    }

    #if os(iOS)
    /// The cards of the ayahs the placed Chosen Ayah widgets show: every explicit choice WidgetKit
    /// reported, plus the newest bookmark whenever a copy has no choice (or nothing has been reported
    /// yet), plus the upcoming picks of the widgets that take turns. Capped: a card is a typeset ayah
    /// with its tajweed runs.
    private func quranWidgetChosenCards(from data: QuranData, snapshot: QuranWidgetSnapshot,
                                        previous: [QuranWidgetSnapshot.ChosenCard]?,
                                        reusePrevious: Bool) -> [QuranWidgetSnapshot.ChosenCard] {
        var requests = Self.chosenAyahRequests
        // Until WidgetKit has said which ayahs are placed (it answers a beat after launch, and not
        // at all when the query fails), the ayahs already carded are the best answer there is: a
        // write in that window used to keep only the default, and every chosen widget dropped to
        // the pack's plain text.
        if !Self.chosenAyahRequestsKnown {
            requests += (previous ?? []).map { ChosenAyahRequest(surah: $0.surah, ayah: $0.ayah) }
        }
        if Self.chosenAyahWantsDefault || !Self.chosenAyahRequestsKnown {
            let fallback = ChosenAyahDefault.resolve(bookmarks: snapshot.bookmarks)
            requests.append(ChosenAyahRequest(surah: fallback.surah, ayah: fallback.ayah))
        }
        var seen = Set<ChosenAyahRequest>()
        // No home screen holds more than a dozen single ayahs.
        var ordered = Array(requests.filter { seen.insert($0).inserted }.prefix(12))
        // The rotating widgets' next picks, the soonest first across all of them, so the cap cuts
        // the far end of every widget's run rather than all of one widget's.
        let now = Date()
        let runs = Self.chosenAyahPlans.map { plan in
            plan.schedule(from: now, count: plan.step.prerenderLength, snapshot: snapshot).map(\.ref)
        }
        let longest = runs.map(\.count).max() ?? 0
        for position in 0..<longest {
            for run in runs where position < run.count {
                let request = ChosenAyahRequest(surah: run[position].surah, ayah: run[position].ayah)
                if seen.insert(request).inserted { ordered.append(request) }
            }
        }
        let reusable: [ChosenAyahRequest: QuranWidgetSnapshot.AyahCard] = reusePrevious
            ? Dictionary((previous ?? []).map { (ChosenAyahRequest(surah: $0.surah, ayah: $0.ayah), $0.card) },
                         uniquingKeysWith: { first, _ in first })
            : [:]
        let bookmarked = Set((snapshot.bookmarks ?? []).map { ChosenAyahRequest(surah: $0.surah, ayah: $0.ayah) })
        return ordered.prefix(Self.chosenAyahCardLimit).compactMap { request in
            if let card = reusable[request] {
                return QuranWidgetSnapshot.ChosenCard(surah: request.surah, ayah: request.ayah, card: card)
            }
            // A bookmark is in the reader's own numbers. Everything else the widget can ask for counts as Hafs
            // does, like the widget's own text: Ayat al-Kursi as the default, the starter picks, a typed
            // reference, the random feed. Under Warsh "Ayat al-Kursi" drew 2:255 of Warsh, the ayah after it,
            // and a tap opened that one (2026-12-25).
            let number = bookmarked.contains(request)
                ? request.ayah : QiraahComparison.readerNumber(forHafs: request.ayah, surahID: request.surah)
            guard let surah = data.surah(request.surah),
                  let ayah = surah.ayahs.first(where: { $0.id == number }) else { return nil }
            return QuranWidgetSnapshot.ChosenCard(surah: request.surah, ayah: request.ayah,
                                                  card: quranWidgetAyahCard(surah: surah, ayah: ayah))
        }
    }

    /// The most cards the snapshot carries: a dozen chosen ayahs and two rotating widgets' runs. The
    /// widget decodes the whole snapshot on every timeline, so this stays a few dozen KB.
    private static let chosenAyahCardLimit = 60
    #endif

    private static func quranWidgetSnippet(_ text: String, maxLength: Int = 90) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > maxLength else { return trimmed }
        return String(trimmed.prefix(maxLength)).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }

    /// Asks WidgetKit which ayahs the placed Chosen Ayah widgets are configured with, and re-renders
    /// their cards when the set changed since the last answer, when a placed copy has no card yet,
    /// or when none were ever rendered. Called on every foregrounding (`AppLifecycle`): a widget
    /// configured while the app was closed shows the pack's plain text until this runs, then the
    /// reader's styling. WidgetKit answers off the main queue; the snapshot write hops back.
    func refreshChosenAyahWidgets() {
        guard Self.isAppProcess else { return }
        #if os(iOS)
        guard #available(iOS 17.0, *) else { return }
        WidgetCenter.shared.getCurrentConfigurations { [weak self] result in
            guard let self, case .success(let infos) = result else { return }
            var requests: [ChosenAyahRequest] = []
            var plans: [ChosenAyahPlan] = []
            var wantsDefault = false
            for info in infos where info.kind == Self.chosenAyahWidgetKind {
                guard let intent = info.widgetConfigurationIntent(of: ChosenAyahConfigurationIntent.self) else {
                    wantsDefault = true
                    continue
                }
                let plan = intent.plan
                if plan.rotates {
                    if !plans.contains(plan) { plans.append(plan) }
                } else if let chosen = plan.chosen {
                    requests.append(ChosenAyahRequest(surah: chosen.surah, ayah: chosen.ayah))
                } else {
                    wantsDefault = true
                }
            }
            DispatchQueue.main.async {
                let changed = !Self.chosenAyahRequestsKnown
                    || requests != Self.chosenAyahRequests
                    || plans != Self.chosenAyahPlans
                    || wantsDefault != Self.chosenAyahWantsDefault
                Self.chosenAyahRequests = requests
                Self.chosenAyahPlans = plans
                Self.chosenAyahWantsDefault = wantsDefault
                Self.chosenAyahRequestsKnown = true
                let snapshot = QuranWidgetStore.load()
                // A rotating widget is short of cards once the first half of its pre-rendered run
                // is not all there: the clock has moved on since the last write. Half, so a launch
                // every few minutes does not re-render (and reload the widget) on every slot.
                let now = Date()
                let upcoming = plans.flatMap { plan in
                    plan.schedule(from: now, count: max(1, plan.step.prerenderLength / 2), snapshot: snapshot).map(\.ref)
                }
                let missing = snapshot?.chosenAyahs == nil
                    || requests.contains { snapshot?.chosenCard(surah: $0.surah, ayah: $0.ayah) == nil }
                    || upcoming.contains { snapshot?.chosenCard(surah: $0.surah, ayah: $0.ayah) == nil }
                if changed || missing {
                    self.refreshQuranWidgets(.chosenAyahs)
                }
            }
        }
        #endif
    }

    /// A bookmark changed: the widget's picker list (and its newest-bookmark default) follow, a beat
    /// later so a burst of edits (a bulk unbookmark, a note typed and saved) writes the snapshot once.
    func scheduleBookmarkWidgetRefresh() {
        guard Self.isAppProcess else { return }
        Self.bookmarkWidgetRefreshWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            Self.bookmarkWidgetRefreshWork = nil
            self?.refreshQuranWidgets(.bookmarks)
        }
        Self.bookmarkWidgetRefreshWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: work)
    }

    /// Builds a widget ayah card with the Arabic rendered per the user's display settings (clean text /
    /// dots) and tagged with the selected Arabic font so the widget can match the in-app look.
    func quranWidgetAyahCard(surah: Surah, ayah: Ayah) -> QuranWidgetSnapshot.AyahCard {
        let arabic = ayah.displayArabicText(surahId: surah.id, clean: cleanArabicText)
        return QuranWidgetSnapshot.AyahCard(
            arabic: arabic,
            reference: String(localized: "Surah \(surah.id):\(ayah.id) • \(surah.displayName)"),
            // The widget has room for one meaning: the language the reader chose, else Saheeh International, and
            // none for an Arabic reader who reads the Arabic alone.
            english: widgetMeaning(surah: surah, ayah: ayah) { ayah in
                AppLanguage.isArabic && !showEnglishSaheeh && !showEnglishMustafa ? "" : ayah.textEnglishSaheeh
            },
            fontName: fontArabic,
            colorRuns: quranWidgetTajweedRuns(surah: surah, ayah: ayah, displayText: arabic),
            surah: surah.id,
            ayah: ayah.id
        )
    }

    /// The meaning a widget prints under an ayah: of the Hafs ayah, or ayahs, its words are. By the ayah's own
    /// number, Warsh's Ayat al-Kursi stood over the translation of the ayah before it.
    private func widgetMeaning(surah: Surah, ayah: Ayah, english: (Ayah) -> String) -> String {
        QuranData.latinAyahs(for: ayah, in: surah, displayQiraah: displayQiraahForArabic, quranData: .shared)
            .map { otherMeaning(surah: surah.id, ayah: $0.id)?.text ?? english($0) }
            .joined(separator: " ")
    }

    /// Extracts tajweed color spans (UTF-16 offsets + RGB) over `displayText` so the widget can re-apply
    /// them without running the tajweed engine. Returns nil when tajweed is off. iOS-only (uses UIKit).
    private func quranWidgetTajweedRuns(surah: Surah, ayah: Ayah, displayText: String) -> [QuranWidgetSnapshot.ColorRun]? {
        #if os(iOS)
        guard showTajweedColors, showArabicText, isHafsDisplay else { return nil }
        let raw = ayah.rawArabicText(surahId: surah.id)
        guard let attributed = TajweedStore.shared.attributedText(
            surah: surah.id,
            ayah: ayah.id,
            text: raw,
            displayText: displayText,
            cleanDisplayText: cleanArabicText
        ) else { return nil }

        let ns = NSAttributedString(attributed)
        // Resolve the adaptive base label color so it can be skipped - only the tajweed hues are stored;
        // the widget keeps un-colored text in its own primary color.
        let label = UIColor.label.resolvedColor(with: .current)
        var lr: CGFloat = 0, lg: CGFloat = 0, lb: CGFloat = 0, la: CGFloat = 0
        label.getRed(&lr, green: &lg, blue: &lb, alpha: &la)

        var runs: [QuranWidgetSnapshot.ColorRun] = []
        ns.enumerateAttribute(.foregroundColor, in: NSRange(location: 0, length: ns.length)) { value, range, _ in
            guard let color = value as? UIColor else { return }
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            guard color.getRed(&r, green: &g, blue: &b, alpha: &a) else { return }
            if abs(r - lr) < 0.03, abs(g - lg) < 0.03, abs(b - lb) < 0.03 { return }
            runs.append(QuranWidgetSnapshot.ColorRun(start: range.location, length: range.length, r: Double(r), g: Double(g), b: Double(b)))
        }
        return runs.isEmpty ? nil : runs
        #else
        return nil
        #endif
    }

    private func upcomingAyahOfTheDayCards(from data: QuranData, days: Int = 7) -> [QuranWidgetSnapshot.DayCard] {
        let now = Date()
        return (1...days).compactMap { ahead in
            guard let date = Calendar.current.date(byAdding: .day, value: ahead, to: now),
                  let ref = ayahOfTheDayReference(for: date, data: data),
                  let surah = data.surah(ref.surahID),
                  let ayah = data.ayah(surah: ref.surahID, ayah: QiraahComparison.readerNumber(forHafs: ref.ayahID, surahID: ref.surahID))
            else { return nil }
            return QuranWidgetSnapshot.DayCard(day: dailyDayIndex(for: date), card: quranWidgetAyahCard(surah: surah, ayah: ayah))
        }
    }

    private func buildQuranWidgetRandomPool(from data: QuranData, count: Int = 20) -> [QuranWidgetSnapshot.AyahCard] {
        var cards: [QuranWidgetSnapshot.AyahCard] = []
        var attempts = 0
        while cards.count < count, attempts < count * 8 {
            attempts += 1
            // Same gentle + short filter as the in-app Ayah of the Day pool, so the widget's fallback matches.
            // The filter reads a row's Hafs words; the card draws the reader's ayah that carries them, which
            // another riwayah may number differently (2026-12-25).
            guard let surah = data.quran.randomElement(),
                  let hafs = surah.ayahs.filter({ !$0.textHafs.isEmpty && Self.isAyahShort($0) && Self.isAyahGentle($0) }).randomElement(),
                  let ayah = data.ayah(surah: surah.id, ayah: QiraahComparison.readerNumber(forHafs: hafs.id, surahID: surah.id))
            else { continue }
            cards.append(quranWidgetAyahCard(surah: surah, ayah: ayah))
        }
        return cards
    }
}
