import SwiftUI

// Search across the Islam tab's ARTICLES: the Pillars & Beliefs pages and the How-to guides.
//
// Three screens search them - the Islam tab root (everything at once, alongside the resources), the
// Pillars & Beliefs index and the How-to Guides index - and all three draw from the two pieces here:
//
//   * `IslamArticleCatalog` is the ONE list of articles: which list section each sits in, its row
//     title, its debug key, and the view type that opens it. The two index screens render their rows
//     from it, so a search result can always say which section an article lives in, and adding an
//     article is one entry (plus its `IslamArticles.destination` case, which the corpus verifier
//     checks).
//   * `IslamArticleSearch` matches a query two ways. TITLE hits are the index rows themselves (the
//     row title, its section name, a few aliases like "wudu" for "Wudhu"). CONTENT hits come from the
//     article prose in `IslamArticles` (the pack the Ask AI chat reads): each hit is one SECTION of
//     one article, shown with the article's title and the section heading it matched in, and
//     opening it lands on that section.
//
// Result rows carry the Quran list's grammar: a context menu and a trailing swipe that clears the
// search and scrolls the index back to the article's own row ("Scroll To Article").

// MARK: - Catalog

/// What a page's own search bar is on, which decides what its results show and in which language.
enum ArticleSearchKind {
    /// An English article (Pillars & Beliefs, the How-To Guides, Proving Islam, the generated pages
    /// and the Miracles articles): IN THIS ARTICLE, then the other articles, in English.
    case article
    /// A page of the app's own, translated or not (a Tajweed Foundations page, a Tajweed Course
    /// lesson, a hadith's explanation): ON THIS PAGE alone, in the reader's language.
    case page
}

enum IslamArticleHome: String, Hashable, CaseIterable {
    case pillars
    case guides
    /// The Proving Islam library (2026-09-29): the cumulative case that Islam is true, adapted from
    /// provingislam.net's "The Complete Case". Its chapters are ordinary catalog articles, so search,
    /// the Ask AI corpus and the in-page search reach them like any other page.
    case proving
    // The six reading libraries opened as Islamic resources on 2026-11-24 (Abu: "Stories of prophets",
    // "Sahaba, Ahlul Bayt, Salaf", "Refuting religions", "Preservation/Compilation of Quran", "Science of
    // Hadiths", "Domino Process proving Islam"). Each is drawn by `IslamLibraryView`; its groups list its
    // own chapters beside the Pillars & Beliefs and Proving Islam articles on the same subject
    // (`IslamArticleCatalog.members`), so the library is whole without a second copy of any page.
    case stories
    case companions
    case religions
    case preservation
    case hadithScience
    /// The Domino Process: Abu's own dawah workshop series (Dawah/Handbook), seven dominoes from
    /// reality to a Creator, to revelation, to Islam.
    case domino

    /// The resource's English title. Data (the Ask AI sources cite it); it is shown beside the English
    /// articles through `AppLanguage.article`, while the Islam tab's own tile translates.
    var title: String {
        switch self {
        case .pillars: return "Pillars & Beliefs"
        case .guides: return "How-To Guides"
        case .proving: return "Proving Islam"
        case .stories: return "Stories of the Prophets"
        case .companions: return "Sahabah, Ahlul Bayt & Salaf"
        case .religions: return "Refuting Religions"
        case .preservation: return "Preservation of the Quran"
        case .hadithScience: return "Science of Hadith"
        case .domino: return "The Domino Process"
        }
    }

    /// The Islam tab resource that shows this home's index, by its `IslamDestination` raw value: the
    /// link its Share button sends (`AppLink.resource`).
    var resourceID: String {
        switch self {
        case .pillars: return "pillarsAndBasics"
        case .guides: return "howToGuides"
        case .proving: return "provingIslam"
        case .stories: return "prophetStories"
        case .companions: return "sahabahAndSalaf"
        case .religions: return "refutingReligions"
        case .preservation: return "quranPreservation"
        case .hadithScience: return "hadithScience"
        case .domino: return "dominoProcess"
        }
    }

    var systemImage: String {
        switch self {
        case .pillars: return "moon.stars"
        case .guides: return "list.bullet.rectangle"
        case .proving: return "checkmark.shield"
        case .stories: return "scroll"
        case .companions: return "person.3"
        case .religions: return "signpost.right"
        case .preservation: return "lock.doc"
        case .hadithScience: return "link"
        case .domino: return "rectangle.split.3x1"
        }
    }

    /// One line of what the home holds: the resource's subtitle, in English (a door to the library sits
    /// on English pages and says it with them).
    var subtitle: String {
        switch self {
        case .pillars: return "The Five Pillars and Six Beliefs"
        case .guides: return "Wudu, Salah, Jumuah, and more"
        case .proving: return "The complete case that Islam is true, one line of evidence at a time"
        case .stories: return "From Ādam to ʿĪsā, told from the Quran and sound hadith"
        case .companions: return "The Companions, the Prophet\u{2019}s household, and the early generations"
        case .religions: return "Other faiths and worldviews, answered fairly"
        case .preservation: return "How the Quran was revealed, memorised, written, and kept"
        case .hadithScience: return "How every narration is checked, graded, and preserved"
        case .domino: return "From reality to a Creator, to revelation, to Islam"
        }
    }

    /// The homes drawn by `IslamLibraryView` (every one but the three with screens of their own).
    var isLibrary: Bool {
        switch self {
        case .pillars, .guides, .proving: return false
        default: return true
        }
    }

    /// The Islam tab's DEBUG launch argument that opens an article on this home's index.
    var debugArticleArgument: String {
        switch self {
        case .pillars: return "-pillarsArticle"
        case .guides: return "-guidesArticle"
        case .proving: return "-provingArticle"
        default: return "-libraryArticle"
        }
    }
}

struct IslamArticleEntry: Identifiable, Hashable {
    /// The article view's type name, e.g. "WudhuView" - the id `IslamArticles` uses too, so a content
    /// hit maps straight back to its index row.
    let id: String
    /// The row title, exactly as the index prints it.
    let title: String
    /// The index section the row sits in ("THE 5 PILLARS OF ISLAM").
    let group: String
    let home: IslamArticleHome
    /// The `-pillarsArticle` / `-guidesArticle` DEBUG launch-argument key. It is also the second half
    /// of the article's shared link (`linkKey`), so a key that has shipped is never renamed.
    let debugKey: String
    /// THE BASICS rows are set larger and in the accent, the way the index has always drawn them.
    var emphasized: Bool = false
    /// Spellings the row title does not carry but a searcher will type ("wudu", "ablution").
    var aliases: [String] = []
    /// The home the article's shared link still names, for a page that moved: the 25 prophets' pages
    /// left Pillars & Beliefs for Stories of the Prophets on 2026-11-25, and "pillars.adam" has shipped.
    var linkHome: IslamArticleHome? = nil

    /// The row id in the index list, the target of "Scroll To Article".
    var listID: String { "article_\(id)" }

    /// What a shared link calls this article (AppLink.swift): "pillars.shahadah", "guides.wudhu".
    /// The home comes first because four keys ("god", "zakah", "hajj", "evil-eye") name a page in
    /// two homes.
    var linkKey: String { "\((linkHome ?? home).rawValue).\(debugKey)" }
}

struct IslamArticleGroup: Identifiable {
    let title: String
    let home: IslamArticleHome
    let entries: [IslamArticleEntry]
    /// How many rows the index shows before a "Show All" row takes over, for a group long enough to
    /// bury the sections under it (the 25 prophets). Nil shows every row.
    var foldedCount: Int? = nil

    var id: String { "\(home.rawValue)/\(title)" }

    /// What the rows are, for a folded group's "Show All 25 Prophets".
    var rowNoun: String {
        title.localizedCaseInsensitiveContains("PROPHETS") ? "Prophets" : "Articles"
    }

    /// The group's icon, drawn on every row in it as an `AccentIconChip` (Abu, 2026-09-19: the index
    /// rows were bare text while every other list in the app leads with a chip, so Pillars and the
    /// How-to Guides read as a different, plainer app). Keyed off the group title, which is the one
    /// thing every row in a section already shares.
    var systemImage: String {
        switch title {
        case "THE BASICS":                      return "questionmark.circle"
        case "THE 5 PILLARS OF ISLAM":          return "building.columns"
        case "THE 6 PILLARS OF ĪMĀN (FAITH)":   return "heart"
        case "THE 3 PILLARS OF TAWḤĪD":         return "hand.point.up"
        case "THE 25 PROPHETS NAMED IN THE QURAN": return "person.wave.2"
        case "THE THREE HOLY MOSQUES":          return "building.2"
        case "QURAN & TAFSĪR":                  return "book.closed"
        case "THE METHOD":                      return "scalemass"
        case "THE MESSENGER":                   return "person.fill.checkmark"
        case "THE BOOK":                        return "book"
        case "WHAT HE COULD NOT HAVE KNOWN":    return "eye"
        case "THE MESSAGE":                     return "text.quote"
        case "THE VERDICT":                     return "checkmark.seal"
        case "THE ISLAMIC CALENDAR":            return "calendar"
        case "HISTORICAL & BIOGRAPHICAL":       return "clock.arrow.circlepath"
        case "SCHOLARS OF AHL AS-SUNNAH":       return "text.book.closed"
        case "SALAFIYYAH: THE WAY OF THE SALAF": return "arrow.triangle.branch"
        case "HOW TO WORSHIP":                  return "hands.sparkles"
        case "PURIFICATION & PRAYER":           return "drop"
        case "MORE PRAYERS":                    return "moon.stars"
        case "PRAYER IN SPECIAL CASES":         return "airplane"
        case "FASTING & CHARITY":               return "sunrise"
        case "ʿĪD":                             return "sparkles"
        case "FAITH & THE HEART":               return "heart.text.square"
        // The six libraries (2026-11-24).
        case "BEFORE THE STORIES":              return "book"
        case "THE FIRST PEOPLE":                return "figure.stand"
        case "IBRĀHĪM AND HIS HOUSE":           return "flame"
        case "PATIENCE AND RETURN":             return "hourglass"
        case "MŪSĀ AND BANĪ ISRĀʾĪL":           return "water.waves"
        case "THE PROPHETS OF ARABIA":          return "sun.dust"
        case "THE KINGS AND PROPHETS OF BANĪ ISRĀʾĪL": return "crown"
        case "THE LAST OF BANĪ ISRĀʾĪL":        return "sunset"   // the last before the Seal (the star and crescent it named is no SF Symbol and drew nothing)
        case "BEYOND THE QURAN":                return "questionmark.folder"
        case "THE SEAL OF THE PROPHETS":        return "seal"
        case "WHO THEY ARE":                    return "person.3"
        case "THE RIGHTLY GUIDED CALIPHS":      return "flag"
        case "PROMISED PARADISE":               return "leaf"
        case "AHLUL BAYT: THE PROPHET'S HOUSEHOLD": return "house"
        case "COMPANIONS OF NOTE":              return "star"
        case "THE SALAF AFTER THEM":            return "arrow.down.forward"
        case "THE PEOPLE OF THE BOOK":          return "book.closed"
        case "THE RELIGIONS OF THE EAST":       return "sunrise"
        case "WITHOUT GOD OR WITHOUT REVELATION": return "questionmark.circle"
        case "NEW PROPHETS AND SECTS":          return "exclamationmark.triangle"
        case "HOW IT CAME DOWN":                return "arrow.down.to.line"
        case "KEPT IN HEARTS AND ON PAGES":     return "heart.text.square"
        case "THE MUṢḤAF ACROSS THE CENTURIES": return "text.book.closed"
        case "THE AḤRUF AND THE QIRĀʾĀT":        return "arrow.left.and.right.text.vertical"
        case "QUESTIONS ANSWERED":              return "questionmark.bubble"
        case "THE FOUNDATIONS":                 return "square.stack.3d.up"
        case "THE CHAIN":                       return "link"
        case "THE TEXT AND ITS FORGERS":        return "exclamationmark.shield"
        case "THE BOOKS AND THEIR GRADES":      return "books.vertical"
        case "ANSWERING THE DOUBTS":            return "bubble.left.and.bubble.right"
        case "PART 1: DOES GOD EXIST?":         return "sparkles"
        case "PART 2: WHICH RELIGION IS TRUE?": return "signpost.right"
        case "PART 3: WHY ISLAM?":              return "moon.stars"
        case "DOING DAʿWAH":                     return "person.wave.2"
        default:                                return "doc.text"
        }
    }
}

/// An article to open on top of its index: what a result on the Islam tab's root asks Pillars & Beliefs
/// or the How-to Guides to push as they appear, so the article stacks on its index (Islam \u{203A} Pillars &
/// Beliefs \u{203A} Shahadah) and Back returns to the index, the way a hadith opened from the Hadith tab's
/// search stacks on its book and chapter. `section` lands the page on that heading.
struct IslamArticleOpenRequest: Hashable {
    let id: String
    var section: String? = nil
    /// The section is one only the full article has (a search hit there): open the page in full.
    var long = false
}

enum IslamArticleCatalog {
    private static func entry(_ id: String, _ title: String, _ group: String, _ home: IslamArticleHome,
                              key: String, emphasized: Bool = false, aliases: [String] = [],
                              linkHome: IslamArticleHome? = nil) -> IslamArticleEntry {
        IslamArticleEntry(id: id, title: title, group: group, home: home, debugKey: key,
                          emphasized: emphasized, aliases: aliases, linkHome: linkHome)
    }

    /// `overview` is the page that introduces a counted set as a whole (THE 5 PILLARS OF ISLAM opens on
    /// "Overview of the 5 Pillars"): it heads the group, in the accent, the way THE BASICS rows are set.
    private static func group(_ title: String, _ home: IslamArticleHome,
                              overview: (id: String, title: String, key: String, aliases: [String])? = nil,
                              _ rows: [(id: String, title: String, key: String, aliases: [String])],
                              emphasized: Bool = false, foldedCount: Int? = nil,
                              linkHome: IslamArticleHome? = nil) -> IslamArticleGroup {
        let head = overview.map {
            entry($0.id, $0.title, title, home, key: $0.key, emphasized: true, aliases: $0.aliases, linkHome: linkHome)
        }
        return IslamArticleGroup(title: title, home: home, entries: (head.map { [$0] } ?? []) + rows.map {
            entry($0.id, $0.title, title, home, key: $0.key, emphasized: emphasized, aliases: $0.aliases,
                  linkHome: linkHome)
        }, foldedCount: foldedCount)
    }

    /// A row of one of the six libraries: a chapter written for it, or an article another home already
    /// has (Pillars & Beliefs, Proving Islam) that the library lists in its reading order too. The
    /// borrowed row keeps its own home and group, so it opens, shares and is cited exactly as before.
    private enum LibraryRow {
        case new(String, String, String, [String])
        case existing(String)
    }

    private static func library(_ title: String, _ home: IslamArticleHome, _ rows: [LibraryRow]) -> IslamArticleGroup {
        IslamArticleGroup(title: title, home: home, entries: rows.compactMap { row in
            switch row {
            case let .new(id, rowTitle, key, aliases):
                return entry(id, rowTitle, title, home, key: key, aliases: aliases)
            case let .existing(id):
                return borrowable[id]
            }
        })
    }

    /// The articles a library may list from the other homes, by id (and the prophets' own pages, which
    /// Stories of the Prophets lists in THE SEAL OF THE PROPHETS as well as in its Prophets view), and the
    /// pages that moved from Pillars & Beliefs into the library that lists them (`movedFromPillars`).
    private static let borrowable: [String: IslamArticleEntry] = Dictionary(
        ((pillarsGroups + guidesGroups + provingGroups + prophetGroups).flatMap(\.entries) + movedFromPillars).map { ($0.id, $0) },
        uniquingKeysWith: { a, _ in a })

    /// Pages that left Pillars & Beliefs on 2026-11-30 for the library that already listed them (Abu: "Now
    /// that we have full Islamic resources for certain things we should remove them from where they
    /// originally were ... so it doesn't get crowded"): all of ANSWERING OTHER PATHS (Refuting Religions)
    /// and HADITH & ITS SCIENCES (Science of Hadith), the Companions, the Ahlul Bayt, the Wives, the
    /// Caliphates and the scholars of the SaHaabah and the Salaf (Sahabah, Ahlul Bayt & Salaf), and the
    /// Compilation of the Quran (Preservation of the Quran). Then the same evening the four qiraat pages, The
    /// 7 AHruf, The 10 Qiraat, Do the Qiraat Contradict? and How the Riwaayaat Differ on the Page (Abu: "Put
    /// all the qiraat stuff in preservation of the Quran and in qiraat explorer"), to its THE AHRUF AND THE
    /// QIRAAT.
    ///
    /// Each page now BELONGS to its library, filed under the library section that lists it (its
    /// `.existing` row there), so its search result, its Previous and Next and the tab's "Scroll To" all
    /// name the library. The shared links keep the home they shipped with, "pillars.christianity"
    /// (`linkHome`), as the 25 prophets' pages did; Hadith Qudsi's link already named its library.
    ///
    /// Left in Pillars though a library lists them too: THE BASICS (the questions a reader starts with);
    /// The Seerah, Ahl As-Sunnah and What is Salafiyyah? (each sits in a section about it).
    static let movedFromPillars: [IslamArticleEntry] = [
        group("THE PEOPLE OF THE BOOK", .religions, [
            ("ChristianityAnswerView", "Answering Christianity", "christianity", ["christian", "trinity", "jesus", "bible", "crucifixion"]),
            ("JudaismAnswerView", "Answering Judaism", "judaism", ["jewish", "jews", "torah", "talmud", "israel"]),
        ], linkHome: .pillars),
        group("THE RELIGIONS OF THE EAST", .religions, [
            ("HinduismAnswerView", "Answering Hinduism", "hinduism", ["hindu", "vedas", "brahman", "karma", "reincarnation"]),
            ("BuddhismAnswerView", "Answering Buddhism", "buddhism", ["buddha", "buddhist", "nirvana", "dharma"]),
        ], linkHome: .pillars),
        group("WITHOUT GOD OR WITHOUT REVELATION", .religions, [
            ("AtheismAnswerView", "Answering Atheism", "atheism", ["atheist", "agnostic", "secular", "evolution", "science"]),
            ("PaganismAnswerView", "Answering Paganism", "paganism", ["pagan", "idols", "polytheism", "shamanism", "witchcraft"]),
        ], linkHome: .pillars),
        group("NEW PROPHETS AND SECTS", .religions, [
            ("ShiaAnswerView", "Answering the Shia", "shia", ["shiah", "shias", "shiite", "shiites", "shiism", "rafidah",
                                                               "rafidha", "rafida", "rafidi", "rafidis", "raafidah", "rawafid",
                                                               "rawafidh", "twelver", "imamah"]),
            ("SufismAnswerView", "Answering Sufism", "sufism", ["sufi", "tasawwuf", "tariqah", "dervish"]),
        ], linkHome: .pillars),
        group("THE FOUNDATIONS", .hadithScience, [
            ("HadithSciencesView", "The Sciences of Hadith", "hadith-sciences",
             ["mustalah", "mustalah al-hadith", "ulum al-hadith", "usul al-hadith", "isnad", "matn", "sahih", "hasan",
              "daif", "da'if", "weak", "mawdu", "fabricated", "grading", "grades", "jarh", "tadil", "rijal", "narrators",
              "mutawatir", "ahad", "aahaad", "maqbul", "maqbool", "mardud", "mardood", "muttafaq alayh", "authentic"]),
        ], linkHome: .pillars),
        group("THE BOOKS AND THEIR GRADES", .hadithScience, [
            ("HadithPreservationView", "How the Hadith Were Preserved", "hadith-preservation",
             ["compilation", "writing hadith", "tadwin", "six books", "kutub as-sittah", "muwatta", "musnad",
              "umar ibn abd al-aziz", "zuhri", "sahifah", "hammam", "bukhari", "muslim"]),
        ], linkHome: .pillars),
        // Also listed by Refuting Religions (NEW PROPHETS AND SECTS), where it shows its home's name.
        group("ANSWERING THE DOUBTS", .hadithScience, [
            ("HadithRejectorsView", "Answering the Hadith Rejectors", "hadith-rejectors",
             ["quranist", "quranists", "quran only", "quran alone", "quraniyyun", "ahl al-quran", "hadith rejector",
              "sunnah rejector", "munkir", "inkar as-sunnah", "parwez", "rashad khalifa", "obey allah and obey the messenger",
              "obey the messenger"]),
        ], linkHome: .pillars),
        // Written for Science of Hadith and lent to Pillars & Beliefs on 2026-11-28 (Abu: "What is Hadith
        // Qudsi put in Islamic pillars and science of Hadith"); back to its own library only, its link
        // "hadithScience.qudsi" as it shipped.
        group("THE TEXT AND ITS FORGERS", .hadithScience, [
            ("HadithScienceQudsiView", "Hadith Qudsi", "qudsi",
             ["what is a hadith qudsi", "sacred hadith", "divine hadith", "hadith ilahi", "hadith rabbani", "40 hadith qudsi", "forty hadith qudsi", "o my servants", "i have forbidden oppression", "as my servant thinks of me", "wali", "friend of allah", "descent of allah", "last third of the night", "fatihah divided", "i was sick and you did not visit me", "hidden treasure", "kuntu kanzan", "allah says", "hadith nabawi"]),
        ]),
        group("WHO THEY ARE", .companions, [
            ("SahabahView", "The Ṣaḥābah (Companions)", "sahabah", ["companions", "abu bakr", "umar", "uthman", "ali"]),
        ], linkHome: .pillars),
        group("THE RIGHTLY GUIDED CALIPHS", .companions, [
            ("CaliphatesView", "The Caliphates", "caliphates", ["khilafah", "caliph", "rashidun", "umayyad", "abbasid", "ottoman"]),
        ], linkHome: .pillars),
        group("AHLUL BAYT: THE PROPHET'S HOUSEHOLD", .companions, [
            ("AhlulBaytView", "The Ahlul Bayt (People of the House)", "ahlulbayt", ["ahl al-bayt", "fatimah", "ali", "hasan", "husayn", "family of the prophet"]),
            ("WivesView", "The Wives of the Prophet", "wives", ["khadijah", "aisha", "aishah", "mothers of the believers", "ummahat"]),
        ], linkHome: .pillars),
        group("COMPANIONS OF NOTE", .companions, [
            ("SahabahScholarsView", "The Scholars of the Ṣaḥābah", "sahabah-scholars", ["ibn abbas", "ibn masud", "ibn umar", "aishah", "zayd"]),
        ], linkHome: .pillars),
        group("THE SALAF AFTER THEM", .companions, [
            ("SalafScholarsView", "The Salaf and the Imams", "salaf", ["abu hanifah", "malik", "shafii", "ahmad", "imams", "tabiun"]),
        ], linkHome: .pillars),
        group("KEPT IN HEARTS AND ON PAGES", .preservation, [
            ("CompileView", "Compilation of the Quran", "compile", ["preservation", "uthman", "abu bakr", "mushaf"]),
        ], linkHome: .pillars),
        // Abu, 2026-11-30: "Put all the qiraat stuff in preservation of the Quran and in qiraat explorer".
        // The Qiraat tools have their doors under this part (`QiraatToolDoors`).
        group("THE AḤRUF AND THE QIRĀʾĀT", .preservation, [
            ("AhrufView", "The 7 Aḥruf (Modes)", "ahruf", ["harf", "modes", "seven ahruf"]),
            ("QiraatView", "The 10 Qiraat (Recitations)", "qiraat", ["qiraah", "riwayah", "hafs", "warsh", "readings", "mudud", "mudood", "muttasil", "munfasil", "lazim", "laazim", "madd"]),
            // Abu, 2026-11-24: "do the qiraat contradict?"
            ("QiraatContradictView", "Do the Qiraat Contradict?", "qiraat-contradict",
             ["contradiction", "contradict", "contradictions", "different readings", "different qurans", "variants",
              "variant readings", "ikhtilaf", "tanawwu", "tadadd", "maliki", "maaliki", "arjulakum", "arjulikum",
              "yathurna", "rasm", "ibn al-jazari", "nashr", "4:82"]),
            ("RiwayatDifferencesView", "How the Riwāyāt Differ on the Page", "riwayat-differences",
             ["hamzah", "hamza", "hamzat al-wasl", "wasl", "madani", "maghribi", "dot", "dots", "imalah", "taqlil",
              "tas-hil", "tashil", "ibdal", "naql", "silah", "warsh", "qalun", "qaloon", "susi", "duri", "abu jafar",
              "hamzah az-zayyat", "kisai", "orthography", "mushaf differences", "dabt",
              "legend", "colors", "color code", "khilaf", "idgham", "sakt", "ishmam", "ghunnah", "tashdid", "bazzi",
              "ibn kathir", "madd al-badal", "tarqiq", "taghlidh", "pronoun ha", "ha dhamir"]),
        ], linkHome: .pillars),
    ].flatMap(\.entries)

    /// Pillars & Beliefs, in the order the index shows them.
    static let pillarsGroups: [IslamArticleGroup] = [
        group("THE BASICS", .pillars, [
            ("GodPillarView", "Does God Exist?", "god", ["existence", "atheism", "creator"]),
            ("IslamPillarView", "What is Islam?", "islam", ["religion", "submission"]),
            ("MuslimPillarView", "What is a Muslim?", "muslim", ["believer", "mumin"]),
            ("AllahPillarView", "Who is Allah \u{FDFB}\u{200E}?", "allah", ["god", "allah"]),
            ("NamesOfAllahPillarView", "The 99 Names of Allah", "names-of-allah",
             ["99 names", "ninety-nine", "asma", "husna", "asma ul husna", "beautiful names", "attributes", "ahsaha"]),
            ("QuranPillarView", "What is the Quran?", "quran", ["koran", "book", "revelation"]),
            // Abu, 2026-11-24: "How do we know the prophet was given the Quran or that Allah gave it to the
            // prophet? Prove just using the Quran then later u can use Hadith."
            ("QuranRevealedPillarView", "How Do We Know Allah Revealed the Quran?", "quran-revealed",
             ["revealed", "revelation", "wahy", "tanzil", "proof of the quran", "is the quran from god", "who wrote the quran",
              "author of the quran", "jibril", "gabriel", "hira", "iqra", "unlettered", "ummi", "challenge", "tahaddi",
              "inspiration", "word of god", "speech of allah"]),
            ("ProphetPillarView", "Who is Prophet Muḥammad \u{FDFA}?", "prophet", ["messenger", "rasul", "muhammad"]),
            ("SunnahPillarView", "What is the Sunnah?", "sunnah", ["tradition", "way of the prophet"]),
            ("HadithPillarView", "What are Hadiths?", "hadith", ["narration", "ahadith", "bukhari", "muslim"]),
        ], emphasized: true),
        // Each counted set opens on its overview (Abu, 2026-11-26: "add an overview introduction navigation
        // link only if consistent"): the five, the six, the three of tawhid and the three mosques. The mixed
        // groups have none.
        group("THE 5 PILLARS OF ISLAM", .pillars, overview: (
            "FivePillarsOverviewView", "Overview of the 5 Pillars", "five-pillars",
            ["five pillars", "5 pillars", "arkan al-islam", "pillars of islam", "islam is built on five",
             "buniya al-islam", "hadith of jibril", "hadith jibril", "gabriel"]), [
            ("ShahadahView", "Shahādah (Testimony of Faith)", "shahadah", ["shahada", "testimony", "declaration"]),
            ("SalahView", "Ṣalāh (Five Daily Prayers)", "salah", ["salat", "prayer", "namaz"]),
            ("SawmView", "Ṣawm (Fasting in Ramaḍān)", "sawm", ["fasting", "fast", "ramadan", "siyam"]),
            ("ZakahView", "Zakāh (Annual Charity)", "zakah", ["zakat", "charity", "alms"]),
            ("HajjView", "Ḥajj (Pilgrimage to Makkah)", "hajj", ["pilgrimage", "mecca", "kaaba"]),
        ]),
        group("THE 6 PILLARS OF ĪMĀN (FAITH)", .pillars, overview: (
            "SixPillarsOverviewView", "Overview of the 6 Pillars of Īmān", "six-pillars",
            ["six pillars", "6 pillars", "arkan al-iman", "pillars of iman", "pillars of faith", "articles of faith",
             "hadith of jibril", "hadith jibril", "branches of iman", "iman increases", "ihsan"]), [
            ("GodView", "Belief in Allah", "belief-allah", ["iman", "tawhid", "god"]),
            ("AngelsView", "Belief in the Angels", "angels", ["angel", "jibril", "gabriel", "malaikah"]),
            ("BooksView", "Belief in the Books", "books", ["scripture", "torah", "gospel", "psalms", "injil", "tawrah"]),
            ("ProphetsView", "Belief in the Prophets", "prophets", ["messengers", "anbiya", "rusul"]),
            ("DayView", "Belief in the Last Day", "lastday", ["judgement", "judgment", "resurrection", "qiyamah", "afterlife", "paradise", "hell"]),
            ("QadarView", "Belief in Al-Qadar", "qadar", ["qadr", "destiny", "predestination", "decree", "fate"]),
        ]),
        // Abu, 2026-11-24: "add a section called three pillars of tawheed", beside the five pillars of
        // Islam and the six of iman. The scholars' word is aqsam, categories; each is a pillar in that
        // tawhid falls without it.
        group("THE 3 PILLARS OF TAWḤĪD", .pillars, overview: (
            "ThreePillarsOverviewView", "Overview of the 3 Pillars of Tawḥīd", "three-pillars",
            ["tawheed", "three pillars", "3 pillars", "categories of tawhid", "types of tawhid", "kinds of tawhid",
             "aqsam at-tawhid", "rububiyyah", "uluhiyyah", "asma wa sifat", "19:65"]), [
            ("RububiyyahView", "Tawḥīd ar-Rubūbiyyah (Lordship)", "rububiyyah",
             ["tawheed", "three pillars", "categories of tawhid", "types of tawhid", "lordship", "rabb", "lord",
              "creator", "creation", "khalq", "mulk", "tadbir", "fitrah", "qadariyyah", "amulet", "tamimah",
              "horoscope", "astrology", "fortune teller", "talbiyah of the pagans", "qawaid al-arba"]),
            ("UluhiyyahView", "Tawḥīd al-Ulūhiyyah (Worship)", "uluhiyyah",
             ["tawheed", "three pillars", "categories of tawhid", "worship", "ibadah", "ibaadah", "ilah", "uloohiyyah",
              "uluhiyya", "ikhlas", "sincerity", "intercession", "shafaah", "tawassul", "istighathah", "graves",
              "dua is worship", "vow", "nadhr", "sacrifice", "wadd", "suwa", "two conditions"]),
            ("AsmaSifatView", "Tawḥīd al-Asmāʾ wa-ṣ-Ṣifāt (Names & Attributes)", "asma-sifat",
             ["tawheed", "three pillars", "categories of tawhid", "names and attributes", "asma wa sifat",
              "asma was sifat", "sifat", "attributes", "istiwa", "istawa", "throne", "arsh", "rising", "malik",
              "where is allah", "above the throne", "uluw", "tahrif", "tatil", "takyif", "tamthil", "tafwid",
              "tawil", "hand of allah", "seeing allah", "ruyah", "tadmuriyyah", "qawaid al-muthla"]),
        ]),
        group("THE THREE HOLY MOSQUES", .pillars, overview: (
            "HolyMosquesOverviewView", "Overview of the Three Holy Mosques", "three-mosques",
            ["three mosques", "holy mosques", "sacred mosques", "shadd ar-rihal", "journey", "travel to mosques",
             "first mosque", "reward of prayer", "100000 prayers", "1000 prayers", "haram", "nabawi", "aqsa"]), [
            ("HaramView", "Masjid Al-Ḥarām (The Holy Mosque)", "haram", ["makkah", "mecca", "kaaba", "kabah"]),
            ("NabawiView", "Masjid An-Nabawī (The Prophet\u{2019}s Mosque)", "nabawi", ["madinah", "medina", "prophet's mosque"]),
            ("AqsaView", "Masjid Al-Aqṣā (The Farthest Mosque)", "aqsa", ["jerusalem", "quds", "palestine", "isra", "who built al-aqsa", "solomon", "solomon's temple", "temple", "sulayman", "haykal", "bayt al-maqdis"]),
        ]),
        group("QURAN & TAFSĪR", .pillars, [
            ("TafsirView", "Tafsīr (Exegesis)", "tafsir", ["commentary", "interpretation", "ibn kathir"]),
            ("TajweedView", "Tajweed", "tajweed", ["recitation rules", "pronunciation"]),
            ("MuqattaatPillarView", "Muqaṭṭaʿāt Letters", "muqattaat", ["muqattaat", "alif lam mim", "disjointed letters", "fawatih"]),
            ("QuranWordsPillarView", "The Words of the Quran", "quran-words",
             ["vocabulary", "quran vocabulary", "common words", "most common words", "word count", "how many words",
              "lemma", "lemmas", "dictionary words", "roots", "jidhr", "learn arabic", "understand the quran",
              "understanding", "tadabbur", "reflect", "meaning", "kalimah"]),
            ("JuzView", "The 30 Juzʾ (Parts)", "juz", ["ajza", "para", "hizb", "parts of the quran"]),
        ]),
        group("THE ISLAMIC CALENDAR", .pillars, [
            ("HijriCalendarView", "Hijri Calendar", "hijri", ["islamic calendar", "lunar", "months", "muharram", "ramadan"]),
            ("SacredMonthsView", "The Sacred Months", "sacred-months", ["ashhur al-hurum", "hurum", "muharram", "rajab", "dhul qadah", "dhul hijjah", "ashura", "nasi", "atirah"]),
            ("MoonSightingView", "Sighting the New Month", "moon-sighting", ["hilal", "crescent", "moon sighting", "ruyah", "new moon", "calculation", "matali", "day of doubt", "eid"]),
        ]),
        group("HISTORICAL & BIOGRAPHICAL", .pillars, [
            ("SeerahView", "The Sīrah (Biography)", "seerah", ["sirah", "biography", "life of the prophet", "hijrah", "badr"]),
            ("FarewellView", "The Farewell (Final) Sermon", "farewell", ["khutbah", "arafah", "last sermon"]),
            ("MadhabView", "The Madhāhib of Fiqh (Schools of Law)", "madhab", ["madhhab", "madhab meaning", "direction", "hanafi", "maliki", "shafii", "hanbali", "fiqh", "jurisprudence"]),
            ("AqeedahMadhabView", "The Madhāhib of ʿAqīdah (Schools of Creed)", "aqeedah", ["aqidah", "creed", "athari", "ashari", "maturidi", "theology", "jahmiyyah", "qadariyyah", "mutazilah", "khawarij"]),
            ("AhlusSunnahView", "Ahl As-Sunnah Wal Jamāʿah", "ahlussunnah", ["ahlus sunnah", "sunni", "jamaah", "saved sect"]),
            ("FiqhAqeedahManhajView", "Fiqh, ʿAqīdah, and Manhaj", "manhaj", ["methodology", "fiqh", "creed"]),
        ]),
        group("SCHOLARS OF AHL AS-SUNNAH", .pillars, [
            ("TabariView", "Ibn Jarīr aṭ-Ṭabarī", "tabari", ["tabari", "history", "tafsir"]),
            ("IbnTaymiyyahView", "Shaykh al-Islam Ibn Taymiyyah", "ibntaymiyyah", ["ibn taymiyya", "taymiyyah", "shaykh al islam"]),
            ("IbnQayyimView", "Ibn al-Qayyim", "ibnqayyim", ["ibn qayyim", "jawziyyah"]),
            ("DhahabiView", "Adh-Dhahabi", "dhahabi", ["dhahabi", "siyar"]),
            ("IbnKathirView", "Ibn Kathir", "ibnkathir", ["ibn kathir", "tafsir", "bidayah"]),
            ("LaterScholarsView", "Later Scholars of the Sunnah", "later", ["ibn hajar", "nawawi", "albani", "ibn baz", "ibn uthaymin", "muhammad ibn abd al-wahhab"]),
        ]),
        group("SALAFIYYAH: THE WAY OF THE SALAF", .pillars, [
            ("TawhidView", "TawHeed: The Oneness of Allah", "tawhid", ["tawheed", "oneness", "monotheism", "la ilaha illa allah",
             "three pillars of tawhid"]),
            ("SalafiyyahView", "What is Salafiyyah?", "salafiyyah", ["salafi", "salafism", "ahl al-hadith", "ahlul hadith", "ahl al-athar", "aided group", "saved sect", "wahhabi", "najd", "ibn abd al-wahhab", "salaf", "dhahabi"]),
            ("QuranSunnahView", "The Quran and the Sunnah", "quransunnah", ["two sources", "revelation", "evidence", "daleel"]),
            ("ShirkView", "Shirk: The Unforgivable Sin", "shirk", ["polytheism", "idolatry", "associating partners", "grave worship"]),
            ("KufrView", "Kufr and What Breaks Islam", "kufr", ["disbelief", "apostasy", "nullifiers", "riddah", "takfir"]),
            ("BidahView", "Bidʿah (Innovation)", "bidah", ["bidah", "innovation", "newly invented", "bidah hasanah",
             "good innovation", "shafii", "two kinds of bidah", "four imams", "istihsan"]),
            ("MawlidView", "The Mawlid", "mawlid", ["birthday", "milad", "rabi al-awwal", "celebration"]),
            // What it is and what it is not (Abu, 2026-11-14); the practical side is the How-to guide
            // `EvilEyeGuideView`, and each page opens the other.
            ("EvilEyeView", "The Evil Eye (Al-ʿAyn)", "evil-eye",
             ["evil eye", "ayn", "al-ayn", "al ayn", "nazar", "hasad", "envy", "jealousy", "ain", "ma sha allah",
              "mashallah", "barakallah", "amulet", "taweez", "tamimah", "blue bead", "nazar bead", "hamsa",
              "hand of fatimah", "superstition", "charm"]),
        ]),
    ]

    /// How-to guides, in the order the index shows them.
    static let guidesGroups: [IslamArticleGroup] = [
        group("HOW TO WORSHIP", .guides, [
            ("HowToPrayView", "How to Pray (Ṣalāh)", "pray", ["salat", "prayer", "namaz", "rakah", "ruku", "sujud"]),
            ("HowToFastView", "How to Fast (Ṣawm)", "fast", ["fasting", "ramadan", "suhoor", "iftar", "siyam"]),
            ("HowToZakahView", "How to Give Zakaah", "zakah", ["zakat", "charity", "nisab", "2.5"]),
            ("HowToHajjView", "How to Perform Hajj", "hajj", ["pilgrimage", "ihram", "tawaf", "arafah", "mina"]),
            ("HowToUmrahView", "How to Perform Umrah", "umrah", ["minor pilgrimage", "ihram", "tawaf", "sai"]),
        ]),
        group("PURIFICATION & PRAYER", .guides, [
            ("WudhuView", "How to Make WuDu", "wudhu", ["wudu", "ablution", "purification", "washing"]),
            ("GhuslView", "How to Make Ghusl", "ghusl", ["bath", "full ablution", "janabah", "ritual bath"]),
            ("TayammumView", "How to Make Tayammum", "tayammum", ["dry ablution", "no water", "earth", "dust", "sand"]),
            // Abu, 2026-11-24: "Awrah of men versus women"
            ("AwrahView", "How to Cover the ʿAwrah (Men and Women)", "awrah",
             ["awrah", "aurah", "aurat", "awra", "satr", "cover", "covering", "private parts", "navel", "knee", "thigh",
              "shoulders", "hijab", "niqab", "khimar", "jilbab", "face veil", "veil", "modesty", "mahram", "dress code",
              "clothing", "what to wear", "prayer clothes", "women in prayer"]),
            ("JumuahView", "How to Pray Jumuah", "jumuah", ["friday prayer", "jummah", "juma", "khutbah", "late for jumuah", "eid on friday"]),
            ("KhutbahView", "How to Give the KhuTbah", "khutbah", ["khutba", "sermon", "friday sermon", "khatib", "minbar", "khutbat al-hajah", "amma bad", "imam"]),
            ("AdhanOtherView", "How to Give the Adhān", "adhan", ["azan", "call to prayer", "muadhin", "muezzin", "jumuah adhan", "first adhan", "tarji"]),
            ("IqamahView", "How to Give the Iqāmah", "iqamah", ["iqama", "second call"]),
        ]),
        group("MORE PRAYERS", .guides, [
            ("RawatibView", "How to Pray the Sunnah Prayers", "rawatib", ["rawatib", "nawafil", "voluntary", "twelve rakah", "before fajr"]),
            ("WitrView", "How to Pray Witr", "witr", ["qunut", "odd", "night", "last prayer"]),
            ("TahajjudView", "How to Pray Tahajjud", "tahajjud", ["night prayer", "qiyam", "qiyam al-layl", "last third"]),
            ("DuhaView", "How to Pray DuHa", "duha", ["forenoon", "ishraq", "morning prayer", "chasht"]),
            ("TaraweehView", "How to Pray TaraaweeH", "taraweeh", ["tarawih", "ramadan night", "qiyam"]),
            ("JanazahView", "How to Pray the Funeral Prayer", "janazah", ["janaza", "funeral", "death", "burial", "shroud", "kafan", "deceased"]),
            // The prayer and its dua are ONE guide (Abu, 2026-10-25: "merge them into one"); the dua page's
            // aliases live here so "dua istikhara" still lands on it.
            ("IstikharahView", "How to Pray Istikhaarah", "istikharah", ["istikhara", "salat al-istikhara", "dua istikhara", "istikhara dua", "dua al-istikhara", "allahumma inni astakhiruka", "supplication", "decision", "guidance prayer", "choice"]),
        ]),
        group("PRAYER IN SPECIAL CASES", .guides, [
            ("TravelPrayerView", "How to Pray While Traveling", "travel", ["traveler", "qasr", "shorten", "combine", "jam", "journey", "plane"]),
            // Abu, 2026-11-25: "a how to guide how to combine prayers when traveling and a how to guide
            // on how to pray on a plane". The overview above opens both.
            ("CombinePrayersView", "How to Combine Prayers While Traveling", "combine",
             ["jam", "jam'", "combining", "combine", "join", "joining", "taqdim", "takhir", "dhuhr and asr",
              "maghrib and isha", "qasr", "traveler", "two prayers together"]),
            ("PlanePrayerView", "How to Pray on a Plane", "plane",
             ["plane", "airplane", "aeroplane", "flight", "flying", "airport", "in the air", "seat", "qiblah",
              "time zones", "long haul", "wudu on a plane", "fasting on a plane"]),
            ("SickPrayerView", "How to Pray When Sick", "sick", ["illness", "sitting", "chair", "lying down", "hospital", "disabled"]),
            ("MissedPrayerView", "How to Make Up Missed Prayers", "missed", ["qada", "make up", "forgot", "slept", "overslept"]),
            ("SujudSahwView", "How to Perform Sujood as-Sahw", "sahw", ["sujud sahw", "forgetfulness", "prostration of forgetfulness", "doubt", "mistake in prayer"]),
        ]),
        group("FASTING & CHARITY", .guides, [
            ("VoluntaryFastsView", "How to Fast Voluntary Fasts", "voluntary-fasts", ["monday", "thursday", "shawwal", "arafah", "ashura", "white days", "ayyam al-bid", "nafl fast"]),
            ("ItikafView", "How to Perform I‘tikaaf", "itikaf", ["itikaf", "seclusion", "last ten nights", "laylat al-qadr", "mosque retreat"]),
            ("ZakatFitrView", "How to Give Zakaat al-FiTr", "zakat-fitr", ["fitrah", "fitra", "sadaqat al-fitr", "eid charity", "sa"]),
        ]),
        group("ʿĪD", .guides, [
            ("TakbiratView", "How to Pray Eid", "eid", ["eid prayer", "takbir", "takbirat", "eid al-fitr", "eid al-adha"]),
            ("UdhiyahView", "How to Offer the Eid Sacrifice", "udhiyah", ["udhiya", "qurbani", "sacrifice", "slaughter", "sheep", "eid al-adha"]),
        ]),
        group("FAITH & THE HEART", .guides, [
            ("BecomeMuslimView", "How to Become a Muslim", "become-muslim", ["convert", "revert", "shahadah", "shahada", "embrace islam", "new muslim"]),
            ("TawbahView", "How to Repent", "tawbah", ["tawba", "repentance", "forgiveness", "istighfar", "sin"]),
            ("MakeDuaView", "How to Make Dua", "dua", ["supplication", "prayer", "ask allah", "etiquette", "times of answer"]),
            ("RuqyahView", "How to Do Ruqyah", "ruqyah", ["ruqya", "ruqyah shariyyah", "raqi", "healing", "shifa", "cure", "evil eye", "ayn", "nazar", "hasad", "envy", "sihr", "magic", "black magic", "jinn", "possession", "muawwidhat", "amulet", "taweez"]),
            ("EvilEyeGuideView", "How to Deal With the Evil Eye", "evil-eye",
             ["evil eye", "ayn", "al-ayn", "al ayn", "nazar", "hasad", "envy", "jealousy", "ain", "ma sha allah",
              "mashallah", "barakallah", "allahumma barik", "protection", "protect", "cure", "wash", "ghusl of the ain",
              "children", "baby", "newborn", "amulet", "blue bead"]),
        ]),
    ]

    /// The Proving Islam library's chapters, in reading order: how the case works, then the man, the
    /// book, what he could not have known, the message, and the verdict. Adapted from provingislam.net's
    /// "The Complete Case" (Abu, 2026-09-29: "incorporate Proving Islam ... actually use a lot of their
    /// stuff"), in the app's own words and held to its sahih/hasan rule.
    static let provingGroups: [IslamArticleGroup] = [
        group("THE METHOD", .proving, [
            ("ProvingCaseView", "How the Case Works", "case", ["cumulative case", "method", "occam", "evidence", "proof"]),
            ("ProvingFingerprintView", "The Human Fingerprint Test", "fingerprint",
             ["fingerprints", "aristotle", "galen", "ptolemy", "darwin", "errors", "human author"]),
        ]),
        group("THE MESSENGER", .proving, [
            ("ProvingProphetView", "The Prophet\u{2019}s Character", "character",
             ["al-amin", "trustworthy", "safa", "khadijah", "heraclius", "abu sufyan", "motive", "liar", "fraud"]),
            ("ProvingContinuationView", "One Message, Many Messengers", "continuation",
             ["prophets", "messengers", "last brick", "seal of the prophets", "religion of ibrahim", "same message"]),
        ]),
        group("THE BOOK", .proving, [
            ("ProvingStylometryView", "Two Voices: Quran and Hadith", "stylometry",
             ["stylometry", "sayoud", "sadeghi", "style", "author", "authorship"]),
            ("ProvingPreservationView", "Preserved as Promised", "preservation",
             ["preservation", "birmingham", "sanaa", "manuscript", "memorisation", "15:9", "corruption"]),
            ("ProvingIjazView", "The Unmatched Quran", "ijaz",
             ["ijaz", "inimitability", "challenge", "poetry", "walid ibn al-mughirah", "musaylimah", "eloquence"]),
            ("ProvingScienceView", "The Errors It Did Not Make", "science",
             ["science", "scientific", "expanding universe", "orbits", "bees", "iron", "embryo", "water"]),
        ]),
        group("WHAT HE COULD NOT HAVE KNOWN", .proving, [
            ("ProvingProphecyView", "Foretold, and Fulfilled", "prophecy",
             ["prophecy", "prophecies", "byzantines", "abu lahab", "mongols", "falsifiable", "fulfilled"]),
            ("ProvingSourcesView", "Where Could He Have Learned It?", "sources",
             ["borrowing", "arabic bible", "king or pharaoh", "abdullah ibn salam", "copied", "teacher"]),
            ("ProvingBibleView", "The Bible Points Ahead", "bible",
             ["bible", "deuteronomy 18", "isaiah 42", "paraclete", "ishmael", "ismail", "kedar", "cornerstone"]),
            ("ProvingScriptureView", "The Quran and Earlier Scripture", "scripture",
             ["torah", "gospel", "talmud", "midrash", "muhaymin", "parallels", "luke", "earlier scripture"]),
        ]),
        group("THE MESSAGE", .proving, [
            ("ProvingEthicsView", "Justice Beyond the Tribe", "ethics",
             ["justice", "ethics", "law", "4:135", "harvard", "tribalism", "harm"]),
            ("ProvingJesusView", "Jesus in the Gospels", "jesus",
             ["jesus", "isa", "gospels", "trinity", "messiah", "christianity", "prophet jesus"]),
            ("ProvingGodView", "God: The Prior Question", "god",
             ["god", "existence of god", "atheism", "first cause", "fine-tuning", "fitrah", "creator"]),
        ]),
        group("THE VERDICT", .proving, [
            ("ProvingQuestionsView", "Six Hard Questions", "questions", ["questions", "sceptic", "skeptic", "critic"]),
            ("ProvingClosingView", "The Converging Case", "closing", ["conclusion", "closing", "verdict", "invitation"]),
        ]),
    ]

    /// The 25 prophets the Quran names, a page each: who he was, his story in short, and every ayah that
    /// names him. They were a section of Pillars & Beliefs until 2026-11-25 (Abu: "Remove 25 prophets
    /// mentioned in Quran in pillars and beliefs", and of Stories of the Prophets, "allow me to click on a
    /// button or picker and it just shows me prophets rather than stories"): Stories of the Prophets owns
    /// them now and lists them in its Prophets view (`IslamLibraryView`), so its search and the tab's
    /// reach them there. Their shared links keep the name they shipped with ("pillars.adam").
    static let prophetGroups: [IslamArticleGroup] = [
        group("THE 25 PROPHETS NAMED IN THE QURAN", .stories, [
            ("ProphetAdamView", "Adam", "adam", ["first man", "father of mankind"]),
            ("ProphetIdrisView", "Idris", "idris", ["enoch"]),
            ("ProphetNuhView", "Nuh", "nuh", ["noah", "ark", "flood"]),
            ("ProphetHudView", "Hud", "hud", ["aad", "ad", "ahqaf"]),
            ("ProphetSalihView", "Salih", "salih", ["saleh", "thamud", "she-camel", "hijr"]),
            ("ProphetIbrahimView", "Ibrahim", "ibrahim", ["abraham", "khalil", "kabah", "sacrifice"]),
            ("ProphetLutView", "Lut", "lut", ["lot", "sodom"]),
            ("ProphetIsmailView", "Isma‘il", "ismail", ["ishmael", "zamzam", "hajar"]),
            ("ProphetIshaqView", "Ishaq", "ishaq", ["isaac", "sarah"]),
            ("ProphetYaqubView", "Ya‘qub / Isra’il", "yaqub", ["jacob", "israil", "israel", "twelve tribes"]),
            ("ProphetYusufView", "Yusuf", "yusuf", ["joseph", "egypt", "well", "dream"]),
            ("ProphetAyyubView", "Ayyub", "ayyub", ["job", "patience", "illness"]),
            ("ProphetShuaybView", "Shu\u{2019}ayb", "shuayb", ["shuaib", "jethro", "madyan", "midian", "weights", "measures"]),
            ("ProphetMusaView", "Musa", "musa", ["moses", "pharaoh", "firaun", "torah", "tuwa", "staff"]),
            ("ProphetHarunView", "Harun", "harun", ["aaron", "calf"]),
            ("ProphetDhulKiflView", "Dhul-Kifl", "dhulkifl", ["dhu al-kifl", "zulkifl", "ezekiel"]),
            ("ProphetDawudView", "Dawud", "dawud", ["david", "zabur", "psalms", "jalut", "goliath"]),
            ("ProphetSulaymanView", "Sulayman", "sulayman", ["solomon", "sulaiman", "jinn", "sheba", "saba", "hoopoe", "ant"]),
            ("ProphetIlyasView", "Ilyas", "ilyas", ["elias", "elijah", "bal"]),
            ("ProphetAlyasaView", "Alyasa", "alyasa", ["elisha", "al-yasa"]),
            ("ProphetYunusView", "Yunus", "yunus", ["jonah", "whale", "dhun-nun", "nineveh"]),
            ("ProphetZakariyaView", "Zakariya", "zakariya", ["zachariah", "zakariyya"]),
            ("ProphetYahyaView", "Yahya", "yahya", ["john the baptist"]),
            ("ProphetIsaView", "Isa", "isa", ["jesus", "masih", "messiah", "injil", "maryam", "mary"]),
            ("ProphetMuhammadView", "Muhammad", "muhammad-prophet", ["final messenger", "seal of the prophets", "khatam"]),
        ], linkHome: .pillars),
    ]

    // BEGIN LIBRARY GROUPS: generated from the libraries' plan (2026-11-24); the order inside a
    // group is reading order, an `.existing` row is a Pillars & Beliefs or Proving Islam page the
    // library lists too.

    /// Stories of the Prophets, in the order its index shows it.
    static let storiesGroups: [IslamArticleGroup] = [
        library("BEFORE THE STORIES", .stories, [
            .new("StoryProphetsView", "Prophets and Messengers", "prophets-and-messengers",
                 ["nabi", "rasul", "anbiya", "rusul", "prophethood", "nubuwwah", "ulul azm", "firm resolve", "ismah", "infallibility", "124000 prophets", "twenty five prophets", "mujizah", "miracles", "scriptures", "suhuf", "zabur", "injil", "tawrah", "o prophet", "seal of the prophets", "khatam an-nabiyyin", "shepherds"]),
            .new("StoryIntroView", "Why the Quran Tells Their Stories", "why",
                 ["qasas", "best of stories", "ahsan al-qasas", "israiliyyat", "israeliyyat", "people of the book", "ibrah", "lessons", "bible", "torah", "sources", "weak stories", "order of the prophets", "chronology", "ibn taymiyyah", "ibn kathir", "repetition"]),
            .new("StoryFamilyView", "One Family: The Prophets\u{2019} Family Tree", "family-tree",
                 ["family tree", "lineage", "genealogy", "nasab", "dhurriyyah", "twelve tribes", "asbat", "tribes of israel", "sons of jacob", "reuben", "levi", "judah", "benjamin", "sam ham yafith", "shem ham japheth", "azar", "terah", "adnan", "quraysh", "hajar", "sarah", "leah", "rachel", "cousins", "israel"]),
            .new("StoryNationsView", "The Peoples They Were Sent To", "nations",
                 ["nations", "peoples", "ad", "aad", "iram", "ahqaf", "thamud", "hijr", "madain salih", "hegra", "sodom", "mutafikat", "madyan", "midian", "aykah", "thicket", "pharaoh", "haman", "qarun", "korah", "nineveh", "ashab ar-rass", "tubba", "saba", "sheba"]),
        ]),
        library("THE FIRST PEOPLE", .stories, [
            .new("StoryAdamView", "Adam", "adam",
                 ["abu al-bashar", "father of mankind", "hawwa", "eve", "iblis", "satan", "khalifah", "successor", "the names", "prostration", "the tree", "garden of eternity", "repentance", "qabil", "habil", "cain", "abel", "shith", "seth", "covenant", "alast", "fitrah", "adamah", "safiyyullah", "bani adam"]),
            .new("StoryIdrisView", "Idris", "idris",
                 ["enoch", "akhnukh", "hanokh", "idrees", "siddiq", "high station", "makanan aliyya", "fourth heaven", "miraj", "hermes", "jared", "methuselah", "israiliyyat", "ka'b al-ahbar"]),
            .new("StoryNuhView", "Nuh", "nuh",
                 ["noah", "noach", "ark", "flood", "deluge", "tufan", "judi", "al-judi", "ararat", "tannur", "wadd", "suwa", "yaghuth", "yauq", "nasr", "950 years", "surah nuh", "grateful servant", "first messenger", "ulul azm", "sam ham yafith", "shem", "japheth", "kanan", "yam"]),
        ]),
        library("THE PROPHETS OF ARABIA", .stories, [
            .new("StoryHudView", "Hud", "hud",
                 ["ad", "aad", "‘ad", "iram", "ahqaf", "al-ahqaf", "barren wind", "dabur", "saba", "east wind", "eber", "abir", "hadramawt", "hood", "surah hud", "envoy of ad", "qayl", "ubar", "sarsar", "cloud", "grey hair", "shayyabatni"]),
            .new("StorySalihView", "Salih", "salih",
                 ["saleh", "thamud", "she-camel", "naqah", "naqat allah", "camel", "hijr", "al-hijr", "madain salih", "mada’in salih", "hegra", "al-ula", "tabuk", "qudar", "nine men", "sayhah", "rajfah", "omen", "tatayyur", "abu zamah"]),
            .new("StoryShuaybView", "Shu\u{2019}ayb", "shuayb",
                 ["shuaib", "shoaib", "shuayb", "jethro", "reuel", "hobab", "madyan", "midian", "aykah", "thicket", "laykah", "al-bad", "scales", "measure", "weights", "mutaffifin", "tatfif", "khatib al-anbiya", "zullah", "old man of madyan", "baqiyyatullah"]),
        ]),
        library("IBRĀHĪM AND HIS HOUSE", .stories, [
            .new("StoryIbrahimView", "Ibrahim", "ibrahim",
                 ["abraham", "abram", "ibraheem", "khalil", "khalilullah", "al-khalil", "azar", "terah", "sarah", "hajar", "namrud", "nimrod", "fire", "idols", "hanif", "millah", "suhuf", "scrolls of ibrahim", "ur", "babylon", "hebron", "father of the prophets", "four birds", "neither jew nor christian"]),
            .new("StoryLutView", "Lut", "lut",
                 ["lot", "sodom", "sadum", "gomorrah", "mutafikat", "al-mutafikat", "overturned cities", "dead sea", "bahr lut", "qawm lut", "people of lut", "sijjil", "fahishah", "wife of lut", "daughters of lut", "ruknun shadid", "strong support", "haran"]),
            .new("StoryKabahView", "Isma\u{2019}il", "ismail-kabah",
                 ["ismail", "ishmael", "ismael", "yishmael", "hajar", "hagar", "zamzam", "safa", "marwah", "sa'y", "jurhum", "kaaba", "kabah", "sacrifice", "dhabih", "adh-dhabih", "maqam ibrahim", "eid al-adha", "nabit", "qaydar", "kedar", "adnan", "arabs", "hajj"]),
            .new("StoryIshaqView", "Ishaq", "ishaq",
                 ["isaac", "yitzhaq", "yitzhak", "ishak", "sarah", "laughter", "glad tidings", "bushra", "guests of ibrahim", "honoured guests", "rebekah", "rifqa", "esau", "al-is", "edom", "nafilah", "ghulam alim"]),
            .new("StoryYaqubView", "Ya\u{2019}qoob / Isra\u{2019}il", "yaqub",
                 ["yaqub", "jacob", "israel", "israil", "isra'il", "bani israil", "children of israel", "twelve tribes", "asbat", "al-asbat", "sabrun jamil", "beautiful patience", "leah", "rachel", "bilhah", "zilpah", "reuben", "judah", "levi", "binyamin", "benjamin", "dinah", "laban", "sciatica", "irq an-nasa"]),
            .new("StoryYusufView", "Yusuf", "yusuf",
                 ["joseph", "yosef", "binyamin", "benjamin", "zulaykha", "zulaikha", "al-aziz", "potiphar", "rachel", "rahil", "eleven stars", "the well", "sabrun jamil", "beautiful patience", "as-siddiq", "ahsan al-qasas", "best of stories", "egypt", "famine", "the shirt", "seven cows", "dream interpretation", "al-karim ibn al-karim", "surah yusuf"]),
        ]),
        library("PATIENCE AND RETURN", .stories, [
            .new("StoryAyyubView", "Ayyub", "ayyub",
                 ["job", "ayub", "iyyov", "patience", "sabr", "awwab", "the spring", "golden locusts", "dighth", "bundle of grass", "oath", "rahmah", "his wife", "illness", "affliction", "worms", "book of job", "hawran", "esau"]),
            .new("StoryYunusView", "Yunus", "yunus",
                 ["jonah", "yonah", "dhun-nun", "dhu an-nun", "sahib al-hut", "companion of the fish", "whale", "the fish", "matta", "amittai", "nineveh", "mosul", "gourd", "yaqtin", "la ilaha illa anta subhanaka", "dua of yunus", "mughadib", "surah yunus", "ibn matta"]),
        ]),
        library("MŪSĀ AND BANĪ ISRĀʾĪL", .stories, [
            .new("StoryMusaEarlyView", "Musa: From the River to the Fire", "musa-early",
                 ["moses", "moshe", "kalimullah", "burning bush", "tuwa", "madyan", "midian", "staff", "white hand", "basket", "nile", "asiyah", "zipporah", "safura", "jethro", "imran", "amram", "jochebed", "miriam", "levi", "tawrah", "torah", "mount tur", "sinai"]),
            .new("StoryMusaPharaohView", "Musa and Pharaoh", "musa-pharaoh",
                 ["moses", "firaun", "fir'awn", "haman", "magicians", "sorcerers", "asiyah", "believer of pharaoh's family", "nine signs", "plagues", "red sea", "exodus", "ashura", "muharram", "drowning", "egypt", "tower", "istikhfaf"]),
            .new("StoryHarunView", "Harun", "harun",
                 ["aaron", "aharon", "wazir", "minister", "golden calf", "samiri", "sister of harun", "ukht harun", "safiyyah", "ali", "tabuk", "manzilah", "fifth heaven", "mount hor", "elisheba", "eleazar", "priesthood", "levi", "ibn umm"]),
            .new("StoryWildernessView", "Bani Isra\u{2019}il in the Wilderness", "wilderness",
                 ["children of israel", "bani israel", "golden calf", "samiri", "tih", "wandering", "forty years", "manna", "quails", "mann", "salwa", "twelve springs", "tablets", "seventy", "see allah", "cow", "baqarah", "qarun", "korah", "yusha", "joshua", "hittah", "red sand hill", "death of musa"]),
            .new("StoryKhidrView", "Musa and al-Khidr", "khidr",
                 ["khadir", "al-khadir", "khizr", "two seas", "majma al-bahrayn", "fish", "yusha", "joshua", "ship", "boy", "wall", "orphans", "ilm ladunni", "kahf", "surah kahf", "is khidr alive", "patience", "knowledge"]),
        ]),
        library("THE KINGS AND PROPHETS OF BANĪ ISRĀʾĪL", .stories, [
            .new("StoryDawudView", "Dawud", "dawud",
                 ["david", "dawood", "daud", "zabur", "psalms", "talut", "saul", "jalut", "goliath", "armour", "chain mail", "iron", "mountains and birds", "awwab", "khalifah", "fast of dawud", "prayer of dawud", "sajdah sad", "two litigants", "jesse", "judah", "bathsheba", "tel dan"]),
            .new("StorySulaymanView", "Sulayman", "sulayman",
                 ["solomon", "sulaiman", "suleiman", "shelomoh", "ant", "naml", "hoopoe", "hudhud", "sheba", "saba", "bilqis", "queen of sheba", "throne", "jinn", "ifrit", "wind", "harut", "marut", "magic", "staff", "horses", "bayt al-maqdis", "two mothers", "in sha allah"]),
            .new("StoryIlyasView", "Ilyas", "ilyas",
                 ["elijah", "elias", "ilyaas", "eliyahu", "baal", "ba'l", "il yasin", "al yasin", "baalbek", "ahab", "jezebel", "carmel", "tishbite", "khidr", "still alive", "chariot of fire"]),
            .new("StoryAlyasaView", "al-Yasa\u{2019}", "alyasa",
                 ["elisha", "alyasa", "al-yasa", "yasa", "al-laysa", "laysa", "elisha son of shaphat", "successor of ilyas", "akhyar", "faddalna", "banyas", "mantle"]),
            .new("StoryDhulKiflView", "Dhul-Kifl", "dhul-kifl",
                 ["dhul kifl", "zul kifl", "dhu al-kifl", "zulkifli", "kifl", "al-kifl", "ezekiel", "hizqil", "bishr", "pledge", "patient", "sabirin", "akhyar", "tomb of dhul kifl"]),
        ]),
        library("THE LAST OF BANĪ ISRĀʾĪL", .stories, [
            .new("StoryZakariyyaView", "Zakariyya", "zakariyya",
                 ["zakariya", "zakaria", "zechariah", "zacharias", "zekharyah", "carpenter", "mihrab", "prayer chamber", "guardian of maryam", "casting of pens", "lots", "kafalah", "barren wife", "elisabeth", "isha", "heir", "three nights silence", "sign of silence", "private supplication", "bayt al-maqdis", "yahya father"]),
            .new("StoryYahyaView", "Yahya", "yahya",
                 ["john", "john the baptist", "yuhanna", "yohanan", "baptist", "hasur", "sayyid", "samiyy", "hanan", "five commands", "five words", "cousins", "sons of maternal aunts", "second heaven", "herod", "salome", "son of zakariyya", "chaste", "wisdom as a child"]),
            .new("StoryMaryamView", "Maryam", "maryam",
                 ["mary", "mariam", "miriam", "virgin mary", "mother of jesus", "imran", "hannah", "anne", "wife of imran", "sister of harun", "sister of aaron", "siddiqah", "batul", "palm tree", "annunciation", "jibril", "mihrab", "muharrar", "best of women", "surah maryam", "joseph", "najran"]),
            .new("StoryIsaView", "Isa", "isa",
                 ["jesus", "yeshua", "yasu", "messiah", "al-masih", "christ", "son of maryam", "ibn maryam", "kalimah", "word of allah", "ruh", "injil", "gospel", "disciples", "hawariyyun", "table", "maidah", "crucifixion", "not crucified", "raised", "second coming", "return of jesus", "dajjal", "damascus", "trinity"]),
        ]),
        library("THE SEAL OF THE PROPHETS", .stories, [
            .new("StoryMuhammadView", "Muhammad ﷺ", "muhammad",
                 ["muhammad", "mohammed", "ahmad", "al-mahi", "al-hashir", "al-aqib", "abu al-qasim", "khatam an-nabiyyin", "seal of the prophets", "ummi", "quraysh", "banu hashim", "abdullah", "aminah", "abd al-muttalib", "abu talib", "khadijah", "fatimah", "ibrahim son of the prophet", "waraqah", "rahmatan lil alamin", "surah muhammad"]),
            .existing("SeerahView"),
            .existing("ProphetMuhammadView"),
        ]),
        library("BEYOND THE QURAN", .stories, [
            .new("StoryIsraeliyyatView", "Prophets Named Only Outside the Quran", "beyond-the-quran",
                 ["israiliyyat", "israeliyyat", "joshua", "yusha ibn nun", "samuel", "shamwil", "seth", "shith", "daniel", "danyal", "tustar", "jeremiah", "irmiya", "isaiah", "ezekiel", "hizqil", "uzayr", "ezra", "khidr", "luqman", "dhul-qarnayn", "talut", "tubba", "khalid ibn sinan", "unnamed prophets"]),
        ]),
    ]

    /// Sahabah, Ahlul Bayt & Salaf, in the order its index shows it.
    static let companionsGroups: [IslamArticleGroup] = [
        library("WHO THEY ARE", .companions, [
            .new("CompanionsIntroView", "Who Are the SaHaabah?", "who",
                 ["sahabi", "sahaba", "companions", "ashab", "adalah", "udul", "best generation", "qarn", "salaf", "muhajirun", "ansar", "badr", "ahl badr", "bayat ar-ridwan", "pledge of ridwan", "hudaybiyah", "people of the tree", "do not revile my companions", "mujtahid", "camel", "siffin", "hawd", "usayhabi", "rafidah", "muawiyah"]),
            .existing("SahabahView"),
            .existing("AhlusSunnahView"),
        ]),
        library("THE RIGHTLY GUIDED CALIPHS", .companions, [
            .new("CompanionAbuBakrView", "Abu Bakr aS-Siddeeq", "abu-bakr",
                 ["abubakar", "siddiq", "siddique", "atiq", "abdullah ibn uthman", "abu quhafah", "cave of thawr", "thani ithnayn", "hijrah", "ibn ad-daghinah", "bilal", "khalil", "saqifah", "banu saidah", "khalifat rasul allah", "riddah", "ridda wars", "apostasy wars", "musaylimah", "yamamah", "usamah", "mistah"]),
            .new("CompanionUmarView", "Umar ibn al-KhaTTaab", "umar",
                 ["omar", "farooq", "faruq", "al-faruq", "abu hafs", "amir al-muminin", "muhaddath", "agreements with revelation", "diwan", "hijri calendar", "qadisiyyah", "yarmuk", "jerusalem", "al-quds", "year of ashes", "ramadah", "amwas", "abu lulu", "tarawih", "black stone", "sasanian", "kisra"]),
            .new("CompanionUthmanView", "Uthman ibn Affan", "uthman",
                 ["usman", "othman", "osman", "dhun-nurayn", "dhul nurain", "two lights", "ruqayyah", "umm kulthum", "well of rumah", "bir rumah", "army of hardship", "jaysh al-usrah", "tabuk", "mushaf", "uthmani mushaf", "hudhayfah", "zayd ibn thabit", "day of the house", "yawm ad-dar", "siege", "al-walid ibn uqbah", "banu umayyah"]),
            .new("CompanionAliView", "Ali ibn Abi Talib", "ali",
                 ["aly", "imam ali", "abu turab", "abu al-hasan", "abu talib", "fatimah", "khaybar", "banner", "harun", "aaron", "tabuk", "ghadir khumm", "mawla", "man kuntu mawlahu", "thaqalayn", "yemen", "khawarij", "kharijites", "haruriyyah", "nahrawan", "ibn muljam", "kufah", "nawasib", "city of knowledge"]),
            .existing("CaliphatesView"),
        ]),
        library("PROMISED PARADISE", .companions, [
            .new("CompanionTenView", "The Ten Promised Paradise", "the-ten",
                 ["ashara mubashshara", "asharah mubashsharah", "mubashsharun", "ten promised jannah", "talha", "talhah ibn ubaydullah", "zubair", "zubayr ibn al-awwam", "abdur rahman ibn auf", "abd al-rahman ibn awf", "saad ibn abi waqqas", "sa'd", "said ibn zayd", "saeed ibn zaid", "abu ubaidah", "abu ubaydah ibn al-jarrah", "amin of this ummah", "hawari", "shura", "bilal", "thabit ibn qays", "ukkashah", "abdullah ibn salam", "qadisiyyah", "amwas plague"]),
        ]),
        library("AHLUL BAYT: THE PROPHET'S HOUSEHOLD", .companions, [
            .new("CompanionKhadijahAishahView", "Khadijah and A\u{2019}ishah", "khadijah-aishah",
                 ["khadija", "khadijah bint khuwaylid", "aisha", "aishah", "ayesha", "aisha bint abi bakr", "mothers of the believers", "umm al-muminin", "ummahat al-muminin", "ifk", "slander", "surah an-nur", "hira", "waraqah", "house of qasab", "tharid", "battle of the camel", "jamal", "year of sorrow", "wives of the prophet"]),
            .new("CompanionFatimahView", "Fatimah, al-Hasan and al-Husayn", "fatimah",
                 ["fatima", "fatimah az-zahra", "zahra", "hasan", "hussain", "husain", "husayn ibn ali", "ahl al-kisa", "people of the cloak", "hadith al-kisa", "mubahalah", "ayah of purification", "karbala", "ashura", "muharram", "yazid", "zayn al-abidin", "year of unity", "am al-jamaah", "leaders of the youth of paradise", "sayyidat nisa ahl al-jannah", "tasbih fatimah"]),
            .new("CompanionUnclesView", "Ḥamzah, al-ʿAbbās and Jaʿfar", "hamzah-abbas",
                 ["hamza", "hamzah ibn abd al-muttalib", "sayyid ash-shuhada", "leader of the martyrs", "wahshi", "uhud", "abbas", "al-abbas ibn abd al-muttalib", "istisqa", "rain prayer", "tawassul", "jafar", "jafar ibn abi talib", "jafar at-tayyar", "dhul-janahayn", "two wings", "mutah", "negus", "najashi", "abyssinia", "habasha", "abu talib", "abu lahab", "surah al-masad", "uncles of the prophet"]),
            .existing("AhlulBaytView"),
            .existing("WivesView"),
            .new("ProphetChildrenView", "The Children of the Prophet", "prophet-children",
                 ["qasim", "abdullah", "ibrahim", "zaynab", "ruqayyah", "umm kulthum", "fatimah", "sons", "daughters", "grandchildren", "tayyib", "tahir", "mariyah", "maria"]),
        ]),
        library("COMPANIONS OF NOTE", .companions, [
            .new("CompanionFirstBelieversView", "The First Believers and the First Martyrs", "first-believers",
                 ["bilal", "ahad ahad", "ammar ibn yasir", "yasir", "sumayyah", "sumayya", "first martyr", "khabbab", "musab ibn umayr", "mus'ab", "abu dharr", "ghifar", "suhayb", "miqdad", "abyssinia", "habasha", "najashi", "negus", "people of the ship", "siffin", "transgressing party", "sabiqun", "early muslims", "persecution"]),
            .new("CompanionAbuHurayrahView", "Abu Hurayrah and the Narrators", "abu-hurayrah",
                 ["abu huraira", "abu hurairah", "abd ar-rahman ibn sakhr", "daws", "dawsi", "suffah", "ahl as-suffah", "mukthirun", "most hadith", "narrators", "ibn umar", "anas ibn malik", "jabir ibn abdullah", "abu said al-khudri", "ibn abbas", "hammam ibn munabbih", "sahifah", "abu rayyah", "goldziher", "orientalists", "adalah", "kitten"]),
            .new("CompanionWomenView", "The Women Companions", "women",
                 ["sahabiyat", "sahabiyyah", "female companions", "umm salamah", "hudaybiyah", "asma bint abi bakr", "two belts", "dhat an-nitaqayn", "umm sulaym", "umm haram", "cyprus", "ash-shifa", "umm atiyyah", "umm ayman", "barakah", "asma bint umays", "umm kulthum bint uqbah", "khawlah", "mujadilah", "pledge of the women", "rubayyi", "umm umarah", "al-hajjaj"]),
            .existing("SahabahScholarsView"),
        ]),
        library("THE SALAF AFTER THEM", .companions, [
            .new("CompanionTabiunView", "The Tābiʿūn", "tabiun",
                 ["tabiun", "tabi'un", "tabiin", "tabi'in", "successors", "uways al-qarani", "uwais", "said ibn al-musayyib", "hasan al-basri", "ibn sirin", "mujahid", "said ibn jubayr", "umar ibn abd al-aziz", "zuhri", "urwah ibn az-zubayr", "atba at-tabiin", "sufyan ath-thawri", "awzai", "layth ibn sad", "ibn al-mubarak", "mujaddid", "renewer", "mukhadram", "hajjaj"]),
            .new("CompanionFourImamsView", "The Four Imams", "four-imams",
                 ["abu hanifa", "abu hanifah", "imam malik", "malik ibn anas", "shafii", "ash-shafi'i", "imam shafi", "ahmad ibn hanbal", "imam ahmad", "hanafi", "maliki", "shafi'i school", "hanbali", "madhhab", "madhab", "muwatta", "risalah", "musnad ahmad", "mihnah", "created quran", "khalq al-quran", "usul al-fiqh", "taqlid", "golden chain"]),
            .existing("SalafScholarsView"),
            .existing("SalafiyyahView"),
        ]),
    ]

    /// Refuting Religions, in the order its index shows it.
    static let religionsGroups: [IslamArticleGroup] = [
        library("THE METHOD", .religions, [
            .new("ReligionsMethodView", "How the Quran Argues With Other Faiths", "method",
                 ["dawah", "debate", "jadal", "hikmah", "mubahalah", "munazarah", "hujjah", "burhan", "dialogue", "interfaith", "heraclius", "najran", "people of the book", "ahl al-kitab", "common word", "ibrahim", "abraham", "namrud", "nimrod", "al-jawab as-sahih", "hidayat al-hayara", "ibn taymiyyah", "ibn al-qayyim", "apologetics"]),
            .new("ReligionsOneView", "One Religion From Adam to Muhammad", "one-religion",
                 ["islam", "submission", "tawhid", "hanif", "hunafa", "din", "shariah", "shirah", "minhaj", "brothers", "allat", "covenant of the prophets", "mithaq", "primordial monotheism", "fitrah", "wadd", "suwa", "yaqub", "jacob", "abraham", "millah", "name muslim", "mohammedan", "noah"]),
            .new("ReligionsPluralismView", "Are All Religions the Same?", "pluralism",
                 ["religious pluralism", "perennialism", "perennial philosophy", "traditionalism", "john hick", "schuon", "guenon", "elephant", "many paths", "unity of religions", "wahdat al-adyan", "interfaith", "salvation", "exclusivism", "2:62", "5:69", "sabians", "ahl al-fatrah", "people of the interval", "message never reached", "la ikraha", "al-kafirun", "lakum dinukum", "permanent committee", "abrahamic"]),
        ]),
        library("THE PEOPLE OF THE BOOK", .religions, [
            .existing("ChristianityAnswerView"),
            .existing("JudaismAnswerView"),
            .new("ReligionsYahwehView", "Is Yahweh a Name of Allah?", "yahweh",
                 ["yahweh", "yhwh", "jehovah", "tetragrammaton", "adonai", "the lord", "name of god", "names of allah", "ehyeh", "i am who i am", "exodus 3:14", "burning bush", "ibn ashur", "ibn aashoor", "tahrir wa tanwir", "haya sharahaya", "ahya sharahiya", "greatest name", "ism al-azam", "al-hayy al-qayyum", "huwa", "tawqifi", "tawqeefi", "hebrew"]),
            .new("ReligionsFatherView", "Is Allah a Father in Any Sense?", "father",
                 ["father", "god the father", "abba", "son of god", "sons of god", "children of god", "iyal allah", "family of allah", "ambiguous terms", "alfaz mujmalah", "istifsar", "jism", "body", "rabb", "lord", "raina", "baal", "hosea", "ishi", "al-jawab as-sahih", "ibn taymiyyah", "5:18", "112:3", "names of allah"]),
        ]),
        library("THE RELIGIONS OF THE EAST", .religions, [
            .existing("HinduismAnswerView"),
            .existing("BuddhismAnswerView"),
            .new("ReligionsSikhismView", "Answering Sikhism", "sikhism",
                 ["sikh", "sikhs", "guru nanak", "nanak", "guru granth sahib", "adi granth", "khalsa", "gurdwara", "waheguru", "ik onkar", "mool mantar", "guru gobind singh", "guru arjan", "punjab", "langar", "reincarnation", "rebirth", "karma", "five ks", "amritsar", "golden temple", "baba farid"]),
            .new("ReligionsZoroastrianismView", "Answering Zoroastrianism", "zoroastrianism",
                 ["zoroaster", "zarathustra", "zoroastrian", "majus", "magians", "magi", "parsi", "parsis", "ahura mazda", "ahriman", "angra mainyu", "avesta", "gathas", "fire temple", "fire worship", "dualism", "chinvat bridge", "persia", "kisra", "salman al-farisi", "nowruz", "jizyah"]),
            .new("ReligionsEastAsiaView", "Answering Confucianism, Taoism and Shinto", "east-asia",
                 ["confucius", "confucian", "kongzi", "analects", "tian", "taoism", "daoism", "laozi", "lao tzu", "tao te ching", "wu wei", "shinto", "kami", "amaterasu", "japanese emperor", "ancestor worship", "ancestors", "china", "japan", "hui", "zheng he", "immortality", "yin yang"]),
        ]),
        library("WITHOUT GOD OR WITHOUT REVELATION", .religions, [
            .existing("AtheismAnswerView"),
            .existing("PaganismAnswerView"),
            .new("ReligionsSecularismView", "Answering Secular Humanism and Liberalism", "secularism",
                 ["secularism", "secular", "humanism", "liberalism", "liberal", "almaniyyah", "ilmaniyyah", "mill", "harm principle", "locke", "rawls", "hume", "is ought", "nietzsche", "autonomy", "freedom", "liberty", "hawa", "desire", "ubudiyyah", "tashri", "legislation", "hukm", "man-made law", "neutrality"]),
        ]),
        library("NEW PROPHETS AND SECTS", .religions, [
            .new("ReligionsNewProphetsView", "Answering the Ahmadiyyah, the Baha\u{2019}is and the Nation of Islam", "new-prophets",
                 ["ahmadiyya", "ahmadi", "qadiani", "qadiyani", "lahori", "mirza ghulam ahmad", "bahai", "baha'i", "bahaullah", "the bab", "kitab-i-aqdas", "nation of islam", "elijah muhammad", "wallace fard", "farrakhan", "malcolm x", "seal of the prophets", "khatam an-nabiyyin", "false prophet", "promised messiah", "mahdi", "yuz asaf"]),
            .existing("ShiaAnswerView"),
            .existing("SufismAnswerView"),
            .existing("HadithRejectorsView"),
        ]),
    ]

    /// Preservation of the Quran, in the order its index shows it.
    static let preservationGroups: [IslamArticleGroup] = [
        library("HOW IT CAME DOWN", .preservation, [
            .existing("QuranRevealedPillarView"),
            .new("PreservationStagesView", "Revealed in Stages", "stages",
                 ["tanjim", "asbab an-nuzul", "occasions of revelation", "laylat al-qadr", "night of decree", "first revelation", "iqra", "hira", "last verse", "last ayah", "makki", "madani", "makkan", "madinan", "meccan", "medinan", "wine prohibition", "khamr", "fatrah", "bayt al-izzah", "jibril", "gabriel", "wahy"]),
        ]),
        library("KEPT IN HEARTS AND ON PAGES", .preservation, [
            .new("PreservationMemoryView", "Preserved in the Hearts", "memory",
                 ["hifz", "hifdh", "hafiz", "huffaz", "memorisation", "memorization", "qurra", "reciters", "ijazah", "sanad", "chain of recitation", "talaqqi", "mu'aradah", "final review", "ardah", "bir maunah", "yamamah", "ubayy ibn kab", "ibn masud", "asim", "hafs", "as-sulami"]),
            .new("PreservationWritingView", "Written in His Lifetime", "writing",
                 ["scribes of revelation", "kuttab al-wahy", "zayd ibn thabit", "katib", "writing the quran", "parchment", "palm stalks", "shoulder blade", "usub", "likhaf", "riqa", "do not write from me", "writing hadith", "suhuf", "mushaf", "muawiyah", "hanzalah", "abu shah", "two covers", "daffatayn"]),
            .existing("CompileView"),
            .new("PreservationOrderView", "The Order of the Aayaat and Surahs", "order",
                 ["tartib", "arrangement", "sequence", "surah order", "ayah order", "tawqifi", "order of revelation", "chronological order", "mufassal", "mathani", "seven long surahs", "tiwal", "miun", "at-tawbah", "basmalah", "bismillah", "surah 9", "ayah count", "munasabah", "ibn az-zubayr", "ibn masud mushaf"]),
        ]),
        library("THE MUṢḤAF ACROSS THE CENTURIES", .preservation, [
            .new("PreservationScriptView", "Dots, Vowels and the Uthmaani Script", "script",
                 ["rasm", "uthmani rasm", "i'jam", "ijam", "naqt", "tashkil", "harakat", "abu al-aswad ad-duali", "duali", "al-khalil ibn ahmad", "farahidi", "nasr ibn asim", "yahya ibn yamur", "al-muqni", "ad-dani", "juz", "hizb", "ayah numbers", "madinah mushaf", "king fahd complex", "uthman taha", "cairo 1924", "diacritics", "quran spelling"]),
            .new("PreservationManuscriptsView", "The Oldest Manuscripts", "manuscripts",
                 ["birmingham quran", "mingana", "tubingen", "tübingen", "radiocarbon", "carbon dating", "sanaa palimpsest", "sana'a", "codex parisino-petropolitanus", "deroche", "topkapi", "samarkand", "tashkent", "uthman's mushaf", "hijazi script", "kufic", "corpus coranicum", "bergstrasser", "van putten", "wansbrough", "parchment", "palimpsest"]),
        ]),
        library("THE AḤRUF AND THE QIRĀʾĀT", .preservation, [
            .existing("AhrufView"),
            .existing("QiraatView"),
            .existing("QiraatContradictView"),
            .existing("RiwayatDifferencesView"),
        ]),
        library("QUESTIONS ANSWERED", .preservation, [
            .new("PreservationNaskhView", "Abrogation (Naskh)", "naskh",
                 ["abrogation", "nasikh", "mansukh", "abrogated verses", "2:106", "verse of stoning", "rajm", "ten sucklings", "five sucklings", "qiblah change", "bada", "bada'", "takhsis", "verse of the sword", "widow's waiting period", "bir maunah", "abrogated recitation", "lifted verses"]),
            .new("PreservationClaimsView", "Answering the Claims of Corruption", "claims",
                 ["tahrif", "corruption of the quran", "ibn masud", "mu'awwidhatayn", "muawwidhatayn", "al-falaq", "an-nas", "ubayy ibn kab", "qunut", "al-khal", "al-hafd", "uthman burned the mushafs", "goat ate the verses", "sheep ate", "surah al-ahzab", "fasl al-khitab", "al-kafi", "nuri tabarsi", "hajjaj", "shia quran", "missing verses", "surat al-wilayah"]),
            .existing("ProvingPreservationView"),
        ]),
    ]

    /// Science of Hadith, in the order its index shows it.
    static let hadithScienceGroups: [IslamArticleGroup] = [
        library("THE FOUNDATIONS", .hadithScience, [
            .existing("HadithPillarView"),
            .existing("HadithSciencesView"),
            .new("HadithScienceTermsView", "The Terms of Hadith", "terms",
                 ["mustalah", "glossary", "terminology", "marfu", "mawquf", "maqtu", "qudsi", "musnad", "muttasil", "thulathiyyat", "musalsal", "aziz", "gharib", "mashhur", "mutabaah", "shahid", "shadh", "munkar", "mudraj", "maqlub", "mudtarib", "musahhaf", "haddathana", "akhbarana", "hasan sahih"]),
        ]),
        library("THE CHAIN", .hadithScience, [
            .new("HadithScienceBreaksView", "When the Chain Breaks", "breaks",
                 ["muallaq", "mursal", "munqati", "mudal", "tadlis", "mudallis", "ananah", "mursal khafi", "taliq", "taghliq", "broken chain", "missing link", "hisham ibn ammar", "maazif", "baqiyyah", "abu az-zubayr", "mustakhraj", "ibn ishaq", "taswiyah", "marasil"]),
            .new("HadithScienceRijalView", "The Narrators and Their Critics", "rijal",
                 ["rijal", "jarh", "tadil", "jarh wa tadil", "adalah", "dabt", "thiqah", "saduq", "taqrib", "tahdhib", "mizan", "ibn hajar", "dhahabi", "ibn main", "shubah", "yahya al-qattan", "ibn abi hatim", "narrator criticism", "backbiting", "mukhtalit", "innovators"]),
            .new("HadithScienceAhadView", "Mutawaatir, AaHaad and Belief", "ahad",
                 ["aahaad", "ahad", "akhbar al-ahad", "khabar al-wahid", "single narrator", "single report", "aqidah", "creed", "tawatur", "mutawatir lafzi", "mutawatir manawi", "kalam", "mutazilah", "zann", "certainty", "risalah", "ibn al-qayyim", "sawaiq", "albani", "talaqqi bil-qabul", "quba qiblah", "muadh yemen", "fatimah bint qais"]),
        ]),
        library("THE TEXT AND ITS FORGERS", .hadithScience, [
            .new("HadithScienceFabricationView", "Fabrication, and How It Was Caught", "fabrication",
                 ["mawdu", "mawdoo", "forged hadith", "fake hadith", "fabricated hadith", "whoever lies about me", "seek knowledge even in china", "love of the homeland", "ink of the scholar", "differing of my ummah is a mercy", "lawlaka", "al-manar al-munif", "ibn al-jawzi", "al-mawdu'at", "silsilah ad-da'ifah", "zindiq", "zanadiqah", "storytellers", "khaybar document", "check before sharing"]),
            .existing("HadithScienceQudsiView"),
        ]),
        library("THE BOOKS AND THEIR GRADES", .hadithScience, [
            .existing("HadithPreservationView"),
            .new("HadithScienceGradesView", "How to Read a Hadith\u{2019}s Grade", "grades",
                 ["grading", "sahih", "hasan", "daif", "da'if", "hasan sahih", "li-ghayrihi", "isnad sahih", "albani", "shuayb al-arnaut", "zubair ali zai", "ahmad shakir", "darussalam", "bashar awad maruf", "weak hadith in virtues", "fadail al-amal", "sunan", "authenticity", "hadith numbering", "tirmidhi"]),
        ]),
        library("ANSWERING THE DOUBTS", .hadithScience, [
            .existing("HadithRejectorsView"),
            .new("HadithScienceOrientalistsView", "Goldziher, Schacht and the Western Critics", "orientalists",
                 ["orientalism", "orientalists", "mustashriq", "juynboll", "common link", "madar", "azami", "al-azami", "motzki", "schoeler", "sezgin", "nabia abbott", "hammam ibn munabbih", "sahifah", "sibai", "isnad-cum-matn", "argument from silence", "backward growth", "zuhri", "three mosques"]),
        ]),
    ]

    /// The Domino Process, in the order its index shows it.
    static let dominoGroups: [IslamArticleGroup] = [
        library("THE METHOD", .domino, [
            .new("DominoIntroView", "The Domino Process", "process",
                 ["domino", "domino effect", "seven dominoes", "dawah", "da'wah", "method", "proving islam", "why are you muslim", "basirah", "yaqin", "certainty", "aql", "reason", "steelman", "how we argue", "private evidence", "al imran", "3:190", "afala taqilun", "workshop"]),
        ]),
        library("PART 1: DOES GOD EXIST?", .domino, [
            .new("DominoRealityView", "Dominoes 1 and 2: Something Exists, Something Is Necessary", "reality",
                 ["contingency", "contingent", "necessary being", "necessary existent", "wajib al-wujud", "mumkin al-wujud", "cosmological argument", "kalam", "ibn sina", "avicenna", "first cause", "infinite regress", "borrowed book", "big bang", "52:35", "surat at-tur", "al-ghani", "al-awwal", "something from nothing", "quantum vacuum", "tahawi"]),
            .new("DominoCreatorView", "Domino 3: An Intelligent Creator", "creator",
                 ["design", "fine-tuning", "fine tuning", "cosmological constant", "chance", "randomness", "takhsis", "particularization", "consciousness", "hard problem", "chalmers", "nagel", "plantinga", "wigner", "mathematics", "attributes of allah", "iradah", "hikmah", "al-ghazali", "bedouin"]),
            .new("DominoOneView", "Domino 4: Only One", "one",
                 ["oneness", "tawhid", "monotheism", "polytheism", "two gods", "dualism", "manichaeism", "tamanu", "mutual hindrance", "21:22", "23:91", "ikhlas", "surah al-ikhlas", "as-samad", "ahad", "fitrah", "ikrimah", "rububiyyah", "uluhiyyah", "hanif"]),
            .new("DominoWorldviewsView", "Atheism, Agnosticism and Deism", "worldviews",
                 ["atheist", "agnostic", "deist", "naturalism", "materialism", "who created god", "multiverse", "god of the gaps", "problem of evil", "suffering", "divine hiddenness", "schellenberg", "huxley", "thomas paine", "watchmaker", "burden of proof", "pair exercise", "did god speak"]),
        ]),
        library("PART 2: WHICH RELIGION IS TRUE?", .domino, [
            .new("DominoRevelationView", "Domino 5: Has the Creator Spoken?", "revelation",
                 ["deism", "deist", "revelation", "wahy", "risalah", "prophethood", "messengers", "purpose of life", "watchmaker", "voltaire", "thomas paine", "is reason enough", "silent god", "why did god send prophets", "suda", "hujjah", "23:115", "75:36", "4:165", "17:15"]),
            .new("DominoTestView", "Domino 6: Testing Every Claim", "test",
                 ["which religion is true", "comparative religion", "criteria for revelation", "heraclius", "abu sufyan", "buddhism", "jainism", "taoism", "confucianism", "polytheism", "zeus", "hinduism", "judaism", "noahide laws", "zoroastrianism", "druze", "sikhism", "bahai", "ahmadiyya", "nation of islam", "seal of the prophets", "khatam an-nabiyyin", "rububiyyah", "uluhiyyah"]),
        ]),
        library("PART 3: WHY ISLAM?", .domino, [
            .new("DominoChristianityView", "Christianity Tested", "christianity",
                 ["jesus", "isa", "trinity", "crucifixion", "cross", "bible", "gospels", "new testament", "nicaea", "paul", "james", "ebionites", "atonement", "original sin", "john 10:30", "john 1:1", "shubbiha lahum", "4:157", "injil", "nasara", "gospel of barnabas", "swoon theory", "1 john 5:7", "canon"]),
            .new("DominoIslamView", "Domino 7: Islam", "islam",
                 ["shahadah", "why islam", "preservation of the quran", "birmingham manuscript", "qiraat", "challenge of the quran", "tahaddi", "ijaz", "jubayr ibn mutim", "prophecies", "romans", "abu lahab", "adi ibn hatim", "al-ikhlas", "seven dominoes", "4:82", "15:9", "becoming muslim", "yaqin", "ikhtilaf"]),
        ]),
        library("DOING DAʿWAH", .domino, [
            .new("DominoDawahView", "Say This, Not That", "dawah",
                 ["dawah", "da'wah", "how to give dawah", "adab", "debate", "jidal", "hikmah", "basirah", "balagh", "16:125", "28:56", "convey from me even one ayah", "red camels", "i don't know", "doubts", "roleplay", "exercises", "common mistakes", "talking to christians", "overclaiming"]),
        ]),
    ]

    static let libraryGroups: [IslamArticleGroup] = storiesGroups + companionsGroups + religionsGroups + preservationGroups + hadithScienceGroups + dominoGroups
    // END LIBRARY GROUPS

    static func groups(for home: IslamArticleHome) -> [IslamArticleGroup] {
        switch home {
        case .pillars: return pillarsGroups
        case .guides: return guidesGroups
        case .proving: return provingGroups
        // The stories, then the prophets' own pages (the library's Prophets view).
        case .stories: return storiesGroups + prophetGroups
        case .companions: return companionsGroups
        case .religions: return religionsGroups
        case .preservation: return preservationGroups
        case .hadithScience: return hadithScienceGroups
        case .domino: return dominoGroups
        }
    }

    /// Every article once, under the home that owns it: a library's borrowed rows are counted where
    /// they live. (Once by id: Stories of the Prophets lists Muhammad's page in two of its own groups.)
    static let all: [IslamArticleEntry] = {
        var seen: Set<String> = []
        let owned = (pillarsGroups + guidesGroups + provingGroups).flatMap(\.entries)
            + (libraryGroups + prophetGroups).flatMap { group in group.entries.filter { $0.home == group.home } }
        return owned.filter { seen.insert($0.id).inserted }
    }()

    /// The article ids each home LISTS, its own and the ones it borrows: what a search scoped to that
    /// home covers (`covers`), so Refuting Religions' search finds Answering Christianity.
    static let members: [IslamArticleHome: Set<String>] = Dictionary(uniqueKeysWithValues: IslamArticleHome.allCases.map { home in
        (home, Set(groups(for: home).flatMap { $0.entries.map(\.id) }))
    })

    /// The article ids in each group, by the group's id ("religions/THE PEOPLE OF THE BOOK"): what the
    /// Topics filter admits (`IslamSearchFilters.admits`), borrowed rows included.
    static let groupMembers: [String: Set<String>] = Dictionary(
        IslamArticleHome.allCases.flatMap(groups(for:)).map { ($0.id, Set($0.entries.map(\.id))) },
        uniquingKeysWith: { a, b in a.union(b) })

    /// Whether a search over `homes` reaches this article: its own home, or a library that lists it.
    static func covers(_ homes: Set<IslamArticleHome>, _ entry: IslamArticleEntry) -> Bool {
        homes.contains(entry.home) || homes.contains { members[$0]?.contains(entry.id) == true }
    }

    static let byID: [String: IslamArticleEntry] = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })

    /// The index row a page with no row of its own is filed under for search: the page that leads to
    /// it. The ten Qiraat imams' and twenty narrators' pages and the Riwayah Statistics page open from The
    /// 10 Qiraat; the Tajweed Foundations pages from Tajweed. Their text is in the corpus (2026-11-28,
    /// Abu: "Double check this for everything": a search must reach every page), and a result is
    /// filed, filtered and ordered as its parent is, but opens the page itself.
    static func parentID(of id: String) -> String? {
        guard byID[id] == nil else { return nil }
        if id.hasPrefix("QiraahMaster") || id.hasPrefix("RiwayahNarrator") || id == "QiraatTextAnalysisView" {
            return "QiraatView"
        }
        if id.hasPrefix("Tajweed") { return "TajweedView" }
        return nil
    }

    /// The row a search files an article under: its own, or its parent's (`parentID`).
    static func searchEntry(for id: String) -> IslamArticleEntry? {
        byID[id] ?? parentID(of: id).flatMap { byID[$0] }
    }

    private static let byLinkKey: [String: IslamArticleEntry] = Dictionary(all.map { ($0.linkKey.lowercased(), $0) }, uniquingKeysWith: { a, _ in a })

    /// The article a shared link names: its `linkKey`, or the catalog id itself ("ShahadahView"),
    /// which a hand-written link may carry. Case is ignored: a link is retyped and autocorrected.
    static func entry(linkKey: String) -> IslamArticleEntry? {
        byLinkKey[linkKey.lowercased()] ?? byID[linkKey] ?? all.first { $0.id.caseInsensitiveCompare(linkKey) == .orderedSame }
    }

    /// Index position per article id (result order) and the folded title+group+aliases haystack per
    /// id: both used to be rebuilt on every keystroke (Performance Guide, Phase 6 step 10).
    static let order: [String: Int] = Dictionary(all.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { a, _ in a })
    static let foldedHaystacks: [String: String] = Dictionary(
        all.map { ($0.id, IslamArticles.fold(([$0.title, $0.group] + $0.aliases).joined(separator: " "))) },
        uniquingKeysWith: { a, _ in a }
    )
    /// The title and aliases alone, folded: what an article is NAMED for, which a passage of it may
    /// lend a query of several words (`IslamSearchQuery.fit`). The index group stays out: it names a
    /// shelf of articles, not this one.
    static let foldedNames: [String: String] = Dictionary(
        all.map { ($0.id, IslamArticles.fold(([$0.title] + $0.aliases).joined(separator: " "))) },
        uniquingKeysWith: { a, _ in a }
    )
    /// Each row's title and aliases folded for spelling (`SpellingFold`), so "yousuf", "ibraheem"
    /// and "dawood" reach Yusuf, Ibrahim and Dawud. The section name stays out: it is a heading, and
    /// folding it would make every row in a section answer to it.
    static let spellings: [String: SpellingFold.Entry] = Dictionary(
        all.map { ($0.id, SpellingFold.Entry(names: [$0.title] + $0.aliases)) },
        uniquingKeysWith: { a, _ in a }
    )

    /// The article's index screen, told to push the article as it appears (`ArticleAutoOpen`). Before
    /// iOS 16 there is no `navigationDestination(isPresented:)`, so the article opens directly.
    @MainActor
    static func homeDestination(_ home: IslamArticleHome, opening request: IslamArticleOpenRequest) -> AnyView {
        #if os(iOS)
        if #available(iOS 16.0, *) {
            switch home {
            case .pillars: return AnyView(PillarsView(openArticle: request))
            case .guides: return AnyView(GuidesView(openArticle: request))
            case .proving: return AnyView(ProvingIslamView(openArticle: request))
            default: return AnyView(IslamLibraryView(home: home, openArticle: request))
            }
        }
        #endif
        return destination(id: request.id, section: request.section, long: request.long)
    }

    /// The article page. With a `section`, the page scrolls to that heading as it appears (see
    /// `ArticleHeader` and `selectableArticleList`). `order` is the index the row sits in, the pages its
    /// Previous | Next pair walks (`ArticlePager`); nil walks the article's own home.
    @MainActor
    static func destination(_ entry: IslamArticleEntry, section: String? = nil,
                            order: ArticleReadingOrder? = nil) -> AnyView {
        destination(id: entry.id, section: section, order: order)
    }

    /// `long` opens the page in full whatever the setting: a search hit in words only the full article
    /// has (ArticleLength.swift).
    ///
    /// On the phone every article opens inside an `ArticlePager`, so the Previous | Next pair at its foot
    /// turns to the next page in place, the way the surah reader turns surahs (Abu, 2026-11-26: "For
    /// every article add a [previous] and next button at the bottom and don't make it open a new page").
    @MainActor
    static func destination(id: String, section: String? = nil, long: Bool = false,
                            order: ArticleReadingOrder? = nil) -> AnyView {
        #if os(iOS)
        guard IslamArticles.has(id) else { return notFound }
        return AnyView(ArticlePager(id: id, order: order ?? .home(of: id), section: section, long: long))
        #else
        guard let view = IslamArticles.destination(for: id) else { return notFound }
        return page(view, id: id, section: section, long: long)
        #endif
    }

    @MainActor
    private static var notFound: AnyView {
        AnyView(EmptyStateView(AppLanguage.article("Article not found"), symbol: "doc.text.magnifyingglass", size: .page))
    }

    /// One article page with its landing: the heading it opens on, and whether it opens in full. The
    /// pager draws each page it turns to through this too.
    @MainActor
    static func page(_ view: AnyView, id: String, section: String?, long: Bool) -> AnyView {
        // Declared open by id, so a `door` row further down the stack that leads back here greys
        // out (`ArticleDoorRow`): articles that cite each other could be pushed without end.
        if let section, !section.isEmpty {
            return AnyView(view.environment(\.articleScrollTarget, section).environment(\.articleOpensLong, long)
                .openScreen(.islamArticle, id: id))
        }
        // Cleared, not left unset: the environment carries down the navigation stack, so an article
        // pushed without a section from one opened on "SUMMARY" (a door row, an OTHER ARTICLES result)
        // inherited that heading, opened hidden and landed on its OWN "SUMMARY" instead of the top.
        return AnyView(view.environment(\.articleScrollTarget, nil).openScreen(.islamArticle, id: id))
    }
}

// MARK: - Previous and Next

/// The pages an article's Previous | Next pair walks, in order: the index the article was opened from,
/// its groups read straight through, so Next from Hajj is Belief in Allah the way the index lists it.
struct ArticleReadingOrder: Equatable {
    let ids: [String]

    /// The rows of `groups` in their order, each article once (Stories of the Prophets lists Muhammad's
    /// page in two of its groups).
    init(_ groups: [IslamArticleGroup]) {
        var seen: Set<String> = []
        ids = groups.flatMap(\.entries).map(\.id).filter { seen.insert($0).inserted }
    }

    /// The index an article lives in, for a page opened from anywhere else (a search result, a door, a
    /// citation): its home's groups. A prophet's own page walks the 25 prophets, the list Stories of the
    /// Prophets shows it in; a story walks the stories. An id no index lists walks nothing.
    static func home(of id: String) -> ArticleReadingOrder {
        if IslamArticleCatalog.prophetGroups.contains(where: { $0.entries.contains { $0.id == id } }) {
            return ArticleReadingOrder(IslamArticleCatalog.prophetGroups)
        }
        guard let entry = IslamArticleCatalog.byID[id] else { return ArticleReadingOrder([]) }
        return ArticleReadingOrder(entry.home == .stories ? IslamArticleCatalog.storiesGroups
                                                          : IslamArticleCatalog.groups(for: entry.home))
    }

    /// The pages either side of `id`; nil past either end. Both nil when the order does not hold it.
    func neighbours(of id: String) -> (previous: IslamArticleEntry?, next: IslamArticleEntry?) {
        guard let index = ids.firstIndex(of: id) else { return (nil, nil) }
        let previous = index > ids.startIndex ? IslamArticleCatalog.byID[ids[index - 1]] : nil
        let next = index + 1 < ids.endIndex ? IslamArticleCatalog.byID[ids[index + 1]] : nil
        return (previous, next)
    }

    /// Whether the pair has anywhere to go: the order holds this page and at least one other. The pair
    /// shows on that, not on THIS page having a neighbour, so the first and last pages keep both slots
    /// with the dead one dimmed (the surah reader's rule, see `ArticlePagePair`).
    func walks(_ id: String) -> Bool { ids.count > 1 && ids.contains(id) }
}

/// What an article's foot needs to turn the page: which page the pager is showing, its neighbours, and
/// the turn itself. Set by `ArticlePager`, read by `ArticlePagerSection`.
struct ArticlePageTurn {
    /// A page either side: what the pair says under Previous or Next, and the id it turns to.
    struct Neighbour {
        let id: String
        let title: String
    }

    /// The page on show. The pair draws only on that page, so an article drawn some other way inside a
    /// pager's environment (a pushed screen inherits it) never shows a pair that turns a page it is not.
    let current: String
    let previous: Neighbour?
    let next: Neighbour?
    let turn: (String) -> Void
}

private struct ArticlePageTurnKey: EnvironmentKey {
    static let defaultValue: ArticlePageTurn? = nil
}

extension EnvironmentValues {
    var articlePageTurn: ArticlePageTurn? {
        get { self[ArticlePageTurnKey.self] }
        set { self[ArticlePageTurnKey.self] = newValue }
    }
}

#if os(iOS)
/// One article at a time, turned in place: the pair at the foot of the page swaps the page for its
/// neighbour in the index rather than pushing it, and Back still returns to the index, the way the surah
/// reader swaps surahs (`navigateToSurah`) and a hadith chapter swaps chapters.
///
/// The page is rebuilt whole on a turn (`.id`), so it opens at its literal top with its own short or full
/// version, search bar and title, as if it had been opened from the index. Only the first page keeps the
/// landing it was opened with (a heading from a search result, the full version for a hit only it has).
struct ArticlePager: View {
    let order: ArticleReadingOrder
    let section: String?
    let long: Bool

    @State private var current: String
    /// Set at the first turn: the landing belonged to the page that was opened, not to the ones after it.
    @State private var turned = false
    @State private var counted: String?

    init(id: String, order: ArticleReadingOrder, section: String?, long: Bool) {
        self.order = order
        self.section = section
        self.long = long
        _current = State(initialValue: id)
    }

    var body: some View {
        let neighbours = order.neighbours(of: current)
        Group {
            if let view = IslamArticles.destination(for: current) {
                IslamArticleCatalog.page(view, id: current, section: turned ? nil : section, long: !turned && long)
            }
        }
        .environment(\.articlePageTurn, order.walks(current)
            ? ArticlePageTurn(current: current,
                              previous: neighbours.previous.map { .init(id: $0.id, title: $0.title) },
                              next: neighbours.next.map { .init(id: $0.id, title: $0.title) },
                              turn: turn)
            : nil)
        // Each page read is counted once, the ones turned to included (`UsageLog`).
        .onAppear {
            guard counted != current else { return }
            counted = current
            UsageLog.count(.article(current))
        }
        .id(current)
    }

    private func turn(to id: String) {
        guard id != current, IslamArticles.has(id) else { return }
        Settings.shared.hapticFeedback()
        turned = true
        current = id
    }
}

/// The same in-place turning for pages that are not catalog articles: a prophecy, a miracle of the
/// Prophet, a sunnah. `pages` is the library's own order and `page` draws one by its id; each page ends
/// in an `ArticlePagerSection` naming that id.
struct ArticleSequencePager<Page: View>: View {
    let pages: [ArticlePageTurn.Neighbour]
    let page: (String) -> Page

    @State private var current: String

    init(id: String, pages: [ArticlePageTurn.Neighbour], @ViewBuilder page: @escaping (String) -> Page) {
        self.pages = pages
        self.page = page
        _current = State(initialValue: id)
    }

    var body: some View {
        let index = pages.firstIndex { $0.id == current }
        page(current)
            .environment(\.articlePageTurn, index.flatMap { at in
                pages.count > 1 ? ArticlePageTurn(current: current,
                                                  previous: at > 0 ? pages[at - 1] : nil,
                                                  next: at + 1 < pages.count ? pages[at + 1] : nil,
                                                  turn: turn) : nil
            })
            .id(current)
    }

    private func turn(to id: String) {
        guard id != current, pages.contains(where: { $0.id == id }) else { return }
        Settings.shared.hapticFeedback()
        current = id
    }
}
#endif

/// The foot of every catalog article: Previous | Next, the surah reader's pair (`surahNavigationButtonPair`),
/// turning the page in place. `ArticleSourcesSection`, the last section of every article, draws it, so no
/// page has to remember to. Nothing outside a pager, and nothing on the watch.
struct ArticlePagerSection: View {
    @Environment(\.articlePageTurn) private var pageTurn
    let article: String

    var body: some View {
        #if os(iOS)
        if let pageTurn, pageTurn.current == article {
            Section {
                ArticlePagePair(pageTurn: pageTurn)
            }
        }
        #endif
    }
}

#if os(iOS)
/// Previous on the left, Next on the right, each with the neighbour's title under it. BOTH slots always
/// render: at the index's ends the dead direction stays, dimmed, with "First Article" / "Last Article"
/// where a title would be, so it reads as "nothing before this" and not as a missing button
/// (`reader-prev-next-pair`). Plain buttons, one per slot: two links in one row would both fire.
private struct ArticlePagePair: View {
    @Environment(\.appearance) private var appearance
    let pageTurn: ArticlePageTurn

    var body: some View {
        HStack(spacing: 10) {
            slot(title: "Previous", target: pageTurn.previous, endNote: "First Article",
                 systemImage: "chevron.backward", trailing: false)
            slot(title: "Next", target: pageTurn.next, endNote: "Last Article",
                 systemImage: "chevron.forward", trailing: true)
        }
        .padding(.vertical, 2)
    }

    private func slot(title: String, target: ArticlePageTurn.Neighbour?, endNote: String,
                      systemImage: String, trailing: Bool) -> some View {
        Button {
            if let target { pageTurn.turn(target.id) }
        } label: {
            HStack(spacing: 10) {
                if !trailing { chevron(systemImage, enabled: target != nil) }

                VStack(alignment: trailing ? .trailing : .leading, spacing: 2) {
                    Text(verbatim: AppLanguage.article(title))
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(target != nil ? .primary : .secondary)

                    Text(verbatim: AppLanguage.article(target?.title ?? endNote))
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(trailing ? .trailing : .leading)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, alignment: trailing ? .trailing : .leading)

                if trailing { chevron(systemImage, enabled: target != nil) }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(target == nil)
        .opacity(target == nil ? 0.55 : 1)
        .accessibilityLabel(Text(verbatim: AppLanguage.article(target.map { "\(title): \($0.title)" } ?? endNote)))
    }

    /// The chevron in a soft accent disc, the surah reader's `surahNavigationChevron`.
    private func chevron(_ systemImage: String, enabled: Bool) -> some View {
        Image(systemName: systemImage)
            .font(.footnote.weight(.bold))
            .foregroundColor(enabled ? appearance.accent : .secondary)
            .frame(width: 28, height: 28)
            .background(Circle().fill((enabled ? appearance.accent : Color.secondary).opacity(0.16)))
    }
}
#endif

// MARK: - Index rows

/// What leads a row in a resource's list of pages (Design Grammar section 9, Abu's pick of 2026-12-13,
/// "by meaning"): a number where the library is read in order (the six libraries, Proving Islam), the
/// group's symbol where you look things up (Pillars, How-To, the Sunnahs, the signs libraries).
enum ResourceRowLeading {
    /// The page's place in a library read in order ("chapter 9" means one page wherever it is said).
    case number(Int)
    /// The page's group symbol, in a library you look things up in.
    case symbol(String)
}

/// One page in a resource's list (Pillars & Beliefs, How-To Guides, the reading libraries, Proving Islam,
/// the Sunnahs and the signs libraries): the same row on every one of them (Design Grammar section 9).
/// A 32 pt tile in the chip's gradient carrying the page's number or its group's symbol, the title in
/// subheadline semibold and the primary colour, the page's Arabic name at the trailing edge, one caption,
/// then its tags.
struct ResourcePageRowLabel: View {
    @Environment(\.appearance) private var appearance

    let leading: ResourceRowLeading
    let title: String
    var arabic: String? = nil
    var caption: String? = nil
    var tags: [ProphetFacts.Tag] = []
    /// Where a borrowed page lives ("PILLARS & BELIEFS"), for a row that opens another resource's page.
    var livesIn: String? = nil
    /// How many pages the row opens onto (Miracles of the Quran's categories), as a trailing `CountPill`.
    var count: Int? = nil

    static let tileSize: CGFloat = 32

    #if os(watchOS)
    /// The watch's one index row. The caption, the tags and where a page lives stay on the phone.
    var body: some View {
        WatchIndexRow(title, arabic: arabic) {
            switch leading {
            case .number(let number): WatchLessonMark(number: number, done: false)
            case .symbol(let symbol): AccentIconChip(systemImage: symbol)
            }
        }
    }
    #else
    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            leadingTile

            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(verbatim: title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let arabic {
                        Spacer(minLength: 6)
                        Text(verbatim: arabic.shownTashkeel)
                            .arabicName(.subheadline, weight: .medium)
                            .foregroundColor(appearance.accent)
                    }
                }

                if let caption, !caption.isEmpty {
                    Text(verbatim: caption)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if !tags.isEmpty {
                    LibraryTagFlow(tags: tags)
                        .padding(.top, 3)
                }

                if let livesIn {
                    Text(verbatim: livesIn.uppercased())
                        .font(.caption2.weight(.bold))
                        .foregroundColor(appearance.accent)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(ChipShape(.caption2).fill(appearance.accent.opacity(0.14)))
                        .padding(.top, 1)
                }
            }

            if let count {
                Spacer(minLength: 8)
                CountPill(count: count)
            }
        }
        .padding(.vertical, 3)
    }

    @ViewBuilder
    private var leadingTile: some View {
        switch leading {
        case .number(let number):
            Text(String(format: "%02d", number))
                .font(.system(.subheadline, design: .rounded).weight(.bold))
                .monospacedDigit()
                .foregroundColor(.white)
                .frame(width: Self.tileSize, height: Self.tileSize)
                .background(
                    RoundedRectangle(cornerRadius: Self.tileSize * 0.28, style: .continuous)
                        .fill(LinearGradient(colors: [appearance.accent.opacity(0.95), appearance.accent.opacity(0.65)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                )
                .accessibilityLabel("Chapter \(number)")
        case .symbol(let symbol):
            AccentIconChip(systemImage: symbol, size: Self.tileSize)
        }
    }
    #endif
}

/// The index screens' sections, drawn from the catalog: one `Section` per group, one navigation row per
/// article, each a `ResourcePageRowLabel` under a `ResourceSectionHeader`.
struct IslamArticleIndexSections: View {
    @Environment(\.appearance) private var appearance

    let groups: [IslamArticleGroup]
    /// The folded groups (`IslamArticleGroup.foldedCount`) the reader opened. Held by the index screen,
    /// so a search and back finds them as they were, and so "Scroll To Article" can open the group its
    /// row is folded into.
    @Binding var unfolded: Set<String>

    init(groups: [IslamArticleGroup], unfolded: Binding<Set<String>> = .constant([])) {
        self.groups = groups
        self._unfolded = unfolded
    }

    #if os(watchOS)
    @State private var openGroups = WatchOpenGroups()

    /// A row a group, its pages opening under it. The group's row carries the symbol, so the pages are
    /// names alone.
    var body: some View {
        let order = ArticleReadingOrder(groups)
        let first = groups.first?.id
        ForEach(groups) { group in
            WatchIndexGroup(title: ArticleContents.title(group.title), systemImage: group.systemImage, count: group.entries.count,
                            isOpen: openGroups.contains(group.id, first: first)) {
                openGroups.toggle(group.id, first: first)
            } rows: {
                ForEach(group.entries) { entry in
                    NavigationLink(destination: LazyDestination { IslamArticleCatalog.destination(entry, order: order) }) {
                        WatchIndexRow(AppLanguage.article(entry.title), arabic: LibraryTags.arabic(for: entry.id))
                    }
                }
            }
        }
    }
    #else
    var body: some View {
        // The pages an article opened here turns through: this index, in its order.
        let order = ArticleReadingOrder(groups)
        ForEach(groups) { group in
            let folded = group.foldedCount.map { $0 < group.entries.count && !unfolded.contains(group.id) } ?? false
            Section(header: ResourceSectionHeader(group.title, count: group.entries.count, icon: group.systemImage)) {
                ForEach(folded ? Array(group.entries.prefix(group.foldedCount ?? 0)) : group.entries) { entry in
                    row(entry, icon: group.systemImage, order: order)
                }

                if group.foldedCount.map({ $0 < group.entries.count }) == true {
                    ShowMoreRow(expanded: Binding(
                        get: { !folded },
                        set: { open in
                            if open { _ = unfolded.insert(group.id) } else { _ = unfolded.remove(group.id) }
                        }
                    ), total: group.entries.count, noun: group.rowNoun)
                }
            }
        }
    }

    /// One index row: the resource page row every library shares (`ResourcePageRowLabel`). These
    /// indexes used to be bare text in two sizes (until 2026-09-19), then a chip with THE BASICS in the
    /// accent; since 2026-12-13 every title is the primary colour, as on every other library, and the
    /// accent stays for what can be tapped inside a row.
    @ViewBuilder
    private func row(_ entry: IslamArticleEntry, icon: String, order: ArticleReadingOrder) -> some View {
        let link = NavigationLink(destination: LazyDestination { IslamArticleCatalog.destination(entry, order: order) }) {
            // The pages of these indexes are looked up, not read in order (Design Grammar section 9).
            // A prophet's row carries his Arabic name and his tags, an answer to another faith its
            // own (`LibraryTags`, 2026-11-24): "so I can see each prophet together".
            ResourcePageRowLabel(leading: .symbol(icon),
                                 title: AppLanguage.article(entry.title),
                                 arabic: LibraryTags.arabic(for: entry.id),
                                 tags: LibraryTags.tags(for: entry.id))
        }
        .id(entry.listID)

        link.islamArticleRowActions(title: entry.title, copyText: nil, onScrollTo: nil)
    }
    #endif
}

/// The one "show more" row of the Islam tab (Design Grammar section 9): "Show All 25 Prophets" under a
/// folded list, "Show Fewer" once it is open, the arrow leading, in the accent. The Quran themes' "Show
/// All" row, so every folded list on every screen reads alike. The screen is an article screen, so the
/// words read English with its rows (`AppLanguage.article`).
struct ShowMoreRow: View {
    @Environment(\.appearance) private var appearance

    @Binding var expanded: Bool
    let total: Int
    /// What the list holds, plural ("Prophets", "Prophecies").
    let noun: String
    /// On a translated screen, where the header above has the count: "Show All" in the interface's language.
    var translated = false

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            withAnimation(.easeInOut) { expanded.toggle() }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: expanded ? "chevron.up.circle" : "chevron.down.circle")
                    .font(WatchMetric.pick(Font.subheadline, watch: Font.caption2))
                    .accessibilityHidden(true)

                Text(verbatim: translated ? (expanded ? String(localized: "Show Fewer") : String(localized: "Show All"))
                                          : expanded ? AppLanguage.article("Show Fewer")
                                                     : AppLanguage.article("Show All \(total) \(noun)"))
                    .font(WatchMetric.pick(Font.subheadline, watch: Font.caption2).weight(.semibold))

                Spacer()
            }
            .foregroundColor(appearance.accent)
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Section anchors

/// A section header inside an article that a search result can scroll to. Every article section is
/// `Section(header: ArticleHeader("HEADING"))`: the same `Text` the pages always drew, with an id
/// the page's `ScrollViewReader` (installed by `selectableArticleList`) can find. The corpus builder
/// reads these headings too (build_islam_corpus.py's SECTION_RE), so the heading a search result
/// names is the heading the page scrolls to.
struct ArticleHeader: View {
    let title: String

    init(_ title: String) { self.title = title }

    var body: some View {
        #if os(iOS)
        Text(quranicInline: title.articleDisplayDigits, size: UIFont.preferredFont(forTextStyle: .footnote).pointSize, relativeTo: .footnote)
            .background(ArticleHeaderProbe(heading: title))
            .id(Self.anchorID(title))
        #else
        Text(title.articleDisplayDigits)
            .id(Self.anchorID(title))
        #endif
    }

    static func anchorID(_ heading: String) -> String { "articleSection_\(heading)" }
}

extension View {
    /// Marks where a passage of a page built at runtime begins, so its own search bar can land there
    /// (`IslamArticle.PagePassage.anchor`): what `ArticleHeader` is to a catalog article, for a row or
    /// a header the page draws its own way. Goes on a section's header, or on the outermost view of
    /// the row.
    func articleAnchor(_ key: String) -> some View {
        #if os(iOS)
        background(ArticleHeaderProbe(heading: key))
            .id(ArticleHeader.anchorID(key))
        #else
        id(ArticleHeader.anchorID(key))
        #endif
    }
}

/// The scroll to a section heading: three plain jumps a fifth of a second apart, then the exact offset.
/// A List measures its rows as they come on screen, so `scrollTo` aims at ESTIMATED row heights; an
/// animated scroll keeps measuring rows on its way and lands a section early or late on a long page
/// (Abu: a result "doesn't scroll to the right place"), while a jump lands, lets the rows around the
/// target measure, and the next jump corrects from a consistent layout. Even then `scrollTo` puts the
/// section's first ROW at the top and leaves the heading itself under the navigation bar, so the last
/// word goes to `ArticleScrollHandle.settle`, which reads the heading's measured frame and sets the
/// offset that shows it `topPadding` points below the bar.
///
/// All of it happens behind `ArticleScrollHandle.isLanding`, which the page reads to stay hidden
/// until the last settle, then fades in on the heading. Shown, the landing was two moves: the jumps
/// left the heading under the bar and the settle then pulled the page back down to it (Abu,
/// 2026-10-27: "it scrolls down properly yay but then it scrolls up a little bit too").
enum ArticleScroll {
    static let topPadding: CGFloat = 16

    static func land(on heading: String, proxy: ScrollViewProxy, after delay: Double, handle: ArticleScrollHandle?) {
        let id = ArticleHeader.anchorID(heading)
        let landing = handle?.beginLanding()
        for step in 0..<3 {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay + Double(step) * 0.2) {
                proxy.scrollTo(id, anchor: .top)
                guard step == 2 else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    handle?.settle(on: heading, padding: topPadding)
                }
                // Settled a second time before the page shows: on a page's first open the rows
                // around the heading can still be measuring at the first settle, and one that
                // changes height after it moves the heading again (the first open of a fresh
                // install ended with the heading under the bar).
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    handle?.settle(on: heading, padding: topPadding)
                    if let landing { handle?.endLanding(landing) }
                }
            }
        }
    }
}

/// The page's UIKit handle for the landing: the header views by heading, registered by
/// `ArticleHeaderProbe` from inside the List, so `settle` can place a heading from its ACTUAL frame
/// instead of from what `ScrollViewProxy.scrollTo` makes of a section header. One per page, handed to
/// the headers through `articleScrollHandle`.
final class ArticleScrollHandle: ObservableObject {
    /// True from the start of a landing to its last settle: the page stays hidden meanwhile, so the
    /// reader sees it once, already on the heading (see `ArticleScroll`).
    @Published private(set) var isLanding = false
    /// Whether a landing has finished on this page. A page opened ON a section hides from its first
    /// frame until then, before its own landing has even begun.
    @Published private(set) var hasLanded = false
    /// Set once the page has asked for its opening landing, so coming back to it (Back from a page it
    /// pushed, a tab switch) does not yank the reader back to the section they searched for.
    var openingLandingRequested = false
    /// The latest landing. Only it may end the hiding; an earlier one it overtook does not.
    private var landingGeneration = 0
    /// The version of the page on screen, for a page written twice (ArticleLength.swift): the
    /// setting's when the page opens, then the switch's. Here because the page's search moves it too: a
    /// hit only the full article has opens the full article before it lands.
    @Published var length: ArticleLength = .preferred

    func beginLanding() -> Int {
        landingGeneration += 1
        let generation = landingGeneration
        isLanding = true
        // Never left hidden: if a landing is cut short (the page closed mid-way), this lets go anyway.
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            self?.endLanding(generation)
        }
        return generation
    }

    func endLanding(_ generation: Int) {
        guard generation == landingGeneration, isLanding else { return }
        isLanding = false
        hasLanded = true
    }

    #if os(iOS)
    private final class Weak {
        weak var view: UIView?
        init(_ view: UIView) { self.view = view }
    }

    private var headers: [String: Weak] = [:]

    func register(_ view: UIView, heading: String) {
        headers[heading] = Weak(view)
    }
    #endif

    /// Sets the scroll offset that shows `heading` `padding` points below the top of the visible area.
    /// Nothing happens while the heading is off screen (its view is not laid out), which is why the
    /// jumps in `ArticleScroll.land` come first.
    func settle(on heading: String, padding: CGFloat) {
        #if os(iOS)
        guard let header = headers[heading]?.view, header.window != nil else { return }
        var ancestor = header.superview
        while let candidate = ancestor, !(candidate is UIScrollView) { ancestor = candidate.superview }
        guard let scrollView = ancestor as? UIScrollView else { return }
        let top = header.convert(CGPoint.zero, to: scrollView).y
        let inset = scrollView.adjustedContentInset
        let minY = -inset.top
        let maxY = max(minY, scrollView.contentSize.height + inset.bottom - scrollView.bounds.height)
        let y = min(max(top - inset.top - padding, minY), maxY)
        scrollView.setContentOffset(CGPoint(x: scrollView.contentOffset.x, y: y), animated: false)
        #endif
    }
}

private struct ArticleScrollHandleKey: EnvironmentKey {
    static let defaultValue: ArticleScrollHandle? = nil
}

extension EnvironmentValues {
    /// The page's `ArticleScrollHandle`, set by `selectableArticleList` for the headers inside the page.
    var articleScrollHandle: ArticleScrollHandle? {
        get { self[ArticleScrollHandleKey.self] }
        set { self[ArticleScrollHandleKey.self] = newValue }
    }
}

#if os(iOS)
/// A drawing-free UIView behind a section heading, registered with the page's handle once it is in the
/// window: the heading's measured frame, for `ArticleScrollHandle.settle`.
private struct ArticleHeaderProbe: UIViewRepresentable {
    @Environment(\.articleScrollHandle) private var handle

    let heading: String

    func makeUIView(context: Context) -> ProbeView {
        let view = ProbeView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ view: ProbeView, context: Context) {
        view.heading = heading
        view.handle = handle
    }

    final class ProbeView: UIView {
        var heading = ""
        weak var handle: ArticleScrollHandle?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil { handle?.register(self, heading: heading) }
        }
    }
}
#endif

/// One block of article prose, as data. The largest articles (Phase 6 step 3 of the Performance Guide)
/// keep their sections in a `static let [ArticleSection]` rendered by `ArticleSectionsView`, so the List
/// gets a keyed `ForEach` tree whose rows are built as they scroll in, instead of a 200-leaf static
/// tuple that SwiftUI materialises in full when the page opens. The spellings are fixed: the corpus
/// builder (Scripts/build_islam_corpus.py) and the quote audit (Scripts/audit_islam_quotes.py) read
/// `.text(`, `.markdown(`, `.quote(text:`, `.ayah(`, `.hadith(` and `ArticleSection("HEADING"` straight
/// out of the source.
enum ArticleBlock {
    /// Plain prose, drawn with `ArticleParagraph(verbatim:)`.
    case text(String)
    /// Prose with inline **bold** terms, drawn through `ArticleParagraph(articleMarkdown:)`.
    case markdown(String)
    /// A `ScriptureQuote`, same arguments: the words of scholars and anything the packs do not
    /// carry, as written.
    case quote(text: String, arabic: String? = nil, dimmed: Bool = false)
    /// A Quran quote by reference (`ScriptureQuote(quran:words:)`): the words come from the Quran
    /// the app ships, never from a copy in the article.
    case ayah(String, words: ClosedRange<Int>? = nil)
    /// A hadith by reference (`ScriptureQuote(hadith:cite:arabic:english:)`): the words come from
    /// the bundled collection's row, each side a token range, or literal where the article's
    /// wording is not the shelf's.
    case hadith(String, cite: String, arabic: ClosedRange<Int>? = nil, english: [ClosedRange<Int>] = [],
                text: String? = nil, arabicText: String? = nil)

    // The design blocks (ArticleDesign.swift, 2026-09-29). Every string here is prose the corpus
    // builder reads, spelled as these cases spell them.

    /// The "In short" card that opens a page.
    case lead(String)
    /// One numbered step, "3. Wash both **hands** ...", markdown.
    case step(String)
    /// One bullet, markdown ("•" optional).
    case bullet(String)
    /// A point set apart in a card with an icon and a title; markdown.
    case callout(String, title: String, icon: String = "lightbulb.fill")
    /// A term with its Arabic set large and its meaning (markdown) under it.
    case term(String, arabic: String, meaning: String)
    /// Number tiles.
    case stats([ArticleStat])
    /// A line drawn node by node (the messengers in order, a chain of causes).
    case chain([ArticleChainLink], caption: String? = nil)
    /// A chain of transmission drawn as the isnad diagram (IsnadDiagram.swift), with the caption that
    /// names its people in order: the words the corpus builder reads for it.
    case isnad(String, ArticleIsnad)
    /// A short list in one card under a heading; each item markdown.
    case checklist([String], title: String, icon: String = "checkmark.circle.fill")
    /// Two things side by side (two spellings, two claims); `correct` tints the right one of a right and wrong pair.
    case versus(ArticleVersus.Side, ArticleVersus.Side, quranic: Bool = true, correct: ArticleVersus.Correct? = nil)
    /// The scale of hadith grades (`HadithGradeLadder`).
    case gradeLadder
    /// The classes of report by how many carried it, counted at the narrowest point
    /// (`HadithCountLadder`).
    case countLadder
    /// One word of an ayah as the canonical readings say it, side by side in Arabic
    /// (`QiraatReadingsCard`): the ayah, which of its differences in the Qiraat table's order, and the
    /// bare skeleton the readings share, when they share one. The words come from the table.
    case readings(String, Int, rasm: String? = nil)
    /// A row that opens another page: an article, a prophecy, a site.
    case door(ArticleDoor)
    /// A prophet's facts card (`ProphetFactsCard`): his Arabic name and his tags, by his key in
    /// `ProphetFacts` ("musa"). Under SUMMARY on his first chapter (2026-11-24).
    case facts(String)
    /// Every surah and ayah that names him (`ProphetMentionsCard`), from the preprocessed table.
    case mentions(String)
    /// Where the dots and the vowel signs came from, drawn (`ScriptStagesCard`, ScriptHistoryDiagrams.swift):
    /// one phrase of 9:3 at each stage of the writing. iPhone only; its words live in `ScriptStage.all`.
    case scriptStages
    /// The outlines several letters shared before the dots, and the letters each stood for
    /// (`LetterShapesCard`). iPhone only; its words live in `LetterShape.all`.
    case letterShapes
    /// How the ten readings came to us, drawn (QiraatHistoryDiagrams.swift, 2026-12-08): the Prophet ﷺ,
    /// his Companions, the six cities and the ten imams (`QiraatJourneyCard`); the seven readers beside
    /// the seven aHruf (`SevenAndSevenCard`); the ten inside the Uthmanic copies inside the seven aHruf
    /// (`QiraatWithinAhrufCard`). iPhone only; the paragraphs beside them carry their words.
    case qiraatJourney
    case sevenAndSeven
    /// One, two, three, then seven: the steps of Sahih Muslim 821 (`AhrufStairCard`).
    case ahrufStair
    case qiraatWithinAhruf
    /// The seven kinds of difference with a word of the ten for each (`QiraatSevenKindsCard`), and how many
    /// places change the meaning, with who differs most from Hafs (`QiraatMeaningCard`). iPhone only.
    case sevenKinds
    case qiraatMeaning
    /// A picture, map or chart of `ArticleFigures` by its key (Figures/, 2026-12-21). iPhone only; a figure
    /// adds no words to the corpus, the paragraphs beside it carry them.
    case figure(String)
    /// A 3D model by its `HolySite` raw value: its picture, which opens the model (`HolySiteCard`). iPhone only.
    case holySite(String)

    // The diagrams of 2026-11-29 (ArticleDiagrams.swift; Abu: "I want more diagrams and explanations
    // and prettier stuff rather than a wall of text"). A view-based page writes the same arguments to
    // the card itself (`ArticleRootCard("salah")`, `ArticleTableCard(...)`), and the corpus builder
    // reads both spellings.

    /// Where an Arabic term comes from (`ArticleRootCard`): its root letters, what the root means,
    /// what the word means in the language and in Islam, and its sister words, by its key in
    /// `ArticleWordRoots` ("salah"). The words live once, in that table.
    case root(String)
    /// A small table under a title: the header cells, then each row's cells in the same order
    /// (`ArticleTableCard`). The first column names the row.
    case table(String, columns: [String], rows: [[String]], note: String? = nil)
    /// One thing and the kinds it divides into (`ArticleTreeCard`): the trunk, then a branch each.
    case tree(String, arabic: String? = nil, note: String? = nil, branches: [ArticleBranch])
    /// Events in order, each under its date or its stage (`ArticleTimelineCard`).
    case timeline([ArticleMoment], title: String? = nil)

    /// A row a view-based page draws in its own words, copied whole into its Diagrams version by the
    /// corpus builder (ArticleVisuals.swift): a video link, a door to a screen, a link to the web, a
    /// picture. Never written by hand: a data-backed page has `door` for these.
    case row(() -> AnyView)

    // The two versions (ArticleLength.swift, 2026-11-25): a block only one of them shows. Unwrapped by
    // `ArticleSection.shown(_:in:)` before any row is made; the corpus builder reads the mark.

    /// A block only the full article shows.
    indirect case longOnly(ArticleBlock)
    /// A block only the short version shows: the few lines that stand in for what it leaves out.
    indirect case shortOnly(ArticleBlock)
}

/// Where an article's `door` row goes. Articles are named by their catalog id, so a door can never
/// point at a page the catalog does not have without the corpus gate noticing (see
/// Scripts/build_islam_corpus.py, which checks every `.article(` door).
enum ArticleDoor {
    /// A Pillars & Beliefs, How-to or Proving Islam article, by its view-type id.
    case article(String)
    /// A Prophecies of the Prophet article, by its entry id (iOS; the watch draws nothing).
    case prophecy(String)
    /// A Miracles of the Quran article, by its slug in the miracles pack, with the title to show (the
    /// row must not load the pack just to draw itself).
    case miracle(String, title: String)
    /// A Miracles of the Prophets article, by its entry id.
    case prophetMiracle(String)
    /// One of the signs libraries, whole.
    case library(ArticleLibrary)
    /// The Proving Islam library itself.
    case provingIslam
    /// One of the six reading libraries (2026-11-24) whole, by its home (`IslamLibraryView`).
    case home(IslamArticleHome)
    /// A tool or another resource of the Islam tab, by its raw value there ("zakahCalculator"): iOS, and only
    /// where this app lists it.
    case resource(String)
    /// The Adhan tab's Fasting Tracker, where the app has that tab (iOS).
    case fastingTracker
    /// A page on the web.
    case link(String, title: String, subtitle: String)
}

/// The data-backed libraries a door can open whole: the three signs libraries, and the Sunnahs of
/// the Prophet (2026-10-26).
enum ArticleLibrary {
    case miraclesOfQuran, propheciesOfProphet, miraclesOfProphets, sunnahsOfProphet
}

struct ArticleSection {
    let heading: String
    /// The one version that shows this section, or nil for both (ArticleLength.swift).
    let only: ArticleLength?
    let blocks: [ArticleBlock]

    init(_ heading: String, only: ArticleLength? = nil, _ blocks: [ArticleBlock]) {
        self.heading = heading
        self.only = only
        self.blocks = blocks
    }
}

/// The sections of a data-backed article: one `Section(header: ArticleHeader(...))` each, the same
/// anchors a search result scrolls to, one row per block.
///
/// Two sections every article has are drawn as cards without the data saying so (2026-09-29): the
/// first paragraph of SUMMARY is the page's `ArticleLead`, and the first paragraph of IN SUMMARY its
/// `ArticleClosing`. The words are the same `.text` they always were.
struct ArticleSectionsView: View {
    let sections: [ArticleSection]

    /// The version on screen, for a page written twice (ArticleLength.swift).
    @Environment(\.articleLength) private var length

    var body: some View {
        // A door that leads nowhere on this platform, and a block or section the other version shows,
        // are left out HERE: every block that reaches a ForEach is exactly one row (see
        // `ArticleBlockView.body`). Rows keep their index in the article as their identity, so a switch
        // between the versions inserts and removes rows instead of redrawing every one.
        let shown = ArticleSection.shown(sections, in: length)
        // The switch between the versions first, above SUMMARY, and the page's contents under it: only
        // the sections that open the page have them (a page can draw its sections in two parts with
        // rows of its own between them).
        if shown.first?.heading == "SUMMARY" {
            ArticleLengthSection()
        }
        ForEach(shown, id: \.index) { section in
            Section(header: ArticleHeader(section.heading)) {
                let first = section.rows.first?.index
                ForEach(section.rows, id: \.index) { row in
                    ArticleBlockView(block: row.block, role: Self.role(heading: section.heading, isFirst: row.index == first))
                }
            }
        }
    }

    /// The first block a version shows of SUMMARY is the page's lead card, and of IN SUMMARY its
    /// closing card.
    static func role(heading: String, isFirst: Bool) -> ArticleBlockView.Role {
        guard isFirst else { return heading == "SUMMARY" ? .summary : .body }
        switch heading {
        case "SUMMARY": return .lead
        case "IN SUMMARY": return .closing
        default: return .body
        }
    }
}

struct ArticleBlockView: View {
    /// Where the block sits, for the two paragraphs a page's structure promotes to cards.
    enum Role {
        case body, lead, closing
        /// Under SUMMARY's lead card, where every row is a card on the page's own ground: a figure or the
        /// facts between two of them would otherwise be a grey row with square corners.
        case summary
    }

    let block: ArticleBlock
    var role: Role = .body

    var body: some View {
        // One view by its type: every paragraph, quote and card of every article is a List row made
        // here, and as a bare `switch` each was a row the List builds to count and re-inserts after
        // a scroll (see `OneRow`). The lead card's cell modifiers are restated on the row, since from
        // inside the container `ArticleLead`'s own never reach the cell.
        OneRow {
            switch block {
            case .text(let prose):
                switch role {
                case .lead: ArticleLead(prose)
                case .closing: ArticleClosing(prose)
                case .body, .summary:
                    ArticleParagraph(verbatim: prose)
                }
            case .markdown(let prose):
                ArticleParagraph(articleMarkdown: prose)
            case .quote(let text, let arabic, let dimmed):
                ScriptureQuote(text: text, arabic: arabic, dimmed: dimmed)
            case .ayah(let reference, let words):
                ScriptureQuote(quran: reference, words: words)
            case .hadith(let link, let cite, let arabic, let english, let text, let arabicText):
                ScriptureQuote(hadith: link, cite: cite, arabic: arabic, english: english, text: text, arabicText: arabicText)
            case .lead(let prose):
                // A lead with its key term in bold (a how-to guide's, carried into its Diagrams version
                // by the corpus builder) keeps the bold: plain, its asterisks would be drawn.
                prose.contains("**") ? ArticleLead(articleMarkdown: prose) : ArticleLead(prose)
            case .step(let prose):
                ArticleStep(prose)
            case .bullet(let prose):
                ArticleBullet(prose)
            case .callout(let prose, let title, let icon):
                ArticleCallout(prose, title: title, systemImage: icon)
            case .term(let term, let arabic, let meaning):
                ArticleTermCard(term, arabic: arabic, meaning: meaning)
            case .stats(let stats):
                ArticleStatGrid(stats)
            case .chain(let links, let caption):
                ArticleChainDiagram(links, caption: caption)
            case .isnad(let caption, let isnad):
                ArticleIsnadCard(caption, isnad: isnad)
            case .checklist(let items, let title, let icon):
                ArticleChecklist(items, title: title, systemImage: icon)
            case .versus(let left, let right, let quranic, let correct):
                ArticleVersus(left, right, quranic: quranic, correct: correct)
            case .gradeLadder:
                HadithGradeLadder()
            case .countLadder:
                HadithCountLadder()
            case .readings(let reference, let index, let rasm):
                QiraatReadingsCard(reference: reference, index: index, rasm: rasm)
            case .door(let door):
                ArticleDoorRow(door: door)
            case .facts(let key):
                if let facts = ProphetFacts.named(key) { ProphetFactsCard(facts: facts, isCard: role == .summary) }
            case .mentions(let key):
                if let facts = ProphetFacts.named(key) { ProphetMentionsCard(facts: facts) }
            #if os(iOS)
            case .scriptStages:
                ScriptStagesCard()
            case .letterShapes:
                LetterShapesCard()
            case .qiraatJourney:
                QiraatJourneyCard()
            case .sevenAndSeven:
                SevenAndSevenCard()
            case .ahrufStair:
                AhrufStairCard()
            case .qiraatWithinAhruf:
                QiraatWithinAhrufCard()
            case .sevenKinds:
                QiraatSevenKindsCard()
            case .qiraatMeaning:
                QiraatMeaningCard()
            case .figure(let key):
                ArticleFigureCard(key)
            case .holySite(let key):
                HolySiteCard(key)
            #else
            case .scriptStages, .letterShapes, .qiraatJourney, .sevenAndSeven, .ahrufStair, .qiraatWithinAhruf,
                 .sevenKinds, .qiraatMeaning, .figure, .holySite:
                EmptyView()
            #endif
            case .root(let key):
                ArticleRootCard(key)
            case .table(let title, let columns, let rows, let note):
                ArticleTableCard(title, columns: columns, rows: rows, note: note)
            case .tree(let trunk, let arabic, let note, let branches):
                ArticleTreeCard(trunk, arabic: arabic, note: note, branches: branches)
            case .timeline(let moments, let title):
                ArticleTimelineCard(moments, title: title)
            case .row(let make):
                make()
            case .longOnly, .shortOnly:
                // Unwrapped before a row is made (`ArticleSection.shown`).
                EmptyView()
            }
        }
        .articleCardRow(when: isLeadCard)
    }

    /// Whether this block draws as a card that IS its row: `ArticleLead`, and a word's origin
    /// (`ArticleRootCard`).
    private var isLeadCard: Bool {
        switch block {
        case .lead, .root: return true
        case .text: return role == .lead
        case .figure, .facts, .holySite: return role == .summary
        default: return false
        }
    }
}

extension ArticleBlock {
    /// False for a door `ArticleDoorRow` draws nothing for (a page this platform does not have, an
    /// id the catalog does not know): `ArticleSectionsView` leaves those out of its rows.
    var drawsRow: Bool {
        switch self {
        case .door(let door): return door.opens
        case .facts(let key), .mentions(let key): return ProphetFacts.named(key) != nil
        case .root(let key): return ArticleWordRoots.named(key) != nil
        case .figure(let key):
            #if os(iOS)
            return ArticleFigures.all[key] != nil
            #else
            return false
            #endif
        case .holySite(let key):
            #if os(iOS)
            return HolySite(rawValue: key) != nil
            #else
            return false
            #endif
        case .scriptStages, .letterShapes, .qiraatJourney, .sevenAndSeven, .ahrufStair, .qiraatWithinAhruf:
            #if os(iOS)
            return true
            #else
            return false
            #endif
        case .readings, .sevenKinds, .qiraatMeaning:
            #if os(iOS) && HAS_QURAN
            return QiraatVariantsStore.isBundled
            #else
            return false
            #endif
        default: return true
        }
    }
}

extension ArticleDoor {
    /// Whether `ArticleDoorRow` has a row to draw for this door: its conditions, restated.
    var opens: Bool {
        switch self {
        case .article(let id):
            return IslamArticleCatalog.byID[id] != nil
        case .link(let raw, _, _):
            return URL(string: raw) != nil
        case .prophecy(let id):
            #if os(iOS)
            return PropheciesView.entries.contains { $0.id == id }
            #else
            return false
            #endif
        case .prophetMiracle(let id):
            #if os(iOS)
            return ProphetMiraclesView.entries.contains { $0.id == id }
            #else
            return false
            #endif
        case .resource(let raw):
            #if os(iOS)
            return IslamView.articleResource(raw) != nil
            #else
            return false
            #endif
        case .fastingTracker:
            #if os(iOS) && HAS_ADHAN
            return true
            #else
            return false
            #endif
        case .miracle, .library, .provingIslam, .home:
            #if os(iOS)
            return true
            #else
            return false
            #endif
        }
    }
}

/// The header of ALSO IN THE APP: drawn by `AlsoInTheAppSection`, and by a resource whose doors are rows
/// of its own (Tajweed Foundations, the Tajweed Course: a legend sheet, a lesson, an article).
struct AlsoInTheAppHeader: View {
    let count: Int

    var body: some View {
        ResourceSectionHeader(String(localized: "ALSO IN THE APP"), count: count, icon: "arrow.up.forward.app")
    }
}

#if os(iOS)
/// ALSO IN THE APP, the foot of a resource's own screen (Design Grammar section 9): every door to another
/// screen of the app, closest first, as door rows under one header. It replaced the "About ..." cards,
/// LEARN MORE, QUICK REFERENCE, FROM PROVING ISLAM and THE SIGNS LIBRARIES (Abu, 2026-12-13: "I want
/// consistency and standardization"). Each row says where its page lives, so no pointer line follows.
/// `footer` is the page's sources line when this is its last section.
struct AlsoInTheAppSection: View {
    let doors: [ArticleDoor]
    var footer: String? = nil

    var body: some View {
        Section {
            ForEach(doors.indices, id: \.self) { index in
                ArticleDoorRow(door: doors[index])
            }
        } header: {
            AlsoInTheAppHeader(count: doors.count)
        } footer: {
            if let footer { Text(verbatim: footer) }
        }
    }
}
#endif

/// One `door` block: a row that opens another page. One link per row (the List rule every article
/// keeps), with the destination built only when it is opened.
struct ArticleDoorRow: View {
    @Environment(\.appearance) private var appearance

    let door: ArticleDoor

    var body: some View {
        switch door {
        case .article(let id):
            if let entry = IslamArticleCatalog.byID[id] {
                #if os(iOS)
                // Guarded: an article already on the stack is shown greyed instead of pushed again
                // (the app's no-infinite-chains rule; these rows were plain links until 2026-10-04).
                OpenScreenLink(screen: .islamArticle, id: id) {
                    IslamArticleCatalog.destination(entry)
                } label: {
                    label(title: AppLanguage.article(entry.title),
                          subtitle: "\(AppLanguage.article(entry.home.title)) \u{203A} \(Self.groupTitle(entry.group))",
                          systemImage: IslamArticleCatalog.groups(for: entry.home).first { $0.title == entry.group }?.systemImage
                              ?? entry.home.systemImage)
                }
                #else
                NavigationLink(destination: LazyDestination { IslamArticleCatalog.destination(entry) }) {
                    label(title: AppLanguage.article(entry.title),
                          subtitle: "\(AppLanguage.article(entry.home.title)) \u{203A} \(Self.groupTitle(entry.group))",
                          systemImage: IslamArticleCatalog.groups(for: entry.home).first { $0.title == entry.group }?.systemImage
                              ?? entry.home.systemImage)
                }
                #endif
            }
        case .prophecy(let id):
            #if os(iOS)
            if let entry = PropheciesView.entries.first(where: { $0.id == id }) {
                NavigationLink(destination: LazyDestination { ProphecyArticleView(entry: entry) }) {
                    label(title: entry.title, subtitle: entry.summary, systemImage: "checkmark.seal")
                }
            }
            #else
            EmptyView()
            #endif
        case .miracle(let slug, let title):
            #if os(iOS)
            NavigationLink(destination: LazyDestination { MiracleDoorDestination(slug: slug) }) {
                label(title: title, subtitle: AppLanguage.article("Miracles of the Quran"), systemImage: "sparkle.magnifyingglass")
            }
            #else
            EmptyView()
            #endif
        case .prophetMiracle(let id):
            #if os(iOS)
            if let entry = ProphetMiraclesView.entries.first(where: { $0.id == id }) {
                NavigationLink(destination: LazyDestination { ProphetMiracleArticleView(entry: entry) }) {
                    label(title: entry.title, subtitle: entry.summary, systemImage: "staroflife")
                }
            }
            #else
            EmptyView()
            #endif
        case .library(let library):
            #if os(iOS)
            // A door sits inside an English article, so the words it shares with the Islam tab's tiles
            // read English with it (`AppLanguage.article`).
            switch library {
            case .miraclesOfQuran:
                OpenScreenLink(screen: .miraclesLibrary) {
                    MiraclesView().openScreen(.miraclesLibrary)
                } label: {
                    label(title: AppLanguage.article("Miracles of the Quran"),
                          subtitle: AppLanguage.article("Signs in creation, science, and history"),
                          systemImage: "sparkle.magnifyingglass")
                }
            case .propheciesOfProphet:
                OpenScreenLink(screen: .propheciesLibrary) {
                    PropheciesView().openScreen(.propheciesLibrary)
                } label: {
                    label(title: AppLanguage.article("Prophecies of the Prophet"),
                          subtitle: AppLanguage.article("What he foretold, and what history did"),
                          systemImage: "checkmark.seal")
                }
            case .miraclesOfProphets:
                OpenScreenLink(screen: .prophetMiraclesLibrary) {
                    ProphetMiraclesView().openScreen(.prophetMiraclesLibrary)
                } label: {
                    label(title: AppLanguage.article("Miracles of the Prophets"),
                          subtitle: AppLanguage.article("The signs given to the prophets, and to him"),
                          systemImage: "staroflife")
                }
            case .sunnahsOfProphet:
                OpenScreenLink(screen: .sunnahLibrary) {
                    SunnahView().openScreen(.sunnahLibrary)
                } label: {
                    label(title: AppLanguage.article("Sunnahs of the Prophet"),
                          subtitle: AppLanguage.article("What he did each day, from waking to sleeping"),
                          systemImage: NewerSymbol.named("sun.horizon"))
                }
            }
            #else
            EmptyView()
            #endif
        case .provingIslam:
            #if os(iOS)
            // Guarded like the three signs libraries: a chapter's door back to the index that pushed it
            // is greyed instead of starting a second lap (the no-infinite-chains rule).
            OpenScreenLink(screen: .provingIslamLibrary) {
                ProvingIslamView().openScreen(.provingIslamLibrary)
            } label: {
                label(title: "Proving Islam: The Complete Case",
                      subtitle: "The case that Islam is true, one line of evidence at a time",
                      systemImage: IslamArticleHome.proving.systemImage)
            }
            #else
            EmptyView()
            #endif
        case .home(let home):
            #if os(iOS)
            OpenScreenLink(screen: .articleLibrary, id: home.rawValue) {
                IslamLibraryView(home: home).openScreen(.articleLibrary, id: home.rawValue)
            } label: {
                label(title: AppLanguage.article(home.title), subtitle: AppLanguage.article(home.subtitle),
                      systemImage: home.systemImage)
            }
            #else
            EmptyView()
            #endif
        case .resource(let raw):
            #if os(iOS)
            if let resource = IslamView.articleResource(raw) {
                // Guarded like the articles: the calculator leads to its article, which leads back to it.
                OpenScreenLink(screen: .islamResource, id: raw) {
                    IslamView.openedElsewhere(raw)
                } label: {
                    label(title: resource.title, subtitle: resource.subtitle, systemImage: resource.systemImage)
                }
            }
            #else
            EmptyView()
            #endif
        case .fastingTracker:
            #if os(iOS) && HAS_ADHAN
            OpenScreenLink(screen: .fastingTracker) {
                FastingView().openScreen(.fastingTracker)
            } label: {
                label(title: AppLanguage.article("Fasting Tracker"),
                      subtitle: AppLanguage.article("Mark your fasts and what you have to make up"),
                      systemImage: "moon.stars.fill")
            }
            #else
            EmptyView()
            #endif
        case .link(let raw, let title, let subtitle):
            if let url = URL(string: raw) {
                Link(destination: url) {
                    label(title: title, subtitle: subtitle, systemImage: "link", external: true)
                }
            }
        }
    }

    /// "THE BOOKS AND THEIR GRADES" -> "The Books and Their Grades", with the small words kept small.
    static func groupTitle(_ group: String) -> String {
        let small: Set<String> = ["of", "the", "and", "in", "to", "a", "an", "on", "at", "for"]
        return group.lowercased().split(separator: " ").enumerated().map { index, word in
            let text = String(word)
            if index > 0, small.contains(text) { return text }
            if text.hasPrefix("(") { return "(" + text.dropFirst().capitalized }
            return text.capitalized
        }.joined(separator: " ")
    }

    @ViewBuilder
    private func label(title: String, subtitle: String, systemImage: String, external: Bool = false) -> some View {
        #if os(watchOS)
        WatchIndexRow(title, systemImage: systemImage)
        #else
        HStack(spacing: 12) {
            AccentIconChip(systemImage: systemImage, size: 29)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 4)

            if external {
                Image(systemName: "arrow.up.forward")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 3)
        #endif
    }
}

extension Text {
    /// Article prose with inline markdown (the **bold** key terms). `Text("...")` takes a
    /// `LocalizedStringKey`, which looks the literal up in a strings table and parses its markdown
    /// every time the text resolves; the app has no strings table, and an article carries up to 270
    /// such literals. This parses once per literal into a process-wide cache. Plain literals are
    /// spelled `Text(verbatim:)` in the article files for the same reason (no lookup, no parse).
    init(articleMarkdown: String) {
        self.init(ArticleMarkdownCache.attributed(articleMarkdown))
    }
}

enum ArticleMarkdownCache {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var cache: [String: AttributedString] = [:]

    static func attributed(_ markdown: String) -> AttributedString {
        lock.lock(); defer { lock.unlock() }
        if let hit = cache[markdown] { return hit }
        // The same inline-only grammar `LocalizedStringKey` uses, so nothing renders differently.
        let parsed = (try? AttributedString(
            markdown: markdown,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )) ?? AttributedString(markdown)
        cache[markdown] = parsed
        return parsed
    }

    /// Memory-warning purge (`MemoryTrim`, 2026-12-26): a paragraph is parsed again when it is next drawn.
    static func purge() {
        lock.lock(); cache = [:]; lock.unlock()
    }
}

private struct ArticleScrollTargetKey: EnvironmentKey {
    static let defaultValue: String? = nil
}

extension EnvironmentValues {
    /// The section heading an article page should scroll to as it appears - set by a search result,
    /// nil for a page opened from its index row.
    var articleScrollTarget: String? {
        get { self[ArticleScrollTargetKey.self] }
        set { self[ArticleScrollTargetKey.self] = newValue }
    }
}

// MARK: - Search

enum IslamArticleSearch {
    /// One section of one article that contains the query.
    struct ContentHit: Identifiable, Equatable {
        let article: IslamArticle
        let section: IslamArticle.Section
        let sectionIndex: Int
        /// A window of the section's prose around the first match, ready to display.
        let snippet: String
        /// True when the match is in the section's quotes' Arabic (an ayah, a hadith, a scholar's
        /// words), so the window is Arabic and reads right to left.
        var snippetIsArabic: Bool = false

        var id: String { "\(article.id)#\(sectionIndex)" }
        var entry: IslamArticleEntry? { IslamArticleCatalog.searchEntry(for: article.id) }
        var home: IslamArticleHome? { entry?.home }

        static func == (l: Self, r: Self) -> Bool { l.id == r.id && l.snippet == r.snippet }
    }

    /// Non-overlapping occurrences of `term` in `haystack`, without the array `components(separatedBy:)`
    /// allocated per term per section (~1,000 sections per keystroke).
    static func occurrences(of term: String, in haystack: String) -> Int {
        IslamSearchQuery.count(term, in: haystack, rule: .contains)
    }

    /// The folded query words: lowercased, punctuation flattened, empties dropped.
    static func words(_ query: String) -> [String] {
        IslamArticles.fold(query).split(separator: " ").map(String.init).filter { !$0.isEmpty }
    }

    /// Index rows whose title, section name or aliases carry the query, under the filters (Match,
    /// Words, Without, Topics).
    /// The last answer (Phase 10.8): the sections view asked this on every body pass while a query was
    /// typed, and the ranking re-folds every title and alias each time.
    nonisolated(unsafe) private static var titleHitsMemo: (key: String, hits: [IslamArticleEntry])?
    private static let titleHitsLock = NSLock()

    static func titleHits(_ query: String, homes: Set<IslamArticleHome>,
                          filters: IslamSearchFilters = IslamSearchFilters()) -> [IslamArticleEntry] {
        let key = [query, homes.map(\.rawValue).sorted().joined(separator: "+"), filters.match.rawValue,
                   filters.combine.rawValue, filters.excludedWords.joined(separator: "+"), filters.exactLetters ? "letters" : "",
                   filters.groups.sorted().joined(separator: "+")].joined(separator: "|")
        titleHitsLock.lock()
        if let memo = titleHitsMemo, memo.key == key { titleHitsLock.unlock(); return memo.hits }
        titleHitsLock.unlock()
        let hits = computeTitleHits(query, homes: homes, filters: filters)
        titleHitsLock.lock(); titleHitsMemo = (key, hits); titleHitsLock.unlock()
        return hits
    }

    private static func computeTitleHits(_ query: String, homes: Set<IslamArticleHome>,
                                         filters: IslamSearchFilters) -> [IslamArticleEntry] {
        let compiled = IslamSearchQuery(query, filters: filters)
        guard !compiled.words.isEmpty else { return [] }
        let candidates = IslamArticleCatalog.all.filter { IslamArticleCatalog.covers(homes, $0) && filters.admits($0) }
        let direct = candidates.filter { entry in
            guard let haystack = IslamArticleCatalog.foldedHaystacks[entry.id], compiled.matches(haystack) else { return false }
            return compiled.letters?.hold(in: ([entry.title] + entry.aliases).joined(separator: " \u{2013} ")) ?? true
        }
        // The article titled for the query leads the ones that carry it in a section name or alias.
        guard direct.isEmpty else { return SearchRank.sorted(direct, by: query) { [$0.title] + $0.aliases } }
        // No row spelled that way: fold the spelling and ask again. A fallback only, and only under the
        // default word rules (Whole Word or Without means what was typed).
        guard filters.match == .contains, filters.combine == .allWords, compiled.excluded.isEmpty, compiled.letters == nil else { return [] }
        return SpellingFold.matches(query, in: candidates) {
            IslamArticleCatalog.spellings[$0.id] ?? SpellingFold.Entry(names: [])
        }
    }

    /// Sections whose prose (or quotes' Arabic) carries the query, in the index's order, at most
    /// `perArticle` sections per article (the ones with the most hits) and `limit` in all; with Best
    /// Match, the strongest first. A query that names an ayah or a hadith lists the passages that cite
    /// exactly it instead.
    ///
    /// Reads `IslamArticles.all`, which inflates the article pack on first use - call this off the
    /// main actor (`IslamArticleSearchModel` does).
    static func contentHits(_ query: String, homes: Set<IslamArticleHome>,
                            perArticle: Int = 3, limit: Int = 60) -> [ContentHit] {
        contentHits(IslamSearchQuery(query), homes: homes, filters: IslamSearchFilters(), perArticle: perArticle, limit: limit)
    }

    static func contentHits(_ query: IslamSearchQuery, homes: Set<IslamArticleHome>, filters: IslamSearchFilters,
                            perArticle: Int = 3, limit: Int = 60) -> [ContentHit] {
        guard !query.isEmpty else { return [] }
        // Index order, so the results read top to bottom like the list they came from.
        let order = IslamArticleCatalog.order
        let articles = IslamArticles.all
            .filter { article in
                guard let entry = IslamArticleCatalog.searchEntry(for: article.id) else { return false }
                return IslamArticleCatalog.covers(homes, entry) && filters.admits(entry)
            }
            // A page with no row of its own stands right after the row it opens from.
            .sorted { (rank(of: $0.id, in: order)) < (rank(of: $1.id, in: order)) }

        if let reference = query.reference {
            let byID = Dictionary(articles.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            let cited = IslamScriptureReference.citations(for: reference.keys)
                .filter { byID[$0.article] != nil }
                .sorted { ((order[$0.article] ?? .max), $0.section) < ((order[$1.article] ?? .max), $1.section) }
            return cited.prefix(max(limit, 120)).compactMap { citation in
                guard let article = byID[citation.article], article.sections.indices.contains(citation.section) else { return nil }
                let section = article.sections[citation.section]
                return ContentHit(article: article, section: section, sectionIndex: citation.section,
                                  snippet: snippet(of: section.text, atUTF16: citation.location))
            }
        }

        // Several words or terms (Abu, 2026-11-30: "if I did Bukhari Shia or Shia Bukhari I can see
        // Bukhari quote about Shias"): a passage may take a word from its article's name (`Fit`), the
        // passages most ABOUT the query lead (`Fit.topic`: words in their article's name or their
        // heading), and an article's passages come best first. One word keeps the index's order.
        let several = query.isSeveral
        var picked: [(article: IslamArticle, index: Int, fit: IslamSearchQuery.Fit, context: String)] = []
        for article in articles {
            // A newer keystroke has already replaced this search: stop walking the articles for it.
            if Task.isCancelled { return [] }
            let context = several ? IslamArticleCatalog.foldedNames[article.id] ?? article.foldedTitle : ""
            let headings = foldedHeadings[article.id] ?? []
            var scored: [(index: Int, fit: IslamSearchQuery.Fit)] = []
            for (index, section) in article.sections.enumerated() {
                let heading = headings.indices.contains(index) ? headings[index] : ""
                if let fit = query.fit(section.folded, section.foldedArabic, heading: heading, context: context),
                   holdsLetters(query, section, title: several ? article.title : "") {
                    scored.append((index, fit))
                }
            }
            guard !scored.isEmpty else { continue }
            // Stable: equal passages keep the page's order.
            var best = Array(scored.enumerated().sorted { a, b in
                a.element.fit != b.element.fit ? a.element.fit > b.element.fit : a.offset < b.offset
            }.map(\.element).prefix(perArticle))
            if !several { best.sort { $0.index < $1.index } }
            picked += best.map { (article, $0.index, $0.fit, context) }
            // An article named for the query may come later in the index, so a query of several words
            // walks them all.
            if filters.sort == .index, !several, picked.count >= limit { break }
        }
        if filters.sort == .relevance {
            // Stable on ties, so equal scores keep the index's order.
            picked = picked.enumerated().sorted { a, b in
                if a.element.fit.topic != b.element.fit.topic { return a.element.fit.topic > b.element.fit.topic }
                return a.element.fit != b.element.fit ? a.element.fit > b.element.fit : a.offset < b.offset
            }.map(\.element)
        } else if several {
            // The index's order within each level of how much of the query a passage is about.
            picked = picked.enumerated().sorted { a, b in
                a.element.fit.topic != b.element.fit.topic ? a.element.fit.topic > b.element.fit.topic : a.offset < b.offset
            }.map(\.element)
        }
        return picked.prefix(limit).map { hit(in: $0.article, at: $0.index, for: query, context: $0.context) }
    }

    /// Each article's section headings, folded once, for `IslamSearchQuery.Fit`.
    private static let foldedHeadings: [String: [String]] = Dictionary(
        IslamArticles.all.map { article in (article.id, article.sections.map { IslamArticles.fold($0.heading) }) },
        uniquingKeysWith: { a, _ in a }
    )

    /// Where an article stands in the index's order: its row, or just after its parent's row.
    private static func rank(of id: String, in order: [String: Int]) -> Double {
        if let own = order[id] { return Double(own) }
        if let parent = IslamArticleCatalog.parentID(of: id), let at = order[parent] { return Double(at) + 0.5 }
        return .greatestFiniteMagnitude
    }

    /// Every section of ONE article whose prose carries the query, in page order: the page's own
    /// search, which has no per-article cap. Off the main actor, like `contentHits`.
    /// `fallback`: the page's own sections, scanned when the corpus has no article for `articleID`
    /// (the prophecy and prophet-miracle pages are generated from data, so the corpus never carries
    /// them and their bar found nothing).
    /// `page`: the page's text as it is shown, searched in place of the corpus (a translated page,
    /// a page built at runtime); its sections land on their anchors and need no heading.
    static func sectionHits(_ query: String, articleID: String, fallback: IslamArticle? = nil,
                            page: IslamArticle? = nil) -> [ContentHit] {
        sectionHits(IslamSearchQuery(query), articleID: articleID, fallback: fallback, page: page)
    }

    static func sectionHits(_ query: IslamSearchQuery, articleID: String, fallback: IslamArticle? = nil,
                            page: IslamArticle? = nil) -> [ContentHit] {
        guard !query.isEmpty,
              let article = page ?? IslamArticles.all.first(where: { $0.id == articleID }) ?? fallback else { return [] }
        if let reference = query.reference, page == nil, article.id == articleID {
            let cited = IslamScriptureReference.citations(for: reference.keys).filter { $0.article == article.id }
            let hits = cited.sorted { $0.section < $1.section }.compactMap { citation -> ContentHit? in
                guard article.sections.indices.contains(citation.section) else { return nil }
                let section = article.sections[citation.section]
                guard !section.heading.isEmpty || section.anchor != nil else { return nil }
                return ContentHit(article: article, section: section, sectionIndex: citation.section,
                                  snippet: snippet(of: section.text, atUTF16: citation.location))
            }
            if !hits.isEmpty || query.words.isEmpty { return hits }
        }
        var hits: [ContentHit] = []
        for (index, section) in article.sections.enumerated() where !section.heading.isEmpty || section.anchor != nil {
            guard query.matches(section.folded, section.foldedArabic), holdsLetters(query, section) else { continue }
            hits.append(hit(in: article, at: index, for: query))
        }
        return hits
    }

    /// Whether a passage the fold found holds the typed letters as typed (Exact Letters).
    private static func holdsLetters(_ query: IslamSearchQuery, _ section: IslamArticle.Section, title: String = "") -> Bool {
        guard let letters = query.letters else { return true }
        return letters.hold(in: [title, section.heading, section.text, section.arabic].joined(separator: " \u{2013} "))
    }

    /// The hit for one matching section, its window cut around the match: in the prose when the
    /// match is there, in the quotes' Arabic when only that carries it.
    private static func hit(in article: IslamArticle, at index: Int, for query: IslamSearchQuery,
                            context: String = "") -> ContentHit {
        let section = article.sections[index]
        let flat = section.text.replacingOccurrences(of: "\n", with: " ")
        // Exact Letters: the window opens on the typed letters, not on a look-alike before them.
        if let letters = query.letters {
            if let range = letters.ranges(in: flat).first {
                return ContentHit(article: article, section: section, sectionIndex: index, snippet: window(flat, around: range))
            }
            let arabic = section.arabic.replacingOccurrences(of: "\n", with: " \u{2022} ")
            if let range = letters.ranges(in: arabic).first {
                return ContentHit(article: article, section: section, sectionIndex: index,
                                  snippet: window(arabic, around: range, radius: 70), snippetIsArabic: true)
            }
        }
        if let range = locate(query, in: flat, context: context) {
            return ContentHit(article: article, section: section, sectionIndex: index, snippet: window(flat, around: range))
        }
        if !section.arabic.isEmpty {
            let arabic = section.arabic.replacingOccurrences(of: "\n", with: " \u{2022} ")
            if let range = locate(query, in: arabic, context: context) ?? locate(query, in: arabic, daggerAsAlif: true, context: context) {
                return ContentHit(article: article, section: section, sectionIndex: index,
                                  snippet: window(arabic, around: range, radius: 70), snippetIsArabic: true)
            }
        }
        return ContentHit(article: article, section: section, sectionIndex: index, snippet: window(flat, around: nil))
    }

    /// Where the query sits in `text` itself, found in its fold and mapped back. `daggerAsAlif` reads
    /// the mushaf's dagger alif as a full alif first (the second Arabic lane, `Section.foldedArabic`);
    /// one scalar for one, so the offsets still fall in `text`.
    static func locate(_ query: IslamSearchQuery, in text: String, daggerAsAlif: Bool = false,
                       context: String = "") -> Range<String.Index>? {
        let source = daggerAsAlif ? text.replacingOccurrences(of: "\u{0670}", with: "\u{0627}") : text
        let (folded, origins) = IslamArticles.foldMapped(source)
        guard let range = query.firstRange(in: folded, context: context) else { return nil }
        let scalars = folded.unicodeScalars
        let low = scalars.distance(from: scalars.startIndex, to: range.lowerBound)
        let high = scalars.distance(from: scalars.startIndex, to: range.upperBound)
        guard high > low, high - 1 < origins.count else { return nil }
        let textScalars = text.unicodeScalars
        guard origins[high - 1] < textScalars.count else { return nil }
        let start = textScalars.index(textScalars.startIndex, offsetBy: origins[low])
        let last = textScalars.index(textScalars.startIndex, offsetBy: origins[high - 1])
        return start..<textScalars.index(after: last)
    }

    /// A window of `text` around a citation at a UTF-16 offset (the reference index's location).
    static func snippet(of text: String, atUTF16 location: Int) -> String {
        let flat = text.replacingOccurrences(of: "\n", with: " ")
        let range = Range(NSRange(location: location, length: 1), in: flat)
        return window(flat, around: range)
    }

    /// A window of `text` around the first occurrence of the query (or of its first word), cut at
    /// word boundaries with ellipses, so the row shows the match in context rather than the section's
    /// opening line.
    static func snippet(of text: String, around query: String, terms: [String], radius: Int = 110) -> String {
        let flat = text.replacingOccurrences(of: "\n", with: " ")
        return window(flat, around: locate(IslamSearchQuery(query), in: flat), radius: radius)
    }

    /// `flat` (one line) cut to about `radius` characters either side of `match`, at word boundaries,
    /// with ellipses where it was cut; the opening of the text when there is no match.
    static func window(_ flat: String, around match: Range<String.Index>?, radius: Int = 110) -> String {
        guard let match else {
            return flat.count > radius * 2 ? String(flat.prefix(radius * 2)).trimmingCharacters(in: .whitespaces) + "\u{2026}" : flat
        }
        // Character boundaries: a scalar index inside an Arabic letter's marks moves back to its letter.
        func aligned(_ index: String.Index) -> String.Index {
            var index = index
            while index > flat.startIndex, index < flat.endIndex, index.samePosition(in: flat) == nil {
                index = flat.unicodeScalars.index(before: index)
            }
            return index
        }
        let lower = aligned(match.lowerBound)
        let upper = match.upperBound >= flat.endIndex ? flat.endIndex : aligned(match.upperBound)

        var start = lower
        var steps = 0
        while start > flat.startIndex, steps < radius {
            start = flat.index(before: start); steps += 1
        }
        var end = max(upper, lower)
        steps = 0
        while end < flat.endIndex, steps < radius {
            end = flat.index(after: end); steps += 1
        }
        // Snap to word boundaries, so the window never opens or closes mid-word.
        if start > flat.startIndex, let space = flat[start...].firstIndex(of: " "), space < lower {
            start = flat.index(after: space)
        }
        if end < flat.endIndex, let space = flat[..<end].lastIndex(of: " "), space > upper {
            end = space
        }
        var out = String(flat[start..<end]).trimmingCharacters(in: .whitespaces)
        if start > flat.startIndex { out = "\u{2026}" + out }
        if end < flat.endIndex { out += "\u{2026}" }
        return out
    }
}

#if os(iOS)
/// The live content search for one screen: debounced, computed off the main actor (the article pack
/// inflates on first use), delivered as `@Published` hits. Title hits are cheap and computed inline by
/// the screen; only the prose scan goes through here.
@MainActor
final class IslamArticleSearchModel: ObservableObject {
    @Published private(set) var contentHits: [IslamArticleSearch.ContentHit] = []
    /// Every matching section of the page's own article (`update(query:homes:within:)`), in page order.
    @Published private(set) var articleHits: [IslamArticleSearch.ContentHit] = []
    /// The duas that carry the query, on the Islam tab's root (`DuaSearch`).
    @Published private(set) var duaHits: [DuaSearch.Hit] = []
    /// The ayah or hadith the query names, for the row that opens it (`IslamScriptureReferenceSection`).
    @Published private(set) var reference: IslamScriptureReference?
    /// True between a query change and its results landing, so the screen can hold "no matches"
    /// until the scan has actually run.
    @Published private(set) var isSearching = false

    private var task: Task<Void, Never>?

    /// Inflate the pack ahead of the first keystroke. Cheap to call repeatedly.
    nonisolated static func prewarm() {
        Task.detached(priority: .utility) { _ = IslamArticles.all }
    }

    /// `within`: the open article's id on an article page. Its own sections come back in `articleHits`
    /// (all of them), while `contentHits` still covers every article for the "other articles" rows.
    /// `fallback`: the page's own sections for an id the corpus lacks (see `sectionHits`).
    /// `page`: the page's text as it is shown, which wins over the corpus (see `sectionHits`).
    /// `filters`: the screen's search filters (Match, Words, Without, Topics, Best Match).
    /// Empty `homes` searches the page alone. `findsDuas`: the Islam tab's root, which lists the duas too.
    func update(query: String, homes: Set<IslamArticleHome>, filters: IslamSearchFilters = IslamSearchFilters(),
                within articleID: String? = nil, fallback: IslamArticle? = nil, page: IslamArticle? = nil,
                findsDuas: Bool = false) {
        task?.cancel()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            if !contentHits.isEmpty { contentHits = [] }
            if !articleHits.isEmpty { articleHits = [] }
            if !duaHits.isEmpty { duaHits = [] }
            if reference != nil { reference = nil }
            isSearching = false
            return
        }
        isSearching = true
        task = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 180_000_000)
            guard !Task.isCancelled else { return }
            let collections = findsDuas ? await DuaLibrary.shared.loaded() : []
            guard !Task.isCancelled else { return }
            let (hits, own, duas, reference) = await Task.detached(priority: .userInitiated) {
                let compiled = IslamSearchQuery(trimmed, filters: filters)
                return (homes.isEmpty ? [] : IslamArticleSearch.contentHits(compiled, homes: homes, filters: filters),
                        articleID.map { IslamArticleSearch.sectionHits(compiled, articleID: $0, fallback: fallback, page: page) } ?? [],
                        findsDuas ? DuaSearch.hits(trimmed, collections: collections, filters: filters) : [],
                        compiled.reference)
            }.value
            guard !Task.isCancelled else { return }
            self?.contentHits = hits
            self?.articleHits = own
            self?.duaHits = duas
            self?.reference = reference
            self?.isSearching = false
        }
    }
}

// MARK: - Result rows

/// An index row as a search result: the title with the match coloured, and beneath it the section it
/// lives in (and, when several resources are searched at once, which resource).
struct IslamArticleTitleRow: View {
    @Environment(\.appearance) private var appearance

    let entry: IslamArticleEntry
    let query: String
    var showHome: Bool = false
    /// True on the Islam tab's root: the row opens the article's index with the article pushed on top.
    var openViaHome: Bool = false
    var scrollLabel: String = "Scroll To Article"
    /// Clears the search and scrolls the index to this article's row. Nil = no such row on this screen.
    var onScrollTo: (() -> Void)? = nil

    private var caption: String {
        showHome ? "\(AppLanguage.article(entry.home.title)) \u{203A} \(entry.group)" : entry.group
    }

    @MainActor
    private var destination: AnyView {
        openViaHome
            ? IslamArticleCatalog.homeDestination(entry.home, opening: IslamArticleOpenRequest(id: entry.id))
            : IslamArticleCatalog.destination(entry)
    }

    var body: some View {
        ColumnLink {
            destination
        } label: {
            VStack(alignment: .leading, spacing: WatchMetric.pick(3, watch: 0)) {
                // Shown through `AppLanguage.article`: many titles are keys a translated screen shares
                // (the search itself matches the English `title`).
                HighlightedSnippet(
                    source: AppLanguage.article(entry.title),
                    term: query,
                    font: WatchMetric.pick(entry.emphasized ? .headline : .subheadline, watch: .caption2),
                    accent: appearance.accent,
                    fg: entry.emphasized ? appearance.accent : .primary
                )

                Text(caption)
                    .font(WatchMetric.pick(Font.caption, watch: Font.footnote))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            // The article's English keeps the left edge in the Arabic interface.
            .frame(maxWidth: .infinity, alignment: .leading)
            .leftToRightContent()
            .padding(.vertical, WatchMetric.pick(4, watch: 0))
        }
        .id(entry.listID)
        .islamArticleRowActions(title: entry.title, copyText: nil, scrollLabel: scrollLabel, onScrollTo: onScrollTo,
                                translated: openViaHome)
    }
}

/// A passage that matched: "Article \u{203A} SECTION" in the accent, then the prose around the match.
/// Opens the article scrolled to that section.
struct IslamArticleContentRow: View {
    @Environment(\.appearance) private var appearance

    let hit: IslamArticleSearch.ContentHit
    let query: String
    var showHome: Bool = false
    /// True on the Islam tab's root: the row opens the article's index with the article pushed on top.
    var openViaHome: Bool = false
    var scrollLabel: String = "Scroll To Article"
    var onScrollTo: (() -> Void)? = nil

    /// The passage as the reader has the vowel marks of the Arabic in it.
    private var shownSnippet: String { appearance.proseTashkeel(hit.snippet, searched: true) }

    private var caption: String {
        var parts: [String] = []
        if showHome, let home = hit.home { parts.append(AppLanguage.article(home.title)) }
        parts.append(AppLanguage.article(hit.article.title))
        if !hit.section.heading.isEmpty { parts.append(hit.section.heading) }
        return parts.joined(separator: " \u{203A} ")
    }

    @MainActor
    private var destination: AnyView {
        // A page with no row of its own (`IslamArticleCatalog.parentID`) opens directly: its home's
        // index has no row to push it from.
        if openViaHome, let home = hit.home, IslamArticleCatalog.byID[hit.article.id] != nil {
            return IslamArticleCatalog.homeDestination(
                home, opening: IslamArticleOpenRequest(id: hit.article.id, section: hit.section.heading,
                                                       long: hit.section.only == .long))
        }
        return IslamArticleCatalog.destination(id: hit.article.id, section: hit.section.heading,
                                               long: hit.section.only == .long)
    }

    var body: some View {
        ColumnLink {
            destination
        } label: {
            VStack(alignment: .leading, spacing: WatchMetric.pick(4, watch: 1)) {
                Text(caption)
                    .font(WatchMetric.pick(Font.caption, watch: Font.footnote).weight(.semibold))
                    .foregroundColor(appearance.accent)
                    .lineLimit(2)

                if hit.snippetIsArabic {
                    // A quote's Arabic (an ayah, a hadith, a scholar's words) in the Islam tab's Arabic face,
                    // against the right edge: `leftToRightContent` below makes that the trailing one.
                    HighlightedSnippet(
                        source: shownSnippet,
                        term: query,
                        font: appearance.islamArabicFont(base: 18, relativeTo: .body),
                        accent: appearance.accent,
                        fg: .primary,
                        lineLimit: 3,
                        guaranteeMatch: true
                    )
                    .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                } else {
                    HighlightedSnippet(
                        source: shownSnippet,
                        term: query,
                        font: WatchMetric.pick(.subheadline, watch: .footnote),
                        accent: appearance.accent,
                        fg: .primary,
                        lineLimit: 4,
                        guaranteeMatch: true
                    )
                }
            }
            // The article's English keeps the left edge in the Arabic interface.
            .frame(maxWidth: .infinity, alignment: .leading)
            .leftToRightContent()
            .padding(.vertical, WatchMetric.pick(4, watch: 0))
        }
        .islamArticleRowActions(title: hit.article.title, copyText: shownSnippet, scrollLabel: scrollLabel, onScrollTo: onScrollTo,
                                translated: openViaHome)
    }
}

/// The Quran list's row grammar on an article result: a context menu (scroll to the article's index
/// row, copy) and a leading swipe that does the same scroll.
private struct IslamArticleRowActions: ViewModifier {
    let title: String
    let copyText: String?
    let scrollLabel: String
    let onScrollTo: (() -> Void)?
    /// True on a translated screen (the Islam tab's root): the menu's own words follow the interface.
    /// Elsewhere the row sits in an English article screen and its menu reads English with it.
    let translated: Bool

    func body(content: Content) -> some View {
        content
            .contextMenu {
                let copyTitle = translated ? String(localized: "Copy Title") : AppLanguage.article("Copy Title")
                if let copyText, !copyText.isEmpty {
                    MenuRow(translated ? String(localized: "Article Actions") : AppLanguage.article("Article Actions")) {
                        MenuRowButton(copyTitle, systemImage: "doc.on.doc", columns: 2) { AppClipboard.copy(title) }
                        MenuRowButton(translated ? String(localized: "Copy Passage") : AppLanguage.article("Copy Passage"),
                                      systemImage: "text.quote", columns: 2) {
                            AppClipboard.copy(copyText.replacingOccurrences(of: "\u{2026}", with: ""))
                        }
                    }
                } else {
                    Button {
                        Settings.shared.hapticFeedback()
                        AppClipboard.copy(title)
                    } label: {
                        Label(copyTitle, systemImage: "doc.on.doc")
                    }
                }

                if let onScrollTo {
                    Divider()

                    Button {
                        Settings.shared.hapticFeedback()
                        onScrollTo()
                    } label: {
                        Label(scrollLabel, systemImage: "arrow.down.circle")
                    }
                }
            }
            .swipeActions(edge: .leading) {
                if let onScrollTo { ScrollDownButton(action: onScrollTo) }
            }
    }
}

extension View {
    func islamArticleRowActions(title: String, copyText: String?, scrollLabel: String = "Scroll To Article",
                                onScrollTo: (() -> Void)?, translated: Bool = false) -> some View {
        modifier(IslamArticleRowActions(title: title, copyText: copyText, scrollLabel: scrollLabel, onScrollTo: onScrollTo,
                                        translated: translated))
    }
}

// MARK: - Result sections

/// The ARTICLES and IN THE ARTICLES sections a searching screen shows, plus the empty state. Title hits
/// are computed inline (cheap); content hits come from the screen's `IslamArticleSearchModel`.
struct IslamArticleSearchSections: View {
    let query: String
    let homes: Set<IslamArticleHome>
    let contentHits: [IslamArticleSearch.ContentHit]
    let isSearching: Bool
    var showHome: Bool = false
    /// True on the Islam tab's root: a result opens the article's index with the article pushed on top.
    /// The root is also the one translated screen these results sit on, so there the empty state and
    /// the rows' menus follow the interface; on the article screens they read English.
    var openViaHome: Bool = false
    /// The open article on an article page: it has its own IN THIS ARTICLE rows, so it is left out here.
    var excludeArticle: String? = nil
    /// The two headers: ARTICLES and IN THE ARTICLES on the indexes and the root, OTHER ARTICLES and IN
    /// OTHER ARTICLES under a page's own matches. The root passes its own, translated.
    var articlesTitle: String = AppLanguage.article("ARTICLES")
    var passagesTitle: String = AppLanguage.article("IN THE ARTICLES")
    /// Both headers' symbol: the magnifying glass every search result header on the Islam tab carries.
    var icon: String? = "magnifyingglass"
    /// True when the screen has other matches of its own (the Islam tab's resources), so an empty
    /// article result is not "nothing matched".
    var hasOtherResults: Bool = false
    /// The menu label for the scroll action: "Scroll To Article" on an index, the resource's name on
    /// the Islam tab root, where the scroll lands on the resource row instead.
    var scrollLabel: (IslamArticleEntry) -> String = { _ in "Scroll To Article" }
    /// Clears the search and scrolls the index to the article's row. Nil on an article page, which has
    /// no index rows to scroll to.
    var onScrollTo: ((IslamArticleEntry) -> Void)? = nil
    /// The screen's search filters (`IslamSearchFilterBar`): Search In and Topics narrow the titles
    /// as they narrow the passages, Match and Words shape both, and Show hides a kind.
    var filters: IslamSearchFilters = IslamSearchFilters()
    /// Exact Letters, for the button a search that found nothing offers.
    var exactLetters: Binding<Bool>? = nil
    /// The ayah or hadith the query names (`IslamArticleSearchModel.reference`): a row on top opens it.
    var reference: IslamScriptureReference? = nil
    /// The duas found, between the articles named for the query and the passages that only carry its words.
    var duas: DuaSearchSection? = nil

    var body: some View {
        let searched = filters.searchedHomes(homes)
        let titleHits = filters.shows(.articles)
            ? IslamArticleSearch.titleHits(query, homes: searched, filters: filters).filter { $0.id != excludeArticle }
            : []
        let passages = !filters.shows(.passages) ? []
            : excludeArticle == nil ? contentHits : contentHits.filter { $0.article.id != excludeArticle }
        let showsReference = reference != nil && filters.shows(.scripture) && excludeArticle == nil

        if showsReference, let reference {
            IslamScriptureReferenceSection(reference: reference, translated: openViaHome)
        }

        if !titleHits.isEmpty {
            Section(header: SectionPillHeader(title: articlesTitle, count: titleHits.count, icon: icon, countText: showHome
                ? SearchResultCount.grouped(titleHits.count, .article, groups: Set(titleHits.map(\.home)).count, .resource)
                : SearchResultCount.text(titleHits.count, .article))) {
                ForEach(titleHits) { entry in
                    IslamArticleTitleRow(entry: entry, query: query, showHome: showHome, openViaHome: openViaHome,
                                         scrollLabel: scrollLabel(entry), onScrollTo: scrollAction(for: entry))
                        .environment(\.searchWordRule, filters.wordRule(for: query))
                }
            }
        }

        duas

        if !passages.isEmpty {
            // The prose search caps both passages per article and the overall list. These are
            // displayed counts, not a claim that every matching passage was retrieved.
            let passageCount = SearchResultCount.grouped(passages.count, .passage, groups: Set(passages.map { $0.article.id }).count, .article)
            Section(header: SectionPillHeader(title: passagesTitle, count: passages.count, icon: icon, countText: String(localized: "Shown: \(passageCount)"))) {
                ForEach(passages) { hit in
                    IslamArticleContentRow(hit: hit, query: query, showHome: showHome, openViaHome: openViaHome,
                                           scrollLabel: hit.entry.map(scrollLabel) ?? "Scroll To Article",
                                           onScrollTo: hit.entry.flatMap(scrollAction))
                        // The colour follows the Match button, as the Quran tab's does.
                        .environment(\.searchWordRule, filters.wordRule(for: query))
                }
            }
        }

        if titleHits.isEmpty, passages.isEmpty, duas?.hits.isEmpty != false, !isSearching, !hasOtherResults, !showsReference {
            Section {
                EmptyStateView(openViaHome ? String(localized: "No articles match your search.")
                                           : AppLanguage.article("No articles match your search."),
                               symbol: "text.magnifyingglass", size: .page)
                if let exactLetters { ExactLettersOffRow(isOn: exactLetters) }
            }
        }
    }

    /// The row's "Scroll To Article" action, or nil where this screen has no index row to scroll to.
    private func scrollAction(for entry: IslamArticleEntry) -> (() -> Void)? {
        guard let onScrollTo else { return nil }
        return { onScrollTo(entry) }
    }
}

/// The "Ask AI about ..." row every searching Islam screen offers, with its sheet. Rendered only where
/// Apple Intelligence can run the chat.
struct AskAISearchSection: View {
    @Environment(\.appearance) private var appearance
    @State private var showAskAI = false

    let query: String
    /// True on a translated screen (the Islam tab's root). The index screens and article pages are
    /// English articles (`englishArticle()`), so there the section reads English with them.
    var translated: Bool = false

    var body: some View {
        if OnDeviceAsk.isAvailable {
            let asked = query.trimmingCharacters(in: .whitespacesAndNewlines)
            // Header gray: a search section (`SectionIconHeader.accentTitle`'s rule).
            Section(header: SectionIconHeader(translated ? String(localized: "ASK AI") : AppLanguage.article("ASK AI"), icon: "sparkles")) {
                Button {
                    Settings.shared.hapticFeedback()
                    showAskAI = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "sparkles")
                            .font(.caption)

                        Text(verbatim: translated ? String(localized: "Ask AI about \u{201C}\(asked)\u{201D}")
                                                  : AppLanguage.article("Ask AI about \u{201C}\(asked)\u{201D}"))
                            .font(.caption.weight(.semibold))

                        Spacer()

                        Image(systemName: "chevron.forward")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .foregroundColor(appearance.accent)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)
                    .contentSurface(clear: true, rectangle: true)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                // On the ROW, never on the Section. A modifier on a Section inside a List is applied
                // to each of the Section's children (the header and every row), so one `.sheet` here
                // became two presentation bridges bound to one Bool: both presented when it flipped,
                // UIKit refused the second ("Attempt to present ... which is already presenting"),
                // and SwiftUI answered by resetting the binding, which dismissed the first. The
                // sheet closed itself the first time it was opened (Abu, 2026-09-22).
                .sheet(isPresented: $showAskAI) {
                    if #available(iOS 16.0, *) {
                        AskAIChatSheet(initialQuestion: query)
                    }
                }
            }
        }
    }
}

// MARK: - Index screens

/// One index screen's search plumbing, shared by Pillars & Beliefs and the How-to Guides: the query,
/// the async content hits, and the "Scroll To Article" target. The screen owns the `List`; this
/// hands it the sections and the bottom bar.
struct IslamArticleIndexSearch: ViewModifier {
    /// The index the bar searches. Its title, in English like the screen, says what it searches ("Search
    /// How-To Guides", where every index read a bare "Search" until 2026-11-29).
    let home: IslamArticleHome
    @Binding var searchText: String
    @Binding var barsCollapsed: Bool
    let scrollTarget: String?
    let proxy: ScrollViewProxy

    func body(content: Content) -> some View {
        content
            // Apple Music-style: the bottom bar minimizes while scrolling down, restores on scroll-up.
            .collapseBarsOnScroll($barsCollapsed)
            .adaptiveSafeArea(edge: .bottom) {
                // The index screens are article screens: their bar reads English with them.
                SearchBar(text: AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut),
                          placeholder: AppLanguage.article("Search \(home.title)"))
                    .minimizedBarStyle(barsCollapsed)
                    .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
                    .padding(.horizontal, 24)
                    .padding(.bottom, BottomBarCushion.standard)
                    .background(Color.white.opacity(0.00001))
            }
            .onChange(of: scrollTarget) { target in
                guard let target else { return }
                // The search rows are still animating out; scroll once the index rows are back.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    withAnimation { proxy.scrollTo(target, anchor: .top) }
                }
            }
    }
}

extension View {
    func islamArticleIndexSearch(_ home: IslamArticleHome, searchText: Binding<String>, barsCollapsed: Binding<Bool>,
                                 scrollTarget: String?, proxy: ScrollViewProxy) -> some View {
        modifier(IslamArticleIndexSearch(home: home, searchText: searchText, barsCollapsed: barsCollapsed,
                                         scrollTarget: scrollTarget, proxy: proxy))
    }
}

// MARK: - A practice page's search

/// The bottom bar of a page that lists its parts itself, the practices: a search field, as
/// on the foundations and the courses beside them (Abu, 2026-12-26: "consistency everywhere whether top bar bottom
/// bar everywhere articles foundations courses practices"). While something is typed the page fades out under
/// its results, as an article's does. Styles the page's List, so the page does not.
struct PageFindBar<Results: View>: ViewModifier {
    let placeholder: String
    @ViewBuilder let results: (String) -> Results

    @State private var searchText = ""
    /// Apple Music-style bar minimization: true while scrolling down.
    @State private var barsCollapsed = false

    func body(content: Content) -> some View {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        content
            // Faded rather than removed, so the page keeps its place.
            .opacity(query.isEmpty ? 1 : 0)
            .accessibilityHidden(!query.isEmpty)
            .overlay {
                if !query.isEmpty {
                    List { Group { results(query) }.themedListRowBackground() }
                        .transition(.opacity)
                }
            }
            .collapseBarsOnScroll($barsCollapsed)
            // Before the bar: insets added first sit nearest the content.
            .applyConditionalListStyle()
            .adaptiveSafeArea(edge: .bottom) {
                SearchBar(text: AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut),
                                   placeholder: placeholder)
                    .minimizedBarStyle(barsCollapsed)
                    .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
                    .padding(.horizontal, 24)
                    .padding(.bottom, BottomBarCushion.standard)
                    .background(Color.white.opacity(0.00001))
            }
            #if DEBUG
            // `-pageFind <query>` types into the bar, for screenshots.
            .onAppear {
                if let seeded = IslamSearchDebug.launchQuery("-pageFind"), searchText.isEmpty {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { searchText = seeded }
                }
            }
            #endif
    }
}

extension View {
    /// A search field at the foot of a page that lists its parts itself (`PageFindBar`).
    func pageFindBar<Results: View>(_ placeholder: String,
                                    @ViewBuilder results: @escaping (String) -> Results) -> some View {
        modifier(PageFindBar(placeholder: placeholder, results: results))
    }
}

/// One thing a practice page opens, for its search: a test, one of its steps, a drill.
struct PracticePart: Identifiable {
    let id: String
    let specimen: String
    let title: String
    let caption: String
    var face: ArabicTopicLinkLabel.Face = .reader
    var keywords: [String] = []
    let destination: () -> AnyView

    init<Page: View>(id: String, specimen: String, title: String, caption: String, face: ArabicTopicLinkLabel.Face = .reader,
                     keywords: [String] = [], @ViewBuilder destination: @escaping () -> Page) {
        self.id = id
        self.specimen = specimen
        self.title = title
        self.caption = caption
        self.face = face
        self.keywords = keywords
        self.destination = { AnyView(destination()) }
    }

    init(_ topic: ArabicTopic) {
        self.init(id: topic.id, specimen: topic.specimen, title: topic.title, caption: topic.caption, face: topic.face,
                  keywords: topic.aliases + topic.keywords) { ArabicTopicDestination(id: topic.id) }
    }

    /// Every word has to hit, the rule the foundations search by.
    static func matching(_ query: String, in parts: [PracticePart]) -> [PracticePart] {
        let terms = IslamArticles.fold(query).split(separator: " ").map(String.init)
        guard !terms.isEmpty else { return [] }
        let matched = parts.filter { part in
            let key = IslamArticles.fold(([part.title, part.caption, part.specimen] + part.keywords).joined(separator: " "))
            return terms.allSatisfy { key.contains($0) }
        }
        return SearchRank.sorted(matched, by: query) { [$0.title, $0.specimen] }
    }
}

/// The rows a practice page's search finds, drawn as the page draws its own.
struct PracticeResults: View {
    let query: String
    let parts: [PracticePart]

    var body: some View {
        let found = PracticePart.matching(query, in: parts)
        if found.isEmpty {
            Section {
                EmptyStateView("Nothing here matches \"\(query)\".", symbol: "magnifyingglass", size: .page)
            }
        } else {
            Section(header: SectionPillHeader(title: String(localized: "SEARCH RESULTS"), count: found.count, icon: "magnifyingglass")) {
                ForEach(found) { part in
                    NavigationLink(destination: LazyDestination { part.destination() }) {
                        ArabicTopicLinkLabel(specimen: part.specimen, title: part.title, caption: part.caption,
                                             face: part.face, wideSpecimen: true)
                    }
                }
            }
        }
    }
}

// MARK: - The article page's own search

/// The search bar at the foot of an article page and its results. Installed by
/// `selectableArticleList(article:)` around the page's List: while a query is typed the page fades out
/// under a results list that shares its wash and bottom insets - IN THIS ARTICLE first (every section
/// of the page that matches, tapped to scroll the page to that heading), then the other articles, which
/// push the way the index results do.
struct ArticleSearchChrome: ViewModifier {
    let articleID: String
    let proxy: ScrollViewProxy
    /// The page's landing handle (see `ArticleScroll`).
    let handle: ArticleScrollHandle
    let disableNowPlayingInset: Bool
    let topContentMargin: CGFloat
    /// The page is mid-landing and stays hidden (see `ArticleScroll`).
    var veiled = false
    /// The page's own sections, scanned in place of the corpus article when the corpus has none for
    /// `articleID` (a generated page). Its headings are the page's `ArticleHeader`s, so a hit still
    /// scrolls to its section. Nil on the catalog pages, which the corpus carries.
    var fallback: IslamArticle? = nil
    /// The page's text as the bar searches it, in place of the corpus: a page the corpus does not
    /// carry, or carries only in English (see `selectableArticleList(kind:)`, `searchablePage`).
    /// Built at the first query and kept while the page is the same (`articleID`).
    var page: (() -> IslamArticle?)? = nil
    var kind: ArticleSearchKind = .article
    /// The pages before and after this one, at the bar's two ends; nil for a page that stands alone.
    var steps: PageSteps? = nil

    @State private var searchText = ""
    /// `page`'s text, once built (a lesson stepped to its neighbour is a new page: see `searched`).
    @State private var builtPage: IslamArticle?
    /// Apple Music-style bar minimization: true while scrolling down.
    @State private var barsCollapsed = false
    /// The heading a result asked for, consumed once the results have faded out.
    @State private var scrollTarget: String?
    @StateObject private var search = IslamArticleSearchModel()
    /// Match, Words and Without for the page's own search (2026-11-24), as the Quran reader's bar has.
    @State private var searchFilters = IslamSearchFilters()

    private var query: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }

    func body(content: Content) -> some View {
        let searching = !query.isEmpty
        content
            // The section this page opened on is the page's own to land on (`SelectableArticleList` has
            // read it above here). Cleared inside, so nothing the page pushes (a door to a library or a
            // prophecy, a link in the prose) inherits it down the stack and lands on a heading of its own.
            .environment(\.articleScrollTarget, nil)
            // Faded rather than removed: the page keeps its scroll position and its measured rows, so the
            // scroll to a picked section starts from where the reader was. It stays faded through the
            // landing and comes back on the heading.
            .opacity(searching || veiled ? 0 : 1)
            .animation(.easeOut(duration: 0.2), value: veiled)
            .overlay {
                if searching {
                    ArticleSearchResults(articleID: articleID, query: query, kind: kind, search: search, filters: $searchFilters) { section in
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                        // Hidden in the same update that clears the search, or the page starts fading
                        // back in at the old spot before the landing hides it again.
                        _ = handle.beginLanding()
                        // Words only the full article has: the full article, under the veil, so the
                        // landing finds the section drawn. The diagrams have no prose to land in.
                        if section.only == .long || handle.length == .diagrams { handle.length = .long }
                        withAnimation { searchText = "" }
                        scrollTarget = section.landing
                    }
                    .transition(.opacity)
                }
            }
            // Apple Music-style: the bottom bar minimizes while scrolling down, restores on scroll-up.
            .collapseBarsOnScroll($barsCollapsed)
            // How far down it is read, as in the Quran's and the hadiths' readers (Abu, 2026-12-29: "Bring that back
            // and add it anywhere else it belongs"): what is read from top to bottom, not a page of tools.
            .scrollProgressBar(!searching && (kind == .article || steps != nil), following: nil)
            .articleListStyle(disableNowPlayingInset: disableNowPlayingInset, topContentMargin: topContentMargin)
            .adaptiveSafeArea(edge: .bottom) {
                PageSearchBar(text: (AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut)),
                                   placeholder: kind == .article ? "Search this article" : String(localized: "Search this page"),
                              steps: steps)
                    .minimizedBarStyle(barsCollapsed)
                    .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
                    .padding(.horizontal, 24)
                    .padding(.bottom, BottomBarCushion.standard)
                    .background(Color.white.opacity(0.00001))
            }
            .onAppear {
                IslamArticleSearchModel.prewarm()
                #if DEBUG
                // `-articleSearch <query>` seeds the page's search; `-articleSearchPick` alongside then
                // taps the first IN THIS ARTICLE row, the only headless way to screenshot both.
                if let seeded = IslamSearchDebug.launchQuery("-articleSearch"), searchText.isEmpty {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { searchText = seeded }
                    if ProcessInfo.processInfo.arguments.contains("-articleSearchPick") {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) {
                            guard let first = search.articleHits.first else { return }
                            _ = handle.beginLanding()
                            withAnimation { searchText = "" }
                            scrollTarget = first.section.landing
                        }
                    }
                }
                #endif
            }
            .onChange(of: searchText) { text in
                search.update(query: text, homes: kind == .article ? Set(IslamArticleHome.allCases) : [], filters: searchFilters,
                              within: articleID, fallback: fallback, page: text.isEmpty ? nil : searched())
                if !text.isEmpty { scrollTarget = nil }
            }
            .onChange(of: searchFilters) { filters in
                guard !searchText.isEmpty else { return }
                search.update(query: searchText, homes: kind == .article ? Set(IslamArticleHome.allCases) : [], filters: filters,
                              within: articleID, fallback: fallback, page: searched())
            }
            .onChange(of: scrollTarget) { target in
                guard let target else { return }
                // The results are still fading out; scroll once the page is back.
                ArticleScroll.land(on: target, proxy: proxy, after: 0.2, handle: handle)
            }
    }

    /// The page's text for this query: built once, and again only for a new page (a lesson's
    /// Previous and Next replace the page in place) or while it is still loading (an explanation
    /// read off the main thread).
    private func searched() -> IslamArticle? {
        guard let page else { return nil }
        if let builtPage, builtPage.id == articleID { return builtPage }
        let built = page()
        builtPage = built
        return built
    }
}

/// The results over an article page: Ask AI, the page's own matching sections, then the other articles.
private struct ArticleSearchResults: View {
    let articleID: String
    let query: String
    let kind: ArticleSearchKind
    @ObservedObject var search: IslamArticleSearchModel
    @Binding var filters: IslamSearchFilters
    /// Called with the tapped section: clears the search and scrolls the page to where it lands (its
    /// heading or anchor), in the full article when only that has it.
    let onScrollTo: (IslamArticle.Section) -> Void

    private var translated: Bool { kind == .page }

    var body: some View {
        List {
            Group {
                AskAISearchSection(query: query, translated: translated)

                // Held until the scan has run, so the page never flashes "nothing matches" mid-keystroke.
                if !search.articleHits.isEmpty || !search.isSearching {
                    Section(header: SectionPillHeader(title: translated ? String(localized: "ON THIS PAGE") : "IN THIS ARTICLE",
                                                      count: search.articleHits.count, countText: SearchResultCount.text(search.articleHits.count, .passage))) {
                        if search.articleHits.isEmpty {
                            EmptyStateView(translated ? String(localized: "No matches on this page.")
                                                      : AppLanguage.article("Nothing in this article matches your search."),
                                           symbol: "text.magnifyingglass")
                            ExactLettersOffRow(isOn: $filters.exactLetters)
                        }

                        ForEach(search.articleHits) { hit in
                            ArticleSectionHitRow(hit: hit, query: query, translated: translated) {
                                onScrollTo(hit.section)
                            }
                            .environment(\.searchWordRule, filters.wordRule(for: query))
                        }
                    }
                }

                if kind == .article {
                    IslamArticleSearchSections(
                        query: query,
                        homes: Set(IslamArticleHome.allCases),
                        contentHits: search.contentHits,
                        isSearching: search.isSearching,
                        showHome: true,
                        excludeArticle: articleID,
                        articlesTitle: "OTHER ARTICLES",
                        passagesTitle: "IN OTHER ARTICLES",
                        hasOtherResults: true,
                        filters: filters
                    )
                }
            }
            .themedListRowBackground()
        }
        // The page's own row of filters rides the RESULTS, not the page under them: an inset on the
        // page would move it while it lands on a section.
        .islamSearchFilterChrome($filters, isSearching: true, homes: [], kinds: [], translated: translated, inPage: true)
        // An overlay outside the page's own `englishArticle()`: an article's results are its English
        // too. A page of the app's own reads in the interface's language.
        .leftToRightContent(kind == .article && AppLanguage.pinsArticlesEnglish)
    }
}

/// One matching section of the open page: the heading in the accent, then the prose around the match.
/// Tapping scrolls the page to the heading - no push, the reader is already on the page.
private struct ArticleSectionHitRow: View {
    @Environment(\.appearance) private var appearance

    let hit: IslamArticleSearch.ContentHit
    let query: String
    /// On a page of the app's own: the menu follows the interface (see `ArticleSearchKind`).
    var translated = false
    let onSelect: () -> Void

    /// The passage as the reader has the vowel marks of the Arabic in it.
    private var shownSnippet: String { appearance.proseTashkeel(hit.snippet, searched: true) }

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            onSelect()
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    // A passage with no heading of its own (a Miracles article's paragraph) is its
                    // words alone.
                    if !hit.section.heading.isEmpty {
                        Text(hit.section.heading)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(appearance.accent)
                            .lineLimit(2)
                    }

                    HighlightedSnippet(
                        source: shownSnippet,
                        term: query,
                        font: .subheadline,
                        accent: appearance.accent,
                        fg: .primary,
                        lineLimit: 4,
                        guaranteeMatch: true
                    )
                }

                Spacer(minLength: 4)

                Image(systemName: "arrow.down.circle")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .islamArticleRowActions(title: hit.section.heading.isEmpty ? hit.article.title : hit.section.heading,
                                copyText: shownSnippet,
                                scrollLabel: translated ? String(localized: "Scroll To Section") : "Scroll To Section",
                                onScrollTo: onSelect, translated: translated)
    }
}

#if DEBUG
/// `-pillarsSearch <query>`, `-guidesSearch <query>`, `-islamSearch <query>`: seed a screen's search a
/// moment after it appears - typing is not scriptable in the simulator, and this is the only way to
/// screenshot the result rows.
enum IslamSearchDebug {
    static func launchQuery(_ argument: String) -> String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let idx = arguments.firstIndex(of: argument), arguments.indices.contains(idx + 1) else { return nil }
        return arguments[idx + 1]
    }
}
#endif
#endif

// MARK: - Article sources

/// The printed works and verified fatwa pages each article's SOURCES section lists. Keyed by the
/// article view's type name (the catalog id). Rows without a URL name a printed work.
enum ArticleSources {
    static let table: [String: [ArticleSource]] = [
        "GodPillarView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Miftāḥ Dār as-Saʿādah", subtitle: "Ibn al-Qayyim, on knowledge, design, and the proofs of the Creator"),
            ArticleSource(title: "Darʾ Taʿāruḍ al-ʿAql wa-n-Naql", subtitle: "Ibn Taymiyyah, revelation and reason do not conflict"),
            ArticleSource(title: "Kashf ash-Shubuhāt", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb"),
            ArticleSource(title: "Existence of God: Any Evidence?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/26745"),
            ArticleSource(title: "Evidence of the Oneness of Allah", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/13532"),
        ],
        "IslamPillarView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Al-Uṣūl ath-Thalāthah", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb, the three fundamental principles"),
            ArticleSource(title: "Kitāb at-Tawḥīd", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb, with Fatḥ al-Majīd by ʿAbd ar-Raḥmān ibn Ḥasan"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "Taysīr al-Karīm ar-Raḥmān"),
            ArticleSource(title: "What Is Islam?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/10446"),
            ArticleSource(title: "The Only Religion in the Sight of Allah", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/287024"),
        ],
        "MuslimPillarView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Al-Uṣūl ath-Thalāthah", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb, the three fundamental principles"),
            ArticleSource(title: "Sharḥ Uṣūl al-Īmān", subtitle: "Ibn al-ʿUthaymīn, on the six pillars of faith"),
            ArticleSource(title: "Fatāwā Arkān al-Islam", subtitle: "Ibn al-ʿUthaymīn, on the pillars of Islam"),
            ArticleSource(title: "Islam and Muslims", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/20756"),
            ArticleSource(title: "What Are the Pillars of Islam?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/13569"),
        ],
        "AllahPillarView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Al-ʿAqīdah al-Wāsiṭiyyah", subtitle: "Ibn Taymiyyah, with the commentary of Ibn al-ʿUthaymīn"),
            ArticleSource(title: "Al-Qawāʿid al-Muthlā", subtitle: "Ibn al-ʿUthaymīn, on the names and attributes of Allah"),
            ArticleSource(title: "Kitāb at-Tawḥīd", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb, with Fatḥ al-Majīd by ʿAbd ar-Raḥmān ibn Ḥasan"),
            ArticleSource(title: "Importance of knowing the Beautiful Names of Allah", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/4043"),
            ArticleSource(title: "Important questions about the beliefs of Ahl as-Sunnah concerning the names and attributes of Allah", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/155478"),
        ],
        "NamesOfAllahPillarView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī 2736 and Ṣaḥīḥ Muslim 2677, with the graded Sunan"),
            ArticleSource(title: "Al-Qawāʿid al-Muthlā", subtitle: "Ibn al-ʿUthaymīn, the rules governing the names and attributes of Allah"),
            ArticleSource(title: "Al-ʿAqīdah al-Wāsiṭiyyah", subtitle: "Ibn Taymiyyah, with the commentary of Ibn al-ʿUthaymīn"),
            ArticleSource(title: "Fatḥ al-Bārī", subtitle: "Ibn Ḥajar al-ʿAsqalānī, on Ṣaḥīḥ al-Bukhārī 2736 and the enumeration"),
            ArticleSource(title: "Importance of knowing the Beautiful Names of Allah", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/4043"),
            ArticleSource(title: "The 99 Names of Allah", subtitle: "Al-Asmāʾ al-Ḥusnā with transliteration and meanings", url: "https://99namesofallah.name/"),
        ],
        "QuranPillarView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Al-Itqān fī ʿUlūm al-Qurʾān", subtitle: "As-Suyūṭī"),
            ArticleSource(title: "Tafsīr Ibn Kathīr", subtitle: "Tafsīr al-Qurʾān al-ʿAẓīm"),
            ArticleSource(title: "Muqaddimah fī Uṣūl at-Tafsīr", subtitle: "Ibn Taymiyyah"),
            ArticleSource(title: "Is the Quran the Word of Allah?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/13804"),
            ArticleSource(title: "Miraculous aspects of the Holy Quran", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/245475"),
        ],
        "QuranRevealedPillarView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Fatḥ al-Bārī", subtitle: "Ibn Ḥajar, on the Book of the Beginning of Revelation in Ṣaḥīḥ al-Bukhārī"),
            ArticleSource(title: "Tafsīr Ibn Kathīr", subtitle: "Tafsīr al-Qurʾān al-ʿAẓīm"),
            ArticleSource(title: "Al-Jawāb aṣ-Ṣaḥīḥ", subtitle: "Ibn Taymiyyah, on the proofs of prophethood"),
            ArticleSource(title: "Is the Quran the Word of Allah?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/13804"),
            ArticleSource(title: "What Is the Evidence that Islam Is True?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/175339"),
        ],
        "ProphetPillarView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Ar-Raḥīq al-Makhtūm (The Sealed Nectar)", subtitle: "Ṣafī ar-Raḥmān al-Mubārakpūrī"),
            ArticleSource(title: "Zād al-Maʿād", subtitle: "Ibn al-Qayyim, the Prophet's guidance in worship and daily life"),
            ArticleSource(title: "Al-Bidāyah wa-n-Nihāyah", subtitle: "Ibn Kathīr"),
            ArticleSource(title: "Who Is Muḥammad?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/11575"),
            ArticleSource(title: "Muḥammad (peace and blessings of Allah be upon him) is the Seal of the Prophets and Messengers", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/113393"),
        ],
        "SunnahPillarView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Miftāḥ al-Jannah fī l-Iḥtijāj bi-s-Sunnah", subtitle: "As-Suyūṭī, on the authority of the Sunnah"),
            ArticleSource(title: "Iʿlām al-Muwaqqiʿīn", subtitle: "Ibn al-Qayyim, on following evidence over men"),
            ArticleSource(title: "Rafʿ al-Malām ʿan al-Aʾimmah al-Aʿlām", subtitle: "Ibn Taymiyyah"),
            ArticleSource(title: "Justification for following the Sunnah", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/604"),
            ArticleSource(title: "If the Quran is perfect and complete and contains everything needed for the laws and regulations of sharīʿah, what need is there for the Sunnah?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/93111"),
        ],
        "HadithPillarView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "The Muqaddimah of Ṣaḥīḥ Muslim", subtitle: "Imām Muslim on the isnād and the rejection of weak reports"),
            ArticleSource(title: "Nukhbat al-Fikar", subtitle: "Ibn Ḥajar al-ʿAsqalānī, hadith terminology, with Nuzhat an-Naẓar"),
            ArticleSource(title: "Silsilat al-Aḥādīth aṣ-Ṣaḥīḥah", subtitle: "Al-Albānī"),
            ArticleSource(title: "Categories of hadith", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/126978"),
            ArticleSource(title: "Guidelines for distinguishing a Ṣaḥīḥ hadith from a Ḍaʿīf one", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/140158"),
        ],
        "ShahadahView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Kitāb at-Tawḥīd", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb, with Fatḥ al-Majīd by ʿAbd ar-Raḥmān ibn Ḥasan"),
            ArticleSource(title: "Al-Uṣūl ath-Thalāthah", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb, the three fundamental principles"),
            ArticleSource(title: "Kashf ash-Shubuhāt", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb"),
            ArticleSource(title: "What Are the Conditions of Lā ilāha illā llāh?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/12295"),
            ArticleSource(title: "Meaning of \"lā ilāha illā llāh Muḥammadun Rasūl Allah\"", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/179"),
        ],
        "SalahView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Ṣifat Ṣalāt an-Nabī", subtitle: "Al-Albānī, the Prophet's prayer described from the Ṣaḥīḥ hadith"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Bulūgh al-Marām", subtitle: "Ibn Ḥajar al-ʿAsqalānī, the hadith of rulings with their grades"),
            ArticleSource(title: "Importance of Prayer", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/12305"),
            ArticleSource(title: "The virtue of one who regularly offers the five daily prayers and does them as enjoined", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/238527"),
        ],
        "SawmView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Fatāwā Arkān al-Islam", subtitle: "Ibn al-ʿUthaymīn, on the pillars of Islam"),
            ArticleSource(title: "Bulūgh al-Marām", subtitle: "Ibn Ḥajar al-ʿAsqalānī, the hadith of rulings with their grades"),
            ArticleSource(title: "Virtues of Ramaḍān", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/13480"),
            ArticleSource(title: "Is Fasting Compulsory?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/26814"),
        ],
        "ZakahView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Fatāwā Arkān al-Islam", subtitle: "Ibn al-ʿUthaymīn, on the pillars of Islam"),
            ArticleSource(title: "Bulūgh al-Marām", subtitle: "Ibn Ḥajar al-ʿAsqalānī, the hadith of rulings with their grades"),
            ArticleSource(title: "Categories of Zakāh Recipients", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/46209"),
            ArticleSource(title: "How to Calculate Zakāh on Money Earned during the Year", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/93414"),
        ],
        "HajjView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "At-Taḥqīq wa-l-Īḍāḥ", subtitle: "Ibn Bāz, on Ḥajj and ʿUmrah"),
            ArticleSource(title: "Manāsik al-Ḥajj wa-l-ʿUmrah", subtitle: "Al-Albānī"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Ḥajj: Its Virtues and Benefits", subtitle: "IslamQA", url: "https://islamqa.info/en/articles/77"),
            ArticleSource(title: "The reason why it is prescribed for Muslims to perform Ḥajj once in a lifetime", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/22466"),
        ],
        "GodView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Al-ʿAqīdah al-Wāsiṭiyyah", subtitle: "Ibn Taymiyyah, with the commentary of Ibn al-ʿUthaymīn"),
            ArticleSource(title: "Al-Qawāʿid al-Muthlā", subtitle: "Ibn al-ʿUthaymīn, on the names and attributes of Allah"),
            ArticleSource(title: "Kitāb at-Tawḥīd", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb, with Fatḥ al-Majīd by ʿAbd ar-Raḥmān ibn Ḥasan"),
            ArticleSource(title: "What Is the Meaning of Belief in Allah?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/34630"),
            ArticleSource(title: "What Is the Meaning of Tawḥīd?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/49030"),
        ],
        "AngelsView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Sharḥ Uṣūl al-Īmān", subtitle: "Ibn al-ʿUthaymīn, on the six pillars of faith"),
            ArticleSource(title: "Al-ʿAqīdah al-Wāsiṭiyyah", subtitle: "Ibn Taymiyyah, with the commentary of Ibn al-ʿUthaymīn"),
            ArticleSource(title: "Al-ʿAqīdah aṭ-Ṭaḥāwiyyah", subtitle: "Aṭ-Ṭaḥāwī, with the commentary of Ibn Abī al-ʿIzz al-Ḥanafī"),
            ArticleSource(title: "Reality of Belief in the Angels", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/9477"),
            ArticleSource(title: "Angels in Islam", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/843"),
        ],
        "BooksView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Sharḥ Uṣūl al-Īmān", subtitle: "Ibn al-ʿUthaymīn, on the six pillars of faith"),
            ArticleSource(title: "Al-ʿAqīdah al-Wāsiṭiyyah", subtitle: "Ibn Taymiyyah, with the commentary of Ibn al-ʿUthaymīn"),
            ArticleSource(title: "Al-ʿAqīdah aṭ-Ṭaḥāwiyyah", subtitle: "Aṭ-Ṭaḥāwī, with the commentary of Ibn Abī al-ʿIzz al-Ḥanafī"),
            ArticleSource(title: "Belief in the Books of Allah", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/9519"),
            ArticleSource(title: "Have the Torah and Gospel Been Changed?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/2001"),
        ],
        "ProphetsView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Sharḥ Uṣūl al-Īmān", subtitle: "Ibn al-ʿUthaymīn, on the six pillars of faith"),
            ArticleSource(title: "Al-ʿAqīdah al-Wāsiṭiyyah", subtitle: "Ibn Taymiyyah, with the commentary of Ibn al-ʿUthaymīn"),
            ArticleSource(title: "Al-ʿAqīdah aṭ-Ṭaḥāwiyyah", subtitle: "Aṭ-Ṭaḥāwī, with the commentary of Ibn Abī al-ʿIzz al-Ḥanafī"),
            ArticleSource(title: "What Is Belief in the Messengers?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/8929"),
            ArticleSource(title: "Belief in the Prophets and Messengers is one of the pillars of faith, not belief in the Messengers only", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/138141"),
        ],
        "ProphetAdamView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on the āyāt of each prophet\u{2019}s account"),
            ArticleSource(title: "Qaṣaṣ al-Anbiyāʾ", subtitle: "Ibn Kathīr, the stories of the prophets, drawn from al-Bidāyah wa-n-Nihāyah"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "ʿAbd ar-Raḥmān as-Saʿdī, Taysīr al-Karīm ar-Raḥmān"),
            ArticleSource(title: "Creation of Man in Islam", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/13286"),
        ],
        "ProphetIdrisView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on the āyāt of each prophet\u{2019}s account"),
            ArticleSource(title: "Qaṣaṣ al-Anbiyāʾ", subtitle: "Ibn Kathīr, the stories of the prophets, drawn from al-Bidāyah wa-n-Nihāyah"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "ʿAbd ar-Raḥmān as-Saʿdī, Taysīr al-Karīm ar-Raḥmān"),
            ArticleSource(title: "Attitude towards al-Isrāʾīliyyāt", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/22289"),
        ],
        "ProphetNuhView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on the āyāt of each prophet\u{2019}s account"),
            ArticleSource(title: "Qaṣaṣ al-Anbiyāʾ", subtitle: "Ibn Kathīr, the stories of the prophets, drawn from al-Bidāyah wa-n-Nihāyah"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "ʿAbd ar-Raḥmān as-Saʿdī, Taysīr al-Karīm ar-Raḥmān"),
            ArticleSource(title: "Did everyone on earth drown at the great Flood at the time of Nūḥ (peace be upon him)?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/130293"),
        ],
        "ProphetHudView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on the āyāt of each prophet\u{2019}s account"),
            ArticleSource(title: "Qaṣaṣ al-Anbiyāʾ", subtitle: "Ibn Kathīr, the stories of the prophets, drawn from al-Bidāyah wa-n-Nihāyah"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "ʿAbd ar-Raḥmān as-Saʿdī, Taysīr al-Karīm ar-Raḥmān"),
        ],
        "ProphetSalihView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on the āyāt of each prophet\u{2019}s account"),
            ArticleSource(title: "Qaṣaṣ al-Anbiyāʾ", subtitle: "Ibn Kathīr, the stories of the prophets, drawn from al-Bidāyah wa-n-Nihāyah"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "ʿAbd ar-Raḥmān as-Saʿdī, Taysīr al-Karīm ar-Raḥmān"),
        ],
        "ProphetIbrahimView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on the āyāt of each prophet\u{2019}s account"),
            ArticleSource(title: "Qaṣaṣ al-Anbiyāʾ", subtitle: "Ibn Kathīr, the stories of the prophets, drawn from al-Bidāyah wa-n-Nihāyah"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "ʿAbd ar-Raḥmān as-Saʿdī, Taysīr al-Karīm ar-Raḥmān"),
            ArticleSource(title: "Which Son was to be Sacrificed?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/5522"),
        ],
        "ProphetLutView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on the āyāt of each prophet\u{2019}s account"),
            ArticleSource(title: "Qaṣaṣ al-Anbiyāʾ", subtitle: "Ibn Kathīr, the stories of the prophets, drawn from al-Bidāyah wa-n-Nihāyah"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "ʿAbd ar-Raḥmān as-Saʿdī, Taysīr al-Karīm ar-Raḥmān"),
            ArticleSource(title: "The Punishment For Homosexuality", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/38622"),
        ],
        "ProphetIsmailView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on the āyāt of each prophet\u{2019}s account"),
            ArticleSource(title: "Qaṣaṣ al-Anbiyāʾ", subtitle: "Ibn Kathīr, the stories of the prophets, drawn from al-Bidāyah wa-n-Nihāyah"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "ʿAbd ar-Raḥmān as-Saʿdī, Taysīr al-Karīm ar-Raḥmān"),
        ],
        "ProphetIshaqView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on the āyāt of each prophet\u{2019}s account"),
            ArticleSource(title: "Qaṣaṣ al-Anbiyāʾ", subtitle: "Ibn Kathīr, the stories of the prophets, drawn from al-Bidāyah wa-n-Nihāyah"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "ʿAbd ar-Raḥmān as-Saʿdī, Taysīr al-Karīm ar-Raḥmān"),
        ],
        "ProphetYaqubView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on the āyāt of each prophet\u{2019}s account"),
            ArticleSource(title: "Qaṣaṣ al-Anbiyāʾ", subtitle: "Ibn Kathīr, the stories of the prophets, drawn from al-Bidāyah wa-n-Nihāyah"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "ʿAbd ar-Raḥmān as-Saʿdī, Taysīr al-Karīm ar-Raḥmān"),
        ],
        "ProphetYusufView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on the āyāt of each prophet\u{2019}s account"),
            ArticleSource(title: "Qaṣaṣ al-Anbiyāʾ", subtitle: "Ibn Kathīr, the stories of the prophets, drawn from al-Bidāyah wa-n-Nihāyah"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "ʿAbd ar-Raḥmān as-Saʿdī, Taysīr al-Karīm ar-Raḥmān"),
        ],
        "ProphetAyyubView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on the āyāt of each prophet\u{2019}s account"),
            ArticleSource(title: "Qaṣaṣ al-Anbiyāʾ", subtitle: "Ibn Kathīr, the stories of the prophets, drawn from al-Bidāyah wa-n-Nihāyah"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "ʿAbd ar-Raḥmān as-Saʿdī, Taysīr al-Karīm ar-Raḥmān"),
        ],
        "ProphetShuaybView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on the āyāt of each prophet\u{2019}s account"),
            ArticleSource(title: "Qaṣaṣ al-Anbiyāʾ", subtitle: "Ibn Kathīr, the stories of the prophets, drawn from al-Bidāyah wa-n-Nihāyah"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "ʿAbd ar-Raḥmān as-Saʿdī, Taysīr al-Karīm ar-Raḥmān"),
            ArticleSource(title: "Was Shuʿayb (peace be upon him) sent to more than one people?", subtitle: "IslamQA, answer 264784 (Arabic)", url: "https://islamqa.info/ar/answers/264784"),
        ],
        "ProphetMusaView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on the āyāt of each prophet\u{2019}s account"),
            ArticleSource(title: "Qaṣaṣ al-Anbiyāʾ", subtitle: "Ibn Kathīr, the stories of the prophets, drawn from al-Bidāyah wa-n-Nihāyah"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "ʿAbd ar-Raḥmān as-Saʿdī, Taysīr al-Karīm ar-Raḥmān"),
            ArticleSource(title: "A brief look at Mūsā (peace be upon him)", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/10242"),
        ],
        "ProphetHarunView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on the āyāt of each prophet\u{2019}s account"),
            ArticleSource(title: "Qaṣaṣ al-Anbiyāʾ", subtitle: "Ibn Kathīr, the stories of the prophets, drawn from al-Bidāyah wa-n-Nihāyah"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "ʿAbd ar-Raḥmān as-Saʿdī, Taysīr al-Karīm ar-Raḥmān"),
        ],
        "ProphetDhulKiflView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on the āyāt of each prophet\u{2019}s account"),
            ArticleSource(title: "Qaṣaṣ al-Anbiyāʾ", subtitle: "Ibn Kathīr, the stories of the prophets, drawn from al-Bidāyah wa-n-Nihāyah"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "ʿAbd ar-Raḥmān as-Saʿdī, Taysīr al-Karīm ar-Raḥmān"),
            ArticleSource(title: "Who is the Dhul-Kifl mentioned in the Quran?", subtitle: "IslamQA, answer 241585 (Arabic)", url: "https://islamqa.info/ar/answers/241585"),
        ],
        "ProphetDawudView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on the āyāt of each prophet\u{2019}s account"),
            ArticleSource(title: "Qaṣaṣ al-Anbiyāʾ", subtitle: "Ibn Kathīr, the stories of the prophets, drawn from al-Bidāyah wa-n-Nihāyah"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "ʿAbd ar-Raḥmān as-Saʿdī, Taysīr al-Karīm ar-Raḥmān"),
        ],
        "ProphetSulaymanView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on the āyāt of each prophet\u{2019}s account"),
            ArticleSource(title: "Qaṣaṣ al-Anbiyāʾ", subtitle: "Ibn Kathīr, the stories of the prophets, drawn from al-Bidāyah wa-n-Nihāyah"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "ʿAbd ar-Raḥmān as-Saʿdī, Taysīr al-Karīm ar-Raḥmān"),
            ArticleSource(title: "The standing of Sulaymān (peace be upon him), and the disbelief of whoever accused him of magic", subtitle: "IslamQA, answer 303167 (Arabic)", url: "https://islamqa.info/ar/answers/303167"),
        ],
        "ProphetIlyasView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on the āyāt of each prophet\u{2019}s account"),
            ArticleSource(title: "Qaṣaṣ al-Anbiyāʾ", subtitle: "Ibn Kathīr, the stories of the prophets, drawn from al-Bidāyah wa-n-Nihāyah"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "ʿAbd ar-Raḥmān as-Saʿdī, Taysīr al-Karīm ar-Raḥmān"),
        ],
        "ProphetAlyasaView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on the āyāt of each prophet\u{2019}s account"),
            ArticleSource(title: "Qaṣaṣ al-Anbiyāʾ", subtitle: "Ibn Kathīr, the stories of the prophets, drawn from al-Bidāyah wa-n-Nihāyah"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "ʿAbd ar-Raḥmān as-Saʿdī, Taysīr al-Karīm ar-Raḥmān"),
        ],
        "ProphetYunusView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on the āyāt of each prophet\u{2019}s account"),
            ArticleSource(title: "Qaṣaṣ al-Anbiyāʾ", subtitle: "Ibn Kathīr, the stories of the prophets, drawn from al-Bidāyah wa-n-Nihāyah"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "ʿAbd ar-Raḥmān as-Saʿdī, Taysīr al-Karīm ar-Raḥmān"),
            ArticleSource(title: "Calling upon Allah with the supplication of Dhun-Nūn", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/318430"),
        ],
        "ProphetZakariyaView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on the āyāt of each prophet\u{2019}s account"),
            ArticleSource(title: "Qaṣaṣ al-Anbiyāʾ", subtitle: "Ibn Kathīr, the stories of the prophets, drawn from al-Bidāyah wa-n-Nihāyah"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "ʿAbd ar-Raḥmān as-Saʿdī, Taysīr al-Karīm ar-Raḥmān"),
        ],
        "ProphetYahyaView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on the āyāt of each prophet\u{2019}s account"),
            ArticleSource(title: "Qaṣaṣ al-Anbiyāʾ", subtitle: "Ibn Kathīr, the stories of the prophets, drawn from al-Bidāyah wa-n-Nihāyah"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "ʿAbd ar-Raḥmān as-Saʿdī, Taysīr al-Karīm ar-Raḥmān"),
        ],
        "ProphetIsaView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on the āyāt of each prophet\u{2019}s account"),
            ArticleSource(title: "Qaṣaṣ al-Anbiyāʾ", subtitle: "Ibn Kathīr, the stories of the prophets, drawn from al-Bidāyah wa-n-Nihāyah"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "ʿAbd ar-Raḥmān as-Saʿdī, Taysīr al-Karīm ar-Raḥmān"),
            ArticleSource(title: "Muslims\u{2019} Belief About Jesus", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/43148"),
        ],
        "ProphetMuhammadView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on the āyāt of each prophet\u{2019}s account"),
            ArticleSource(title: "Qaṣaṣ al-Anbiyāʾ", subtitle: "Ibn Kathīr, the stories of the prophets, drawn from al-Bidāyah wa-n-Nihāyah"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "ʿAbd ar-Raḥmān as-Saʿdī, Taysīr al-Karīm ar-Raḥmān"),
            ArticleSource(title: "Muḥammad (peace and blessings of Allah be upon him) is the Seal of the Prophets and Messengers", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/113393"),
        ],
        "DayView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Sharḥ Uṣūl al-Īmān", subtitle: "Ibn al-ʿUthaymīn, on the six pillars of faith"),
            ArticleSource(title: "Al-ʿAqīdah al-Wāsiṭiyyah", subtitle: "Ibn Taymiyyah, with the commentary of Ibn al-ʿUthaymīn"),
            ArticleSource(title: "Al-ʿAqīdah aṭ-Ṭaḥāwiyyah", subtitle: "Aṭ-Ṭaḥāwī, with the commentary of Ibn Abī al-ʿIzz al-Ḥanafī"),
            ArticleSource(title: "The reality of belief in the Last Day", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/13994"),
            ArticleSource(title: "What Will Happen on the Day Of Resurrection?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/220511"),
        ],
        "QadarView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Sharḥ Uṣūl al-Īmān", subtitle: "Ibn al-ʿUthaymīn, on the six pillars of faith"),
            ArticleSource(title: "Shifāʾ al-ʿAlīl", subtitle: "Ibn al-Qayyim, on divine decree"),
            ArticleSource(title: "Al-ʿAqīdah al-Wāsiṭiyyah", subtitle: "Ibn Taymiyyah, with the commentary of Ibn al-ʿUthaymīn"),
            ArticleSource(title: "What Is Qadar in Islam?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/34732"),
            ArticleSource(title: "Al-Qaḍāʾ wal Qadar according to Ahl as-Sunnah", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/49004"),
        ],
        // The overviews of the counted sets (2026-11-26).
        "FivePillarsOverviewView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Jāmiʿ al-ʿUlūm wa-l-Ḥikam", subtitle: "Ibn Rajab, on the hadith of Jibrīl and “Islam is built on five” (hadith 2 and 3 of an-Nawawī's Forty)"),
            ArticleSource(title: "Al-Uṣūl ath-Thalāthah", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb, the second principle: Islam, īmān and iḥsān"),
            ArticleSource(title: "Sharḥ Thalāthat al-Uṣūl", subtitle: "Ibn al-ʿUthaymīn, the pillars of Islam with their evidence"),
        ],
        "SixPillarsOverviewView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Sharḥ Uṣūl al-Īmān", subtitle: "Ibn al-ʿUthaymīn, on the six pillars of faith"),
            ArticleSource(title: "Kitāb al-Īmān", subtitle: "Ibn Taymiyyah, on īmān and Islam said together and apart, and how īmān rises and falls (Majmūʿ al-Fatāwā, vol. 7)"),
            ArticleSource(title: "Jāmiʿ al-ʿUlūm wa-l-Ḥikam", subtitle: "Ibn Rajab, on the hadith of Jibrīl (hadith 2 of an-Nawawī's Forty)"),
            ArticleSource(title: "What Is the Meaning of Belief in Allah?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/34630"),
        ],
        "ThreePillarsOverviewView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Sharḥ Thalāthat al-Uṣūl", subtitle: "Ibn al-ʿUthaymīn, the definitions of the three categories of tawḥīd (Majmūʿ Fatāwā wa-Rasāʾil, vol. 6)"),
            ArticleSource(title: "Al-Qawāʿid al-Arbaʿ", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb, that the idolaters affirmed Allah's Lordship"),
            ArticleSource(title: "Al-ʿAqīdah al-Wāsiṭiyyah", subtitle: "Ibn Taymiyyah, with the commentary of Ibn al-ʿUthaymīn"),
            ArticleSource(title: "What Is the Meaning of Tawḥīd?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/49030"),
            ArticleSource(title: "Dividing Tawḥīd into categories", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/10262"),
        ],
        "HolyMosquesOverviewView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Fatḥ al-Bārī", subtitle: "Ibn Ḥajar al-ʿAsqalānī, commentary on Ṣaḥīḥ al-Bukhārī"),
            ArticleSource(title: "Iqtiḍāʾ aṣ-Ṣirāṭ al-Mustaqīm", subtitle: "Ibn Taymiyyah"),
            ArticleSource(title: "Does the Multiplied Prayer Reward Apply to All of the Ḥaram (sanctuary)?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/124812"),
            ArticleSource(title: "The Importance of Al-Quds for Muslims", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/7726"),
        ],
        "RububiyyahView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Sharḥ Thalāthat al-Uṣūl", subtitle: "Ibn al-ʿUthaymīn, the definitions of the three categories of tawḥīd (Majmūʿ Fatāwā wa-Rasāʾil, vol. 6)"),
            ArticleSource(title: "Al-Qawāʿid al-Arbaʿ", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb, the first principle"),
            ArticleSource(title: "At-Tadmuriyyah", subtitle: "Ibn Taymiyyah, that no people held two equal makers (Majmūʿ al-Fatāwā, vol. 3)"),
            ArticleSource(title: "What Is Tawḥīd Ar-Rubūbiyyah?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/49025"),
            ArticleSource(title: "Dividing Tawḥīd into categories", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/10262"),
        ],
        "UluhiyyahView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Sharḥ Thalāthat al-Uṣūl", subtitle: "Ibn al-ʿUthaymīn, the definitions of the three categories of tawḥīd (Majmūʿ Fatāwā wa-Rasāʾil, vol. 6)"),
            ArticleSource(title: "Al-Uṣūl ath-Thalāthah", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb, the kinds of worship"),
            ArticleSource(title: "Kitāb at-Tawḥīd", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb, with al-Qawl al-Mufīd by Ibn al-ʿUthaymīn"),
            ArticleSource(title: "Al-ʿUbūdiyyah", subtitle: "Ibn Taymiyyah, the definition of worship"),
            ArticleSource(title: "Madārij as-Sālikīn", subtitle: "Ibn al-Qayyim, the two kinds of tawḥīd (vol. 3)"),
            ArticleSource(title: "Al-Ikhlāṣ wa-n-Niyyah", subtitle: "Ibn Abī ad-Dunyā, al-Fuḍayl ibn ʿIyāḍ on the sincere and correct deed"),
            ArticleSource(title: "Conditions of Acceptability of Deeds by Allah", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/14258"),
            ArticleSource(title: "The real meaning of ʿubūdiyyah (true submission to Allah)", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/49016"),
        ],
        "AsmaSifatView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Sharḥ Thalāthat al-Uṣūl", subtitle: "Ibn al-ʿUthaymīn, the definitions of the three categories of tawḥīd (Majmūʿ Fatāwā wa-Rasāʾil, vol. 6)"),
            ArticleSource(title: "Al-ʿAqīdah al-Wāsiṭiyyah", subtitle: "Ibn Taymiyyah, with the commentary of Ibn al-ʿUthaymīn"),
            ArticleSource(title: "At-Tadmuriyyah", subtitle: "Ibn Taymiyyah, the two principles on the attributes (Majmūʿ al-Fatāwā, vol. 3)"),
            ArticleSource(title: "Al-Qawāʿid al-Muthlā", subtitle: "Ibn al-ʿUthaymīn, the rules on the names and attributes of Allah"),
            ArticleSource(title: "Al-Asmāʾ wa-ṣ-Ṣifāt and Sharḥ Uṣūl Iʿtiqād Ahl as-Sunnah", subtitle: "Al-Bayhaqī and al-Lālakāʾī, the statements of the Salaf with their chains"),
            ArticleSource(title: "Ash-Sharīʿah and Mukhtaṣar al-ʿUluww", subtitle: "Al-Ājurrī; and adh-Dhahabī's al-ʿUluww abridged by al-Albānī, with his gradings"),
            ArticleSource(title: "Darʾ Taʿāruḍ al-ʿAql wa-n-Naql", subtitle: "Ibn Taymiyyah, on tafwīḍ (vol. 1)"),
            ArticleSource(title: "How to Understand the Names and Attributes of Allah", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/178915"),
            ArticleSource(title: "Meaning of tafwīḍ with regard to the names and attributes of Allah", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/138920"),
            ArticleSource(title: "Is Allah above the Throne?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/11035"),
        ],
        "HaramView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Fatḥ al-Bārī", subtitle: "Ibn Ḥajar al-ʿAsqalānī, commentary on Ṣaḥīḥ al-Bukhārī"),
            ArticleSource(title: "Al-Bidāyah wa-n-Nihāyah", subtitle: "Ibn Kathīr"),
            ArticleSource(title: "Iqtiḍāʾ aṣ-Ṣirāṭ al-Mustaqīm", subtitle: "Ibn Taymiyyah"),
            ArticleSource(title: "Does the Multiplied Prayer Reward Apply to All of the Ḥaram (sanctuary)?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/124812"),
            ArticleSource(title: "Righteous deeds in Makkah are better than those done elsewhere, but we do not know to what degree they are better, except in the case of prayer", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/118128"),
        ],
        "NabawiView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Fatḥ al-Bārī", subtitle: "Ibn Ḥajar al-ʿAsqalānī, commentary on Ṣaḥīḥ al-Bukhārī"),
            ArticleSource(title: "Al-Bidāyah wa-n-Nihāyah", subtitle: "Ibn Kathīr"),
            ArticleSource(title: "Iqtiḍāʾ aṣ-Ṣirāṭ al-Mustaqīm", subtitle: "Ibn Taymiyyah"),
            ArticleSource(title: "Etiquette of Visiting the Prophet's Mosque", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/34464"),
            ArticleSource(title: "Islamic Guidelines for Visitors to the Prophet's Mosque", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/36863"),
        ],
        "AqsaView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Fatḥ al-Bārī", subtitle: "Ibn Ḥajar al-ʿAsqalānī, commentary on Ṣaḥīḥ al-Bukhārī"),
            ArticleSource(title: "Al-Bidāyah wa-n-Nihāyah", subtitle: "Ibn Kathīr"),
            ArticleSource(title: "Iqtiḍāʾ aṣ-Ṣirāṭ al-Mustaqīm", subtitle: "Ibn Taymiyyah"),
            ArticleSource(title: "Kashf al-Mushkil", subtitle: "Ibn al-Jawzī, on the forty years between the two mosques"),
            ArticleSource(title: "Who First Built al-Masjid al-Ḥarām and al-Masjid al-Aqṣā?", subtitle: "IslamQA (Arabic)", url: "https://islamqa.info/ar/answers/209366"),
            ArticleSource(title: "Was Al-Masjid Al-Aqṣā Built on the Temple’s Ruins?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/224401"),
            ArticleSource(title: "Was the Temple of Sulaymān Real or a Myth?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/230200"),
            ArticleSource(title: "The Importance of Al-Quds for Muslims", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/7726"),
            ArticleSource(title: "Is al-Masjid al-Aqṣā considered to be a sanctuary?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/34751"),
        ],
        "CompileView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Al-Itqān fī ʿUlūm al-Qurʾān", subtitle: "As-Suyūṭī"),
            ArticleSource(title: "Faḍāʾil al-Qurʾān in Ṣaḥīḥ al-Bukhārī", subtitle: "The chapters on the collection of the Quran"),
            ArticleSource(title: "Fatḥ al-Bārī", subtitle: "Ibn Ḥajar al-ʿAsqalānī, commentary on Ṣaḥīḥ al-Bukhārī"),
            ArticleSource(title: "An-Nashr fī al-Qirāʾāt al-ʿAshr", subtitle: "Ibn al-Jazarī, on the Uthmanic copies and why they were left without dots"),
            ArticleSource(title: "Majmūʿ al-Fatāwā", subtitle: "Ibn Taymiyyah, his answer on the seven aḥruf (vol. 13)"),
            ArticleSource(title: "ʿUthmān's compilation of the Muṣḥaf in one style (Ḥarf)", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/125091"),
            ArticleSource(title: "Who Wrote the Quran?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/10012"),
        ],
        "TafsirView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Muqaddimah fī Uṣūl at-Tafsīr", subtitle: "Ibn Taymiyyah"),
            ArticleSource(title: "Tafsīr Ibn Kathīr", subtitle: "Tafsīr al-Qurʾān al-ʿAẓīm"),
            ArticleSource(title: "Tafsīr aṭ-Ṭabarī", subtitle: "Jāmiʿ al-Bayān fī Taʾwīl al-Qurʾān"),
            ArticleSource(title: "The principles of tafsīr (Quranic exegesis)", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/287146"),
            ArticleSource(title: "Tafsīr on the basis of narrated texts and tafsīr on the basis of individual understanding", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/205290"),
        ],
        "TajweedView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Al-Muqaddimah al-Jazariyyah", subtitle: "Ibn al-Jazarī, the rules of recitation in verse"),
            ArticleSource(title: "At-Tamhīd fī ʿIlm at-Tajwīd", subtitle: "Ibn al-Jazarī"),
            ArticleSource(title: "An-Nashr fī l-Qirāʾāt al-ʿAshr", subtitle: "Ibn al-Jazarī"),
            ArticleSource(title: "Is It Obligatory to Read the Quran with Tajwīd?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/125106"),
            ArticleSource(title: "She resolved to memorize the Quran but was told to learn Tajwīd first", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/84312"),
        ],
        "QuranWordsPillarView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Iqtiḍāʾ aṣ-Ṣirāṭ al-Mustaqīm", subtitle: "Ibn Taymiyyah, on Arabic as part of the religion (ed. Nāṣir al-ʿAql, vol. 1)"),
            ArticleSource(title: "Tafsīr as-Saʿdī", subtitle: "ʿAbd ar-Raḥmān as-Saʿdī, Taysīr al-Karīm ar-Raḥmān"),
            ArticleSource(title: "Tafsīr Ibn Kathīr", subtitle: "Tafsīr al-Qurʾān al-ʿAẓīm"),
            ArticleSource(title: "The Quranic Arabic Corpus", subtitle: "The word, dictionary-word and root counts, checked against the app's Ḥafṣ text"),
            ArticleSource(title: "Will a person be rewarded for reading Quran even if he does not know the meaning of what he reads?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/4040"),
            ArticleSource(title: "Do You Get Reward for Listening to the Quran Without Understanding It?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/150633"),
            ArticleSource(title: "Is it wājib (obligatory) for non-Arabs to learn Arabic?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/6524"),
        ],
        "MuqattaatPillarView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr Ibn Kathīr", subtitle: "Tafsīr al-Qurʾān al-ʿAẓīm"),
            ArticleSource(title: "Tafsīr aṭ-Ṭabarī", subtitle: "Jāmiʿ al-Bayān fī Taʾwīl al-Qurʾān"),
            ArticleSource(title: "Al-Itqān fī ʿUlūm al-Qurʾān", subtitle: "As-Suyūṭī"),
            ArticleSource(title: "The meaning of al-Ḥurūf al-muqaṭṭaʿah in the Quran", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/21811"),
            ArticleSource(title: "There is no contradiction between the description of the Quran as being clear and explained in detail, and the appearance of the Ḥurūf muqaṭṭaʿah in it", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/242365"),
        ],
        "JuzView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Al-Itqān fī ʿUlūm al-Qurʾān", subtitle: "As-Suyūṭī"),
            ArticleSource(title: "Al-Burhān fī ʿUlūm al-Qurʾān", subtitle: "Az-Zarkashī"),
            ArticleSource(title: "Tafsīr Ibn Kathīr", subtitle: "Tafsīr al-Qurʾān al-ʿAẓīm"),
            ArticleSource(title: "The division of the Quran into parts and portions", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/109885"),
            ArticleSource(title: "Do the thirty juzʾ of the Quran have special names?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/153745"),
        ],
        "AhrufView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "An-Nashr fī l-Qirāʾāt al-ʿAshr", subtitle: "Ibn al-Jazarī"),
            ArticleSource(title: "Majmūʿ al-Fatāwā", subtitle: "Ibn Taymiyyah, his answer on the seven aḥruf (vol. 13)"),
            ArticleSource(title: "Al-Ibānah ʿan Maʿānī al-Qirāʾāt", subtitle: "Makkī ibn Abī Ṭālib"),
            ArticleSource(title: "Al-Itqān fī ʿUlūm al-Qurʾān", subtitle: "As-Suyūṭī"),
            ArticleSource(title: "The revelation of the Quran in seven styles (aḥruf, sing. Ḥarf)", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/5142"),
            ArticleSource(title: "ʿUthmān's compilation of the Muṣḥaf in one style (Ḥarf)", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/125091"),
        ],
        "RiwayatDifferencesView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Ḥirz al-Amānī wa-Wajh at-Tahānī (ash-Shāṭibiyyah)", subtitle: "Al-Qāsim ibn Fīrruh ash-Shāṭibī, the principles of the seven readings"),
            ArticleSource(title: "Ad-Durrah al-Muḍiyyah", subtitle: "Ibn al-Jazarī, the three readings that complete the ten"),
            ArticleSource(title: "An-Nashr fī al-Qirāʾāt al-ʿAshr", subtitle: "Ibn al-Jazarī, the ten readings and their narrators"),
            ArticleSource(title: "Al-Muḥkam fī Naqṭ al-Maṣāḥif", subtitle: "Abū ʿAmr ad-Dānī, on the marks added to the muṣḥaf"),
            ArticleSource(title: "The printed muṣḥafs of the twenty riwāyāt", subtitle: "The King Fahd Complex and Islamweb editions this app’s texts are taken from"),
        ],
        "HadithSciencesView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "The Muqaddimah of Ṣaḥīḥ Muslim", subtitle: "Imām Muslim on the isnād, with the sayings of Ibn Sīrīn and Ibn al-Mubārak"),
            ArticleSource(title: "Muqaddimah Ibn aṣ-Ṣalāh", subtitle: "Ibn aṣ-Ṣalāh, ʿUlūm al-Hadith, with ash-Shāfiʿī’s ar-Risālah on the conditions of a report"),
            ArticleSource(title: "Nuzhat an-Naẓar and Taqrīb at-Tahdhīb", subtitle: "Ibn Ḥajar al-ʿAsqalānī, on the terms of the science and the ranks of the narrators"),
            ArticleSource(title: "Conditions of a Ṣaḥīḥ (sound) hadith", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/79163"),
            ArticleSource(title: "The science of hadith is based on reason and sharʿī guidelines", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/239540"),
        ],
        "HadithPreservationView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Fatḥ al-Bārī and Hady as-Sārī", subtitle: "Ibn Ḥajar al-ʿAsqalānī, on the writing of hadith and his count of Ṣaḥīḥ al-Bukhārī"),
            ArticleSource(title: "Muqaddimah Ibn aṣ-Ṣalāh", subtitle: "Ibn aṣ-Ṣalāh, ʿUlūm al-Hadith, on the writing of hadith and the two Ṣaḥīḥs"),
            ArticleSource(title: "Ṣaḥīfah Hammām ibn Munabbih", subtitle: "Edited by Muḥammad Ḥamīdullāh, with an introduction on the early compilation of hadith"),
            ArticleSource(title: "The soundness of the hadith “Do not write anything from me…” and explanation of what it means", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/22394"),
            ArticleSource(title: "What are the reasons why the hadiths were written down?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/488953"),
        ],
        "HadithRejectorsView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Ar-Risālah and Jimāʿ al-ʿIlm", subtitle: "Ash-Shāfiʿī, on the Sunnah as the Wisdom, and his debate with a man who rejected all reports"),
            ArticleSource(title: "Al-Iḥkām fī Uṣūl al-Aḥkām", subtitle: "Ibn Ḥazm, on the one who takes only what he finds in the Quran"),
            ArticleSource(title: "Jāmiʿ Bayān al-ʿIlm wa-Faḍlih", subtitle: "Ibn ʿAbd al-Barr, the chapter on the place of the Sunnah beside the Book"),
            ArticleSource(title: "AHL Al-Quran Movement in Colonial Punjab: Exclusion of Hadith Literature", subtitle: "Saadia Sumbal, Journal of Social Sciences and Humanities 29:1 (2021)", url: "https://ojs.aiou.edu.pk/index.php/jssh/article/view/2202"),
            ArticleSource(title: "Refutation of those who quote the Holy Quran to reject the Sunnah and justify not acting upon it", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/256435"),
        ],
        "ProvingCaseView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "The Complete Case", subtitle: "Proving Islam, the methodology and the note on intellectual honesty", url: "https://provingislam.net/"),
            ArticleSource(title: "Nuzhat an-Naẓar", subtitle: "Ibn Ḥajar al-ʿAsqalānī, on the mutawātir report and the certainty it gives"),
            ArticleSource(title: "Al-Jawāb aṣ-Ṣaḥīḥ li-man Baddala Dīn al-Masīḥ", subtitle: "Ibn Taymiyyah, his reply to a Christian treatise sent from Cyprus"),
        ],
        "ProvingFingerprintView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "The Complete Case", subtitle: "Proving Islam, the section on the human fingerprint test", url: "https://provingislam.net/"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on 4:82 and 18:86"),
            ArticleSource(title: "Ibn an-Nafīs, the pulmonary circulation, and the Islamic Golden Age", subtitle: "John B. West, Journal of Applied Physiology, 2008", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC2612469/"),
            ArticleSource(title: "The Variation of Animals and Plants under Domestication", subtitle: "Charles Darwin, 1868, where he proposed pangenesis"),
            ArticleSource(title: "Dialogue Concerning the Two Chief World Systems", subtitle: "Galileo Galilei, 1632, whose fourth day sets out his theory of the tides"),
        ],
        "ProvingProphetView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "As-Silsilah aṣ-Ṣaḥīḥah", subtitle: "Muḥammad Nāṣir ad-Dīn al-Albānī, no. 92: the report of ʿAqīl ibn Abī Ṭālib, graded ḥasan"),
            ArticleSource(title: "Al-Jāmiʿ li-Aḥkām al-Qurʾān", subtitle: "Al-Qurṭubī, on what the Prophet concealed in Quran 33:37"),
            ArticleSource(title: "The Complete Case", subtitle: "Proving Islam, the section on the Prophet’s character and the psychology of fraud", url: "https://provingislam.net/"),
            ArticleSource(title: "Detailed discussion about the verse “But you did hide in yourself that which Allah will make manifest” [al-Aḥzāb 33:37]", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/96464"),
        ],
        "ProvingContinuationView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Majmūʿ al-Fatāwā", subtitle: "Ibn Taymiyyah, vol. 18, on “I was a prophet while Ādam was between spirit and body”"),
            ArticleSource(title: "The Holy Bible, King James Version", subtitle: "Deuteronomy 6:4 and Mark 12:29"),
            ArticleSource(title: "The Complete Case", subtitle: "Proving Islam, the section on prophetic continuation", url: "https://provingislam.net/"),
            ArticleSource(title: "Muḥammad (peace and blessings of Allah be upon him) is the Seal of the Prophets and Messengers", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/113393"),
        ],
        "ProvingStylometryView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Iʿjāz al-Qurʾān", subtitle: "Abū Bakr al-Bāqillānī, the chapter on the speech of the Prophet"),
            ArticleSource(title: "The Chronology of the Quran: A Stylometric Research Program", subtitle: "Behnam Sadeghi, Arabica 58 (2011), pages 210–299"),
            ArticleSource(title: "Author discrimination between the Holy Quran and Prophet’s statements", subtitle: "Ḥalīm Sayoud, Literary and Linguistic Computing 27:4 (2012), pages 427–444", url: "https://academic.oup.com/dsh/article-abstract/27/4/427/941526"),
            ArticleSource(title: "The Complete Case", subtitle: "Proving Islam, the section on stylometry", url: "https://provingislam.net/"),
        ],
        "ProvingPreservationView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Al-Jāmiʿ li-Aḥkām al-Qurʾān", subtitle: "Al-Qurṭubī, on 15:9 and the scriptures entrusted to their guardians"),
            ArticleSource(title: "Ṣanʿāʾ 1 and the Origins of the Quran", subtitle: "Behnam Sadeghi and Mohsen Goudarzi, Der Islam 87 (2012), pages 1–129"),
            ArticleSource(title: "A Textual Commentary on the Greek New Testament", subtitle: "Bruce M. Metzger, on Mark 16:9–20, John 7:53–8:11 and 1 John 5:7–8"),
            ArticleSource(title: "Birmingham Quran manuscript dated among the oldest in the world", subtitle: "University of Birmingham, 22 July 2015", url: "https://www.birmingham.ac.uk/news-archive/2015/birmingham-quran-manuscript-dated-among-the-oldest-in-the-world"),
            ArticleSource(title: "The Complete Case", subtitle: "Proving Islam, the section on preservation", url: "https://provingislam.net/"),
        ],
        "ProvingIjazView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Al-Itqān fī ʿUlūm al-Qurʾān", subtitle: "As-Suyūṭī, the chapter on the inimitability of the Quran"),
            ArticleSource(title: "Al-Mustadrak ʿalā aṣ-Ṣaḥīḥayn", subtitle: "Al-Ḥākim, with adh-Dhahabī's Talkhīṣ: the report of al-Walīd ibn al-Mughīrah"),
            ArticleSource(title: "Al-Istīʿāb fī Maʿrifat al-Aṣḥāb", subtitle: "Ibn ʿAbd al-Barr, the entry on Labīd ibn Rabīʿah"),
            ArticleSource(title: "Miraculous aspects of the Holy Quran", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/245475"),
            ArticleSource(title: "The Complete Case", subtitle: "Proving Islam, the section on the unmatched Quran", url: "https://provingislam.net/"),
        ],
        "ProvingScienceView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī"),
            ArticleSource(title: "Jāmiʿ al-Bayān and Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "aṭ-Ṭabarī and Ibn Kathīr, for the classical range of meaning of each verse"),
            ArticleSource(title: "Al-Muwāfaqāt", subtitle: "ash-Shāṭibī, on the limits of reading the sciences into the Quran"),
            ArticleSource(title: "History of Animals, Meteorology and Generation of Animals", subtitle: "Aristotle, the Greek science the Quran's age inherited, on bees, hail, metals and the embryo"),
            ArticleSource(title: "Development of Religion and Thought in Ancient Egypt", subtitle: "James Henry Breasted (1912), on the Pyramid Texts"),
            ArticleSource(title: "The Complete Case", subtitle: "Proving Islam, the section on scientific compatibility", url: "https://provingislam.net/"),
        ],
        "ProvingProphecyView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with Sunan Abī Dāwūd, Jāmiʿ at-Tirmidhī, Sunan an-Nasāʾī and Sunan Ibn Mājah"),
            ArticleSource(title: "Sharḥ Ṣaḥīḥ Muslim", subtitle: "an-Nawawī, on the hadith of the Turks and of the last Chosroes and Caesar"),
            ArticleSource(title: "ʿAwn al-Maʿbūd", subtitle: "The commentary on Sunan Abī Dāwūd, on the hadith of al-Baṣrah and the Tigris"),
            ArticleSource(title: "The History of the Decline and Fall of the Roman Empire", subtitle: "Edward Gibbon, chapter 46, on the Persian war of Heraclius"),
            ArticleSource(title: "The Complete Case", subtitle: "Proving Islam, the section on prophecy", url: "https://provingislam.net/"),
            ArticleSource(title: "Proofs of Islam", subtitle: "Proving Islam: prophecies and historical accuracies", url: "https://provingislam.com/proofs"),
        ],
        "ProvingSourcesView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "The Bible in Arabic", subtitle: "Sidney H. Griffith, Princeton University Press, 2013"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on 6:105, 16:103 and 2:102"),
            ArticleSource(title: "Majmūʿ al-Fatāwā", subtitle: "Ibn Taymiyyah, on the protection of the prophets (4/319-320)"),
            ArticleSource(title: "The Complete Case", subtitle: "Proving Islam, the section on historical and scriptural knowledge", url: "https://provingislam.net/"),
            ArticleSource(title: "Quranic Accuracy Vs. Biblical Error: The Kings & Pharaohs of Egypt", subtitle: "Islamic Awareness, citing Gardiner's Egyptian Grammar and Wilkinson's Dictionary of Ancient Egypt", url: "https://www.islamic-awareness.org/quran/contrad/external/josephdetail.html"),
        ],
        "ProvingBibleView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with al-Ḥākim’s Mustadrak"),
            ArticleSource(title: "Al-Jawāb aṣ-Ṣaḥīḥ li man Baddala Dīn al-Masīḥ", subtitle: "Ibn Taymiyyah, the chapters on the glad tidings of the earlier prophets and the Fāraqlīṭ"),
            ArticleSource(title: "Hidāyat al-Ḥayārā fī Ajwibat al-Yahūd wa-n-Naṣārā", subtitle: "Ibn al-Qayyim, with the debate on Deuteronomy 18 in the Maghrib"),
            ArticleSource(title: "Iẓhār al-Ḥaqq", subtitle: "Raḥmatullāh al-Kayrānawī, the sixteenth glad tiding: the parable of the vineyard"),
            ArticleSource(title: "The Holy Bible, King James Version", subtitle: "Every Bible passage quoted; the Jewish readings from Rashi and the Aramaic Targum"),
            ArticleSource(title: "The Complete Case", subtitle: "Proving Islam, the section on Biblical prophecies", url: "https://provingislam.net/"),
        ],
        "ProvingScriptureView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on 5:48, 2:63, 7:171 and 27:76, and his introduction on the reports of the People of the Book"),
            ArticleSource(title: "The Mishnah, the Talmud and the Midrash", subtitle: "Mishnah Sanhedrin 4:5; Babylonian Talmud, Shabbat 88a and Bava Metzia 86b; Genesis Rabbah 48:14; Pirkei de-Rabbi Eliezer 21; Midrash Tanhuma, Bereshit 10"),
            ArticleSource(title: "The Holy Bible, King James Version, and the Arabic Gospel of the Infancy", subtitle: "The Bible as quoted; the infancy gospel in the Ante-Nicene Fathers, volume 8"),
            ArticleSource(title: "The failure of a Jewish program of public satire in the squares of Medina", subtitle: "Reuven Firestone, in the journal Judaism (1997), on “we hear and we disobey”"),
            ArticleSource(title: "The Complete Case", subtitle: "Proving Islam, the section on the Quran and prior scripture", url: "https://provingislam.net/"),
        ],
        "ProvingEthicsView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Al-Arbaʿūn an-Nawawiyyah", subtitle: "An-Nawawī, hadith 32 (no harm) and 33 (proof on the claimant), with his gradings"),
            ArticleSource(title: "On Liberty", subtitle: "John Stuart Mill, 1859: the harm principle"),
            ArticleSource(title: "The “Constitution” of Medina: Translation, Commentary, and Meaning Today", subtitle: "Ovamir Anjum, Yaqeen Institute for Islamic Research, 2021"),
            ArticleSource(title: "The Complete Case", subtitle: "Proving Islam, the section on ethics and law", url: "https://provingislam.net/"),
            ArticleSource(title: "Which Islamic or Quranic verse or quote is written on Harvard's main gate?", subtitle: "Harvard Library, Ask a Librarian: Quran 4:135 in the Words of Justice exhibit", url: "https://ask.library.harvard.edu/faq/82441"),
        ],
        "ProvingJesusView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "The Holy Bible, King James Version", subtitle: "The Gospels, Acts and Hebrews, quoted in the standard text of the Authorized Version"),
            ArticleSource(title: "Al-Jawāb aṣ-Ṣaḥīḥ li man Baddala Dīn al-Masīḥ", subtitle: "Ibn Taymiyyah, on John 17:3 and John 20:17 among the Gospels’ own witness"),
            ArticleSource(title: "The Catholic Encyclopedia", subtitle: "“The Blessed Trinity” (1912), on Theophilus of Antioch and Tertullian"),
            ArticleSource(title: "Trinity: History of Trinitarian Doctrines", subtitle: "Stanford Encyclopedia of Philosophy", url: "https://plato.stanford.edu/entries/trinity/trinity-history.html"),
            ArticleSource(title: "The Complete Case", subtitle: "Proving Islam, the section on Jesus", url: "https://provingislam.net/"),
        ],
        "ProvingGodView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Darʾ Taʿāruḍ al-ʿAql wa-n-Naql", subtitle: "Ibn Taymiyyah, on why a regress of causes is impossible"),
            ArticleSource(title: "Just Six Numbers", subtitle: "Martin Rees (1999), the constants on which stars and life depend"),
            ArticleSource(title: "The Beginning of the Universe", subtitle: "Alexander Vilenkin, Inference: International Review of Science (2015), on the Borde-Guth-Vilenkin theorem"),
            ArticleSource(title: "Fine-Tuning", subtitle: "Stanford Encyclopedia of Philosophy", url: "https://plato.stanford.edu/entries/fine-tuning/"),
            ArticleSource(title: "The Complete Case", subtitle: "Proving Islam, the section on God’s existence", url: "https://provingislam.net/"),
        ],
        "ProvingQuestionsView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "The Complete Case", subtitle: "Proving Islam, the section on the key questions", url: "https://provingislam.net/"),
            ArticleSource(title: "King or Pharaoh?", subtitle: "Mohammad Baqer, Proving Islam", url: "https://provingislam.com/proofs/kingorpharaoh"),
            ArticleSource(title: "Author discrimination between the Holy Quran and Prophet’s statements", subtitle: "Ḥalīm Sayoud, Literary and Linguistic Computing 27:4, 2012"),
            ArticleSource(title: "The Chronology of the Quran: A Stylometric Research Program", subtitle: "Behnam Sadeghi, Arabica 58, 2011"),
            ArticleSource(title: "The Codex of a Companion of the Prophet and the Quran of the Prophet", subtitle: "Behnam Sadeghi and Uwe Bergmann, Arabica 57, 2010, on the Ṣanʿāʾ palimpsest"),
        ],
        "ProvingClosingView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "The Complete Case", subtitle: "Proving Islam, the closing argument and its pillars", url: "https://provingislam.net/"),
            ArticleSource(title: "Proofs of Islam", subtitle: "Proving Islam, the proof articles on prophecy and history", url: "https://provingislam.com/proofs"),
            ArticleSource(title: "Nuzhat an-Naẓar", subtitle: "Ibn Ḥajar al-ʿAsqalānī, on the mutawātir report and the certainty it gives"),
        ],
        "QiraatView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "An-Nashr fī l-Qirāʾāt al-ʿAshr", subtitle: "Ibn al-Jazarī"),
            ArticleSource(title: "Al-Ibānah ʿan Maʿānī al-Qirāʾāt", subtitle: "Makkī ibn Abī Ṭālib"),
            ArticleSource(title: "Al-Itqān fī ʿUlūm al-Qurʾān", subtitle: "As-Suyūṭī"),
            ArticleSource(title: "The revelation of the Quran in seven styles (aḥruf, sing. Ḥarf)", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/5142"),
            ArticleSource(title: "Ruling on one who, whilst praying, switches between the seven modes of recitation that were narrated via mutawātir reports", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/192182"),
            ArticleSource(title: "Majmūʿ al-Fatāwā", subtitle: "Ibn Taymiyyah, his answer on the seven aḥruf and the readings (vol. 13)"),
            ArticleSource(title: "Al-Majmūʿ Sharḥ al-Muhadhdhab", subtitle: "An-Nawawī, on reciting the shādh readings (3/392)"),
            ArticleSource(title: "Ghāyat an-Nihāyah fī Ṭabaqāt al-Qurrāʾ", subtitle: "Ibn al-Jazarī, the lives and teachers of the readers"),
            ArticleSource(title: "Mīzān al-Iʿtidāl", subtitle: "Adh-Dhahabī, on Ḥumrān ibn Aʿyan"),
        ],
        "HijriCalendarView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr Ibn Kathīr", subtitle: "Tafsīr al-Qurʾān al-ʿAẓīm"),
            ArticleSource(title: "Al-Bidāyah wa-n-Nihāyah", subtitle: "Ibn Kathīr"),
            ArticleSource(title: "Fatḥ al-Bārī", subtitle: "Ibn Ḥajar al-ʿAsqalānī, commentary on Ṣaḥīḥ al-Bukhārī"),
            ArticleSource(title: "Why Is the Age of Islam Based on the Beginning of Hijrah?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/176819"),
            ArticleSource(title: "The reason why the Hijrī months are called by their well-known names", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/211395"),
        ],
        "SacredMonthsView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr Ibn Kathīr", subtitle: "Tafsīr al-Qurʾān al-ʿAẓīm, on Quran 9:36-37"),
            ArticleSource(title: "Tabyīn al-ʿAjab bimā Warada fī Faḍl Rajab", subtitle: "Ibn Ḥajar al-ʿAsqalānī, on what is and is not established about Rajab"),
            ArticleSource(title: "Laṭāʾif al-Maʿārif", subtitle: "Ibn Rajab al-Ḥanbalī, on the seasons of the year and their acts of worship"),
            ArticleSource(title: "Majmūʿ al-Fatāwā", subtitle: "Ibn Taymiyyah, on the sacred months and on innovated observances"),
            ArticleSource(title: "Virtues of al-Muḥarram", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/204142"),
            ArticleSource(title: "Is Fasting in the Month of Rajab Recommended?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/75394"),
        ],
        "MoonSightingView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Fatḥ al-Bārī", subtitle: "Ibn Ḥajar al-ʿAsqalānī, the book of fasting, on sighting the crescent"),
            ArticleSource(title: "Al-Majmūʿ Sharḥ al-Muhadhdhab", subtitle: "An-Nawawī, on the sighting and on the differing places of moonrise"),
            ArticleSource(title: "Fatāwā Ibn Bāz and the Permanent Committee for Scholarly Research and Iftāʾ", subtitle: "On sighting versus calculation, and on one sighting for the ummah"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, on each land following its own sighting"),
            ArticleSource(title: "Sighting the moon not following astronomical calculations", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/1226"),
            ArticleSource(title: "Should he fast with his own country or with any country that sights the new moon?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/106487"),
        ],
        "SeerahView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Ar-Raḥīq al-Makhtūm (The Sealed Nectar)", subtitle: "Ṣafī ar-Raḥmān al-Mubārakpūrī"),
            ArticleSource(title: "Zād al-Maʿād", subtitle: "Ibn al-Qayyim, the Prophet's guidance in worship and daily life"),
            ArticleSource(title: "Al-Bidāyah wa-n-Nihāyah", subtitle: "Ibn Kathīr"),
            ArticleSource(title: "Important books for the seeker of Islamic knowledge", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/14082"),
            ArticleSource(title: "Biography of the Prophet", subtitle: "IslamQA", url: "https://islamqa.info/en/categories/topics/263/biography-of-the-prophet"),
        ],
        "FarewellView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Zād al-Maʿād", subtitle: "Ibn al-Qayyim, the Prophet's guidance in worship and daily life"),
            ArticleSource(title: "Ar-Raḥīq al-Makhtūm (The Sealed Nectar)", subtitle: "Ṣafī ar-Raḥmān al-Mubārakpūrī"),
            ArticleSource(title: "Fatḥ al-Bārī", subtitle: "Ibn Ḥajar al-ʿAsqalānī, commentary on Ṣaḥīḥ al-Bukhārī"),
            ArticleSource(title: "حَجَّةُ الوَدَاع", subtitle: "IslamQA", url: "https://islamqa.info/ar/answers/175128"),
            ArticleSource(title: "مُقتَطَفَاتٌ مِن خُطبَةِ حَجَّةِ الوَدَاع", subtitle: "Ibn Bāz", url: "https://binbaz.org.sa/videos/96/%D9%85%D9%82%D8%AA%D8%B7%D9%81%D8%A7%D8%AA-%D9%85%D9%86-%D8%AE%D8%B7%D8%A8%D8%A9-%D8%AD%D8%AC%D8%A9-%D8%A7%D9%84%D9%88%D8%AF%D8%A7%D8%B9"),
        ],
        "AhlulBaytView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Al-ʿAqīdah al-Wāsiṭiyyah", subtitle: "Ibn Taymiyyah, with the commentary of Ibn al-ʿUthaymīn"),
            ArticleSource(title: "Minhāj as-Sunnah an-Nabawiyyah", subtitle: "Ibn Taymiyyah"),
            ArticleSource(title: "Faḍāʾil aṣ-Ṣaḥābah", subtitle: "Aḥmad ibn Ḥanbal"),
            ArticleSource(title: "Zād al-Maʿād", subtitle: "Ibn al-Qayyim, the chapter on his children"),
            ArticleSource(title: "Who Are Ahl al-Bayt?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/10055"),
            ArticleSource(title: "Prophet Muḥammad’s Children: How Many?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/23294"),
            ArticleSource(title: "Virtues of Ahl Al-Bayt", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/121948"),
        ],
        "ProphetChildrenView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Zād al-Maʿād", subtitle: "Ibn al-Qayyim, the chapter on his children"),
            ArticleSource(title: "Aṭ-Ṭabaqāt al-Kubrā", subtitle: "Ibn Saʿd, the entries on his children and his wives"),
            ArticleSource(title: "Al-Istīʿāb fī Maʿrifat al-Aṣḥāb", subtitle: "Ibn ʿAbd al-Barr, on Khadījah and her four daughters"),
            ArticleSource(title: "Fatḥ al-Bārī", subtitle: "Ibn Ḥajar al-ʿAsqalānī"),
            ArticleSource(title: "Prophet Muḥammad’s Children: How Many?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/23294"),
            ArticleSource(title: "Wives of Prophet Muḥammad", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/47072"),
        ],
        "WivesView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Aṭ-Ṭabaqāt al-Kubrā", subtitle: "Ibn Saʿd, the entries on his children and his wives"),
            ArticleSource(title: "Al-Iṣābah fī Tamyīz aṣ-Ṣaḥābah", subtitle: "Ibn Ḥajar al-ʿAsqalānī"),
            ArticleSource(title: "Siyar Aʿlām an-Nubalāʾ", subtitle: "Adh-Dhahabī"),
            ArticleSource(title: "Al-ʿAqīdah al-Wāsiṭiyyah", subtitle: "Ibn Taymiyyah, with the commentary of Ibn al-ʿUthaymīn"),
            ArticleSource(title: "Wives of Prophet Muḥammad", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/47072"),
            ArticleSource(title: "The attitudes of the Messenger of Allah (blessings and peace of Allah be upon him) towards his wives and his good treatment of them", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/191429"),
        ],
        "SahabahView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Al-Iṣābah fī Tamyīz aṣ-Ṣaḥābah", subtitle: "Ibn Ḥajar al-ʿAsqalānī"),
            ArticleSource(title: "Siyar Aʿlām an-Nubalāʾ", subtitle: "Adh-Dhahabī"),
            ArticleSource(title: "Al-ʿAqīdah al-Wāsiṭiyyah", subtitle: "Ibn Taymiyyah, with the commentary of Ibn al-ʿUthaymīn"),
            ArticleSource(title: "Virtues of the Ṣaḥābah (Prophet's Companions)", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/83121"),
            ArticleSource(title: "The view of Ahl as-Sunnah towards the Ṣaḥābah and the leadership of Abū Bakr aṣ-Ṣiddīq", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/13713"),
        ],
        "CaliphatesView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Al-Bidāyah wa-n-Nihāyah", subtitle: "Ibn Kathīr"),
            ArticleSource(title: "Tārīkh al-Khulafāʾ", subtitle: "As-Suyūṭī"),
            ArticleSource(title: "Minhāj as-Sunnah an-Nabawiyyah", subtitle: "Ibn Taymiyyah"),
            ArticleSource(title: "How the caliph of the Muslims is appointed", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/111836"),
            ArticleSource(title: "The hadith \"There will appear among you twelve imāms coming one after another, all of them from Quraysh.\"", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/146316"),
        ],
        "MadhabView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Kitāb al-ʿIlm", subtitle: "Ibn al-ʿUthaymīn, question 80, on keeping to one madhhab"),
            ArticleSource(title: "Majmūʿ al-Fatāwā", subtitle: "Ibn Taymiyyah, volume 20"),
            ArticleSource(title: "Iʿlām al-Muwaqqiʿīn", subtitle: "Ibn al-Qayyim, on following evidence over men"),
            ArticleSource(title: "Rafʿ al-Malām ʿan al-Aʾimmah al-Aʿlām", subtitle: "Ibn Taymiyyah"),
            ArticleSource(title: "Jāmiʿ Bayān al-ʿIlm wa-Faḍlih", subtitle: "Ibn ʿAbd al-Barr"),
            ArticleSource(title: "Do You Have to Follow a Madhhab?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/21420"),
            ArticleSource(title: "Why are there differences of opinion among the imāms concerning fiqhī matters? Is it essential to follow one of the madhhabs?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/128658"),
        ],
        "AqeedahMadhabView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Al-ʿAqīdah al-Wāsiṭiyyah", subtitle: "Ibn Taymiyyah, with the commentary of Ibn al-ʿUthaymīn"),
            ArticleSource(title: "Sharḥ Uṣūl Iʿtiqād Ahl as-Sunnah", subtitle: "Al-Lālakāʾī, the creed of the Salaf with chains"),
            ArticleSource(title: "Al-Ibānah ʿan Uṣūl ad-Diyānah", subtitle: "Abū al-Ḥasan al-Ashʿarī, his final creed"),
            ArticleSource(title: "Khalq Afʿāl al-ʿIbād", subtitle: "Al-Bukhārī, against the Jahmiyyah"),
            ArticleSource(title: "Minhāj as-Sunnah an-Nabawiyyah and at-Tisʿīniyyah", subtitle: "Ibn Taymiyyah, on the two senses of Ahl as-Sunnah and the degrees of the Jahmiyyah"),
            ArticleSource(title: "Shifāʾ al-ʿAlīl", subtitle: "Ibn al-Qayyim, the four levels of the decree"),
            ArticleSource(title: "Who are the Ashʿarīs? Are they among Ahl as-Sunnah?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/226290"),
            ArticleSource(title: "Differences between Māturīdīs and Ahl as-Sunnah", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/205836"),
        ],
        "AhlusSunnahView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Uṣūl as-Sunnah", subtitle: "Aḥmad ibn Ḥanbal, the creed of the Salaf in his own words"),
            ArticleSource(title: "Sharḥ as-Sunnah", subtitle: "Al-Barbahārī"),
            ArticleSource(title: "Al-ʿAqīdah al-Wāsiṭiyyah", subtitle: "Ibn Taymiyyah, with the commentary of Ibn al-ʿUthaymīn"),
            ArticleSource(title: "Who are Ahl as-Sunnah wa-l-Jamāʿah?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/10777"),
            ArticleSource(title: "Which Group Is the Saved One?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/90112"),
        ],
        "FiqhAqeedahManhajView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Al-Uṣūl ath-Thalāthah", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb, the three fundamental principles"),
            ArticleSource(title: "Lumʿat al-Iʿtiqād", subtitle: "Ibn Qudāmah al-Maqdisī, with the commentary of Ibn al-ʿUthaymīn"),
            ArticleSource(title: "Iʿlām al-Muwaqqiʿīn", subtitle: "Ibn al-Qayyim, on following evidence over men"),
            ArticleSource(title: "What Is ʿAqīdah?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/951"),
            ArticleSource(title: "Difference between Sharīʿah, Fiqh and Uṣūl Al-Fiqh", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/282538"),
        ],
        "SahabahScholarsView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Al-Iṣābah fī Tamyīz aṣ-Ṣaḥābah", subtitle: "Ibn Ḥajar al-ʿAsqalānī"),
            ArticleSource(title: "Siyar Aʿlām an-Nubalāʾ", subtitle: "Adh-Dhahabī"),
            ArticleSource(title: "Al-ʿAqīdah al-Wāsiṭiyyah", subtitle: "Ibn Taymiyyah, with the commentary of Ibn al-ʿUthaymīn"),
            ArticleSource(title: "Who Is ʿAbdullāh ibn ʿAbbās?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/330016"),
            ArticleSource(title: "The Rightly-Guided Caliphs (may Allah be pleased with them) were more knowledgeable and more virtuous than the rest of the Ṣaḥābah", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/211865"),
        ],
        "SalafScholarsView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Siyar Aʿlām an-Nubalāʾ", subtitle: "Adh-Dhahabī"),
            ArticleSource(title: "Al-Intiqāʾ fī Faḍāʾil ath-Thalāthah al-Aʾimmah al-Fuqahāʾ", subtitle: "Ibn ʿAbd al-Barr"),
            ArticleSource(title: "Uṣūl as-Sunnah", subtitle: "Aḥmad ibn Ḥanbal, the creed of the Salaf in his own words"),
            ArticleSource(title: "Brief overview of the madhhab of Imām Abū Ḥanīfah", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/46992"),
            ArticleSource(title: "A brief biography of Imām Aḥmad", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/153333"),
        ],
        "TabariView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr aṭ-Ṭabarī", subtitle: "Jāmiʿ al-Bayān fī Taʾwīl al-Qurʾān"),
            ArticleSource(title: "Tārīkh ar-Rusul wa-l-Mulūk", subtitle: "Aṭ-Ṭabarī"),
            ArticleSource(title: "Siyar Aʿlām an-Nubalāʾ", subtitle: "Adh-Dhahabī"),
            ArticleSource(title: "Which is more sound, Tafsīr Ibn Kathīr or Tafsīr aṭ-Ṭabarī?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/43778"),
        ],
        "IbnTaymiyyahView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Al-ʿAqīdah al-Wāsiṭiyyah", subtitle: "Ibn Taymiyyah, with the commentary of Ibn al-ʿUthaymīn"),
            ArticleSource(title: "Majmūʿ al-Fatāwā", subtitle: "Ibn Taymiyyah"),
            ArticleSource(title: "Al-Aʿlām al-ʿAliyyah fī Manāqib Ibn Taymiyyah", subtitle: "Al-Bazzār"),
            ArticleSource(title: "The ʿaqīdah of Shaykh al-Islam Ibn Taymiyyah and the praise of the imāms for him and Ibn Ḥajar's attitude towards him", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/96323"),
            ArticleSource(title: "Effect of Shaykh al-Islam Ibn Taymiyyah on the daʿwah of Shaykh Muḥammad ibn ʿAbd al-Wahhāb", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/89671"),
        ],
        "IbnQayyimView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Madārij as-Sālikīn", subtitle: "Ibn al-Qayyim"),
            ArticleSource(title: "Zād al-Maʿād", subtitle: "Ibn al-Qayyim, the Prophet's guidance in worship and daily life"),
            ArticleSource(title: "Iʿlām al-Muwaqqiʿīn", subtitle: "Ibn al-Qayyim, on following evidence over men"),
            ArticleSource(title: "تَرجَمَةُ ابنِ القَيِّمِ وَابنِ الجَوزِيِّ ، وَمَعنَى \"نَفَعَنَا اللَّهُ بِبَرَكَتِهِم\" فِي كَلَامِ العُلَمَاء", subtitle: "IslamQA", url: "https://islamqa.info/ar/answers/127762"),
            ArticleSource(title: "Specious arguments of the Ashʿarīs about Ibn al-Qayyim and Ibn Abī l-ʿIzz (may Allah have mercy on them)", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/235416"),
        ],
        "DhahabiView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Siyar Aʿlām an-Nubalāʾ", subtitle: "Adh-Dhahabī"),
            ArticleSource(title: "Al-ʿUluww li-l-ʿAliyy al-Ghaffār", subtitle: "Adh-Dhahabī"),
            ArticleSource(title: "Tadhkirat al-Ḥuffāẓ", subtitle: "Adh-Dhahabī"),
            ArticleSource(title: "Biography of Imām adh-Dhahabī", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/229097"),
        ],
        "IbnKathirView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr Ibn Kathīr", subtitle: "Tafsīr al-Qurʾān al-ʿAẓīm"),
            ArticleSource(title: "Al-Bidāyah wa-n-Nihāyah", subtitle: "Ibn Kathīr"),
            ArticleSource(title: "Al-Bāʿith al-Ḥathīth", subtitle: "Ibn Kathīr, on hadith sciences"),
            ArticleSource(title: "تَرجَمَةٌ مُوجَزَةٌ لِلحَافِظِ ابنِ كَثِير", subtitle: "IslamQA", url: "https://islamqa.info/ar/answers/110699"),
            ArticleSource(title: "التَّعرِيفُ بِكِتَابِ البِدَايَةِ وَالنِّهَايَةِ وَكُتُبٌ يُنصَحُ بِاقتِنَائِهَا", subtitle: "Ibn Bāz", url: "https://binbaz.org.sa/fatwas/12339/%D8%A7%D9%84%D8%AA%D8%B9%D8%B1%D9%8A%D9%81-%D8%A8%D9%83%D8%AA%D8%A7%D8%A8-%D8%A7%D9%84%D8%A8%D8%AF%D8%A7%D9%8A%D8%A9-%D9%88%D8%A7%D9%84%D9%86%D9%87%D8%A7%D9%8A%D8%A9-%D9%88%D9%83%D8%AA%D8%A8-%D9%8A%D9%86%D8%B5%D8%AD-%D8%A8%D8%A7%D9%82%D8%AA%D9%86%D8%A7%D8%A6%D9%87%D8%A7"),
        ],
        "LaterScholarsView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Majmūʿ Fatāwā wa-Maqālāt", subtitle: "Ibn Bāz"),
            ArticleSource(title: "Majmūʿ Fatāwā wa-Rasāʾil", subtitle: "Ibn al-ʿUthaymīn"),
            ArticleSource(title: "Silsilat al-Aḥādīth aṣ-Ṣaḥīḥah", subtitle: "Al-Albānī"),
            ArticleSource(title: "Shaykh al-Albānī (may Allah have mercy on him) was a great muḥaddith and a mujtahid faqīh", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/113687"),
            ArticleSource(title: "Advice to those who do not recognize the Salafī scholars and call them Wahhābīs", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/12203"),
        ],
        "TawhidView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Kitāb at-Tawḥīd", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb, with Fatḥ al-Majīd by ʿAbd ar-Raḥmān ibn Ḥasan"),
            ArticleSource(title: "Al-Uṣūl ath-Thalāthah", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb, the three fundamental principles"),
            ArticleSource(title: "Kashf ash-Shubuhāt", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb"),
            ArticleSource(title: "What Is the Meaning of Tawḥīd?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/49030"),
            ArticleSource(title: "What Are the Conditions of Lā ilāha illā llāh?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/12295"),
        ],
        "SalafiyyahView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Uṣūl as-Sunnah", subtitle: "Aḥmad ibn Ḥanbal, the creed of the Salaf in his own words"),
            ArticleSource(title: "Sharḥ as-Sunnah", subtitle: "Al-Barbahārī"),
            ArticleSource(title: "Ad-Durar as-Saniyyah", subtitle: "The letters and creed of Muḥammad ibn ʿAbd al-Wahhāb and the scholars of Najd"),
            ArticleSource(title: "Al-Ansāb", subtitle: "As-Samʿānī, the entry on the ascription “as-Salafī”"),
            ArticleSource(title: "Siyar Aʿlām an-Nubalāʾ", subtitle: "Adh-Dhahabī, the imāms he called Salafī"),
            ArticleSource(title: "Al-Muḥaddith al-Fāṣil", subtitle: "Ar-Rāmahurmuzī, the words of az-Zuhrī"),
            ArticleSource(title: "Sharaf Aṣḥāb al-Hadith", subtitle: "Al-Khaṭīb al-Baghdādī"),
            ArticleSource(title: "Sharḥ Uṣūl Iʿtiqād Ahl as-Sunnah", subtitle: "Al-Lālakāʾī, the creed of Abū Ḥātim ar-Rāzī"),
            ArticleSource(title: "Majmūʿ al-Fatāwā", subtitle: "Ibn Taymiyyah, volumes 4 and 33"),
            ArticleSource(title: "Who Are Ahl al-Hadith?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/12761"),
            ArticleSource(title: "Who are the Wahhābīs and what is their message?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/10867"),
            ArticleSource(title: "Muḥammad ibn ʿAbd al-Wahhāb – a reformer concerning whom many malicious lies have been told", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/36616"),
        ],
        "QuranSunnahView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Miftāḥ al-Jannah fī l-Iḥtijāj bi-s-Sunnah", subtitle: "As-Suyūṭī, on the authority of the Sunnah"),
            ArticleSource(title: "Iʿlām al-Muwaqqiʿīn", subtitle: "Ibn al-Qayyim, on following evidence over men"),
            ArticleSource(title: "Rafʿ al-Malām ʿan al-Aʾimmah al-Aʿlām", subtitle: "Ibn Taymiyyah"),
            ArticleSource(title: "Justification for following the Sunnah", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/604"),
            ArticleSource(title: "The misguided sect of al-Qurāniyyīn", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/3440"),
        ],
        "ShirkView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Kitāb at-Tawḥīd", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb, with Fatḥ al-Majīd by ʿAbd ar-Raḥmān ibn Ḥasan"),
            ArticleSource(title: "Kashf ash-Shubuhāt", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb"),
            ArticleSource(title: "Ighāthat al-Lahfān", subtitle: "Ibn al-Qayyim"),
            ArticleSource(title: "What Is Shirk and its types?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/34817"),
            ArticleSource(title: "Minor shirk", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/91763"),
        ],
        "KufrView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Nawāqiḍ al-Islam", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb, with the commentary of Ibn al-ʿUthaymīn"),
            ArticleSource(title: "Majmūʿ al-Fatāwā, volumes 3 and 12", subtitle: "Ibn Taymiyyah, on takfīr and its conditions"),
            ArticleSource(title: "Madārij as-Sālikīn", subtitle: "Ibn al-Qayyim"),
            ArticleSource(title: "Is there scholarly consensus on all ten things which nullify Islam that were mentioned by Imām Muḥammad ibn ʿAbd al-Wahhāb?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/227935"),
            ArticleSource(title: "What Is Takfīr?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/85102"),
        ],
        "BidahView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Al-Iʿtiṣām", subtitle: "Ash-Shāṭibī, on innovation"),
            ArticleSource(title: "Iqtiḍāʾ aṣ-Ṣirāṭ al-Mustaqīm", subtitle: "Ibn Taymiyyah"),
            ArticleSource(title: "Al-Ibānah al-Kubrā", subtitle: "Ibn Baṭṭah"),
            ArticleSource(title: "Bidʿah Ḥasanah (\"Good Innovations\")", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/864"),
            ArticleSource(title: "What Is the Meaning of Bidʿah?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/7277"),
            ArticleSource(title: "Jāmiʿ al-ʿUlūm wa-l-Ḥikam", subtitle: "Ibn Rajab, on hadith 28, \"every innovation is misguidance\""),
            ArticleSource(title: "The Notion of Bidʿah Ḥasanah: the Statements of Imām ash-Shāfiʿī", subtitle: "Bidah.com, part 3 of the series", url: "https://www.bidah.com/articles/rouuz-the-notion-of-bidah-hasanah-good-innovation-in-worship-destroyed-part-3.cfm"),
            ArticleSource(title: "Majmūʿ al-Fatāwā", subtitle: "Ibn Taymiyyah, the definition of bidʿah in belief and worship (vol. 18)"),
            ArticleSource(title: "Which Group Is the Saved One?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/90112"),
        ],
        "QiraatContradictView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "An-Nashr fī al-Qirāʾāt al-ʿAshr", subtitle: "Ibn al-Jazarī, on the three kinds of difference between the readings"),
            ArticleSource(title: "Majmūʿ al-Fatāwā", subtitle: "Ibn Taymiyyah, the fatwā on the seven aḥruf (vol. 13)"),
            ArticleSource(title: "Tafsīr Ibn Kathīr", subtitle: "Tafsīr al-Qurʾān al-ʿAẓīm, on al-Māʾidah 5:6"),
            ArticleSource(title: "The revelation of the Quran in seven styles (aḥruf)", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/5142"),
            ArticleSource(title: "The seven modes of recitation are mutawātir", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/178120"),
        ],
        "AwrahView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Majmūʿ al-Fatāwā", subtitle: "Ibn Taymiyyah, the chapter on dress in prayer (vol. 22)"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, on the conditions of prayer"),
            ArticleSource(title: "Fatāwā al-Lajnah ad-Dāʾimah", subtitle: "The Permanent Committee, fatwās 5128 and 21302"),
            ArticleSource(title: "Risālat al-Ḥijāb and Jilbāb al-Marʾah al-Muslimah", subtitle: "Ibn al-ʿUthaymīn and al-Albānī, the two views on the face"),
            ArticleSource(title: "Evidence that Men's ʿAwrah Is from the Navel to the Knee", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/34976"),
            ArticleSource(title: "What is a woman permitted to uncover in front of other women and maḥrams?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/34745"),
        ],
        "MawlidView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Iqtiḍāʾ aṣ-Ṣirāṭ al-Mustaqīm", subtitle: "Ibn Taymiyyah"),
            ArticleSource(title: "Al-Mawrid fī ʿAmal al-Mawlid", subtitle: "Al-Fākihānī"),
            ArticleSource(title: "Majmūʿ Fatāwā wa-Maqālāt", subtitle: "Ibn Bāz"),
            ArticleSource(title: "Celebrating Mawlid an-Nabī (Muḥammad's Birthday): Allowed?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/249"),
            ArticleSource(title: "Ruling on celebrating the birthday of the Messenger (blessings and peace of Allah be upon him) without any singing or other Ḥarām things", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/148053"),
        ],
        "EvilEyeView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Tafsīr al-Qurʾān al-ʿAẓīm", subtitle: "Ibn Kathīr, on al-Qalam 68:51 and Yūsuf 12:67"),
            ArticleSource(title: "Fatḥ al-Bārī", subtitle: "Ibn Ḥajar al-ʿAsqalānī, the Book of Medicine: ruqyah for the eye and “the eye is real”"),
            ArticleSource(title: "Sharḥ Ṣaḥīḥ Muslim", subtitle: "An-Nawawī, on the hadiths of the eye, the decree, and envy"),
            ArticleSource(title: "Zād al-Maʿād and Badāʾiʿ al-Fawāʾid", subtitle: "Ibn al-Qayyim, on the eye, the envier, and their cure"),
            ArticleSource(title: "Majmūʿ al-Fatāwā", subtitle: "Ibn Taymiyyah, on envy and its kinds"),
            ArticleSource(title: "Kitāb at-Tawḥīd and al-Qawl al-Mufīd", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb, the chapter on ruqyah and amulets, with Ibn al-ʿUthaymīn's commentary on amulets, causes, and omens"),
            ArticleSource(title: "Majmūʿ Fatāwā Ibn Bāz and Majmūʿ Fatāwā Ibn al-ʿUthaymīn", subtitle: "On amulets made of Quran, what to say on admiring, and precaution against the eye"),
            ArticleSource(title: "Fatāwā al-Lajnah ad-Dāʾimah", subtitle: "The Standing Committee, volume 1: the eye, amulets, and fumigation"),
            ArticleSource(title: "Protection from the Evil Eye: How?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/20954"),
            ArticleSource(title: "Can a man harm his beautiful wife with the “evil eye”?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/7190"),
            ArticleSource(title: "Types of amulets and superstition that some Muslims fall into", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/126359"),
            ArticleSource(title: "Meaning of Ḥasad", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/105471"),
            ArticleSource(title: "Waswas (Satanic Whispers) About the Evil Eye", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/89604"),
        ],
        "SufismAnswerView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Al-Furqān bayna Awliyāʾ ar-Raḥmān wa-Awliyāʾ ash-Shayṭān", subtitle: "Ibn Taymiyyah"),
            ArticleSource(title: "Madārij as-Sālikīn", subtitle: "Ibn al-Qayyim"),
            ArticleSource(title: "Majmūʿ al-Fatāwā, volumes 10 and 11", subtitle: "Ibn Taymiyyah, on taṣawwuf"),
            ArticleSource(title: "Ṣūfī Ṭarīqahs and the ruling on joining them", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/20375"),
            ArticleSource(title: "What Is Sufism?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/47431"),
        ],
        "ShiaAnswerView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Minhāj as-Sunnah an-Nabawiyyah", subtitle: "Ibn Taymiyyah"),
            ArticleSource(title: "Al-ʿAqīdah al-Wāsiṭiyyah", subtitle: "Ibn Taymiyyah, with the commentary of Ibn al-ʿUthaymīn"),
            ArticleSource(title: "Al-Muntaqā min Minhāj al-Iʿtidāl", subtitle: "Adh-Dhahabī's abridgement of Minhāj as-Sunnah"),
            ArticleSource(title: "Information about the Shīʿah", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/97448"),
            ArticleSource(title: "The status of the imāms of the Ithnā Ashʿarī Shīʿah", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/101272"),
        ],
        "ChristianityAnswerView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Al-Jawāb aṣ-Ṣaḥīḥ li man Baddala Dīn al-Masīḥ", subtitle: "Ibn Taymiyyah"),
            ArticleSource(title: "Hidāyat al-Ḥayārā", subtitle: "Ibn al-Qayyim, answering the Jews and Christians"),
            ArticleSource(title: "Al-Fiṣal fī l-Milal wa-l-Ahwāʾ wa-n-Niḥal", subtitle: "Ibn Ḥazm"),
            ArticleSource(title: "What is the concept of the Christian Trinity that the Quran declares to be false?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/243142"),
            ArticleSource(title: "The crucifixion of the Messiah between Islam and Christianity", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/224199"),
        ],
        "JudaismAnswerView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Al-Jawāb aṣ-Ṣaḥīḥ li man Baddala Dīn al-Masīḥ", subtitle: "Ibn Taymiyyah"),
            ArticleSource(title: "Hidāyat al-Ḥayārā", subtitle: "Ibn al-Qayyim, answering the Jews and Christians"),
            ArticleSource(title: "Al-Fiṣal fī l-Milal wa-l-Ahwāʾ wa-n-Niḥal", subtitle: "Ibn Ḥazm"),
            ArticleSource(title: "Question about the distortion to which the Torah was subjected", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/305743"),
            ArticleSource(title: "The misguidance of the Jews with regard to ʿaqīdah", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/9905"),
        ],
        "ReligionsYahwehView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī, with the graded Sunan"),
            ArticleSource(title: "At-Taḥrīr wa-t-Tanwīr", subtitle: "Ibn ʿĀshūr, under 20:14 and 36:15"),
            ArticleSource(title: "Tafsīr ʿAbd ar-Razzāq and Jāmiʿ al-Bayān", subtitle: "ʿAbd ar-Razzāq and aṭ-Ṭabarī, under 10:22"),
            ArticleSource(title: "Al-Muṣannaf", subtitle: "Ibn Abī Shaybah, with Ibn Kathīr’s Tafsīr under 20:46"),
            ArticleSource(title: "Al-Jāmiʿ li Aḥkām al-Qurʾān", subtitle: "Al-Qurṭubī, under 27:40"),
            ArticleSource(title: "Fatḥ al-Bārī", subtitle: "Ibn Ḥajar, Kitāb ad-Daʿawāt, on the greatest name"),
            ArticleSource(title: "Zād al-Maʿād", subtitle: "Ibn al-Qayyim"),
            ArticleSource(title: "Al-Qawāʿid al-Muthlā", subtitle: "Ibn ʿUthaymīn, on the names of Allah"),
            ArticleSource(title: "The name Yahweh in the Torah", subtitle: "IslamQA, answer 393818 (Arabic)", url: "https://islamqa.info/ar/answers/393818"),
            ArticleSource(title: "Do Muslims Believe “YHWH” Is Allah’s Name?", subtitle: "The Orthodox Muslim (video)", url: "https://www.youtube.com/watch?v=FbthjvC1UoM"),
        ],
        "ReligionsFatherView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim"),
            ArticleSource(title: "Majmūʿ al-Fatāwā", subtitle: "Ibn Taymiyyah, 12/114 and 13/145-146, on ambiguous terms"),
            ArticleSource(title: "Al-Jawāb aṣ-Ṣaḥīḥ li man Baddala Dīn al-Masīḥ", subtitle: "Ibn Taymiyyah, 3/194 and 4/150-151"),
            ArticleSource(title: "Majmaʿ az-Zawāʾid", subtitle: "Al-Haythamī, on the narration of ʿiyāl Allah"),
            ArticleSource(title: "Sunan Saʿīd ibn Manṣūr", subtitle: "The report from ʿUmar, no. 807"),
            ArticleSource(title: "Saying “we are all children of God”", subtitle: "IslamQA, answer 26728 (Arabic)", url: "https://islamqa.info/ar/answers/26728"),
            ArticleSource(title: "Is Allah A Father In ANY Sense? (Answered)", subtitle: "The Orthodox Muslim (video)", url: "https://www.youtube.com/watch?v=z96N5-wvmJE"),
        ],
        "HinduismAnswerView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Kitāb at-Tawḥīd", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb, with Fatḥ al-Majīd by ʿAbd ar-Raḥmān ibn Ḥasan"),
            ArticleSource(title: "Ighāthat al-Lahfān", subtitle: "Ibn al-Qayyim"),
            ArticleSource(title: "Al-Fiṣal fī l-Milal wa-l-Ahwāʾ wa-n-Niḥal", subtitle: "Ibn Ḥazm"),
            ArticleSource(title: "A brief look at Hinduism", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/126472"),
            ArticleSource(title: "Reincarnation in Islam", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/14379"),
        ],
        "PaganismAnswerView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Kitāb at-Tawḥīd", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb, with Fatḥ al-Majīd by ʿAbd ar-Raḥmān ibn Ḥasan"),
            ArticleSource(title: "Ighāthat al-Lahfān", subtitle: "Ibn al-Qayyim"),
            ArticleSource(title: "Al-Fiṣal fī l-Milal wa-l-Ahwāʾ wa-n-Niḥal", subtitle: "Ibn Ḥazm"),
            ArticleSource(title: "What is meant by al-wathaniyyah (idolatry)", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/307198"),
            ArticleSource(title: "Witchcraft and Seeking Help From Practitioners of it", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/12578"),
        ],
        "BuddhismAnswerView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Kitāb at-Tawḥīd", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb, with Fatḥ al-Majīd by ʿAbd ar-Raḥmān ibn Ḥasan"),
            ArticleSource(title: "Ighāthat al-Lahfān", subtitle: "Ibn al-Qayyim"),
            ArticleSource(title: "Al-Fiṣal fī l-Milal wa-l-Ahwāʾ wa-n-Niḥal", subtitle: "Ibn Ḥazm"),
            ArticleSource(title: "Buddha was a kāfir philosopher not a Prophet", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/106416"),
            ArticleSource(title: "Categories of religion", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/21525"),
        ],
        "AtheismAnswerView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Miftāḥ Dār as-Saʿādah", subtitle: "Ibn al-Qayyim, on knowledge, design, and the proofs of the Creator"),
            ArticleSource(title: "Darʾ Taʿāruḍ al-ʿAql wa-n-Naql", subtitle: "Ibn Taymiyyah, revelation and reason do not conflict"),
            ArticleSource(title: "Kashf ash-Shubuhāt", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb"),
            ArticleSource(title: "Existence of God: Any Evidence?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/26745"),
            ArticleSource(title: "Falseness of the theory of evolution", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/34508"),
        ],
        "HowToPrayView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Ṣifat Ṣalāt an-Nabī", subtitle: "Al-Albānī, the Prophet's prayer described from the Ṣaḥīḥ hadith"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Bulūgh al-Marām", subtitle: "Ibn Ḥajar al-ʿAsqalānī, the hadith of rulings with their grades"),
            ArticleSource(title: "Description of the Prophet's Prayer", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/13340"),
            ArticleSource(title: "Obligatory Parts and Sunnah Acts of Prayer", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/65847"),
        ],
        "HowToFastView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Fatāwā Arkān al-Islam", subtitle: "Ibn al-ʿUthaymīn, on the pillars of Islam"),
            ArticleSource(title: "Bulūgh al-Marām", subtitle: "Ibn Ḥajar al-ʿAsqalānī, the hadith of rulings with their grades"),
            ArticleSource(title: "What Breaks Your Fast", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/38023"),
            ArticleSource(title: "Matters that Break the Fast", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/22981"),
        ],
        "HowToZakahView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Fatāwā Arkān al-Islam", subtitle: "Ibn al-ʿUthaymīn, on the pillars of Islam"),
            ArticleSource(title: "Bulūgh al-Marām", subtitle: "Ibn Ḥajar al-ʿAsqalānī, the hadith of rulings with their grades"),
            ArticleSource(title: "How to Calculate Zakāh on Gold", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/214221"),
            ArticleSource(title: "Evidence That the Rate of Zakāh is 2.5%", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/145600"),
        ],
        "HowToHajjView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "At-Taḥqīq wa-l-Īḍāḥ", subtitle: "Ibn Bāz, on Ḥajj and ʿUmrah"),
            ArticleSource(title: "Manāsik al-Ḥajj wa-l-ʿUmrah", subtitle: "Al-Albānī"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Description of Ḥajj", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/31822"),
            ArticleSource(title: "How to Perform Ḥajj", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/27090"),
        ],
        "HowToUmrahView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "At-Taḥqīq wa-l-Īḍāḥ", subtitle: "Ibn Bāz, on Ḥajj and ʿUmrah"),
            ArticleSource(title: "Manāsik al-Ḥajj wa-l-ʿUmrah", subtitle: "Al-Albānī"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "How to Perform ʿUmrah", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/154979"),
            ArticleSource(title: "What Is ʿUmrah?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/31819"),
        ],
        "WudhuView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Bulūgh al-Marām", subtitle: "Ibn Ḥajar al-ʿAsqalānī, the hadith of rulings with their grades"),
            ArticleSource(title: "Fatāwā Arkān al-Islam", subtitle: "Ibn al-ʿUthaymīn, on the pillars of Islam"),
            ArticleSource(title: "How to Make Wuḍūʾ", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/11497"),
            ArticleSource(title: "What Are the Pillars of Wuḍūʾ?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/226422"),
        ],
        "GhuslView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Bulūgh al-Marām", subtitle: "Ibn Ḥajar al-ʿAsqalānī, the hadith of rulings with their grades"),
            ArticleSource(title: "Fatāwā Arkān al-Islam", subtitle: "Ibn al-ʿUthaymīn, on the pillars of Islam"),
            ArticleSource(title: "Description of Islamic Ghusl (Complete Body Ablution)", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/415"),
            ArticleSource(title: "How to Make Ghusl for Major Impurity", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/82344"),
        ],
        "TayammumView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Bulūgh al-Marām", subtitle: "Ibn Ḥajar al-ʿAsqalānī, the hadith of rulings with their grades"),
            ArticleSource(title: "Fatāwā Arkān al-Islam", subtitle: "Ibn al-ʿUthaymīn, on the pillars of Islam"),
            ArticleSource(title: "How to Perform Tayammum", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/21074"),
            ArticleSource(title: "Can You Do Tayammum Instead of Ghusl?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/40204"),
        ],
        "JumuahView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Zād al-Maʿād", subtitle: "Ibn al-Qayyim, the Prophet's guidance in worship and daily life"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Bulūgh al-Marām", subtitle: "Ibn Ḥajar al-ʿAsqalānī, the hadith of rulings with their grades"),
            ArticleSource(title: "Is the khuṭbah a condition of Jumuah prayer being valid?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/290308"),
            ArticleSource(title: "Conditions of Friday Khuṭbah", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/115854"),
            ArticleSource(title: "Is Talking during Khuṭbah Permissible?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/45651"),
            ArticleSource(title: "What Are the Recommended Acts of Worship on Friday?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/13815"),
        ],
        "KhutbahView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Zād al-Maʿād", subtitle: "Ibn al-Qayyim, the Prophet's guidance in his khuṭbahs"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Khuṭbat al-Ḥājah", subtitle: "Al-Albānī, the opening the Prophet taught his Companions"),
            ArticleSource(title: "Al-Ajwibah an-Nāfiʿah", subtitle: "Al-Albānī, on the Friday Adhān and khuṭbah"),
            ArticleSource(title: "Conditions of Friday Khuṭbah", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/115854"),
            ArticleSource(title: "Friday khuṭbah in languages other than Arabic", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/112041"),
            ArticleSource(title: "What is your opinion of a Jumuah khuṭbah that, along with the prayer, lasts ten minutes?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/112084"),
        ],
        "AdhanOtherView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Bulūgh al-Marām", subtitle: "Ibn Ḥajar al-ʿAsqalānī, the hadith of rulings with their grades"),
            ArticleSource(title: "Ṣifat Ṣalāt an-Nabī", subtitle: "Al-Albānī, the Prophet's prayer described from the Ṣaḥīḥ hadith"),
            ArticleSource(title: "How to Call Adhān", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/21376"),
            ArticleSource(title: "Is it valid to recite the adhān with thirteen phrases, including two takbīrs at the beginning and without tarjīʿ (repeating) of the Shahādatayn?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/340598"),
            ArticleSource(title: "Who Should Give Adhān?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/196257"),
            ArticleSource(title: "Is It Permissible to Give Recorded Adhān from Radio?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/48990"),
        ],
        "IqamahView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Bulūgh al-Marām", subtitle: "Ibn Ḥajar al-ʿAsqalānī, the hadith of rulings with their grades"),
            ArticleSource(title: "Ṣifat Ṣalāt an-Nabī", subtitle: "Al-Albānī, the Prophet's prayer described from the Ṣaḥīḥ hadith"),
            ArticleSource(title: "Iqāmah: How Is It Done?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/10458"),
            ArticleSource(title: "Is it prescribed to repeat the phrases of the iqāmah twice?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/111893"),
            ArticleSource(title: "Is there a set time for the iqāmah (call immediately before the prayer)?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/97009"),
        ],
        "RawatibView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Zād al-Maʿād", subtitle: "Ibn al-Qayyim, the Prophet's guidance in worship and daily life"),
            ArticleSource(title: "Qiyām Ramaḍān", subtitle: "Al-Albānī"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Sunnah Prayers", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/1048"),
            ArticleSource(title: "Sunnah Prayers: 10 or 12?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/175137"),
        ],
        "WitrView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Zād al-Maʿād", subtitle: "Ibn al-Qayyim, the Prophet's guidance in worship and daily life"),
            ArticleSource(title: "Qiyām Ramaḍān", subtitle: "Al-Albānī"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "How to Pray Witr", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/46544"),
            ArticleSource(title: "When to Pray Witr?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/32577"),
            ArticleSource(title: "The Schools on the Qunūt in Witr and Fajr", subtitle: "Dār al-Iftāʾ al-Miṣriyyah, in Arabic", url: "https://www.dar-alifta.org/ar/fatwa/details/15984"),
        ],
        "TahajjudView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Zād al-Maʿād", subtitle: "Ibn al-Qayyim, the Prophet's guidance in worship and daily life"),
            ArticleSource(title: "Qiyām Ramaḍān", subtitle: "Al-Albānī"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "How to Pray Tahajjud and Witr", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/216236"),
            ArticleSource(title: "What Is the Difference between Tahajjud and Qiyām Al-layl?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/143240"),
        ],
        "DuhaView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Zād al-Maʿād", subtitle: "Ibn al-Qayyim, the Prophet's guidance in worship and daily life"),
            ArticleSource(title: "Qiyām Ramaḍān", subtitle: "Al-Albānī"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Duha Prayer: How Many Rakʿahs?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/209657"),
            ArticleSource(title: "Duha Prayer Time", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/22389"),
        ],
        "TaraweehView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Zād al-Maʿād", subtitle: "Ibn al-Qayyim, the Prophet's guidance in worship and daily life"),
            ArticleSource(title: "Qiyām Ramaḍān", subtitle: "Al-Albānī"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Numbers of Rakʿahs in Tarāwīḥ Prayer", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/9036"),
            ArticleSource(title: "Is Tarāwīḥ Prayed in Sets of Two Rakʿahs?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/106463"),
        ],
        "JanazahView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Aḥkām al-Janāʾiz", subtitle: "Al-Albānī"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Bulūgh al-Marām", subtitle: "Ibn Ḥajar al-ʿAsqalānī, the hadith of rulings with their grades"),
            ArticleSource(title: "How to Pray Ṣalāt al-Janāzah", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/12363"),
            ArticleSource(title: "How to Wash the Deceased in Islam", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/201085"),
        ],
        "IstikharahView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Fatḥ al-Bārī", subtitle: "Ibn Ḥajar al-ʿAsqalānī, commentary on Ṣaḥīḥ al-Bukhārī, on the Istikhārah hadith"),
            ArticleSource(title: "Al-Wābil aṣ-Ṣayyib", subtitle: "Ibn al-Qayyim, on dhikr and duʿāʾ"),
            ArticleSource(title: "Ad-Dāʾ wa-d-Dawāʾ", subtitle: "Ibn al-Qayyim"),
            ArticleSource(title: "Ḥiṣn al-Muslim", subtitle: "Saʿīd ibn ʿAlī al-Qaḥṭānī, the authentic adhkār and duʿāʾs"),
            ArticleSource(title: "How to Pray Istikhārah", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/2217"),
            ArticleSource(title: "Istikhārah prayer", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/11981"),
        ],
        "TravelPrayerView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Fatāwā Arkān al-Islam", subtitle: "Ibn al-ʿUthaymīn, on the pillars of Islam"),
            ArticleSource(title: "Risālah fī Sujūd as-Sahw", subtitle: "Ibn al-ʿUthaymīn"),
            ArticleSource(title: "Ruling on Shortening Prayers when Travelling", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/82751"),
            ArticleSource(title: "Is Combining Prayers when Travelling Permissible?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/49885"),
        ],
        "CombinePrayersView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Mawāqīt aṣ-Ṣalāh", subtitle: "Ibn al-ʿUthaymīn, on the times of the prayers"),
            ArticleSource(title: "Al-Mughnī", subtitle: "Ibn Qudāmah"),
            ArticleSource(title: "Majmūʿ al-Fatāwā", subtitle: "Ibn Taymiyyah, on joining and shortening"),
            ArticleSource(title: "Fatāwā al-Lajnah ad-Dāʾimah", subtitle: "The Standing Committee, volume 8"),
            ArticleSource(title: "How to Combine Maghrib and Isha Prayers when Travelling", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/153665"),
            ArticleSource(title: "The difference between joining and shortening prayers", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/105109"),
            ArticleSource(title: "Can You Combine Prayers before Travelling?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/20017"),
            ArticleSource(title: "Ruling on Returning Home after Joining Prayers", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/22387"),
        ],
        "PlanePrayerView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Fatāwā al-Lajnah ad-Dāʾimah", subtitle: "The Standing Committee, volumes 8 and 10, on prayer and fasting in an aircraft"),
            ArticleSource(title: "Iʿlām al-Musāfirīn", subtitle: "Ibn al-ʿUthaymīn, on the manners of travel and what concerns those who fly"),
            ArticleSource(title: "Al-Mughnī", subtitle: "Ibn Qudāmah"),
            ArticleSource(title: "How to Pray on a Plane", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/82536"),
            ArticleSource(title: "Praying on board an airplane", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/21874"),
            ArticleSource(title: "How should a passenger on an airplane do wuḍūʾ if there is no water?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/10798"),
            ArticleSource(title: "When a Traveler By Plane Breaks the Fast", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/37670"),
        ],
        "SickPrayerView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Fatāwā Arkān al-Islam", subtitle: "Ibn al-ʿUthaymīn, on the pillars of Islam"),
            ArticleSource(title: "Risālah fī Sujūd as-Sahw", subtitle: "Ibn al-ʿUthaymīn"),
            ArticleSource(title: "Can You Pray Sitting Down?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/67934"),
            ArticleSource(title: "How to pray when lying down", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/294088"),
        ],
        "MissedPrayerView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Fatāwā Arkān al-Islam", subtitle: "Ibn al-ʿUthaymīn, on the pillars of Islam"),
            ArticleSource(title: "Risālah fī Sujūd as-Sahw", subtitle: "Ibn al-ʿUthaymīn"),
            ArticleSource(title: "Ruling on making up missed prayers", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/13664"),
            ArticleSource(title: "How should missed prayers be made up?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/20882"),
            ArticleSource(title: "How to Make Up Missed Prayers", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/111783"),
            ArticleSource(title: "Did not pray until twenty-four: must he make up?", subtitle: "Ibn Bāz, fatwā 3911", url: "https://binbaz.org.sa/fatwas/3911/%D9%84%D9%85-%D9%8A%D8%B5%D9%84-%D8%A7%D9%84%D8%A7-%D8%A8%D8%B9%D8%AF%D9%85%D8%A7-%D8%A8%D9%84%D8%BA-%D8%A7%D9%84%D8%B1%D8%A7%D8%A8%D8%B9%D8%A9-%D9%88%D8%A7%D9%84%D8%B9%D8%B4%D8%B1%D9%8A%D9%86-%D9%81%D9%87%D9%84-%D8%B9%D9%84%D9%8A%D9%87-%D9%82%D8%B6%D8%A7%D8%A1"),
            ArticleSource(title: "Left the prayer for years, then repented", subtitle: "Ibn Bāz, fatwā 24773", url: "https://binbaz.org.sa/fatwas/24773/%D8%AD%D9%83%D9%85-%D9%85%D9%86-%D8%AA%D8%B1%D9%83-%D8%A7%D9%84%D8%B5%D9%84%D8%A7%D8%A9-%D8%B3%D9%86%D9%88%D8%A7%D8%AA-%D8%B9%D8%AF%D9%8A%D8%AF%D8%A9-%D8%AB%D9%85-%D8%AA%D8%A7%D8%A8"),
            ArticleSource(title: "Praying Fajr late despite an alarm", subtitle: "Ibn Bāz, fatwā 10010", url: "https://binbaz.org.sa/fatwas/10010/%D8%AD%D9%83%D9%85-%D9%85%D9%86-%D9%84%D8%A7-%D9%8A%D8%B5%D9%84%D9%8A-%D8%A7%D9%84%D9%81%D8%AC%D8%B1-%D8%A7%D9%84%D8%A7-%D9%85%D8%AA%D8%A7%D8%AE%D8%B1%D8%A7"),
        ],
        "SujudSahwView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Fatāwā Arkān al-Islam", subtitle: "Ibn al-ʿUthaymīn, on the pillars of Islam"),
            ArticleSource(title: "Risālah fī Sujūd as-Sahw", subtitle: "Ibn al-ʿUthaymīn"),
            ArticleSource(title: "Reasons for Sujūd As-Sahw", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/12527"),
            ArticleSource(title: "When to Offer Sujūd As-Sahw", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/77430"),
        ],
        "VoluntaryFastsView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Fatāwā Arkān al-Islam", subtitle: "Ibn al-ʿUthaymīn, on the pillars of Islam"),
            ArticleSource(title: "Bulūgh al-Marām", subtitle: "Ibn Ḥajar al-ʿAsqalānī, the hadith of rulings with their grades"),
            ArticleSource(title: "Voluntary Fasting in Islam", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/21979"),
            ArticleSource(title: "Virtues of Shawwāl Fasting", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/7859"),
        ],
        "ItikafView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Zād al-Maʿād", subtitle: "Ibn al-Qayyim, the Prophet's guidance in worship and daily life"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Fatāwā Arkān al-Islam", subtitle: "Ibn al-ʿUthaymīn, on the pillars of Islam"),
            ArticleSource(title: "How Did Prophet Muḥammad Perform Iʿtikāf?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/12658"),
            ArticleSource(title: "Conditions of Iʿtikāf", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/12411"),
        ],
        "ZakatFitrView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Fatāwā Arkān al-Islam", subtitle: "Ibn al-ʿUthaymīn, on the pillars of Islam"),
            ArticleSource(title: "Bulūgh al-Marām", subtitle: "Ibn Ḥajar al-ʿAsqalānī, the hadith of rulings with their grades"),
            ArticleSource(title: "Rules of Zakāt al-Fiṭr", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/207225"),
            ArticleSource(title: "How Much Is Zakāt al-Fiṭr?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/49793"),
        ],
        "TakbiratView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Zād al-Maʿād", subtitle: "Ibn al-Qayyim, the Prophet's guidance in worship and daily life"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Aḥkām al-Uḍḥiyah wa-dh-Dhakāh", subtitle: "Ibn al-ʿUthaymīn"),
            ArticleSource(title: "How to Pray ʿĪd Prayer", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/36491"),
            ArticleSource(title: "Is ʿĪd Prayer Obligatory?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/48983"),
            ArticleSource(title: "ʿĪd Takbīr: What Are the Different Formulas?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/158543"),
        ],
        "UdhiyahView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Zād al-Maʿād", subtitle: "Ibn al-Qayyim, the Prophet's guidance in worship and daily life"),
            ArticleSource(title: "Ash-Sharḥ al-Mumtiʿ", subtitle: "Ibn al-ʿUthaymīn, commentary on Zād al-Mustaqniʿ"),
            ArticleSource(title: "Aḥkām al-Uḍḥiyah wa-dh-Dhakāh", subtitle: "Ibn al-ʿUthaymīn"),
            ArticleSource(title: "Conditions of Uḍḥiyah", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/36755"),
            ArticleSource(title: "Rulings of Uḍḥiyah", subtitle: "IslamQA", url: "https://islamqa.info/en/articles/67"),
        ],
        "BecomeMuslimView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Al-Uṣūl ath-Thalāthah", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb, the three fundamental principles"),
            ArticleSource(title: "Kitāb at-Tawḥīd", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb, with Fatḥ al-Majīd by ʿAbd ar-Raḥmān ibn Ḥasan"),
            ArticleSource(title: "Fatāwā Arkān al-Islam", subtitle: "Ibn al-ʿUthaymīn, on the pillars of Islam"),
            ArticleSource(title: "How to Become a Muslim", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/11819"),
            ArticleSource(title: "A person just accepting Islam should pronounce shahādah before wuḍūʾ", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/177"),
        ],
        "TawbahView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Madārij as-Sālikīn, the station of tawbah", subtitle: "Ibn al-Qayyim"),
            ArticleSource(title: "Ad-Dāʾ wa-d-Dawāʾ", subtitle: "Ibn al-Qayyim"),
            ArticleSource(title: "Riyāḍ aṣ-Ṣāliḥīn", subtitle: "An-Nawawī, with the takhrīj of al-Albānī"),
            ArticleSource(title: "Conditions of Repentance", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/289765"),
            ArticleSource(title: "How to Repent in Islam", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/14289"),
        ],
        "MakeDuaView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Al-Wābil aṣ-Ṣayyib", subtitle: "Ibn al-Qayyim, on dhikr and duʿāʾ"),
            ArticleSource(title: "Ad-Dāʾ wa-d-Dawāʾ", subtitle: "Ibn al-Qayyim"),
            ArticleSource(title: "Ḥiṣn al-Muslim", subtitle: "Saʿīd ibn ʿAlī al-Qaḥṭānī, the authentic adhkār and duʿāʾs"),
            ArticleSource(title: "How to Make Duʿāʾ", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/36902"),
            ArticleSource(title: "Times When Duʿāʾ Is Accepted", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/22438"),
        ],
        "RuqyahView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Kitāb at-Tawḥīd", subtitle: "Muḥammad ibn ʿAbd al-Wahhāb, the chapters on ruqyah, amulets and nushrah"),
            ArticleSource(title: "Al-Qawl al-Mufīd ʿalā Kitāb at-Tawḥīd", subtitle: "Ibn al-ʿUthaymīn, its explanation"),
            ArticleSource(title: "Fatḥ al-Bārī", subtitle: "Ibn Ḥajar al-ʿAsqalānī, on the conditions of ruqyah"),
            ArticleSource(title: "Zād al-Maʿād", subtitle: "Ibn al-Qayyim, the Prophet's medicine"),
            ArticleSource(title: "Majmūʿ Fatāwā Ibn Bāz", subtitle: "Ibn Bāz, on ruqyah and the treatment of magic"),
            ArticleSource(title: "Selection of Verses and Supplications for Incantation Purposes", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/175189"),
            ArticleSource(title: "What conditions should be met by a “rāqī”?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/7874"),
            ArticleSource(title: "“Recite your ruqyahs to me. There is nothing wrong with a ruqyah that does not involve shirk”", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/209745"),
            ArticleSource(title: "Taking payment for reciting Quran over a sick person", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/12627"),
            ArticleSource(title: "UnIslamic ruqyah may be a cause of harm", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/180492"),
        ],
        "EvilEyeGuideView": [
            ArticleSource(title: "The Quran and the authentic Sunnah", subtitle: "Saheeh International translation; Ṣaḥīḥ al-Bukhārī and Ṣaḥīḥ Muslim, with the graded Sunan"),
            ArticleSource(title: "Zād al-Maʿād", subtitle: "Ibn al-Qayyim, the Prophet's guidance in treating the one struck by the eye"),
            ArticleSource(title: "Fatḥ al-Bārī and Sharḥ Ṣaḥīḥ Muslim", subtitle: "Ibn Ḥajar and an-Nawawī, on the washing of the one the eye came from"),
            ArticleSource(title: "Al-Muwaṭṭaʾ", subtitle: "Mālik ibn Anas, the Book of the Eye: the washing of ʿĀmir ibn Rabīʿah"),
            ArticleSource(title: "Badāʾiʿ al-Fawāʾid", subtitle: "Ibn al-Qayyim, on Sūrah al-Falaq: ten things that turn away the envier's harm"),
            ArticleSource(title: "Majmūʿ Fatāwā wa-Rasāʾil and al-Qawl al-Mufīd", subtitle: "Ibn al-ʿUthaymīn, on the eye, its treatment, and lawful precaution"),
            ArticleSource(title: "Majmūʿ Fatāwā Ibn Bāz and Fatāwā Nūr ʿalā ad-Darb", subtitle: "Ibn Bāz, on treating the eye, what to say, and amulets"),
            ArticleSource(title: "Fatāwā al-Lajnah ad-Dāʾimah", subtitle: "The Standing Committee, volume 1: the eye, its washing, and fumigation"),
            ArticleSource(title: "Protection from the Evil Eye: How?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/20954"),
            ArticleSource(title: "How to Protect Yourself from the Evil Eye", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/11359"),
            ArticleSource(title: "Bārak Allāhu Laka or ʿAlayk: Ward off the Evil Eye by It", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/130786"),
            ArticleSource(title: "How can a person know who has envied him, and how should the one who has been envied be treated?", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/45659"),
            ArticleSource(title: "Wearing gold on which Āyat al-Kursī is engraved or which is in the shape of an eye or hand", subtitle: "IslamQA", url: "https://islamqa.info/en/answers/91370"),
        ],
    ]
}
