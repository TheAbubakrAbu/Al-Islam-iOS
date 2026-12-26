import Foundation

// The narrators of the shelf's chains, each with every narration that names him, and the groups of
// chains that are the same chain (Abu, 2026-10-27: "click on each person in the chain and see where
// else they are mentioned and see how many they are in, how many sahih, daif, etc and how many
// Hadiths they narrated and show all of them"; "all chains that are the exact same"; "all of this
// preprocessed and efficient and done so beforehand").
//
// Nothing here counts or compares. Scripts/build_hadith_chains.py numbered every narrator of every
// chain it reads (one id per name as the shelf writes it, the written forms of one man joined by the
// rules its `Identities` prints: a title set aside, the accusative alef, at the top of a chain a
// shorter name folded into the one fuller name it fits ten to one and a nisba dropped, and a bare
// name read under its student; a relation like "أبيه" has none), numbered
// the chains that are the same chain narrator for narrator, wrote both ids into the chain codes
// (HadithChains.swift), and shipped the profiles and the lists: Resources/Data/Hadith/HadithNarrators.qpk.
// This file reads a profile, a narrator's list, or a group's members, each a binary search in one
// decompressed block.

/// The six counts a profile carries, in the pack's order (`grade_category` in the script): the
/// strongest word of each grader's verdict, "graders differ" when they disagree, "none" for a book
/// that records no grading. The app counts them again by the grader the reader goes by, All Graders among
/// them (`HadithGraderTable`), by the rule that draws the badges, so a chart, a filter and a row agree. By
/// one grader nothing is "graders differ". The two Sahihs carry no grade line by design and count as sahih,
/// but for Muslim's Introduction, his own words on narrators, which is not of the hadiths he vouched for.
enum HadithGradeCategory: Int, CaseIterable {
    case sahih = 0, hasan, daif, differ, other, none

    var title: String {
        switch self {
        case .sahih: return String(localized: "Sahih")
        case .hasan: return String(localized: "Hasan")
        case .daif: return String(localized: "Da'if")
        case .differ: return String(localized: "Graders differ")
        case .other: return String(localized: "Other verdicts")
        case .none: return String(localized: "No grade recorded")
        }
    }

    /// Where one grader's verdict is counted: a fabricated report with the weak.
    init(tier: HadithVerdictTier) {
        switch tier {
        case .sahih: self = .sahih
        case .hasan: self = .hasan
        case .daif, .mawdoo: self = .daif
        }
    }
}

/// Whose grading the app goes by where graders differ over a hadith: the Hadith Grades setting (Abu,
/// 2026-12-20: "for hadiths so many ahdith differ so can we make it where i can choose which person graded
/// it like albani or maybe just have albani be the default?"). Of the 27,567 graded hadiths on the shelf
/// 17,797 have more than one grader, and on 5,633 of those the graders name different grades, so the badge
/// read a range ("Da'if to Sahih") and the counts filed the hadith under "Graders differ".
///
/// With one grader chosen every hadith has one grade: that scholar's, or, where they gave none, the next
/// grader's in line. The two Sahihs carry no grader's verdict and are sahih whoever is chosen.
enum HadithGrader: String, CaseIterable, Identifiable, Sendable {
    /// In the order a hadith falls back through them, which is how many of the shelf's hadiths each has
    /// graded, from al-Albani's 23,255 down to 2,304.
    case albani, zubair, darussalam, shuaib, abuGhuddah, fouad, muhyi, shakir, bashar
    /// Every grader weighed at once: one grade where they agree, "Graders differ" where they do not.
    case all

    static let settingKey = "hadithGrader"

    /// The reader's choice, readable from any thread: the counts and the searches run off the main one.
    static var current: HadithGrader {
        UserDefaults.standard.string(forKey: settingKey).flatMap(HadithGrader.init(rawValue:)) ?? .albani
    }

    /// The graders themselves, in fallback order.
    static let scholars: [HadithGrader] = allCases.filter { $0 != .all }

    var id: String { rawValue }

    /// The name as the packs write it. `HadithGradeSpelling.grader` is how it is shown.
    private var packName: String {
        switch self {
        case .albani: return "Al-Albani"
        case .zubair: return "Zubair Ali Zai"
        case .darussalam: return "Darussalam"
        case .shuaib: return "Shuaib Al Arnaut"
        case .abuGhuddah: return "Abu Ghuddah"
        case .fouad: return "Muhammad Fouad Abd al-Baqi"
        case .muhyi: return "Muhammad Muhyi Al-Din Abdul Hamid"
        case .shakir: return "Ahmad Muhammad Shakir"
        case .bashar: return "Bashar Awad Maarouf"
        case .all: return ""
        }
    }

    var title: String {
        switch self {
        case .albani: return String(localized: "Al-Albani")
        case .zubair: return String(localized: "Zubair Ali Zai")
        case .darussalam: return String(localized: "Darussalam")
        case .shuaib: return String(localized: "Shuaib Al Arnaut")
        case .abuGhuddah: return String(localized: "Abu Ghuddah")
        case .fouad: return String(localized: "Muhammad Fouad Abd al-Baqi")
        case .muhyi: return String(localized: "Muhammad Muhyi Al-Din Abdul Hamid")
        case .shakir: return String(localized: "Ahmad Muhammad Shakir")
        case .bashar: return String(localized: "Bashar Awad Maarouf")
        case .all: return String(localized: "All Graders")
        }
    }

    private static let byPackName = Dictionary(uniqueKeysWithValues: scholars.map { ($0.packName, $0) })

    /// The grader a verdict's name is, nil for one who graded a single book or a hadith or two (Salim
    /// al-Hilali on the Muwatta, at-Tirmidhi): there is no other grader there to choose them over, and a
    /// hadith still falls back to them.
    static func named(_ name: String) -> HadithGrader? { byPackName[name] }

    /// Where a grader comes in line under this choice: the chosen one, the others in order, then anyone else.
    fileprivate static func place(of grader: HadithGrader?, choosing choice: HadithGrader) -> Int {
        guard let grader else { return scholars.count }
        return grader == choice ? -1 : (scholars.firstIndex(of: grader) ?? scholars.count)
    }

    /// Which of a hadith's verdicts the app goes by, as its place among them: the first grader in line whose
    /// verdict names a grade ("Mauquf" says whose words they are and names none). Nil for All Graders, and
    /// where no verdict names one.
    func pick(_ verdicts: [(name: String, grade: String)]) -> Int? {
        guard self != .all else { return nil }
        return verdicts.indices
            .filter { HadithVerdictTier.of(verdicts[$0].grade) != nil }
            .min { Self.place(of: Self.named(verdicts[$0].name), choosing: self)
                < Self.place(of: Self.named(verdicts[$1].name), choosing: self) }
    }

    /// A hadith's verdicts for a line that prints every one of them: the one the app goes by first, the rest
    /// as they stood. `marked` is whether the first is to stand out: a lone verdict has nothing to stand out
    /// from, and All Graders prefers none.
    func ordered(_ verdicts: [(name: String, grade: String)]) -> (verdicts: [(name: String, grade: String)], marked: Bool) {
        guard verdicts.count > 1, let first = pick(verdicts) else { return (verdicts, false) }
        return ([verdicts[first]] + verdicts.indices.filter { $0 != first }.map { verdicts[$0] }, true)
    }
}

/// A verdict and its grader as the app spells Arabic in English ("Ḥasan Ṣaḥīḥ", "Al-Albānī"), wherever one is
/// drawn, shared or read out (Abu, 2026-12-24: "Could we? Yeah let's do it"). The packs keep sunnah.com's own
/// letters ("Hasan Sahih", "Isnaad", "Lahee'ah"), and everything that reads a verdict or finds a grader by name
/// (`HadithVerdictTier`, `HadithGrader`, the search's grade filter, the counts) reads those.
///
/// Only the spelling of a word changes, never the verdict: a word this does not know stays as it came. The same
/// in every interface language, as the verdicts are sunnah.com's English in all of them, and without its marks
/// when the reader has them off.
enum HadithGradeSpelling {
    /// "Al-Albānī" for "Al-Albani": the name Hadith Settings lists him under, from the same table.
    static func grader(_ name: String) -> String {
        cached(name, in: \.graders) {
            let listed = name.englishDisplay
            return listed == name ? marked(name).shownMarks : listed
        }
    }

    /// "Ṣaḥīḥ li-ghayrihi" for "Sahih Lighairihi".
    static func verdict(_ text: String) -> String {
        cached(text, in: \.verdicts) { marked(text).shownMarks }
    }

    /// `text` with every word the list knows in its marked spelling, whatever the switch says.
    static func marked(_ text: String) -> String {
        var text = text
        for (written, spelled) in phrases where text.contains(written) {
            text = text.replacingOccurrences(of: written, with: spelled)
        }
        var out = "", word = ""
        let letters = Array(text)
        func close() {
            if !word.isEmpty { out += spelled(word) ?? word }
            word = ""
        }
        for (index, letter) in letters.enumerated() {
            let joins = letter == "-" && !word.isEmpty && index + 1 < letters.count
                && (letters[index + 1].isLetter || quotes.contains(letters[index + 1]))
            if letter.isLetter || quotes.contains(letter) || joins {
                word.append(letter)
            } else {
                close()
                out.append(letter)
            }
        }
        close()
        return out
    }

    /// A word of a verdict in its marked spelling, nil for one the list does not have. The quotes at its ends are
    /// its ʿ and ʾ ("Maqtu'", "'Abdullah") and go with the old spelling; the article and an English 's stay.
    private static func spelled(_ word: String) -> String? {
        let plain = String(word.map { quotes.contains($0) ? "'" : $0 })
        let bare = plain.trimmingCharacters(in: CharacterSet(charactersIn: "'"))
        if let known = words[bare] { return known }
        if bare.hasSuffix("'s"), let known = words[String(bare.dropLast(2))] { return known + "'s" }
        guard let hyphen = bare.firstIndex(of: "-"), articles.contains(bare[..<hyphen].lowercased()),
              let known = words[bare[bare.index(after: hyphen)...].trimmingCharacters(in: CharacterSet(charactersIn: "'"))]
        else { return nil }
        return bare[...hyphen] + known
    }

    /// Every way the packs write a ʿ or a ʾ, and an apostrophe.
    private static let quotes: Set<Character> = ["'", "\u{2018}", "\u{2019}", "`", "\u{02BB}", "\u{02BC}"]
    private static let articles: Set<String> = ["al", "ad", "an", "ar", "as", "ash", "at", "ath", "az"]

    /// What takes more than a word to read, the longer first.
    private static let phrases = [
        ("li ghairihi", "li-ghayrihi"), ("li ghairih", "li-ghayrihi"),
        ("'Abdur- Rahman", "ʿAbd ar-Raḥmān"), ("Al- Koofi", "al-Kūfī"),
    ]

    /// As the packs write a word (a quote inside it as '), then as the app does. The narrators are the men of the
    /// hadith's own chain, whose Arabic settles the letters: "Najiz" is ناجذ, "Husain al-Mazani" حصين المزني. A word
    /// that is only a slip of the pen ("inuuqati'", "Saheel") is not here and stays as it is.
    /// `HadithGradeSpellingTests` reads every verdict on the shelf through this.
    private static let words: [String: String] = {
        let list = """
        Sahih Ṣaḥīḥ, sahih ṣaḥīḥ, Sahihs Ṣaḥīḥs, Hasan Ḥasan, Da'if Ḍaʿīf, da'if ḍaʿīf, daeef ḍaʿīf, D'eef Ḍaʿīf, \
        Da'ifah Ḍaʿīfah, Ad-Da'ifah Aḍ-Ḍaʿīfah, Isnaad Isnād, isnad isnād, isnads isnāds, Mauquf Mawqūf, \
        mauquf mawqūf, mawqoof mawqūf, Maqtu Maqṭūʿ, Marfu Marfūʿ, marfu marfūʿ, Marfoo Marfūʿ, marfoo marfūʿ, \
        Shadh Shādh, shadh shādh, Mawdu Mawḍūʿ, mawdoo mawḍūʿ, Mawdū Mawḍūʿ, Batil Bāṭil, Malool Maʿlūl, \
        munqati munqaṭiʿ, mu'allaq muʿallaq, Mutawatir Mutawātir, Qawi Qawī, qawi qawī, Mukhtasar Mukhtaṣar, \
        Lighairihi li-ghayrihi, lighairihi li-ghayrihi, alayh ʿalayh, alay ʿalay, Hadeeth Hadith, hadeeth hadith, \
        wal-Hadith wa-l-Hadith, thiqat thiqāt, la lā, asla aṣla, bituruqihi bi-ṭuruqihi, \
        bishawahidihi bi-shawāhidihi, lishawahidihi li-shawāhidihi, shawahidihi shawāhidihi, \
        Bukhari Bukhārī, Bukhaari Bukhārī, bukhari Bukhārī, alBukhari al-Bukhārī, Tirmidhi Tirmidhī, \
        Albani Albānī, Al-Bani Al-Albānī, Shaikh Shaykh, Shakir Shākir, Hilali Hilālī, Hanbal Ḥanbal, \
        ihram iḥrām, iqamah iqāmah, takbir takbīr, qiran qirān, rak'ahs rakʿahs, sa ṣāʿ, ratls raṭls, makkuk makkūk, \
        Hajj Ḥajj, Umrah ʿUmrah, Zuhr Dhuhr, \
        Abbas ʿAbbās, Abd ʿAbd, Abdul ʿAbd, Abdur ʿAbd, Rahman ar-Raḥmān, al-Rahman ar-Raḥmān, Raheem ar-Raḥīm, \
        Kareem al-Karīm, Abdullah ʿAbdullāh, Abdur-Rahman ʿAbd ar-Raḥmān, Abdul-A'la ʿAbd al-Aʿlā, \
        abdul-A'la ʿAbd al-Aʿlā, Abdul-Kareem ʿAbd al-Karīm, Abdul-Malik ʿAbd al-Malik, Abi Abī, Abu Abū, Abul Abū, \
        Abul-'Ala Abū al-ʿAlāʾ, Abul-Hasna Abū al-Ḥasnāʾ, Abul-Ja'd Abū al-Jaʿd, Abul-Muwarri Abū al-Muwarriʿ, \
        A'bud Aʿbud, Ahmad Aḥmad, Aishah ʿĀʾishah, Ali ʿAlī, Alqamah ʿAlqamah, Amir ʿĀmir, Amr ʿAmr, Ansar Anṣār, \
        Ansari Anṣārī, al-As al-ʿĀṣ, Asim ʿĀṣim, Assim ʿĀṣim, Asma Asmāʾ, Asram Aṣram, Ata ʿAṭāʾ, A'war Aʿwar, Ayyash ʿAyyāsh, \
        Banu Banū, Basri Baṣrī, bin ibn, Buraid Burayd, Dhakwan Dhakwān, Dujain Dujayn, Eesa ʿĪsā, Eisa ʿĪsā, \
        Fadalah Faḍālah, Fakhitah Fākhitah, Farrookh Farrūkh, Fatimah Fāṭimah, Firas Firās, Fudail Fuḍayl, \
        Fulaih Fulayḥ, Ghadban Ghaḍbān, Ghurab Ghurāb, Hafs Ḥafṣ, Hajjaj Ḥajjāj, Hakam Ḥakam, Hakeem Ḥakīm, \
        Hamnah Ḥamnah, Hanash Ḥanash, Hani Hāniʾ, Hanzalah Ḥanẓalah, Harith Ḥārith, Al-Harithul-A'war Al-Ḥārith al-Aʿwar, \
        Haroon Hārūn, Hashmi Hāshimī, Hibban Ḥibbān, Hubaish Ḥubaysh, Hudaij Ḥudayj, Hudhali Hudhalī, Humrah Ḥumrah, \
        Husain Ḥuṣayn, Ibraheem Ibrāhīm, Ikrimah ʿIkrimah, Ilba ʿIlbāʾ, Imran ʿImrān, Ishaq Isḥāq, Isma'eel Ismāʿīl, \
        Iyas Iyās, Jabeerah Jabīrah, Jabir Jābir, Ja'far Jaʿfar, Jahsh Jaḥsh, Jud'an Judʿān, Judan Judʿān, Ju'fi Juʿfī, \
        Juhani Juhanī, Katheer Kathīr, Khabbab Khabbāb, Khath'ami Khathʿamī, Khawlani Khawlānī, Khuthaim Khuthaym, \
        Kindi Kindī, Koofi Kūfī, Kuhail Kuhayl, Kulal Kulāl, Labeebah Labībah, Lahee'ah Lahīʿah, Laila Laylā, laila Laylā, \
        Ma'bad Maʿbad, Madani Madanī, Mahboob Maḥbūb, Makhul Makḥūl, Makki Makkī, Malik Mālik, al-Malik al-Malik, Ma'qil Maʿqil, \
        Marzooq Marzūq, Ma'shar Maʿshar, Matar Maṭar, Mazani Muzanī, Miqdam al-Miqdām, Moosa Mūsā, Mubarak Mubārak, \
        Muhammad Muḥammad, Muhriz Muḥriz, Mujalid Mujālid, Mukhtar Mukhtār, Mulail Mulayl, Mus'ab Muṣʿab, Musli Muslī, \
        Mu'tamir Muʿtamir, Muwarri Muwarriʿ, Muzani Muzanī, Nabighah Nābighah, Nafi Nāfiʿ, Najiz Nājidh, Nakha'i Nakhaʿī, \
        Nawwa Nawwāʾ, Nu'aim Nuʿaym, Nuh Nūḥ, Nu'man Nuʿmān, Nusair Nuṣayr, Qais Qays, Qari Qāriʾ, Qatadah Qatādah, \
        Qumair Qumayr, Quraish Quraysh, Qurashi Qurashī, Rabah Rabāḥ, Rabee Rabīʿ, Rabee'ah Rabīʿah, Rafi Rāfiʿ, \
        Sabakhi Sabakhī, Sabu Sabuʿ, Sadaqah Ṣadaqah, Sa'd Saʿd, Sa'eed Saʿīd, Sa'id Saʿīd, Salam Sallām, Salih Ṣāliḥ, \
        Salim Sālim, Shami Shāmī, Shareek Sharīk, Sinan Sinān, Sufyan Sufyān, Sulaim Sulaym, Sulaiman Sulaymān, \
        Talhah Ṭalḥah, Talib Ṭālib, Tamim Tamīm, Tariq Ṭāriq, Tha'labi Thaʿlabī, Thabit Thābit, thabit Thābit, \
        Thaqafi Thaqafī, Thuwair Thuwayr, Ubaid ʿUbayd, Ubaidullah ʿUbaydullāh, Umar ʿUmar, al'Umari al-ʿUmarī, \
        Utaibah ʿUtaybah, Uthman ʿUthmān, Wakee Wakīʿ, Wasiti Wāsiṭī, Yahya Yaḥyā, Yamami Yamāmī, Yasar Yasār, \
        Yashkuri Yashkurī, Yazeed Yazīd, Yoonus Yūnus, Zabyan Ẓabyān, Zadhan Zādhān, Zaid Zayd, Za'idah Zāʾidah, \
        Ziyad Ziyād, Zubair Zubayr
        """
        return Dictionary(list.components(separatedBy: ", ").compactMap { entry in
            guard let space = entry.firstIndex(of: " ") else { return nil }
            return (String(entry[..<space]), String(entry[entry.index(after: space)...]))
        }, uniquingKeysWith: { first, _ in first })
    }()

    /// A row draws its line on every pass over it, and the shelf has 2,458 verdicts and 14 graders in all.
    private struct Cache {
        var graders: [String: String] = [:]
        var verdicts: [String: String] = [:]
    }
    private static let lock = NSLock()
    nonisolated(unsafe) private static var cache = Cache()

    private static func cached(_ text: String, in names: WritableKeyPath<Cache, [String: String]>, _ make: () -> String) -> String {
        lock.lock()
        let ready = cache[keyPath: names][text]
        lock.unlock()
        if let ready { return ready }
        let made = make()
        lock.lock()
        cache[keyPath: names][text] = made
        lock.unlock()
        return made
    }
}

/// Every grader's verdict on every graded hadith, a byte each, so a book can be counted by whichever grader
/// the reader chooses without its text being read again. Read from the packs once, off the main thread (the
/// pages that count grades load that way), and kept in Caches after that.
final class HadithGraderTable: @unchecked Sendable {
    static let shared = HadithGraderTable()

    /// A byte per grader in `HadithGrader.scholars`, then one for anyone else. 0: no verdict; 1 to 4: the
    /// grade it names (`HadithVerdictTier`, weakest first); 5: a verdict that names none.
    private static let slots = HadithGrader.scholars.count + 1
    private static let namesNone: UInt8 = 5
    /// Raise it when `HadithVerdictTier` reads a verdict differently, so no table read the old way is kept.
    private static let rule = 1

    private struct Key: Hashable {
        let slug: String
        let grader: HadithGrader
    }

    private let lock = NSLock()
    /// The categories counted so far, a byte a hadith. The table they are counted from is not kept: another
    /// choice reads its file again.
    private var counts: [Key: [UInt8]] = [:]

    /// The rows of Sahih Muslim that are its Introduction (chapter 0), at the foot of the book: they wear
    /// no badge, and so count under no grade.
    static let muslimIntroduction = 7_368 ..< 7_459

    /// A book's `HadithGradeCategory` per row by the chosen grader. `pack` is the same as
    /// Scripts/build_hadith_chains.py counted it over every grader: what al-Bukhari and the books that
    /// record no grading are either way, and which rows have a verdict at all. Its own "graders differ" is
    /// not shown: it read some verdicts otherwise than the badges do (223 rows, 190 of them Ahmad's).
    func categories(slug: String, pack: [UInt8], grader: HadithGrader) -> [UInt8] {
        let none = UInt8(HadithGradeCategory.none.rawValue)
        if slug == "muslim", pack.count == Self.muslimIntroduction.upperBound {
            var counted = pack
            for row in Self.muslimIntroduction { counted[row] = none }
            return counted
        }
        guard slug != "bukhari", slug != "muslim", pack.contains(where: { $0 != none }) else { return pack }
        lock.lock()
        defer { lock.unlock() }
        let key = Key(slug: slug, grader: grader)
        if let ready = counts[key] { return ready }
        guard let verdicts = table(slug: slug, pack: pack) else { return pack }

        let order = HadithGrader.scholars.indices.sorted {
            HadithGrader.place(of: HadithGrader.scholars[$0], choosing: grader)
                < HadithGrader.place(of: HadithGrader.scholars[$1], choosing: grader)
        } + [Self.slots - 1]
        var counted = pack
        for row in pack.indices where pack[row] != none {
            let start = row * Self.slots
            if grader == .all {
                // The one grade every grader who names one agrees on, as the badge has it.
                let grades = Set(verdicts[start ..< start + Self.slots].compactMap { byte in
                    byte >= 1 && byte < Self.namesNone ? HadithVerdictTier(rawValue: Int(byte) - 1).map(HadithGradeCategory.init(tier:)) : nil
                })
                counted[row] = UInt8((grades.count > 1 ? .differ : grades.first ?? HadithGradeCategory.other).rawValue)
                continue
            }
            let named = order.lazy.map { verdicts[start + $0] }.first { $0 >= 1 && $0 < Self.namesNone }
            let tier = named.flatMap { HadithVerdictTier(rawValue: Int($0) - 1) }
            counted[row] = UInt8((tier.map(HadithGradeCategory.init(tier:)) ?? .other).rawValue)
        }
        counts[key] = counted
        return counted
    }

    /// The book's bytes: from Caches, or read out of its pack, which takes the four large graded books a few
    /// tenths of a second between them. Called with the lock held.
    private func table(slug: String, pack: [UInt8]) -> [UInt8]? {
        let size = pack.count * Self.slots
        let file = Self.fileURL(slug: slug)
        if let file, let packed = try? Data(contentsOf: file),
           let raw = try? (packed as NSData).decompressed(using: .lzfse), raw.length == size {
            return [UInt8](raw as Data)
        }
        guard let url = HadithPack.bundledURL(slug), let book = HadithPack(slug: slug, url: url),
              book.rows.count == pack.count else { return nil }
        let none = UInt8(HadithGradeCategory.none.rawValue)
        var table = [UInt8](repeating: 0, count: size)
        book.readGradings(where: { pack[$0] != none }) { row, verdicts in
            for verdict in verdicts {
                let slot = HadithGrader.named(verdict.name).flatMap { HadithGrader.scholars.firstIndex(of: $0) } ?? Self.slots - 1
                let at = row * Self.slots + slot
                // A grader named twice on one hadith goes by the first of the two that names a grade,
                // as in `HadithGrader.pick`.
                guard table[at] == 0 || table[at] == Self.namesNone else { continue }
                table[at] = HadithVerdictTier.of(verdict.grade).map { UInt8($0.rawValue + 1) } ?? Self.namesNone
            }
        }
        if let file, let packed = try? (Data(table) as NSData).compressed(using: .lzfse) {
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? (packed as Data).write(to: file, options: .atomic)
        }
        return table
    }

    /// Every book read into Caches, once a shelf, so the first page to count grades finds them there: a
    /// narrator's page counts his on its first frame. Off the main thread. A mark says it was finished: the
    /// folder alone, made with the first book, stopped a run the app was closed in from ever going on.
    func prewarm() {
        guard let mark = Self.fileURL(slug: "")?.deletingLastPathComponent().appendingPathComponent("complete"),
              !FileManager.default.fileExists(atPath: mark.path) else { return }
        defer {
            try? FileManager.default.createDirectory(at: mark.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? Data().write(to: mark)
        }
        for book in HadithCatalogBook.all {
            guard let rows = HadithPictureData.shared.rowCount(book.slug) else { continue }
            _ = HadithPictureData.shared.book(book.slug, rows: rows)
        }
    }

    /// By the shelf it was read from, so an update that brings new packs reads its own.
    private static func fileURL(slug: String) -> URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("hadith-graders-\(HadithVocabulary.shelfFingerprint)-\(rule)", isDirectory: true)
            .appendingPathComponent("\(slug).bin")
    }

    /// Memory pressure: the next count reads the files in Caches.
    func purge() {
        lock.lock()
        counts = [:]
        lock.unlock()
    }
}

/// One narration naming a narrator.
struct HadithNarratorRef: Hashable {
    enum Role: Int {
        /// Somewhere along the chain.
        case link = 0
        /// The top of a chain that names the Prophet ﷺ above it: the one who narrates from him.
        case top = 1
        /// The foot of the chain: the compiler's own teacher.
        case teacher = 2
        /// The top of a chain that does not name the Prophet ﷺ: the chain as written goes no higher
        /// than this narrator, so the narration is his own words or his own account. Its own place
        /// since 2026-11-22; until then such a row read `top`, and the page badged it "From the
        /// Prophet ﷺ" (815 of 'Ali's rows for the 590 that reach the Prophet ﷺ).
        case end = 3
    }

    let slug: String
    let idInBook: Int
    let role: Role
    let grade: HadithGradeCategory
}

/// How a narrator's narrations stand inside one book, or inside some narrations of it (a chapter):
/// how many name him there, and at which place of the chain.
struct HadithNarratorTally: Equatable {
    /// The narrations there whose chain names him.
    var narrations = 0
    /// Those he narrates from the Prophet ﷺ himself (`HadithNarratorRef.Role.top`).
    var fromProphet = 0
    /// Those in which he is the compiler's own teacher.
    var teacher = 0
    /// Those whose chain, as written, stops at him.
    var ends = 0

    /// The middle links: every narration that is none of the three ends.
    var links: Int { narrations - fromProphet - teacher - ends }

    fileprivate mutating func count(_ role: HadithNarratorRef.Role) {
        narrations += 1
        switch role {
        case .top: fromProphet += 1
        case .teacher: teacher += 1
        case .end: ends += 1
        case .link: break
        }
    }
}

/// Who the chains of one book name, narration by narration: the narrators' own lists (the pack's
/// refs) turned the other way round, for the narrators of a book and of a chapter (Abu, 2026-11-23:
/// "Within each book at the bottom have narrators but only include if in the book ... would be nice
/// to have the same thing with each chapter"). Nothing is counted anew: a narration stands here
/// under a narrator exactly when his page lists it, with the place his page gives it, so a count
/// here and his page held to the same book always agree. One walk of the refs blocks
/// (`HadithNarratorsPack.bookIndex`), kept for the book on screen.
struct HadithNarratorBookIndex {
    let slug: String
    /// By narration number: each narrator its chain names, packed as his id times four plus his place.
    fileprivate let byRow: [Int: [UInt32]]
    /// Everyone the book's chains name, with his counts across the whole book.
    let narrators: [Int: HadithNarratorTally]

    /// The narrators of some narrations of the book (a chapter's), with their counts in those alone.
    func narrators(rows: [Int]) -> [Int: HadithNarratorTally] {
        var out: [Int: HadithNarratorTally] = [:]
        for row in rows {
            for packed in byRow[row] ?? [] {
                guard let role = HadithNarratorRef.Role(rawValue: Int(packed & 3)) else { continue }
                out[Int(packed >> 2), default: HadithNarratorTally()].count(role)
            }
        }
        return out
    }
}

/// Where a narrator stands in the chains that reach the Prophet ﷺ: his usual distance from him.
/// 1 is the generation that narrates from the Prophet ﷺ himself (the Companions), 2 the one that
/// narrates from them (the Successors), and so on down to the compilers' teachers; 0 when none of his
/// chains, as written, reaches the Prophet ﷺ. Counted ahead of time by Scripts/build_hadith_chains.py
/// as the most common of his places; a Companion who also narrates from another Companion keeps his.
enum HadithNarratorGeneration {
    static func title(_ generation: Int) -> String {
        switch generation {
        case 0: return String(localized: "Not placed")
        case 1: return String(localized: "Companions")
        case 2: return String(localized: "Successors (Tabi'un)")
        case 3: return String(localized: "Successors of the Successors")
        default: return String(localized: "Generation \(generation)")
        }
    }

    /// The short form a row shows beside a name.
    static func label(_ generation: Int) -> String {
        switch generation {
        case 0: return ""
        case 1: return String(localized: "Companion")
        case 2: return String(localized: "Successor")
        default: return String(localized: "Generation \(generation)")
        }
    }
}

/// A narrator's page: his name as the shelf most often writes it, and his counts.
struct HadithNarratorProfile: Identifiable {
    let id: Int
    let name: String
    /// His name in English letters (Scripts/arabic_translit.py), as the shelf's titles are written.
    let english: String
    /// The folded name the index files him under, for search (marks and hamza seats set aside).
    let key: String
    /// His usual distance from the Prophet ﷺ (`HadithNarratorGeneration`); 0 unknown.
    let generation: Int
    /// The other ways the shelf writes his name, each with how many narrations write it so: a title
    /// set aside ("أم المؤمنين"), a shorter form ("ابن مسعود" for "عبد الله بن مسعود"), a bare name read
    /// under his student ("عبد الله" under Abu Wa'il). Empty when the shelf writes him one way.
    let forms: [(name: String, count: Int)]
    /// Every narration whose chain names him.
    let narrations: Int
    /// The narrations he narrates from the Prophet ﷺ himself (the top of a chain that reaches him).
    let fromProphet: Int
    /// The narrations in which he is the compiler's own teacher (the foot of the chain).
    let teacher: Int
    /// The narrations whose chain, as written, stops at him and names no one above (`Role.end`).
    let ends: Int
    /// By grade, in `HadithGradeCategory` order.
    let grades: [Int]
    /// By book, in the pack's book order, the books with none left out.
    let books: [(slug: String, count: Int)]

    func count(_ grade: HadithGradeCategory) -> Int {
        grades.indices.contains(grade.rawValue) ? grades[grade.rawValue] : 0
    }

    /// The seven Companions with more than a thousand reports, by the count the scholars pass on: the
    /// reports under each name in the Musnad of Baqi ibn Makhlad, repeated chains and all, as Ibn al-Jawzi
    /// gives them (the articles' own table, `SahabahAndSalaf`). One book's count, where `narrations` runs
    /// over every book on the shelf, so a page that gives one says what the other is. By `key`.
    static let countsInBaqi: [String: Int] = [
        "ابو هريره دوسي": 5_374, "عبد الله بن عمر عدوي": 2_630, "انس بن مالك انصاري": 2_286,
        "عائشه بنت ابي بكر صديق": 2_210, "عبد الله بن عباس قرشي": 1_660, "جابر بن عبد الله انصاري": 1_540,
        "ابو سعيد خدري": 1_170,
    ]

    /// The figure usually quoted for one of the seven, nil for anyone else. A key is not one man's alone (a
    /// late narrator named 65 times shares Ibn ‘Umar's), and only the Companion himself passes his own figure.
    var countInBaqi: Int? {
        guard generation == 1, let count = Self.countsInBaqi[key], narrations > count else { return nil }
        return count
    }

    /// What this app's count is beside that figure.
    var countBesideBaqi: String? {
        countInBaqi.map {
            String(localized: "The figure usually quoted, \($0.formatted()), was counted in one book, the Musnad of Baqi ibn Makhlad. This one runs over every book here, so it is higher.")
        }
    }

    /// The same narrator with other grade counts: the pack's are over every grader
    /// (`HadithNarratorGrading`).
    func graded(_ grades: [Int]) -> HadithNarratorProfile {
        HadithNarratorProfile(id: id, name: name, english: english, key: key, generation: generation, forms: forms,
                              narrations: narrations, fromProphet: fromProphet, teacher: teacher, ends: ends,
                              grades: grades, books: books)
    }
}

/// HadithNarrators.qpk in the app's pack container (`QuranPackContainer`); the layout is in
/// `write_narrators_pack` of the script. The eager section names the books (a ref's book byte), the
/// narrator count, the shard size and count, and the group count. Block 0 is the profiles, a
/// `HadithRowBlock` by narrator id; blocks 1 to S are the lists, shard k holding the ids
/// k*shard+1 ... (k+1)*shard; the last block is the groups, by group id. Mapped, not read; a block is
/// decompressed the first time a page asks for a row of it.
final class HadithNarratorsPack: @unchecked Sendable {
    let slugs: [String]
    let narratorCount: Int
    let shardSize: Int
    let shardCount: Int
    let groupCount: Int
    private let container: QuranPackContainer

    static func bundledURL() -> URL? {
        Bundle.main.url(forResource: "HadithNarrators", withExtension: "qpk", subdirectory: "Data/Hadith")
            ?? Bundle.main.url(forResource: "HadithNarrators", withExtension: "qpk", subdirectory: "Hadith")
            ?? Bundle.main.url(forResource: "HadithNarrators", withExtension: "qpk")
    }

    /// Every block stays in the cache once read (`keepsEveryBlock`: 6.6 MB decompressed on
    /// 2026-12-13, 3.95 MB of it the one block of names every chain line reads); a memory warning
    /// still empties it (`purge`). The cache was a fixed 4 MB from the day the pack was 2.3 MB, and
    /// once the pack passed it the names were dropped whenever a book's lists were read and inflated
    /// again by the next row.
    init?(url: URL) {
        guard let container = QuranPackContainer(url: url, keepsEveryBlock: true) else { return nil }
        var reader = QuranPackReader(bytes: container.eager)
        let books = reader.u32()
        guard books > 0, books < 64 else { return nil }
        var slugs: [String] = []
        for _ in 0..<books {
            let slug = reader.string()
            guard !slug.isEmpty else { return nil }
            slugs.append(slug)
        }
        let narrators = reader.u32()
        let shard = reader.u32()
        let shards = reader.u32()
        let groups = reader.u32()
        guard reader.remaining == 0, narrators > 0, shard > 0, shards == (narrators + shard - 1) / shard,
              container.blockCount == shards + 2, container.recordCount == container.blockCount,
              container.unitCount == narrators else { return nil }
        self.slugs = slugs
        self.narratorCount = narrators
        self.shardSize = shard
        self.shardCount = shards
        self.groupCount = groups
        self.container = container
    }

    /// The narrator's page, or nil for an id the pack does not hold.
    func profile(id: Int) -> HadithNarratorProfile? {
        guard id >= 1, id <= narratorCount else { return nil }
        return withBlock(0, count: narratorCount) { block, count -> HadithNarratorProfile? in
            guard let index = block.index(of: id, count: count), let payload = block.payload(at: index, count: count)
            else { return nil }
            return decodeProfile(id: id, payload: payload)
        } ?? nil
    }

    /// Every narrator the pack holds, by id: one walk of the profiles block, for the index of
    /// narrators (HadithNarratorViews.swift). About 7,400 short decodes, off the main thread.
    func allProfiles() -> [HadithNarratorProfile] {
        withBlock(0, count: narratorCount) { block, count -> [HadithNarratorProfile] in
            var out: [HadithNarratorProfile] = []
            out.reserveCapacity(count)
            for index in 0..<count {
                guard let payload = block.payload(at: index, count: count),
                      let profile = decodeProfile(id: block.id(at: index), payload: payload) else { continue }
                out.append(profile)
            }
            return out
        } ?? []
    }

    /// One profile's payload (`narrator_payload` in the script), or nil when it is not this layout.
    private func decodeProfile(id: Int, payload: ArraySlice<UInt8>) -> HadithNarratorProfile? {
        var reader = QuranPackReader(bytes: Array(payload))
        let name = reader.string()
        let narrations = reader.u32()
        let fromProphet = reader.u32()
        let teacher = reader.u32()
        let ends = reader.u32()
        let grades = (0..<HadithGradeCategory.allCases.count).map { _ in reader.u32() }
        let books = reader.u8()
        guard !name.isEmpty, books == slugs.count else { return nil }
        var byBook: [(slug: String, count: Int)] = []
        for slug in slugs {
            let count = reader.u32()
            if count > 0 { byBook.append((slug, count)) }
        }
        let generation = reader.u8()
        let english = reader.string()
        let key = reader.string()
        let formCount = reader.u16()
        var forms: [(name: String, count: Int)] = []
        forms.reserveCapacity(formCount)
        for _ in 0..<formCount {
            let form = reader.string()
            let count = reader.u32()
            guard !form.isEmpty else { return nil }
            forms.append((form, count))
        }
        guard reader.remaining == 0 else { return nil }
        return HadithNarratorProfile(id: id, name: name, english: english, key: key, generation: generation, forms: forms,
                                     narrations: narrations, fromProphet: fromProphet, teacher: teacher, ends: ends,
                                     grades: grades, books: byBook)
    }

    /// Every narration naming the narrator, in the shelf's order (book, then row).
    func refs(id: Int) -> [HadithNarratorRef] {
        guard id >= 1, id <= narratorCount else { return [] }
        let shard = (id - 1) / shardSize
        let count = min(shardSize, narratorCount - shard * shardSize)
        return withBlock(1 + shard, count: count) { block, count -> [HadithNarratorRef] in
            guard let index = block.index(of: id, count: count), let payload = block.payload(at: index, count: count)
            else { return [] }
            let size = 7
            guard payload.count % size == 0 else { return [] }
            var out: [HadithNarratorRef] = []
            out.reserveCapacity(payload.count / size)
            var at = payload.startIndex
            while at + size <= payload.endIndex {
                let book = Int(payload[at])
                let row = Int(payload[at + 1]) | Int(payload[at + 2]) << 8 | Int(payload[at + 3]) << 16 | Int(payload[at + 4]) << 24
                let role = HadithNarratorRef.Role(rawValue: Int(payload[at + 5]))
                let grade = HadithGradeCategory(rawValue: Int(payload[at + 6]))
                at += size
                guard slugs.indices.contains(book), let role, let grade else { continue }
                out.append(HadithNarratorRef(slug: slugs[book], idInBook: row, role: role, grade: grade))
            }
            return out
        } ?? []
    }

    /// The narrations carried by the chains of a group, in the shelf's order.
    func members(group: Int) -> [(slug: String, idInBook: Int)] {
        guard group >= 1, group <= groupCount else { return [] }
        return withBlock(shardCount + 1, count: groupCount) { block, count -> [(slug: String, idInBook: Int)] in
            guard let index = block.index(of: group, count: count), let payload = block.payload(at: index, count: count)
            else { return [] }
            let size = 5
            guard payload.count % size == 0 else { return [] }
            var out: [(slug: String, idInBook: Int)] = []
            var at = payload.startIndex
            while at + size <= payload.endIndex {
                let book = Int(payload[at])
                let row = Int(payload[at + 1]) | Int(payload[at + 2]) << 8 | Int(payload[at + 3]) << 16 | Int(payload[at + 4]) << 24
                at += size
                guard slugs.indices.contains(book) else { continue }
                out.append((slugs[book], row))
            }
            return out
        } ?? []
    }

    /// Every narrator's list read for one book (`HadithNarratorBookIndex`): one pass over the refs
    /// where they lie, nothing made into an object but the answer. Nil for a book the pack does not
    /// know (a collection whose rows carry no chain). Off the main thread: it inflates every shard.
    func bookIndex(slug: String) -> HadithNarratorBookIndex? {
        guard let book = slugs.firstIndex(of: slug) else { return nil }
        var byRow: [Int: [UInt32]] = [:]
        var narrators: [Int: HadithNarratorTally] = [:]
        let size = 7
        for shard in 0..<shardCount {
            let count = min(shardSize, narratorCount - shard * shardSize)
            withBlock(1 + shard, count: count) { block, count in
                for index in 0..<count {
                    guard let payload = block.payload(at: index, count: count), payload.count % size == 0 else { continue }
                    let id = block.id(at: index)
                    guard id >= 1 else { continue }
                    var at = payload.startIndex
                    while at + size <= payload.endIndex {
                        defer { at += size }
                        guard Int(payload[at]) == book,
                              let role = HadithNarratorRef.Role(rawValue: Int(payload[at + 5])) else { continue }
                        let row = Int(payload[at + 1]) | Int(payload[at + 2]) << 8 | Int(payload[at + 3]) << 16 | Int(payload[at + 4]) << 24
                        byRow[row, default: []].append(UInt32(id) << 2 | UInt32(role.rawValue))
                        narrators[id, default: HadithNarratorTally()].count(role)
                    }
                }
            }
        }
        return HadithNarratorBookIndex(slug: slug, byRow: byRow, narrators: narrators)
    }

    func purge() { container.purge() }

    /// `QuranPackContainer.holdsEveryBlock`, for the test that holds the pack to it.
    var cacheHoldsEveryBlock: Bool { container.holdsEveryBlock }

    private func withBlock<T>(_ block: Int, count: Int, _ body: (HadithRowBlock, Int) -> T) -> T? {
        guard count > 0, let bytes = container.block(block),
              // The ids, the offsets, and at least the payloads' start: anything shorter is not this layout.
              bytes.count >= 8 * count + 4 else { return nil }
        return body(HadithRowBlock(bytes: bytes), count)
    }
}

/// The shipped narrators, opened on first use: the chains store's shape (`HadithChainStore`). Not
/// observable; nothing asks on a render, only a page that opens.
final class HadithNarratorStore: @unchecked Sendable {
    static let shared = HadithNarratorStore()
    private init() {}

    private let lock = NSLock()
    private var opened = false
    private var openedPack: HadithNarratorsPack?
    /// Every profile, kept once read (`allProfiles`); let go under memory pressure.
    private var profiles: [HadithNarratorProfile]?
    /// The index of the book last asked for (`bookIndex`): the book on screen, and its chapters.
    private var lastBookIndex: HadithNarratorBookIndex?

    /// The pack, opened once; nil for good when it is missing or does not parse (no profile opens).
    var pack: HadithNarratorsPack? {
        lock.lock()
        defer { lock.unlock() }
        if !opened {
            opened = true
            openedPack = HadithNarratorsPack.bundledURL().flatMap(HadithNarratorsPack.init(url:))
        }
        return openedPack
    }

    func profile(id: Int) -> HadithNarratorProfile? { pack?.profile(id: id) }

    /// Every narrator, for the index page; empty when the pack is missing. The first ask walks
    /// the profiles block (ten thousand short decodes, tens of milliseconds) and the answer is
    /// kept, so the Hadith tab reads them off the main thread as its door appears
    /// (`HadithNarratorsDoor`) and the index opens on its first frame with nothing to wait for.
    func allProfiles() -> [HadithNarratorProfile] {
        lock.lock()
        if let profiles {
            lock.unlock()
            return profiles
        }
        lock.unlock()
        let read = pack?.allProfiles() ?? []
        lock.lock()
        if profiles == nil, !read.isEmpty { profiles = read }
        lock.unlock()
        return read
    }

    /// How many narrators the pack holds, for the door that opens the index (0 without the pack).
    var narratorCount: Int { pack?.narratorCount ?? 0 }

    func refs(id: Int) -> [HadithNarratorRef] { pack?.refs(id: id) ?? [] }

    func members(group: Int) -> [(slug: String, idInBook: Int)] { pack?.members(group: group) ?? [] }

    /// Who one book's chains name, narration by narration; nil for a book that carries no chains.
    /// The first ask of a book walks the pack's lists (off the main thread, please: 3 ms on the
    /// simulator once the shards are inflated, some tens the first time); the answer is kept until
    /// another book is asked for, so a chapter opened from its book finds it made.
    func bookIndex(slug: String) -> HadithNarratorBookIndex? {
        if let cached = cachedBookIndex(slug: slug) { return cached }
        let built = pack?.bookIndex(slug: slug)
        lock.lock()
        if let built { lastBookIndex = built }
        lock.unlock()
        return built
    }

    /// `bookIndex` when it is already made, and nil, never a walk, when it is not.
    func cachedBookIndex(slug: String) -> HadithNarratorBookIndex? {
        lock.lock()
        defer { lock.unlock() }
        return lastBookIndex?.slug == slug ? lastBookIndex : nil
    }

    /// Memory pressure (`MemoryTrim`): the decompressed blocks go; the next page inflates its own again.
    func purge() {
        lock.lock()
        let loaded = openedPack
        profiles = nil
        lastBookIndex = nil
        lock.unlock()
        loaded?.purge()
    }
}
