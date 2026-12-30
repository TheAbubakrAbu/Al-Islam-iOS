#if os(iOS)
import SwiftUI

// Three more ways to find your way around the Quran, all from the Quranic Universal Library packs
// built by Scripts/build_qul_packs.py:
//   * `QuranTopicsStore`  - QuranTopics.json.xz: 2,512 topics in three families - the Clear Quran's
//                           thematic index (Doctrine, Stories, The Unseen), the Quranic Arabic
//                           Corpus ontology (concepts: Living Creation, Location, Event, ...) and a
//                           general A-Z index - each with the ayahs it annotates. Browse by Theme's
//                           other three tabs, the topic chips under an ayah, and topic search hits.
//   * `AyahThemesStore`   - AyahThemes.json.xz: 1,049 passage themes, one short sentence per run of
//                           ayahs ("Hypocrites and the consequences of hypocrisy", 2:8-16). The
//                           PASSAGE line under an ayah, a Themes source in About this Surah, and
//                           passage search hits.
//   * `QuranMetadata`     - QuranMetadata.json: the hizb, ruku and manzil boundaries. The metadata
//                           line under an ayah and the "hizb 5" / "ruku 12" / "manzil 3" searches.

// MARK: - Topics

final class QuranTopicsStore: @unchecked Sendable {
    static let shared = QuranTopicsStore()
    private init() {}

    enum Family: String, CaseIterable, Identifiable {
        /// The Clear Quran's thematic tree.
        case thematic
        /// The Quranic Arabic Corpus ontology.
        case ontology
        /// The general A-Z index.
        case index

        var id: String { rawValue }

        var title: String {
            switch self {
            case .thematic: return "Topics"
            case .ontology: return "Concepts"
            case .index: return "Index"
            }
        }

        var footnote: String {
            switch self {
            case .thematic: return String(localized: "Thematic topics from The Clear Quran (Dr. Mustafa Khattab), via the Quranic Universal Library.")
            case .ontology: return String(localized: "Concepts from the Quranic Arabic Corpus ontology (Kais Dukes), via the Quranic Universal Library.")
            case .index: return String(localized: "General index from the Quranic Universal Library.")
            }
        }
    }

    struct Topic: Identifiable, Hashable {
        let id: Int
        let name: String
        let arabic: String
        let parent: Int?
        let thematicParent: Int?
        let ontologyParent: Int?
        let description: String
        let wiki: String
        let isThematic: Bool
        let isOntology: Bool
        /// "surah:ayah" keys, in the corpus's order.
        let ayahs: [String]
        let related: [Int]

        static func == (lhs: Topic, rhs: Topic) -> Bool { lhs.id == rhs.id }
        func hash(into hasher: inout Hasher) { hasher.combine(id) }

        var family: Family { isThematic ? .thematic : (isOntology ? .ontology : .index) }

        /// The parent link that matters for this topic's own family.
        var familyParent: Int? {
            switch family {
            case .thematic: return thematicParent
            case .ontology: return ontologyParent
            case .index: return parent
            }
        }

        /// The QSAC-shaped value the shared topic screens render.
        func asThemeTopic(parentName: String?) -> ThemeTopic {
            ThemeTopic(id: "qul-\(id)", name: name, description: description,
                       domain: family.title, category: parentName ?? "", ayahs: ayahs, arabicName: arabic)
        }
    }

    struct Section: Identifiable {
        let title: String
        let topics: [Topic]
        var id: String { title }
    }

    private struct Table {
        let topics: [Topic]
        let byID: [Int: Topic]
        /// family parent id → children in id order.
        let children: [Int: [Int]]
        /// ayah key → topic ids.
        let byAyah: [String: [Int]]
    }

    private let lock = NSLock()
    private var table: Table?
    private var sectionsCache: [Family: [Section]] = [:]
    private var loadFailed = false
    /// `search`'s pre-folded texts (once per load) and its last answer (Phase 10.8).
    private var foldedTopics: [(name: String, arabic: String, description: String)]?
    private var searchMemo: (folded: String, limit: Int, hits: [Topic])?

    static let isBundled: Bool = ThemesPack.url("QuranTopics") != nil

    func topics() -> [Topic] { loadedTable()?.topics ?? [] }

    func topic(id: Int) -> Topic? { loadedTable()?.byID[id] }

    /// The direct subtopics, in the corpus's order.
    func children(of topic: Topic) -> [Topic] {
        guard let table = loadedTable() else { return [] }
        return (table.children[topic.id] ?? []).compactMap { table.byID[$0] }
    }

    func parent(of topic: Topic) -> Topic? {
        guard let id = topic.familyParent else { return nil }
        return self.topic(id: id)
    }

    /// The path from the family's root down to the topic's parent, for a breadcrumb.
    func ancestors(of topic: Topic) -> [Topic] {
        var out: [Topic] = []
        var current = parent(of: topic)
        var seen = Set<Int>([topic.id])
        while let node = current, seen.insert(node.id).inserted {
            out.insert(node, at: 0)
            current = parent(of: node)
        }
        return out
    }

    /// Every topic annotating this ayah, thematic first, then concepts, then the index.
    func topics(forSurah surah: Int, ayah: Int) -> [Topic] {
        guard let table = loadedTable() else { return [] }
        let found = (table.byAyah["\(surah):\(ayah)"] ?? []).compactMap { table.byID[$0] }
        return found.sorted { a, b in
            if a.family != b.family { return Self.familyOrder(a.family) < Self.familyOrder(b.family) }
            return a.id < b.id
        }
    }

    private static func familyOrder(_ family: Family) -> Int {
        switch family {
        case .thematic: return 0
        case .ontology: return 1
        case .index: return 2
        }
    }

    /// The browse sections of one family, memoized: the thematic tree's second level, the
    /// ontology's roots, and the index's initial letters.
    func sections(for family: Family) -> [Section] {
        lock.lock()
        if let cached = sectionsCache[family] { lock.unlock(); return cached }
        lock.unlock()
        guard let table = loadedTable() else { return [] }

        let roots = table.topics.filter { $0.family == family && $0.familyParent == nil }
        var built: [Section] = []
        switch family {
        case .thematic:
            for root in roots {
                for child in children(of: root) {
                    let members = descendantsWithAyahs(of: child, table: table)
                    if !members.isEmpty {
                        built.append(Section(title: "\(root.name) › \(child.name)", topics: members))
                    }
                }
            }
        case .ontology:
            for root in roots {
                let members = descendantsWithAyahs(of: root, table: table)
                if !members.isEmpty {
                    built.append(Section(title: root.name, topics: members))
                }
            }
        case .index:
            var byLetter: [String: [Topic]] = [:]
            for root in roots where !root.ayahs.isEmpty || !(table.children[root.id] ?? []).isEmpty {
                byLetter[Self.indexLetter(of: root.name), default: []].append(root)
            }
            for letter in byLetter.keys.sorted() {
                let members = (byLetter[letter] ?? []).sorted {
                    $0.name.foldingLatinDiacritics.localizedCaseInsensitiveCompare($1.name.foldingLatinDiacritics) == .orderedAscending
                }
                built.append(Section(title: letter, topics: members))
            }
        }

        lock.lock(); defer { lock.unlock() }
        if sectionsCache[family] == nil, !built.isEmpty { sectionsCache[family] = built }
        return sectionsCache[family] ?? built
    }

    /// By its first letter without marks: "ʿĀd" files under A, "Ṣāliḥ" under S.
    static func indexLetter(of name: String) -> String {
        let first = name.foldingLatinDiacritics.uppercased().first.map(String.init) ?? "#"
        return first.rangeOfCharacter(from: .letters) != nil ? first : "#"
    }

    /// The subtree under a node, depth first, keeping only the topics that annotate ayahs.
    private func descendantsWithAyahs(of node: Topic, table: Table) -> [Topic] {
        var out: [Topic] = []
        var seen = Set<Int>()
        func walk(_ topic: Topic) {
            guard seen.insert(topic.id).inserted else { return }
            if !topic.ayahs.isEmpty { out.append(topic) }
            for child in (table.children[topic.id] ?? []).compactMap({ table.byID[$0] }) {
                walk(child)
            }
        }
        walk(node)
        return out
    }

    /// Topics whose name, Arabic name or description carries the query, most-annotated first.
    func search(_ query: String, limit: Int = 12) -> [Topic] {
        let folded = Settings.shared.cleanSearch(query, whitespace: true)
        guard folded.count >= 2, let table = loadedTable() else { return [] }
        // Asked per body pass while the Quran search has a query (Phase 10.8): the folds of 2,512 names,
        // Arabic names and descriptions are computed once per load, and the last answer is kept.
        lock.lock()
        if let memo = searchMemo, memo.folded == folded, memo.limit == limit { lock.unlock(); return memo.hits }
        if foldedTopics == nil {
            let settings = Settings.shared
            foldedTopics = table.topics.map { topic in
                (name: settings.cleanSearch(topic.name),
                 arabic: topic.arabic.isEmpty ? "" : settings.cleanSearch(topic.arabic),
                 description: topic.description.isEmpty ? "" : settings.cleanSearch(topic.description))
            }
        }
        let folds = foldedTopics ?? []
        lock.unlock()
        let spellings = LatinSpelling.alternatives(of: folded)
        var hits: [(topic: Topic, name: String)] = []
        for (index, topic) in table.topics.enumerated() where !topic.ayahs.isEmpty && folds.indices.contains(index) {
            let fold = folds[index]
            if fold.name.containsAny(of: spellings) || (!fold.arabic.isEmpty && fold.arabic.contains(folded))
                || (!fold.description.isEmpty && fold.description.containsAny(of: spellings)) {
                hits.append((topic, fold.name))
            }
        }
        // Exact-name matches first, then the ones that start with the query, then by coverage.
        hits.sort { a, b in
            let an = a.name, bn = b.name
            let aExact = spellings.contains(an), bExact = spellings.contains(bn)
            if aExact != bExact { return aExact }
            let aPrefix = spellings.contains(where: an.hasPrefix), bPrefix = spellings.contains(where: bn.hasPrefix)
            if aPrefix != bPrefix { return aPrefix }
            return a.topic.ayahs.count > b.topic.ayahs.count
        }
        let result = Array(hits.prefix(limit).map(\.topic))
        lock.lock(); searchMemo = (folded, limit, result); lock.unlock()
        return result
    }

    static func prewarm() {
        guard isBundled else { return }
        Task.detached(priority: .utility) { TopicLibrary.shared.build() }
    }

    func unload() {
        lock.lock(); defer { lock.unlock() }
        table = nil
        sectionsCache = [:]
        loadFailed = false
        foldedTopics = nil
        searchMemo = nil
    }

    private func loadedTable() -> Table? {
        lock.lock()
        if let table { lock.unlock(); return table }
        if loadFailed { lock.unlock(); return nil }
        lock.unlock()

        guard let parsed = Self.load() else {
            lock.lock(); loadFailed = true; lock.unlock()
            return nil
        }
        lock.lock(); defer { lock.unlock() }
        if let table { return table }
        table = parsed
        return parsed
    }

    private static func load() -> Table? {
        guard let root = ThemesPack.json("QuranTopics") as? [String: Any],
              let rows = root["topics"] as? [[String: Any]] else { return nil }
        var topics: [Topic] = []
        topics.reserveCapacity(rows.count)
        for row in rows {
            guard let id = row["id"] as? Int, let name = row["n"] as? String, !name.isEmpty else { continue }
            topics.append(Topic(
                id: id,
                name: name,
                arabic: row["ar"] as? String ?? "",
                parent: row["p"] as? Int,
                thematicParent: row["tp"] as? Int,
                ontologyParent: row["op"] as? Int,
                description: row["d"] as? String ?? "",
                wiki: row["w"] as? String ?? "",
                isThematic: (row["t"] as? Int ?? 0) == 1,
                isOntology: (row["o"] as? Int ?? 0) == 1,
                ayahs: row["ay"] as? [String] ?? [],
                related: row["rel"] as? [Int] ?? []
            ))
        }
        guard !topics.isEmpty else { return nil }
        topics.sort { $0.id < $1.id }
        var byID: [Int: Topic] = [:]
        var children: [Int: [Int]] = [:]
        var byAyah: [String: [Int]] = [:]
        for topic in topics {
            byID[topic.id] = topic
            if let parent = topic.familyParent { children[parent, default: []].append(topic.id) }
            for key in topic.ayahs { byAyah[key, default: []].append(topic.id) }
        }
        return Table(topics: topics, byID: byID, children: children, byAyah: byAyah)
    }
}

// MARK: - One topic, one name

/// Both topic libraries as one, with each topic in it once.
///
/// They were joined as they came, so an ayah about Lūṭ listed "Lūṭ 27", "Lot 51" and "Lūṭ 27" (Abu, 2026-12-29, a
/// screenshot of 11:81: "Next one has lut mentioned multiple times"). The libraries file one topic under an Arabic and
/// an English name, in the singular and the plural, and the general index lists a single Arabic word under each of its
/// English meanings ("Mockery" and "Ridicule", the same 39 ayahs). Here those are one topic, with one name and the
/// ayahs of every entry, wherever a topic is shown: an ayah's sheet, the search, Browse by Theme, a surah's pictures
/// and a topic's own page.
///
/// Two entries are one topic when their names fold alike (marks, capitals, a plural s and anything in brackets set
/// aside), or when `TopicNames.sameTopic` says so. That table was read through by hand, entry by entry: two entries
/// under one Arabic word are not always one topic (الأيمان is "Oaths", الإيمان is "Faith").
final class TopicLibrary: @unchecked Sendable {
    static let shared = TopicLibrary()
    private init() {}

    private struct Table {
        /// Every topic that names an ayah or gathers subtopics, each once.
        let topics: [ThemeTopic]
        /// Either library's id -> the topic it is shown as.
        let place: [String: Int]
        /// The ids of either library each topic gathers, the app's own library first.
        let members: [[String]]
    }

    private let lock = NSLock()
    private var kept: Table?

    /// The topic an id of either library is shown as.
    func topic(id: String) -> ThemeTopic? {
        let table = table()
        return table.place[id].map { table.topics[$0] }
    }

    /// The list with each topic once, in its order, as the library shows it.
    func once(_ topics: [ThemeTopic]) -> [ThemeTopic] {
        let table = table()
        var seen = Set<String>()
        return topics.map { topic in table.place[topic.id].map { table.topics[$0] } ?? topic }
            .filter { seen.insert($0.id).inserted }
    }

    /// One of the second library's topics as it is shown.
    func shown(_ topic: QuranTopicsStore.Topic) -> ThemeTopic {
        self.topic(id: "qul-\(topic.id)") ?? topic.asThemeTopic(parentName: QuranTopicsStore.shared.parent(of: topic)?.name)
    }

    /// The topics naming an ayah, the app's own library first.
    func topics(forSurah surah: Int, ayah: Int) -> [ThemeTopic] {
        once(ThematicTopicsStore.shared.topics(forSurah: surah, ayah: ayah)
             + QuranTopicsStore.shared.topics(forSurah: surah, ayah: ayah).map(shown))
    }

    /// The second library's topics a shown topic gathers, the one with the most to say first (an Arabic name, then a
    /// page to read more on, then the most ayahs).
    func qulMembers(of id: String) -> [QuranTopicsStore.Topic] {
        let table = table()
        guard let place = table.place[id] else { return [] }
        return table.members[place].compactMap { Self.qulNumber($0) }.compactMap { QuranTopicsStore.shared.topic(id: $0) }
            .sorted { one, other in
                let oneSays = (one.arabic.isEmpty ? 0 : 2) + (one.wiki.isEmpty ? 0 : 1)
                let otherSays = (other.arabic.isEmpty ? 0 : 2) + (other.wiki.isEmpty ? 0 : 1)
                if oneSays != otherSays { return oneSays > otherSays }
                return one.ayahs.count == other.ayahs.count ? one.id < other.id : one.ayahs.count > other.ayahs.count
            }
    }

    /// One of the second library's lists for Browse by Theme, each topic once in a section. The index is filed again
    /// by the names shown: "Lot" stands under L as Lūṭ, and "Devil" under S with Satan.
    func sections(for family: QuranTopicsStore.Family) -> [(domain: String, topics: [ThemeTopic])] {
        let sections = QuranTopicsStore.shared.sections(for: family)
        guard family == .index else { return sections.map { ($0.title, once($0.topics.map(shown))) } }
        var byLetter: [String: [ThemeTopic]] = [:]
        for topic in once(sections.flatMap { $0.topics.map(shown) }) {
            byLetter[QuranTopicsStore.indexLetter(of: topic.name), default: []].append(topic)
        }
        return byLetter.keys.sorted().map { letter in
            (letter, (byLetter[letter] ?? []).sorted {
                $0.name.foldingLatinDiacritics.localizedCaseInsensitiveCompare($1.name.foldingLatinDiacritics) == .orderedAscending
            })
        }
    }

    func build() { _ = table() }

    func unload() {
        lock.lock(); defer { lock.unlock() }
        kept = nil
    }

    private static func qulNumber(_ id: String) -> Int? { id.hasPrefix("qul-") ? Int(id.dropFirst(4)) : nil }

    private func table() -> Table {
        lock.lock()
        if let kept { lock.unlock(); return kept }
        lock.unlock()
        let made = Self.make()
        lock.lock(); defer { lock.unlock() }
        // Nothing is kept of a run in which a pack did not load.
        if kept == nil, !made.topics.isEmpty { kept = made }
        return kept ?? made
    }

    private static func make() -> Table {
        let store = QuranTopicsStore.shared
        let all = ThematicTopicsStore.shared.topics()
            + store.topics().map { $0.asThemeTopic(parentName: store.parent(of: $0)?.name) }

        var order: [String] = []
        var groups: [String: [ThemeTopic]] = [:]
        for topic in all {
            let key = TopicNames.key(of: topic)
            if groups[key] == nil { order.append(key) }
            groups[key, default: []].append(topic)
        }

        var topics: [ThemeTopic] = []
        var place: [String: Int] = [:]
        var members: [[String]] = []
        topics.reserveCapacity(order.count)
        for key in order {
            guard let group = groups[key], let first = group.first else { continue }
            for topic in group { place[topic.id] = topics.count }
            members.append(group.map(\.id))
            let name = TopicNames.name(for: key, of: group)
            guard group.count > 1 || name != first.name else { topics.append(first); continue }

            var ayahs = first.ayahs
            if group.count > 1 {
                var seen = Set<String>()
                ayahs = group.flatMap(\.ayahs).filter { seen.insert($0).inserted }
                    .map { (key: $0, place: Self.placeInQuran($0)) }
                    .sorted { $0.place < $1.place }.map(\.key)
            }
            topics.append(ThemeTopic(
                id: first.id, name: name,
                description: group.first { !$0.description.isEmpty }?.description ?? "",
                domain: first.domain, category: first.category, ayahs: ayahs,
                arabicName: group.first { !$0.arabicName.isEmpty }?.arabicName ?? "",
                otherNames: Array(Set(group.map(\.name)).subtracting([name])).sorted(),
                sourceName: first.name
            ))
        }
        return Table(topics: topics, place: place, members: members)
    }

    private static func placeInQuran(_ key: String) -> Int {
        let parts = key.split(separator: ":").compactMap { Int($0) }
        return parts.count == 2 ? parts[0] * 1000 + parts[1] : 0
    }
}

/// What a topic is called, and which names are one topic.
enum TopicNames {
    /// Names that are one topic, under the name it is shown by. A person or a place the two languages call differently
    /// is shown by the app's spelling with the English one in brackets, as "Maryam (Mary)" always was, so either is
    /// recognised. Read through against both libraries by hand on 2026-12-29.
    static let sameTopic: [(name: String, names: [String])] = [
        // The prophets and the people of the stories.
        ("Ibrāhīm (Abraham)", ["Ibrahim", "Abraham"]),
        ("Mūsā (Moses)", ["Musa", "Moses"]),
        ("Hārūn (Aaron)", ["Harun", "Aaron"]),
        ("Nūḥ (Noah)", ["Nuh", "Noah"]),
        ("Yūsuf (Joseph)", ["Yusuf", "Joseph", "in the story of his son Joseph"]),
        ("ʿĪsā (Jesus)", ["Isa", "Jesus"]),
        ("Lūṭ (Lot)", ["Lut", "Lot"]),
        ("Yaʿqūb (Jacob)", ["Yaqub", "Jacob"]),
        ("Isḥāq (Isaac)", ["Ishaq", "Isaac"]),
        ("Ismāʿīl (Ishmael)", ["Ismail", "Ishmael"]),
        ("Dāwūd (David)", ["Dawud", "David"]),
        ("Sulaymān (Solomon)", ["Sulayman", "Solomon"]),
        ("Ilyās (Elijah)", ["Ilyas", "Elijah", "Elias"]),
        ("Al-Yasaʿ (Elisha)", ["Al-Yasa", "Elisha"]),
        ("Zakariyyā (Zechariah)", ["Zakariyya", "Zechariah", "Zachariah"]),
        ("Yaḥyā (John)", ["Yahya", "John baptist", "John the Baptist"]),
        ("Yūnus (Jonah)", ["Yunus", "Jonah"]),
        ("Ayyūb (Job)", ["Ayyub", "Job"]),
        ("Idrīs (Enoch)", ["Idris", "Enoch"]),
        ("Maryam (Mary)", ["Maryam", "Mary"]),
        ("Ṭālūt (Saul)", ["Talut", "Saul"]),
        ("Jālūt (Goliath)", ["Jalut", "Goliath"]),
        ("Qārūn (Korah)", ["Qarun", "Korah"]),
        ("ʿUzayr (Ezra)", ["Uzayr", "Ezra"]),
        ("Jibrīl (Gabriel)", ["Jibril", "Gabriel"]),
        ("Mīkāʾīl (Michael)", ["Mikail", "Michael"]),
        ("Satan (Iblīs)", ["Satan", "Iblis", "Devil", "Shaitan"]),
        ("Qābīl and Hābīl (Cain and Abel)", ["Cain", "Abel", "Cain and Abel", "Abel and Cain"]),
        ("Hārūt and Mārūt", ["Harut and Marut", "Harut", "Marut"]),
        ("Sāmirī", ["Samiri", "Samaritan"]),
        ("Luqmān", ["Luqman", "Luqman's advice to his son"]),
        ("Queen of Sheba (Bilqīs)", ["Queen of Sheba", "and the Queen of Sheba", "story with the Queen of Sheba"]),
        ("Hoopoe", ["Hoopoe", "story with the hoopoe"]),
        ("Sabians", ["Sabians", "Sabeans"]),
        ("Romans (Byzantines)", ["Romans", "Byzantines"]),
        ("Bedouins", ["Bedouin", "Arabs"]),
        ("Jews and Judaism", ["Jews", "Jewish", "Judaism"]),
        ("Christians and Christianity", ["Christians", "Christianity"]),

        // Places and books.
        ("Sabaʾ (Sheba)", ["Saba", "Sheba", "people of Sheba"]),
        ("Makkah", ["Makkah", "Mecca"]),
        ("Masjid al-Ḥarām (Sacred Mosque)", ["Masjid al-Haram", "Sacred mosque"]),
        ("Mount Sinai", ["Mount Sinai", "Sinai", "Sinai, Mt."]),
        ("Garden of Eden", ["Garden of Eden", "Eden"]),
        ("Battle of the Trench", ["Battle of the Trench", "Trench"]),
        ("Torah", ["Torah", "Old testament"]),
        ("Gospel (Injīl)", ["Gospel", "Injil"]),
        ("Psalms (Zabūr)", ["Psalms", "Zabur"]),
        ("Scriptures", ["Scriptures", "Pages"]),

        // What is believed.
        ("Faith (Īmān)", ["Faith", "Belief"]),
        ("Islam", ["Islam", "Submission"]),
        ("Disbelief (Kufr)", ["Disbelief", "Kufr", "Infidelity"]),
        ("Day of Judgment", ["Day of Resurrection", "Judgement day", "Last Day"]),
        ("Laylat al-Qadr (Night of Decree)", ["Laylat al-Qadr", "Night of Decree"]),
        // Not "Throne of Allah": the index's list holds the queen's throne and Yūsuf's too.
        ("Throne", ["Throne of Allah", "Allah's Throne", "Throne"]),
        ("Paradise", ["Paradise", "Heaven"]),
        ("Ḥūr ʿĪn (Houris)", ["Hur in", "Houries"]),
        ("Keepers", ["Keepers", "Custodian"]),
        ("Destination", ["Destination", "Destiny"]),
        ("Allah Brings Their Scheming to Nought", ["Allah brings their scheming to nought", "brings disbelievers schemes to nought"]),
        ("Parables", ["Parables and Similitudes", "Parable", "Example"]),
        ("Religion", ["Religion", "Religious"]),

        // Worship and law.
        ("Prayer (Ṣalāh)", ["Prayer", "Salat", "Namaz"]),
        ("Prayer Times", ["Prayer Times", "times of day of"]),
        ("Zakāh and Charity", ["Charity", "Zakat"]),
        ("Ḥajj (Pilgrimage)", ["Hajj", "Pilgrimage", "Pilgrimage to Makkah"]),
        ("Ramaḍān", ["Ramadan", "during Ramadan"]),
        ("Supplication (Duʿāʾ)", ["Supplication", "Dua"]),
        ("Ribā (Usury)", ["Riba", "Usury", "Prohibition of Riba"]),
        ("Lawful (Ḥalāl)", ["Lawful", "Halal"]),
        ("Jizyah", ["Jizyah", "Tax"]),
        ("Veil (Ḥijāb)", ["Hijab", "Veil", "Partition"]),
        ("Jihād", ["Jihad", "Strive", "striving hard in Allah's cause"]),
        ("Wine and Intoxicants", ["Intoxicants", "Alcohol", "Wine"]),
        ("Pigs and Pork", ["Pork", "Pig", "Swine"]),
        ("Retribution (Qiṣāṣ)", ["Qisas"]),
        ("Recompense", ["Retribution", "Repayment"]),
        ("Reward", ["Reward", "Recompense"]),
        ("Covenants", ["Covenant", "Agreement"]),
        ("Theft", ["Theft", "Stealing"]),
        ("Girls Buried Alive", ["female children buried alive will ask for what crime she'd been killed",
                                "female offspring buried alive will ask for what crime she'd been slain"]),
        ("Fighting Only While It Lasts", ["killing only during hostilities in progress", "only during hostilities in progress"]),
        ("Killing and Murder", ["Killing", "Murder"]),
        ("Magic", ["Magic", "Sorcery", "Magician"]),
        ("Trade and Sale", ["Trade", "Sale", "Transaction"]),
        ("What Is Right (Maʿrūf)", ["Acceptable", "Exactitude"]),
        ("Slavery", ["Slavery", "Slave"]),

        // The heart and conduct.
        ("Taqwā (Consciousness of Allah)", ["Consciousness of Allah", "Piety", "Pious"]),
        ("Patience", ["Patience", "Patient", "Endurance"]),
        ("Humility", ["Humility", "Humble"]),
        ("Righteousness", ["Righteousness", "Righteous"]),
        ("Trustworthiness", ["Trustworthiness", "Trustworthy", "Trust"]),
        ("Heedlessness", ["Heedlessness", "Heedless"]),
        ("Contemplation and Reflection", ["Contemplation", "Reflection"]),
        ("Obedience", ["Obedience", "Obedient"]),
        ("Purification", ["Purification", "Purity"]),
        ("Greed", ["Greed", "Materialism"]),
        ("Mockery", ["Mockery", "Ridicule"]),
        ("Backbiting and Gossip", ["Backbiting", "Gossiping"]),
        ("Boasting and Pride", ["Boasting", "Pride"]),
        ("Immorality", ["Immorality", "Obscenity"]),
        ("Humiliation", ["Humiliation", "Abasement"]),
        ("Dissension", ["Dissension", "Hostility"]),
        ("Assumption", ["Assumption", "Conjecture"]),
        ("Anger", ["Anger", "Angry", "Rage"]),
        ("Joy", ["Joy", "Rejoice"]),
        ("Loss", ["Loss", "Loser"]),
        ("Advice", ["Advice", "Advisor"]),
        ("Hospitality", ["Hospitality", "Accommodation"]),
        ("Allies", ["Allies", "Alliances"]),
        ("Questions and Requests", ["Question", "Questionning", "Request"]),
        ("Interpretation", ["Interpretation", "Meaning"]),
        ("Clear Evidence", ["Evidence", "Clear"]),
        ("News", ["News", "Tidings"]),
        ("Warning", ["Warning", "Warner"]),

        // People and their lives.
        ("Fathers and Forefathers", ["Father", "Ancestors"]),
        ("Brotherhood", ["Brotherhood", "Brother"]),
        ("Relatives", ["Relatives", "Clan"]),
        ("Nations and Communities", ["Nation", "Community"]),
        ("Pairs and Spouses", ["Pair", "Spouse", "Wives"]),
        ("Sexuality", ["Sexuality", "Sex", "Sexes"]),
        ("Infertility", ["Infertility", "Barren"]),
        ("Nursing", ["Nursing", "Nurse"]),
        ("Youth", ["Youth", "Young"]),
        ("Wealth", ["Wealth", "Money"]),
        ("Poverty", ["Poverty", "Poor"]),
        ("Safety and Security", ["Safety", "Security"]),
        ("Powerlessness", ["Powerlessness", "Failure"]),
        ("Calamity", ["Calamity", "Disaster"]),
        ("Illness", ["Disease", "Sickness"]),
        ("Leprosy", ["Leprosy", "Leper"]),
        ("The Soul", ["Soul", "Self"]),
        ("The Human Body", ["Human Body", "Body Parts"]),
        ("Embryology and Reproduction", ["Embryology", "Reproduction"]),
        ("Poets", ["Poet"]),

        // The world.
        ("Earth and Land", ["Earth", "Land"]),
        ("East and West", ["East", "West"]),
        ("Motion of the Universe", ["Universe Motion", "motion of objects in the Universe"]),
        ("Sunrise", ["Sunrise", "Daybreak"]),
        ("Sunset", ["Sunset", "Dusk"]),
        ("Palaces", ["Palace", "Castle"]),
        ("Stairways", ["Stairway", "Ladder"]),
        ("Ships", ["Ship", "Boat"]),
        ("Golden Calf", ["Golden Calf", "Calf"]),
        ("Grain and Seeds", ["Grain", "Seed"]),
        ("Date Palms", ["Date Palm", "Palm"]),
        ("Grapes", ["Grape", "Grapevines"]),
    ]

    /// Entries whose name says one thing and whose ayahs are about another: the first library's "Retribution" is the
    /// law of qiṣāṣ, the index's is recompense; its "guardian" is an angel's title, its "Religious" a kind of imposter.
    private static let keyByID: [String: String] = [
        "retribution": fold("Qisas"), "qul-881": fold("Qisas"),
        "qul-355": "qul-355", "qul-751": "qul-751",
    ]

    /// Words a heading cannot open or close on its own: the index's sub-entries are read under the entry they stand in
    /// ("Adultery", then "punishment for"), so on an ayah's list two of them could be the same words about two things.
    private static let hangingWords: Set<String> = ["of", "for", "to", "by", "with", "and", "in", "on", "from", "during", "against"]

    private static let shownKeys: [String: (key: String, name: String)] = {
        var table: [String: (key: String, name: String)] = [:]
        for entry in sameTopic {
            let key = fold(entry.names[0])
            for name in entry.names { table[fold(name)] = (key, entry.name) }
        }
        return table
    }()

    /// The name without its marks, capitals, brackets and plural endings.
    static func fold(_ name: String) -> String {
        name.replacingOccurrences(of: "\\([^)]*\\)", with: "", options: .regularExpression)
            .foldingLatinDiacritics.lowercased()
            .replacingOccurrences(of: "[ʿʾ‘’'`]", with: "", options: .regularExpression)
            .split { !($0.isLetter || $0.isNumber) }
            .map { word -> Substring in
                guard word.count > 3, word.hasSuffix("s") else { return word }
                return word.dropLast()
            }
            .joined(separator: " ")
    }

    /// Whether the name only means something under the entry above it.
    static func hangs(_ name: String) -> Bool {
        let words = name.replacingOccurrences(of: "\\([^)]*\\)", with: "", options: .regularExpression).split(separator: " ")
        guard let first = words.first?.lowercased(), let last = words.last?.lowercased() else { return false }
        return hangingWords.contains(first) || hangingWords.contains(last)
    }

    /// What two entries of one topic share.
    static func key(of topic: ThemeTopic) -> String {
        if let own = keyByID[topic.id] { return own }
        let folded = fold(topic.name)
        if let shown = shownKeys[folded] { return shown.key }
        return folded.isEmpty || hangs(topic.name) ? topic.id : folded
    }

    /// The name the group is shown by: the table's, else the app's own library's, else the plainest of them (one
    /// without brackets, starting with a capital).
    static func name(for key: String, of group: [ThemeTopic]) -> String {
        if let shown = shownKeys[key], shown.key == key { return shown.name }
        guard let first = group.first else { return "" }
        if hangs(first.name), first.name.first?.isLowercase == true, !first.category.isEmpty { return "\(capitalized(first.category)): \(first.name)" }
        guard first.id.hasPrefix("qul-") else { return first.name }
        let plain = group.map(\.name).filter { !$0.contains("(") }
        return capitalized(plain.first { $0.first?.isUppercase == true } ?? plain.first ?? first.name)
    }

    /// A subtopic's name on the page of the entry it stands under, which has said the first half already.
    static func nameUnderItsEntry(_ topic: ThemeTopic) -> String {
        !topic.sourceName.isEmpty && hangs(topic.sourceName) ? topic.sourceName : topic.name
    }

    /// The index's sub-entries are in lower case ("lawful", "clouds").
    static func capitalized(_ name: String) -> String {
        guard let first = name.first, first.isLowercase else { return name }
        return first.uppercased() + name.dropFirst()
    }
}

// MARK: - Passage themes

final class AyahThemesStore: @unchecked Sendable {
    static let shared = AyahThemesStore()
    private init() {}

    struct Theme: Identifiable, Hashable {
        let surah: Int
        let start: Int
        let end: Int
        let title: String
        let keywords: [String]

        var id: String { "\(surah):\(start)-\(end)" }
        var rangeLabel: String { start == end ? "\(surah):\(start)" : "\(surah):\(start)-\(end)" }
        var ayahCount: Int { end - start + 1 }
    }

    private let lock = NSLock()
    private var table: [Int: [Theme]]?
    private var loadFailed = false

    static let isBundled: Bool = ThemesPack.url("AyahThemes") != nil

    /// The passage an ayah sits in, or nil (two small gaps in the corpus).
    func theme(surah: Int, ayah: Int) -> Theme? {
        themes(surah: surah).first { $0.start <= ayah && ayah <= $0.end }
    }

    /// The surah's passages in order.
    func themes(surah: Int) -> [Theme] {
        loadedTable()?[surah] ?? []
    }

    /// Passages whose sentence carries the query, in mushaf order.
    func search(_ query: String, limit: Int = 10) -> [Theme] {
        let folded = Settings.shared.cleanSearch(query, whitespace: true)
        guard folded.count >= 3, let table = loadedTable() else { return [] }
        // Per body pass while the Quran search has a query (Phase 10.8): the 1,049 titles fold once
        // per load, and the last answer is kept.
        lock.lock()
        if let memo = searchMemo, memo.folded == folded, memo.limit == limit { lock.unlock(); return memo.hits }
        if foldedTitles == nil {
            var folds: [Int: [String]] = [:]
            for (surah, themes) in table { folds[surah] = themes.map { Settings.shared.cleanSearch($0.title) } }
            foldedTitles = folds
        }
        let folds = foldedTitles ?? [:]
        lock.unlock()
        let spellings = LatinSpelling.alternatives(of: folded)
        var hits: [Theme] = []
        search: for surah in table.keys.sorted() {
            let themes = table[surah] ?? []
            let titles = folds[surah] ?? []
            for (index, theme) in themes.enumerated() where titles.indices.contains(index) && titles[index].containsAny(of: spellings) {
                hits.append(theme)
                if hits.count >= limit { break search }
            }
        }
        lock.lock(); searchMemo = (folded, limit, hits); lock.unlock()
        return hits
    }

    /// The surah's passages as an outline, in the markdown the About this Surah sheet renders.
    /// `localized`: the headings and the credit in the interface's language, for the copy the sheet
    /// DRAWS; false keeps them English, for the copy the on-device model reads.
    /// Memoized per surah and language (Phase 10.8): the sheet read it several times per body pass.
    func outlineMarkdown(surah: Int, localized: Bool) -> String? {
        let key = OutlineKey(surah: surah, localized: localized)
        lock.lock()
        if let cached = outlineCache[key] { lock.unlock(); return cached }
        lock.unlock()
        let rows = themes(surah: surah)
        let built: String?
        if rows.isEmpty {
            built = nil
        } else {
            var lines: [String] = []
            for theme in rows {
                let range: String
                if localized {
                    range = theme.start == theme.end ? String(localized: "Ayah \(theme.start)") : String(localized: "Ayahs \(theme.start)-\(theme.end)")
                } else {
                    range = theme.start == theme.end ? "Ayah \(theme.start)" : "Ayahs \(theme.start)-\(theme.end)"
                }
                lines.append("**\(range)**: \(theme.title)")
            }
            lines.append("")
            lines.append(localized
                         ? "_\(String(localized: "Passage themes from the Quranic Universal Library."))_"
                         : "_Passage themes from the Quranic Universal Library._")
            built = lines.joined(separator: "\n\n")
        }
        lock.lock(); outlineCache[key] = .some(built); lock.unlock()
        return built
    }

    private struct OutlineKey: Hashable {
        let surah: Int
        let localized: Bool
    }

    private var foldedTitles: [Int: [String]]?
    private var searchMemo: (folded: String, limit: Int, hits: [Theme])?
    private var outlineCache: [OutlineKey: String?] = [:]

    func unload() {
        lock.lock(); defer { lock.unlock() }
        table = nil
        foldedTitles = nil
        searchMemo = nil
        outlineCache = [:]
        loadFailed = false
    }

    private func loadedTable() -> [Int: [Theme]]? {
        lock.lock()
        if let table { lock.unlock(); return table }
        if loadFailed { lock.unlock(); return nil }
        lock.unlock()

        guard let parsed = Self.load() else {
            lock.lock(); loadFailed = true; lock.unlock()
            return nil
        }
        lock.lock(); defer { lock.unlock() }
        if let table { return table }
        table = parsed
        return parsed
    }

    private static func load() -> [Int: [Theme]]? {
        guard let root = ThemesPack.json("AyahThemes") as? [String: Any],
              let rows = root["themes"] as? [String: [[Any]]] else { return nil }
        var out: [Int: [Theme]] = [:]
        for (key, entries) in rows {
            guard let surah = Int(key) else { continue }
            let themes = entries.compactMap { entry -> Theme? in
                guard entry.count >= 3, let start = entry[0] as? Int, let end = entry[1] as? Int,
                      let title = entry[2] as? String, !title.isEmpty else { return nil }
                let keywords = (entry.count > 3 ? entry[3] as? String : nil)?
                    .split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) } ?? []
                return Theme(surah: surah, start: start, end: end, title: title, keywords: keywords)
            }
            if !themes.isEmpty { out[surah] = themes.sorted { ($0.start, $0.end) < ($1.start, $1.end) } }
        }
        return out.isEmpty ? nil : out
    }
}

// MARK: - Hizb, ruku, manzil

/// The mushaf's other divisions. Boundaries are (surah, ayah) pairs, which order exactly like the
/// mushaf, so a lookup is a binary search over them - no global ayah table needed.
enum QuranMetadata {
    struct Boundary: Comparable {
        let surah: Int
        let ayah: Int
        static func < (lhs: Boundary, rhs: Boundary) -> Bool {
            lhs.surah != rhs.surah ? lhs.surah < rhs.surah : lhs.ayah < rhs.ayah
        }
    }

    enum Division: String, CaseIterable {
        case hizb, ruku, manzil

        var title: String {
            switch self {
            case .hizb: return String(localized: "Hizb")
            case .ruku: return String(localized: "Ruku")
            case .manzil: return String(localized: "Manzil")
            }
        }
    }

    private struct Table {
        let boundaries: [Division: [Boundary]]
    }

    private static let table: Table? = load()

    static var isBundled: Bool { table != nil }

    /// The 1-based number of the division holding the ayah.
    static func number(of division: Division, surah: Int, ayah: Int) -> Int? {
        guard let boundaries = table?.boundaries[division], !boundaries.isEmpty else { return nil }
        let target = Boundary(surah: surah, ayah: ayah)
        // The last boundary at or before the ayah.
        var low = 0, high = boundaries.count - 1, found = -1
        while low <= high {
            let mid = (low + high) / 2
            if boundaries[mid] <= target { found = mid; low = mid + 1 } else { high = mid - 1 }
        }
        return found >= 0 ? found + 1 : nil
    }

    static func count(of division: Division) -> Int {
        table?.boundaries[division]?.count ?? 0
    }

    /// The first ayah of a division, and the first ayah of the next one (nil past the last).
    static func range(of division: Division, number: Int) -> (start: Boundary, next: Boundary?)? {
        guard let boundaries = table?.boundaries[division], (1...boundaries.count).contains(number) else { return nil }
        let next = number < boundaries.count ? boundaries[number] : nil
        return (boundaries[number - 1], next)
    }

    /// "Juz 1 · Hizb 1 · Ruku 1 · Manzil 1 · Page 1" for one ayah, from what is known about it.
    static func caption(for ayah: Ayah, surah: Int) -> String {
        captionParts(for: ayah, surah: surah).joined(separator: " · ")
    }

    /// `caption`'s pieces, one division each: "Juz 1", "Hizb 1", "Ruku 1", "Manzil 1", "Page 1".
    static func captionParts(for ayah: Ayah, surah: Int) -> [String] {
        var parts: [String] = []
        if let juz = ayah.juz { parts.append(String(localized: "Juz \(juz)")) }
        if let hizb = number(of: .hizb, surah: surah, ayah: ayah.id) { parts.append(String(localized: "Hizb \(hizb)")) }
        if let ruku = number(of: .ruku, surah: surah, ayah: ayah.id) { parts.append(String(localized: "Ruku \(ruku)")) }
        if let manzil = number(of: .manzil, surah: surah, ayah: ayah.id) { parts.append(String(localized: "Manzil \(manzil)")) }
        if let page = ayah.page { parts.append(String(localized: "Page \(page)")) }
        return parts
    }

    private static func load() -> Table? {
        guard let url = Bundle.main.url(forResource: "QuranMetadata", withExtension: "json", subdirectory: "Data/Quran")
                ?? Bundle.main.url(forResource: "QuranMetadata", withExtension: "json", subdirectory: "Quran")
                ?? Bundle.main.url(forResource: "QuranMetadata", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        var boundaries: [Division: [Boundary]] = [:]
        for division in Division.allCases {
            guard let keys = root[division.rawValue] as? [String] else { return nil }
            let parsed = keys.compactMap { key -> Boundary? in
                let parts = key.split(separator: ":").compactMap { Int($0) }
                guard parts.count == 2 else { return nil }
                return Boundary(surah: parts[0], ayah: parts[1])
            }
            guard parsed.count == keys.count, parsed == parsed.sorted() else { return nil }
            boundaries[division] = parsed
        }
        return Table(boundaries: boundaries)
    }
}

// MARK: - What an ayah is about: passage, topics, place in the mushaf

/// The insight rows under an ayah in its actions sheet: the passage it belongs to, where it sits in
/// the mushaf's divisions, and the topics that annotate it (each a push to the topic's ayahs).
struct AyahInsightsCard: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var themeHighlights = ThemeHighlights.shared
    let surah: Surah
    let ayah: Ayah
    /// Heads the card with what it is (the ayah actions sheet, where it sits under the reciter and the
    /// sheet's switches with nothing saying what it holds; Abu, 2026-10-31: "underneath choose reciter
    /// and other toggles explain what the theme is"). Word Study's Themes tab names it already.
    var explains: Bool = false

    /// The topics naming the ayah in either library, the app's own first, each once.
    private var topics: [ThemeTopic] { TopicLibrary.shared.topics(forSurah: surah.id, ayah: ayah.id) }

    private var passage: AyahThemesStore.Theme? {
        AyahThemesStore.shared.theme(surah: surah.id, ayah: ayah.id)
    }

    var body: some View {
        let passage = passage
        let topics = topics
        let places = QuranMetadata.captionParts(for: ayah, surah: surah.id)
        let wash = themeHighlights.washSource(surah: surah.id, ayah: ayah.id)

        if passage != nil || !topics.isEmpty || !places.isEmpty || wash != nil {
            sections(passage: passage, topics: topics, places: places, wash: wash)
        }
    }

    /// ONE layout for the ayah sheet and Word Study's Themes tab, which had a form each (Abu, 2026-12-13:
    /// "Themes looks ugly for double tap word and hold down ayah"). THEMES is a card: the passage (what it
    /// is about, then where it runs), the ayah's place in the divisions as small capsules, and the colour
    /// Highlight Themes gives it. TOPICS follow (`AyahTopicsList`). The ayah sheet says what the two hold
    /// at the foot (Abu, 2026-10-31: "explain what the theme is"); Word Study's tab says it itself.
    @ViewBuilder
    private func sections(passage: AyahThemesStore.Theme?, topics: [ThemeTopic], places: [String],
                          wash: (color: ThemeWashColor, source: ThemeHighlights.WashSource)?) -> some View {
        // The surah's passages as Highlight Themes paints them, for the ribbon the ayah is pinned on.
        let ribbon = SurahThemeAtlas.passages(surah: surah.id, ayahCount: surah.numberOfAyahs)
        let hasCard = passage != nil || !places.isEmpty || wash != nil || ribbon.count > 1
        VStack(alignment: .leading, spacing: 0) {
            if hasCard {
                VStack(alignment: .leading, spacing: AyahActionsSheet.sectionHeaderSpacing) {
                    AyahSheetSectionHeader(title: String(localized: "THEMES"))
                    VStack(alignment: .leading, spacing: 12) {
                        if let passage {
                            passageBlock(passage)
                        }
                        if ribbon.count > 1 {
                            placeInSurah(ribbon)
                        }
                        if !places.isEmpty {
                            placeCapsules(places)
                        }
                        if let wash {
                            if passage != nil || !places.isEmpty {
                                Divider()
                            }
                            washRow(wash.color, source: wash.source)
                        }
                    }
                    .ayahSheetCard()
                }
            }

            if !topics.isEmpty {
                VStack(alignment: .leading, spacing: AyahActionsSheet.sectionHeaderSpacing) {
                    AyahSheetSectionHeader(title: String(localized: "TOPICS"))
                    topicsInSurah(topics)
                    AyahTopicsList(topics: topics)
                }
                .padding(.top, hasCard ? AyahActionsSheet.actionGroupSpacing : 0)
            }

            if explains {
                Text(topics.isEmpty
                     ? String(localized: "What this ayah is about: the passage of the surah it belongs to, and where it falls in the Quran's divisions.")
                     : String(localized: "What this ayah is about: the passage of the surah it belongs to, and the topics it is indexed under. Tap a topic to see every ayah on it."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
                    .padding(.top, 10)
            }
        }
    }

    /// The passage's range over its title: "PASSAGE 1:1-7 · 7 ayahs", then what it is about.
    private func passageBlock(_ passage: AyahThemesStore.Theme) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text("PASSAGE")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(passage.rangeLabel.localizedDigits)
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .foregroundColor(settings.accentColor.color)
                if passage.ayahCount > 1 {
                    Text("· \(passage.ayahCount) ayahs")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Text(passage.title)
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Where the ayah is in its surah (Abu, 2026-12-24: "maybe hold down ayah showing like where it is"):
    /// the surah's passages as one ribbon with a pin on this ayah, the passage holding it in full color and
    /// named underneath. The ribbon is Highlight Themes' outline, which cuts a surah finer than the passage
    /// named above it, so the block has its own name here.
    private func placeInSurah(_ segments: [SurahThemeSegment]) -> some View {
        let holder = SurahThemeRibbon.segment(holding: ayah.id, in: segments)
        // The ribbon's own ends say how long the surah is, so the line over it names the ayah alone.
        let place = String(localized: "Ayah \(ayah.id)").localizedDigits
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text("WHERE IT FALLS")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(place)
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .foregroundColor(settings.accentColor.color)
            }
            SurahThemeRibbon(segments: segments, ayahCount: surah.numberOfAyahs, height: 14, marked: ayah.id)
            if let holder {
                let color = SurahSectionsStore.shared.color(for: holder.section)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Circle()
                        .fill(color.color)
                        .frame(width: 8, height: 8)
                    Text("\(holder.rangeLabel.localizedDigits): \(holder.title.shownMarks)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(holder.map { "\(place). \($0.rangeLabel.localizedDigits): \($0.title)" } ?? place)
    }

    /// Where else in the surah the ayah's topics come up (Abu, 2026-12-29: "For themes for long hold ayah add a similar
    /// theme chart or diagram"): the surah's info sheet's picture of its topics, with this ayah's own topics and a line
    /// down through them at the ayah. Not drawn when no topic names another ayah of the surah.
    @ViewBuilder
    private func topicsInSurah(_ topics: [ThemeTopic]) -> some View {
        let rows = SurahThemeAtlas.rows(of: topics, surah: surah.id, ayahCount: surah.numberOfAyahs)
        if rows.contains(where: { $0.ayahs.count > 1 }) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text("WHERE THEY COME UP")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(verbatim: String(localized: "Ayah \(ayah.id)").localizedDigits)
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundColor(settings.accentColor.color)
                }
                DataTickRowChart(
                    rows: rows.prefix(SurahThemesPictures.topicRows).map {
                        .init(id: $0.id, label: AyahTopicsList.displayName($0.topic.name), places: $0.ayahs,
                              spoken: SurahThemesPictures.spoken($0.ayahs))
                    },
                    slots: 1...max(surah.numberOfAyahs, 1),
                    ends: (first: String(localized: "Ayah \(1)"), last: String(localized: "Ayah \(surah.numberOfAyahs)")),
                    tint: settings.accentColor.color, marked: ayah.id
                )
            }
            .ayahSheetCard()
        }
    }

    /// Juz, hizb, ruku, manzil and page as a capsule each, in place of one sentence of five numbers
    /// behind a map symbol.
    private func placeCapsules(_ places: [String]) -> some View {
        FlowLayoutView(spacing: 6) {
            ForEach(places, id: \.self) { place in
                Text(place)
                    .font(.caption.weight(.medium).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.primary.opacity(0.07)))
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// The colour Highlight Themes washes this ayah in, said in words: what the colour stands for
    /// (the legend's meaning and its line), and which lit theme or passage put it there.
    private func washRow(_ color: ThemeWashColor, source: ThemeHighlights.WashSource) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Circle()
                .fill(color.color)
                .frame(width: 10, height: 10)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text("Highlighted in \(color.name): \(color.meaning)")
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(color.legendDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(washSourceLine(source))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func washSourceLine(_ source: ThemeHighlights.WashSource) -> String {
        switch source {
        case .theme(let theme):
            return String(localized: "Lit by the theme \u{201C}\(theme.name)\u{201D} in Highlight Themes.")
        case .passage(let section):
            let title = AppLanguage.isArabicScript && !section.titleArabic.isEmpty ? section.titleArabic : section.title
            return String(localized: "Lit by its passage in Highlight Themes: \(title) (\(section.rangeLabel)).")
        }
    }
}

/// Topic chips that wrap onto as many lines as they need, each pushing the topic's ayahs.
struct TopicChipFlow: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    let topics: [ThemeTopic]

    var body: some View {
        FlowLayoutView(spacing: 6) {
            ForEach(topics) { topic in
                NavigationLink {
                    LazyDestination {
                        ThemeTopicDetailView(topic: topic, onOpenAyah: nil)
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(topic.name)
                            .font(.caption.weight(.medium))
                            .lineLimit(1)
                        Text("\(topic.ayahs.count)")
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(settings.accentColor.color.opacity(0.12)))
                    .foregroundColor(settings.accentColor.color)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// An ayah's topics, each a door to every ayah on it: two equal glass pills a row, the hold sheet's
/// action look, each with how many ayahs carry it (Abu, 2026-12-13: "Themes looks ugly"; shown rows
/// and pills side by side, Abu picked the pills). Half the 323 names run past what half a row holds,
/// so a long name takes a second line at full size instead of shrinking on its own beside a short
/// one, and the pills of a row stand as tall as each other.
struct AyahTopicsList: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    let topics: [ThemeTopic]

    /// A topic named in lower case ("false claim that they are female") starts with a capital, as
    /// its neighbours do.
    static func displayName(_ name: String) -> String {
        guard let first = name.first, first.isLowercase else { return name }
        return first.uppercased() + name.dropFirst()
    }

    var body: some View {
        let accent = settings.accentColor.accent1
        let corner = AyahActionsSheet.pillHeight / 2
        SummaryTileGrid(columns: 2, spacing: AyahActionsSheet.actionTileSpacing) {
            ForEach(topics) { topic in
                NavigationLink {
                    LazyDestination {
                        ThemeTopicDetailView(topic: topic, onOpenAyah: nil)
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(Self.displayName(topic.name))
                            .font(.subheadline.weight(.semibold))
                            .multilineTextAlignment(.center)
                            .lineLimit(3)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(verbatim: topic.ayahs.count.formatted())
                            .font(.caption2.weight(.bold).monospacedDigit())
                            .foregroundColor(.white)
                            .padding(.horizontal, 6)
                            .frame(minWidth: 18, minHeight: 18)
                            .background(Capsule().fill(accent))
                    }
                    .foregroundStyle(accent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, minHeight: AyahActionsSheet.pillHeight, maxHeight: .infinity)
                    .contentShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
                }
                .buttonStyle(.plain)
                .ayahSheetPillGlass()
                .accessibilityLabel(Text(verbatim: Self.displayName(topic.name)))
                .accessibilityValue(Text("\(topic.ayahs.count) ayahs"))
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.large)
    }
}

/// A wrapping row of chips. iOS 16 has `Layout`; below it the chips fall back to a plain column.
struct FlowLayoutView<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
        if #available(iOS 16.0, *) {
            FlowLayout(spacing: spacing) { content() }
        } else {
            VStack(alignment: .leading, spacing: spacing) { content() }
        }
    }
}

@available(iOS 16.0, *)
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    /// An item wider than the whole line (a long one at a large text size) wraps inside the line instead of
    /// running past its end.
    private func fitted(_ subview: LayoutSubview, width: CGFloat) -> CGSize {
        let size = subview.sizeThatFits(.unspecified)
        return size.width > width ? subview.sizeThatFits(ProposedViewSize(width: width, height: nil)) : size
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for subview in subviews {
            let size = fitted(subview, width: width)
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            maxX = max(maxX, x - spacing)
        }
        return CGSize(width: width == .infinity ? maxX : width, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for subview in subviews {
            let size = fitted(subview, width: bounds.width)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
#endif
