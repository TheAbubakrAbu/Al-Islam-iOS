#if os(iOS)
import Foundation
import SwiftUI
import Compression

/// Tajweed / khilaf coloring for the 19 non-Hafs riwayat. Two generations:
///  * v2 (the 7 non-beta KFGQPC riwayat): rules and EXACT letter extents are
///    derived from the original texts' own marks at build time - the imalah
///    dot (U+065C), taqlil ring (U+06EA), silah waw (U+06E5), the idgham
///    bare-letter + shadda orthography, Warsh's naql/badal/raa/lam patterns -
///    cross-checked against the Islamweb prints (Scripts note in repo).
///    Khilaf word flags still come from the print extraction; their letter
///    extents are refined by diffing the word against its aligned Hafs token.
///  * v1 (the 12 beta riwayat): word flags + ink extents extracted from the
///    Islamweb printed mushaf PDFs, letters resolved at paint time.
/// Each riwayah pack carries:
///  * word-level rule colors (`rules`): what differs from Hafs, idgham,
///    imalah/taqlil, sakt, ... The MEANING of a color is per edition and
///    ships in `legend`, transcribed from that mushaf's own printed legend box.
///  * the riwayah's own ayah -> page table (`pages`): the true pagination of
///    ITS 604-page print. The Madinah page numbers on the Hafs rows do not
///    hold for other riwayat (merged ayahs, different orthography), which is
///    why page mode used to break on them.
///
/// Same storage/loading pattern as `BetaQiraatStore`: one raw-deflate JSON
/// per riwayah, lazily loaded, thread-safe by lock (rendering reads on main,
/// pagination reads from a detached build).
final class QiraahTajweedStore: @unchecked Sendable {
    static let shared = QiraahTajweedStore()
    private init() {}

    struct LegendEntry: Identifiable {
        let letter: Character
        /// Stable rule key ("idgham", "silah_meem", ...) - the same rule keeps the same key
        /// across riwayat, so descriptions and show/hide preferences follow the MEANING.
        let key: String
        let arabic: String
        let english: String
        var id: String { key }
        var color: Color { Color(uiColor) }
        /// The reader's own color for this rule when they picked one, else the print's.
        var uiColor: UIColor { QiraahTajweedStore.uiColor(forRule: key, letter: letter) }
        /// The print's own color, before any custom pick.
        var defaultColor: Color { Color(QiraahTajweedStore.uiColor(for: letter)) }
        /// Where this rule's custom color is stored (`TajweedColorOverrides`).
        var colorKey: String { TajweedColorOverrides.key(forRiwayahRule: key) }
        var shortDescription: String { QiraahTajweedStore.shortDescriptions[key] ?? "" }
        var longDescription: String { QiraahTajweedStore.longDescriptions[key] ?? "" }
    }

    /// One line for the legend card.
    static let shortDescriptions: [String: String] = [
        "khilaf_word": String(localized: "Word read differently from Ḥafṣ."),
        "khilaf_harf": String(localized: "Letter read differently from Ḥafṣ."),
        "idgham": String(localized: "Letter merges into the next."),
        "imalah": String(localized: "Vowel inclined toward 'eh'."),
        "imalah_taqlil": String(localized: "Vowel inclined toward 'eh' (full or slight)."),
        "taqlil": String(localized: "Vowel slightly inclined toward 'eh'."),
        "silah_meem": String(localized: "Plural mīm linked with a small wāw."),
        "ha_dhamir": String(localized: "Pronoun hāʾ vowelled differently from Ḥafṣ."),
        "sakt": String(localized: "Brief breathless pause."),
        "ishmam_sad": String(localized: "Ṣād blended toward a zāy sound."),
        "ghunnah_kha_ghayn": String(localized: "Nasal kept even before khāʾ/ghayn."),
        "madd_badal": String(localized: "Hamzah followed by a lengthened vowel."),
        "madd_leen": String(localized: "Soft wāw/yāʾ stretched before a hamzah in its word."),
        "raa_muraqqaqah": String(localized: "Rāʾ pronounced light here."),
        "lam_mughallazah": String(localized: "Lām pronounced heavy here."),
        "tashdid_ta": String(localized: "Tāʾ doubled onto the word before."),
        "ibtida_wasl": String(localized: "If you begin here, the hamzah becomes a madd letter."),
    ]

    /// The longer note under the card.
    static let longDescriptions: [String: String] = [
        "khilaf_word": String(localized: "This whole word is recited differently from the Ḥafṣ an ʿĀṣim reading: a different word form, added or dropped letters, or different vowels. The coloring follows this riwayah's printed muṣḥaf exactly."),
        "khilaf_harf": String(localized: "A letter in this word differs from the Ḥafṣ an ʿĀṣim reading: its dots, its hamzah, or its vowel. The coloring follows this riwayah's printed muṣḥaf exactly."),
        "idgham": String(localized: "The colored letter is merged (assimilated) into the letter after it instead of being pronounced separately, including the major idghām this riwayah is known for, where even vowelled letters merge."),
        "imalah": String(localized: "The colored vowel is 'inclined': the alif drifts from 'aa' toward 'eh', the way this reader recites it. Listen for a sound between fatḥah and kasrah."),
        "imalah_taqlil": String(localized: "The colored vowel is 'inclined' from 'aa' toward 'eh', fully (imālah kubrā) or slightly (taqlīl), as this reader recites it in these words."),
        "taqlil": String(localized: "The colored vowel is slightly inclined from 'aa' toward 'eh' (between the plain fatḥah and full imālah), the hallmark of this reading in these words."),
        "silah_meem": String(localized: "The plural mīm (كُم / هُم / تُم) is given a ḍammah and linked to the next word with a small wāw sound: mīm becomes 'muu' before the following word."),
        "ha_dhamir": String(localized: "The pronoun hāʾ in this word carries different vowelling than Ḥafṣ, typically linked with a long vowel (ṣilah) where Ḥafṣ reads it short, or vice versa."),
        "sakt": String(localized: "The reader pauses here for a brief moment WITHOUT taking a breath, then continues, a signature of this transmission in these specific places."),
        "ishmam_sad": String(localized: "The colored ṣād is pronounced with a blend of zāy in it (like the ṣ in 'aṣ-ṣirāṭ' shading toward z), a distinctive feature of this reading."),
        "ghunnah_kha_ghayn": String(localized: "The nūn/tanwīn keeps its nasal sound (ghunnah) even before خ and غ, where other readings drop it, a hallmark of Abū Jaʿfar's reading."),
        "madd_badal": String(localized: "A hamzah followed by a long vowel (like آمَنُوا) is stretched longer than usual in this reading: Warsh lengthens these to two, four, or six counts."),
        "madd_leen": String(localized: "The soft wāw or yāʾ (after a fatḥah) before a hamzah in the same word, as in شَيۡء, is stretched: Warsh holds it for four or six counts, reading on or stopping."),
        "raa_muraqqaqah": String(localized: "This rāʾ is pronounced LIGHT (muraqqaqah) where Ḥafṣ says it heavy, one of Warsh's well-known rāʾ rules after a kasrah or yāʾ."),
        "lam_mughallazah": String(localized: "This lām is pronounced HEAVY (mughallaẓah): Warsh thickens the lām after ṣād, ṭāʾ, or ẓāʾ, similar to the lām of Allāh."),
        "tashdid_ta": String(localized: "The tāʾ that begins this word is doubled and joined to the word before it (وَلَا تَّيَمَّمُوا, أَن تَّبَدَّلَ), al-Bazzī's best-known rule. It only happens when the two words are joined, so the particle before is colored with it; when stopping there, the tāʾ is read single."),
        "ibtida_wasl": String(localized: "Joined to the word before, this waṣl hamzah is silent. But if you BEGIN reciting at this word, it takes a vowel and the silent hamzah after it becomes a long vowel: ٱئۡتِنَا is begun إِيتِنَا, and ٱؤۡتُمِنَ is begun أُوتُمِنَ. The dot's position on the alif is the vowel (below for kasrah, halfway up for ḍammah), and this muṣḥaf colors it in the sixteen places where beginning changes the word this way."),
    ]

    // MARK: - The one order of the rules

    /// The order every list of these rules follows (Abu, 2026-11-01: "in tajweed legend taqlil should
    /// come after imaalah", then "fix them to be best order that makes sense"; the riwayat page explains
    /// the differences "using the tajweed legend and the sorting of them"). Grouped by what the reader
    /// hears, the most common group first: what differs from Hafs (every print's first color); the
    /// tilted vowel, with the slight tilt right after the full one; the lengthenings (Warsh's two
    /// madds); the joins, where a pronoun takes a long vowel (the plural mim, the pronoun ha); the
    /// letters sounded differently (merged, doubled, hummed, blended); the thin ra and the thick lam;
    /// and last the pauses and the beginnings. A pack's printed legend box is re-sorted to it as it
    /// loads, so one rule sits in the same slot in every riwayah's legend and in the All Riwayat
    /// comparison; a key not listed here keeps the print's place, after the listed ones.
    static let ruleOrder: [String] = [
        "khilaf_word", "khilaf_harf",
        "imalah", "imalah_taqlil", "taqlil",
        "madd_badal", "madd_leen",
        "silah_meem", "ha_dhamir",
        "idgham", "tashdid_ta", "ghunnah_kha_ghayn", "ishmam_sad",
        "raa_muraqqaqah", "lam_mughallazah",
        "sakt", "ibtida_wasl",
    ]

    /// Where `key` sits in `ruleOrder`; a key it does not list sorts after every listed one.
    static func ruleRank(_ key: String) -> Int {
        ruleOrder.firstIndex(of: key) ?? ruleOrder.count
    }

    /// `items` in `ruleOrder`, stable: items of one rank keep the order they came in.
    static func sortedByRule<T>(_ items: [T], key: (T) -> String) -> [T] {
        items.enumerated()
            .sorted { a, b in
                let rankA = ruleRank(key(a.element)), rankB = ruleRank(key(b.element))
                return rankA == rankB ? a.offset < b.offset : rankA < rankB
            }
            .map(\.element)
    }

    /// Rule keys that are ONE rule under two printed captions: sixteen prints call the magenta "the
    /// letter differing from Hafs" and three (ad-Duri, Khalaf, Khallad) "the word differing from Hafs".
    /// A list of the rules ACROSS riwayat folds the second into the first; a riwayah's own legend keeps
    /// its print's wording.
    static let ruleAliases: [String: String] = ["khilaf_word": "khilaf_harf"]

    /// The names of a folded rule, so a cross-riwayah list is not titled after whichever print came first.
    static let ruleTitleOverrides: [String: (english: String, arabic: String)] = [
        "khilaf_harf": ("Differing from Ḥafṣ", "المُخَالِفُ لِحَفصٍ"),
    ]

    /// One print's use of a rule: its own legend entry (caption and color) and the words it colors.
    struct RuleUse: Identifiable {
        let tag: String
        let entry: LegendEntry
        let count: Int
        var id: String { tag }
    }

    /// A rule across every print that marks it, for the lists that compare the prints (the Legend's
    /// By Rule index, the riwayat page's color-code guide).
    struct RuleAcrossRiwayat: Identifiable {
        let key: String
        /// The plain English caption (`ruleTitleOverrides`, else the first print's), untranslated.
        let english: String
        let arabic: String
        /// The prints that mark it, in `Settings.Riwayah.allOptions` order.
        let uses: [RuleUse]
        var id: String { key }
    }

    /// Every rule the packs of `tags` mark, in `ruleOrder`, folded by `ruleAliases`. Loads every pack
    /// named, so call it off the main thread.
    func rulesAcrossRiwayat(tags: [String]) -> [RuleAcrossRiwayat] {
        var byKey: [String: (english: String, arabic: String, uses: [RuleUse])] = [:]
        let order = Settings.Riwayah.allOptions.map(\.tag)
        for tag in order where tags.contains(tag) {
            let counts = ruleWordCounts(for: tag)
            for entry in legend(for: tag) {
                let key = Self.ruleAliases[entry.key] ?? entry.key
                var collected = byKey[key] ?? (entry.english, entry.arabic, [])
                collected.uses.append(RuleUse(tag: tag, entry: entry, count: counts[entry.key] ?? 0))
                byKey[key] = collected
            }
        }
        let rules = byKey.map { key, collected in
            let override = Self.ruleTitleOverrides[key]
            return RuleAcrossRiwayat(key: key, english: override?.english ?? collected.english,
                                     arabic: override?.arabic ?? collected.arabic, uses: collected.uses)
        }
        return Self.sortedByRule(rules.sorted { $0.english < $1.english }, key: \.key)
    }

    struct WordRule {
        let letter: Character
        /// INCLUSIVE base-letter index range the rule colors within the word
        /// (reading order). -1 = the whole word is colored.
        /// v2 packs (the 8 KFGQPC riwayat) carry exact letters derived from the
        /// text's own marks (imalah dots, silah waws, idgham shaddas, ...);
        /// v1 packs (beta riwayat) carry print-ink extents, resolved at paint time.
        let baseLo: Int
        let baseHi: Int
        var hasExtent: Bool { baseLo >= 0 }
    }

    struct Pack {
        /// surah -> ayah (riwayah's own numbering, = `Ayah.id`) -> word index
        /// over space/NBSP-split tokens -> rules (a word can carry several:
        /// e.g. a khilaf wash plus an exact imalah letter).
        let rules: [Int: [Int: [Int: [WordRule]]]]
        /// surah -> ayah -> page (1...604) in this riwayah's own print.
        let pages: [Int: [Int: Int]]
        let legend: [LegendEntry]
        /// Ayahs whose number medallion is printed with a magenta ring - the
        /// ayah NUMBERING there differs from Hafs (merge/split points).
        let khilafMarkers: [Int: Set<Int>]
        /// v2 = text-derived exact-letter extents: paint them directly, no
        /// resolver guessing. v1 (beta packs) keeps the resolver-first behavior.
        let exactLetters: Bool
    }

    private let lock = NSLock()
    private var loaded: [String: Pack] = [:]
    private var missing: Set<String> = []

    /// Finished paints (and the "nothing painted" answer) by every input that changes them (Phase 10.5).
    /// Without it a non-Hafs reader with tajweed on re-ran the whole paint (token spans, per-rule
    /// extents, a dynamic `UIColor` per run, the `AttributedString` bridge) for every visible row on
    /// every body pass; the Hafs store caches exactly this. The custom-colour signature and the hidden
    /// rules ride in the key, so a recolour or a legend toggle misses it the way a text change does.
    private final class PaintBox {
        let value: AttributedString?
        init(_ value: AttributedString?) { self.value = value }
    }
    private let paintCache: NSCache<NSString, PaintBox> = {
        let cache = NSCache<NSString, PaintBox>()
        cache.countLimit = 1500
        return cache
    }()

    /// Drops the painted strings (a memory warning); the rule packs stay.
    func purgePaintCache() {
        paintCache.removeAllObjects()
    }

    private static func textDigest(_ string: String) -> UInt64 {
        var hash: UInt64 = 1469598103934665603
        for byte in string.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1099511628211
        }
        return hash
    }

    /// File base name for a riwayah tag; nil when the tag has no tajweed pack.
    static func fileName(for tag: String) -> String? {
        switch Settings.Riwayah.canonicalTag(tag) {
        case Settings.Riwayah.warsh: return "TajweedWarsh"
        case Settings.Riwayah.qaloon: return "TajweedQaloon"
        case Settings.Riwayah.duri: return "TajweedDuri"
        case Settings.Riwayah.susi: return "TajweedSusi"
        case Settings.Riwayah.buzzi: return "TajweedBazzi"
        case Settings.Riwayah.qunbul: return "TajweedQunbul"
        case Settings.Riwayah.shubah: return "TajweedShubah"
        case Settings.Riwayah.hisham: return "TajweedHisham"
        case Settings.Riwayah.ibnDhakwan: return "TajweedIbnDhakwan"
        case Settings.Riwayah.khalaf: return "TajweedKhalaf"
        case Settings.Riwayah.khallad: return "TajweedKhallad"
        case Settings.Riwayah.abuHarith: return "TajweedAbuHarith"
        case Settings.Riwayah.duriKisai: return "TajweedDuriKisai"
        case Settings.Riwayah.ibnWardan: return "TajweedIbnWardan"
        case Settings.Riwayah.ibnJammaz: return "TajweedIbnJammaz"
        case Settings.Riwayah.ruways: return "TajweedRuways"
        case Settings.Riwayah.rawh: return "TajweedRawh"
        case Settings.Riwayah.ishaq: return "TajweedIshaq"
        case Settings.Riwayah.idris: return "TajweedIdris"
        default: return nil
        }
    }

    func isAvailable(tag: String) -> Bool {
        pack(for: tag) != nil
    }

    func legend(for tag: String) -> [LegendEntry] {
        pack(for: tag)?.legend ?? []
    }

    func wordRules(tag: String, surah: Int, ayah: Int) -> [Int: [WordRule]]? {
        pack(for: tag)?.rules[surah]?[ayah]
    }

    /// The riwayah's own ayah -> page table, for `MushafPagination`.
    func pageTable(for tag: String) -> [Int: [Int: Int]]? {
        pack(for: tag)?.pages
    }

    /// The print rings this ayah's number medallion in magenta: its NUMBERING
    /// differs from Hafs (a merge/split point of this riwayah's own counting).
    func isKhilafNumbered(tag: String, surah: Int, ayah: Int) -> Bool {
        pack(for: tag)?.khilafMarkers[surah]?.contains(ayah) ?? false
    }

    /// The print's "differs from Hafs" letters of one ayah: word index -> the khilaf rule's INCLUSIVE
    /// base-letter cluster extents (lo -1 = the print colors the whole word). Words the print leaves
    /// black are absent. The letter-level diff tint (`QiraatLetterDiff`) carries these onto Hafs.
    func khilafExtents(tag: String, surah: Int, ayah: Int) -> [Int: [(lo: Int, hi: Int)]] {
        guard let pack = pack(for: tag), let rules = pack.rules[surah]?[ayah] else { return [:] }
        let khilafLetters = Set(pack.legend.filter { $0.key == "khilaf_word" || $0.key == "khilaf_harf" }.map(\.letter))
        var out: [Int: [(lo: Int, hi: Int)]] = [:]
        for (word, list) in rules {
            let extents = list.filter { khilafLetters.contains($0.letter) }.map { (lo: $0.baseLo, hi: $0.baseHi) }
            if !extents.isEmpty { out[word] = extents }
        }
        return out
    }

    /// Only the print's khilaf letters, in one `tint` instead of the print's magenta: what the reader
    /// draws for a letter-level riwayah with Tajweed Colors off, where the whole-word diff tint used to
    /// paint (`QiraatLetterDiff`). Same inputs as `attributedText`; nil when the print marks nothing.
    func khilafText(tag: String, surah: Int, ayah: Int, displayText: String,
                    beginnerSpacing: Bool = false, fullText: String? = nil, tint: UIColor) -> AttributedString? {
        let hidden = Set(legend(for: tag).map(\.key)).subtracting(["khilaf_word", "khilaf_harf"])
        guard let painted = attributedText(tag: tag, surah: surah, ayah: ayah, displayText: displayText,
                                           beginnerSpacing: beginnerSpacing, hiddenRules: hidden,
                                           fullText: fullText) else { return nil }
        return Self.recolored(painted, to: tint)
    }

    /// `painted` with every colored run (anything but the label color) in `tint`.
    static func recolored(_ painted: AttributedString, to tint: UIColor) -> AttributedString {
        let ns = NSMutableAttributedString(attributedString: NSAttributedString(painted))
        ns.enumerateAttribute(.foregroundColor, in: NSRange(location: 0, length: ns.length)) { value, range, _ in
            guard let color = value as? UIColor, color != .label else { return }
            ns.addAttribute(.foregroundColor, value: tint, range: range)
        }
        return AttributedString(ns)
    }

    // MARK: - Legend examples and counts

    /// Where a rule is seen in this riwayah's own text, for the legend's example block.
    struct ExampleAyah {
        let surah: Int
        /// The riwayah's OWN ayah number (the pack's numbering).
        let ayah: Int
        /// The riwayah's text of that ayah, fully vocalized.
        let text: String
    }

    /// Examples found so far, by "tag|rule"; nil remembers that none exists.
    private var exampleCache: [String: ExampleAyah?] = [:]
    /// `ruleWordCounts(for:)` by tag.
    private var countCache: [String: [String: Int]] = [:]

    /// The earliest SHORT ayah (twelve words or fewer) this riwayah's print colors with `ruleKey`, else
    /// the earliest at all (Abu, 2026-11-01: "for all qiraat including hafs give an example in more
    /// detail"). Nil while the riwayah's text may not render (a beta text before consent: `textArabic`
    /// would hand back Hafs) and when the pack never marks the rule. Cached per riwayah and rule;
    /// safe from any thread (the pack is immutable and `QuranData.ayah` reads under its own lock).
    func exampleAyah(tag: String, ruleKey: String) -> ExampleAyah? {
        let key = Settings.Riwayah.canonicalTag(tag)
        if Settings.Riwayah.isBeta(key), !Settings.shared.betaQiraatEnabled { return nil }
        let cacheKey = "\(key)|\(ruleKey)"
        lock.lock()
        if let hit = exampleCache[cacheKey] { lock.unlock(); return hit }
        lock.unlock()
        let found = findExample(tag: key, ruleKey: ruleKey)
        lock.lock()
        exampleCache[cacheKey] = .some(found)
        lock.unlock()
        return found
    }

    private func findExample(tag: String, ruleKey: String) -> ExampleAyah? {
        guard let pack = pack(for: tag),
              let letter = pack.legend.first(where: { $0.key == ruleKey })?.letter else { return nil }
        let quranData = QuranData.shared
        var fallback: ExampleAyah?
        for surah in pack.rules.keys.sorted() {
            // A long example is better than none, but a short one a few surahs on is better still:
            // the search goes on for five surahs past the first find, then settles.
            if let fallback, surah > fallback.surah + 5 { return fallback }
            guard let ayahs = pack.rules[surah] else { continue }
            for number in ayahs.keys.sorted() {
                guard let words = ayahs[number],
                      words.values.contains(where: { $0.contains { $0.letter == letter } }),
                      let ayah = quranData.ayah(surah: surah, ayah: number),
                      ayah.existsInQiraah(tag, surahID: surah) else { continue }
                let text = ayah.textArabic(for: tag, surahID: surah)
                guard !text.isEmpty else { continue }
                let example = ExampleAyah(surah: surah, ayah: number, text: text)
                if text.split(separator: " ").count <= 12 { return example }
                if fallback == nil { fallback = example }
            }
        }
        return fallback
    }

    /// How many words of this riwayah's text the print colors with each rule (rule key -> words): the
    /// riwayah legend's count line, the Hafs cards' counterpart (Abu, 2026-11-01: "for comparing
    /// riwayaat mention the count of each riwayah"). A word carrying a rule twice counts once. Cached.
    func ruleWordCounts(for tag: String) -> [String: Int] {
        let key = Settings.Riwayah.canonicalTag(tag)
        lock.lock()
        if let hit = countCache[key] { lock.unlock(); return hit }
        lock.unlock()
        guard let pack = pack(for: key) else { return [:] }
        var byLetter: [Character: Int] = [:]
        for ayahs in pack.rules.values {
            for words in ayahs.values {
                for rules in words.values {
                    var seen = Set<Character>()
                    for rule in rules where seen.insert(rule.letter).inserted {
                        byLetter[rule.letter, default: 0] += 1
                    }
                }
            }
        }
        var counts: [String: Int] = [:]
        for entry in pack.legend { counts[entry.key] = byLetter[entry.letter] ?? 0 }
        lock.lock()
        countCache[key] = counts
        lock.unlock()
        return counts
    }

    /// The magenta the prints ring khilaf-numbered ayahs with - one place, so
    /// every surface (list suffix, page medallion) uses the same tone. It is the khilaf rule's
    /// color, so it follows the reader's custom pick for that rule.
    static var khilafNumberColor: UIColor { uiColor(forRule: "khilaf_harf", letter: "m") }

    func pack(for tag: String) -> Pack? {
        let key = Settings.Riwayah.canonicalTag(tag)
        lock.lock()
        if let cached = loaded[key] { lock.unlock(); return cached }
        if missing.contains(key) { lock.unlock(); return nil }
        lock.unlock()

        guard let name = Self.fileName(for: key), let parsed = Self.load(name) else {
            lock.lock(); missing.insert(key); lock.unlock()
            return nil
        }
        lock.lock(); defer { lock.unlock() }
        if let cached = loaded[key] { return cached }
        loaded[key] = parsed
        return parsed
    }

    // MARK: - Colors

    /// The color a rule paints in: the reader's own pick for that rule KEY when there is one (keys
    /// are meaning-stable across riwayat, so one pick recolors the rule in every riwayah that marks
    /// it), else the print palette's color for the pack's letter.
    static func uiColor(forRule key: String, letter: Character) -> UIColor {
        TajweedColorOverrides.shared.uiColor(forKey: TajweedColorOverrides.key(forRiwayahRule: key))
            ?? uiColor(for: letter)
    }

    /// The print palette, adjusted per appearance for on-screen legibility.
    /// r red, b blue, m magenta, c cyan, o orange, g green, e sea green, l royal, y olive.
    static func uiColor(for letter: Character) -> UIColor {
        palette[letter] ?? .label
    }

    /// Built once, so every run of one rule carries the SAME instance: a dynamic colour equals only
    /// itself, and `FontGlyphs.colourWholeGlyphs` tells one rule from two by `isEqual` (a fresh colour
    /// per run left a ligature painted by two runs of one rule "mixed", the rule hidden inside it).
    /// A `static let` is initialized once under a lock, and the painters run off main too.
    private static let palette: [Character: UIColor] = {
        func dyn(_ light: (CGFloat, CGFloat, CGFloat), _ dark: (CGFloat, CGFloat, CGFloat)) -> UIColor {
            UIColor { traits in
                let c = traits.userInterfaceStyle == .dark ? dark : light
                return UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
            }
        }
        return [
            "m": dyn((0.78, 0.00, 0.58), (1.00, 0.38, 0.86)),
            "b": dyn((0.05, 0.20, 0.88), (0.42, 0.60, 1.00)),
            "r": dyn((0.82, 0.06, 0.06), (1.00, 0.42, 0.36)),
            "c": dyn((0.00, 0.52, 0.66), (0.30, 0.83, 1.00)),
            "o": dyn((0.85, 0.42, 0.00), (1.00, 0.64, 0.22)),
            "g": dyn((0.00, 0.58, 0.12), (0.32, 0.88, 0.42)),
            // Deeper and bluer than "g" on purpose: the two Abu Jaʿfar volumes are the only
            // ones that use both, and the print itself separates them the same way
            // (#00ff00 for the sakt, #00b050 for the waṣl dot).
            "e": dyn((0.00, 0.45, 0.33), (0.20, 0.80, 0.62)),
            "l": dyn((0.32, 0.42, 0.95), (0.60, 0.72, 1.00)),
            "y": dyn((0.55, 0.53, 0.00), (0.82, 0.80, 0.28)),
        ]
    }()

    // MARK: - Coloring

    /// `displayText` colored from the riwayah's print, letter-precise like the
    /// Hafs engine: the pack says WHICH word carries a rule (straight from the
    /// print), and a per-rule resolver says WHICH LETTERS of that word the rule
    /// lives on (the ṣād of an ishmām, the final mīm of a ṣilah, the inclined
    /// vowel of an imālah, the merging letter of an idghām, ...). A resolver
    /// that can't find its target letters falls back to the whole word.
    /// `hiddenRules` (rule keys) come from the legend's show/hide toggles.
    /// `beginnerSpacing` tells the tokenizer the text carries a space after every
    /// letter, so words are recovered from the wider original gaps instead.
    /// `fullText` is the fully vocalized twin of a "Hide Tashkeel and Signs"
    /// `displayText`: with it, the colors are computed over the full text and
    /// projected onto the stripped rendering - the same offsets-mapped survival
    /// the Hafs engine gets from `tajweedProjection` - so the coloring no longer
    /// vanishes when tashkeel or dots are hidden.
    /// `reading` adds the second kind of colour, off unless asked for: the rules every riwayah is
    /// recited by (the madds, the nasal sounds, the bounce, the heavy and the silent letters), read
    /// off this riwayah's own spelling by `QiraahReadingRules` and drawn UNDER the print's colours,
    /// in Hafs's legend colours. The set is the rules to show; nil draws the print's colours alone.
    /// They know a letter by its dots, so under Hide Dots (tashkeel showing) `fullText` is the same
    /// text with its dots, of the same length.
    /// Nil when nothing paints (plain text renders cheaper).
    func attributedText(tag: String, surah: Int, ayah: Int, displayText: String,
                        beginnerSpacing: Bool = false,
                        hiddenRules: Set<String> = [],
                        fullText: String? = nil,
                        reading: QiraahReadingLayer? = nil) -> AttributedString? {
        let hidden = hiddenRules.isEmpty ? "" : hiddenRules.sorted().joined(separator: ",")
        let reading = reading.flatMap { $0.rules.isEmpty ? nil : $0 }
        let key = "\(tag)|\(surah)|\(ayah)|\(Self.textDigest(displayText))|\(fullText.map(Self.textDigest) ?? 0)|\(beginnerSpacing ? 1 : 0)|\(hidden)|\(TajweedColorOverrides.shared.signature)|\(Self.drawingFontName(tag: tag))|\(reading?.mask ?? "0")" as NSString
        if let hit = paintCache.object(forKey: key) { return hit.value }
        let painted = computeAttributedText(tag: tag, surah: surah, ayah: ayah, displayText: displayText,
                                            beginnerSpacing: beginnerSpacing, hiddenRules: hiddenRules,
                                            fullText: fullText, reading: reading)
        paintCache.setObject(PaintBox(painted), forKey: key)
        return painted
    }

    private func computeAttributedText(tag: String, surah: Int, ayah: Int, displayText: String,
                                       beginnerSpacing: Bool, hiddenRules: Set<String>,
                                       fullText: String?, reading: QiraahReadingLayer?) -> AttributedString? {
        // Beginner Mode writes a laam alif's أٓ as ءَ ا (`String.beginnerSpaced`), one letter more
        // than the pack counts. Paint the text with the pair joined back, then spread the colours
        // over the written-out form: the hamza plain, the alif in the madd's colour.
        if beginnerSpacing {
            let display = Self.joiningBeginnerMadd(displayText)
            let full = fullText.map(Self.joiningBeginnerMadd)
            if !display.splits.isEmpty || !(full?.splits.isEmpty ?? true) {
                let painted = computeJoinedAttributedText(tag: tag, surah: surah, ayah: ayah,
                                                          displayText: display.joined,
                                                          beginnerSpacing: true, hiddenRules: hiddenRules,
                                                          fullText: full?.joined, reading: reading)
                // a stripped display has no madd sign, so nothing of it was written out
                guard let painted, !display.splits.isEmpty else { return painted }
                return Self.spreadingBeginnerMadd(painted, joined: display.joined,
                                                  onto: displayText, splits: display.splits)
            }
        }
        return computeJoinedAttributedText(tag: tag, surah: surah, ayah: ayah, displayText: displayText,
                                           beginnerSpacing: beginnerSpacing, hiddenRules: hiddenRules,
                                           fullText: fullText, reading: reading)
    }

    /// The split sites of `String.beginnerMaddWrittenOut` in a beginner-spaced text (UTF-16 offset of
    /// each ء), and the text with each one joined back into أٓ. A site is ءَ ا right after a laam's
    /// letter gap: no riwayah text has a genuine laam + ءَا, so after a laam the pair is always the split.
    static func joiningBeginnerMadd(_ text: String) -> (joined: String, splits: [Int]) {
        let units = Array(text.utf16)
        let written = Array(String.beginnerMaddWrittenOut.utf16)
        let seat = Array(String(String.beginnerMaddSeat).utf16)
        guard units.count >= written.count + 2 else { return (text, []) }
        var splits: [Int] = []
        var out: [UInt16] = []
        out.reserveCapacity(units.count)
        var i = 0
        while i < units.count {
            if units[i] == written[0], i + written.count <= units.count,
               Array(units[i..<(i + written.count)]) == written,
               i >= 2, units[i - 1] == 0x20, followsLaam(units, before: i - 1) {
                splits.append(i)
                out.append(contentsOf: seat)
                i += written.count
            } else {
                out.append(units[i])
                i += 1
            }
        }
        guard !splits.isEmpty else { return (text, []) }
        return (String(decoding: out, as: UTF16.self), splits)
    }

    /// Whether the letter cluster ending just before `end` is built on a laam (its marks skipped).
    private static func followsLaam(_ units: [UInt16], before end: Int) -> Bool {
        var k = end - 1
        while k >= 0, !isBase(units[k]), units[k] != 0x20 { k -= 1 }
        return k >= 0 && units[k] == 0x0644
    }

    /// `painted` (over `joined`) carried onto the written-out `displayText`: every unit keeps its colour,
    /// except at each split, where ءَ and its letter gap stay plain and the alif takes the seat's colour.
    static func spreadingBeginnerMadd(_ painted: AttributedString, joined: String,
                                      onto displayText: String, splits: [Int]) -> AttributedString? {
        let source = NSAttributedString(painted)
        guard source.string == joined else { return nil }
        let ns = NSMutableAttributedString(string: displayText)
        ns.addAttribute(.foregroundColor, value: UIColor.label, range: NSRange(location: 0, length: ns.length))
        let writtenLength = String.beginnerMaddWrittenOut.utf16.count
        let seatLength = String(String.beginnerMaddSeat).utf16.count
        func colour(at index: Int) -> UIColor? {
            guard index < source.length else { return nil }
            return source.attribute(.foregroundColor, at: index, effectiveRange: nil) as? UIColor
        }
        var d = 0, j = 0
        for split in splits + [ns.length] {
            while d < split, d < ns.length {
                if let c = colour(at: j) { ns.addAttribute(.foregroundColor, value: c, range: NSRange(location: d, length: 1)) }
                d += 1; j += 1
            }
            guard split < ns.length else { break }
            // the seat's colour, or the madd sign's when only that was painted
            let seatColour = [colour(at: j), colour(at: j + 1)].compactMap { $0 }.first { $0 != .label }
            if let seatColour {
                ns.addAttribute(.foregroundColor, value: seatColour,
                                range: NSRange(location: split + writtenLength - 1, length: 1))
            }
            d = split + writtenLength
            j += seatLength
        }
        return AttributedString(ns)
    }

    /// The painting itself, over a text whose beginner أٓ (if any) is joined back.
    private func computeJoinedAttributedText(tag: String, surah: Int, ayah: Int, displayText: String,
                                             beginnerSpacing: Bool, hiddenRules: Set<String>,
                                             fullText: String?, reading: QiraahReadingLayer?) -> AttributedString? {
        // A display string with combining marks IS the full text - paint it directly. Without
        // marks it can only be the "Hide Tashkeel and Signs" rendering, whose token indices and
        // letter offsets no longer match the pack (stripping deletes the standalone ۞ token and
        // moves the letter extents) - so paint the FULL text instead and project the colored
        // runs onto the stripped twin. With no `fullText` to project from, dropping the colors
        // stays the safe failure.
        let hasMarks = displayText.unicodeScalars.contains(where: { scalar in
            let v = scalar.value
            return (0x064B...0x065F).contains(v) || v == 0x0670 || (0x06D6...0x06ED).contains(v)
        })
        if !hasMarks {
            guard let fullText, fullText != displayText,
                  let coloredFull = paintedText(tag: tag, surah: surah, ayah: ayah,
                                                displayText: fullText,
                                                beginnerSpacing: beginnerSpacing,
                                                hiddenRules: hiddenRules, reading: reading) else { return nil }
            return Self.projectColors(from: coloredFull, fullText: fullText, onto: displayText)
        }
        // Hide Dots draws skeleton letters, and the reading rules know a letter by its dots: they read
        // the dotted twin when the caller hands one over (the same length, scalar for scalar).
        let dotted = reading == nil ? nil : fullText.flatMap { $0.utf16.count == displayText.utf16.count ? $0 : nil }
        return paintedText(tag: tag, surah: surah, ayah: ayah, displayText: displayText,
                           beginnerSpacing: beginnerSpacing, hiddenRules: hiddenRules, reading: reading,
                           dotted: dotted)
    }

    /// The direct painting pass over a fully vocalized text (the pre-projection body of
    /// `attributedText`).
    private func paintedText(tag: String, surah: Int, ayah: Int, displayText: String,
                             beginnerSpacing: Bool, hiddenRules: Set<String>,
                             reading: QiraahReadingLayer?, dotted: String? = nil) -> AttributedString? {
        guard let pack = pack(for: tag) else { return nil }
        // An ayah the print leaves plain still has its reading rules.
        let rules = pack.rules[surah]?[ayah] ?? [:]
        guard !rules.isEmpty || reading != nil else { return nil }
        var keyOf: [Character: String] = [:]
        for entry in pack.legend { keyOf[entry.letter] = entry.key }

        let ns = NSMutableAttributedString(string: displayText)
        ns.addAttribute(.foregroundColor, value: UIColor.label,
                        range: NSRange(location: 0, length: ns.length))

        let units = Array(displayText.utf16)
        var painted = false
        var paintedUnits = [Bool](repeating: false, count: units.count)
        let tokens = Self.tokenSpans(in: units, beginnerSpacing: beginnerSpacing)

        // The reading rules go on first, so the print's colours are drawn over them: where the print
        // marks a letter, that is what the reader came to this riwayah to see.
        if let reading {
            let found = Self.readingLayer(reading.rules, rules: rules, legend: keyOf, exactLetters: pack.exactLetters,
                                          in: units, spelled: dotted.map { Array($0.utf16) } ?? units,
                                          tokens: tokens, beginnerSpacing: beginnerSpacing,
                                          stoppingOnAddedYa: Self.stopsOnAddedYa(tag: tag))
            var colours: [QiraahReadingRule: UIColor] = [:]
            var at = 0
            while at < found.count {
                guard let rule = found[at] else { at += 1; continue }
                var end = at + 1
                while end < found.count, found[end] == rule { end += 1 }
                // One instance for a rule's every run: `colourWholeGlyphs` tells rules apart by it.
                let colour = colours[rule] ?? Self.readingColour(rule, full: reading.fullColor)
                colours[rule] = colour
                for run in Self.subrangesExcludingStopSigns(NSRange(location: at, length: end - at), in: units) {
                    ns.addAttribute(.foregroundColor, value: colour, range: run)
                    painted = true
                    for i in run.location..<min(NSMaxRange(run), units.count) { paintedUnits[i] = true }
                }
                at = end
            }
        }

        for run in Self.printRuns(rules: rules, legend: keyOf, exactLetters: pack.exactLetters,
                                  hiddenRules: hiddenRules, in: units, tokens: tokens) {
            ns.addAttribute(.foregroundColor, value: Self.uiColor(forRule: run.key, letter: run.letter), range: run.range)
            painted = true
            for i in run.range.location..<min(NSMaxRange(run.range), units.count) { paintedUnits[i] = true }
        }
        guard painted else { return nil }
        // A glyph shows only its first character's colour, so a rule on a later character of a ligature
        // (a lam-alif's madd) would not show; the whole glyph takes it where it can (2026-10-27).
        FontGlyphs.colourWholeGlyphs(ns, painted: paintedUnits, fontName: Self.drawingFontName(tag: tag))
        FontGlyphs.plainSajdahLine(ns, fontName: Self.drawingFontName(tag: tag), plain: UIColor.label)
        return AttributedString(ns)
    }

    /// One stretch of the print's colour on an ayah's text.
    private struct PrintRun {
        let range: NSRange
        let key: String
        let letter: Character
    }

    /// Where the print colours an ayah, in the order it is painted (a later run covers an earlier one).
    private static func printRuns(rules: [Int: [WordRule]], legend keyOf: [Character: String], exactLetters: Bool,
                                  hiddenRules: Set<String>, in units: [UInt16],
                                  tokens: [(start: Int, end: Int)]) -> [PrintRun] {
        var runs: [PrintRun] = []
        for (tokenIndex, token) in tokens.enumerated() {
            let (start, end) = token
            for rule in rules[tokenIndex] ?? [] {
                let key = keyOf[rule.letter] ?? String(rule.letter)
                if hiddenRules.contains(key) { continue }
                // v2 packs (exact letters from the text's own marks at build time) paint their
                // extents verbatim; -1 = the print colors the whole word (khilaf words).
                // v1 (beta packs) prefer the resolver for rules whose target letter is DETERMINED
                // by the rule itself (the final mim of a silah, the sad of an ishmam, ...) - the
                // print's floating signs sit BETWEEN words and their ink bleeds into neighbor
                // runs, so measured extents are noisy exactly for these. Positional rules use
                // the measured extent, resolver as fallback.
                let resolverFirst = !exactLetters
                    && ["silah_meem", "ha_dhamir", "ishmam_sad",
                        "raa_muraqqaqah", "lam_mughallazah"].contains(key)
                let ranges: [NSRange]
                if exactLetters, !rule.hasExtent {
                    ranges = [NSRange(location: start, length: end - start)]
                } else if !resolverFirst, rule.hasExtent,
                          let extent = clusterRange(baseLo: rule.baseLo, baseHi: rule.baseHi,
                                                    in: units, tokenStart: start, tokenEnd: end) {
                    ranges = [key == "madd_badal" ? withoutLaamBeforeMaddSeat(extent, in: units) : extent]
                } else {
                    ranges = paintRanges(key: key, in: units, tokenStart: start, tokenEnd: end)
                }
                for range in ranges {
                    // Around the stop signs, never over them: the waqf ornaments ride on a word's last
                    // letter in these texts, so a whole-word or last-cluster wash would tint them too.
                    for run in subrangesExcludingStopSigns(range, in: units) {
                        runs.append(PrintRun(range: run, key: key, letter: rule.letter))
                    }
                }
            }
        }
        return runs
    }

    // MARK: Reading rules

    /// The reading rules that SHOW on each UTF-16 unit of an ayah's text, for a word's own card: what
    /// `attributedText` draws with the same arguments, so a letter the print colours answers nil.
    /// `text` is the ayah's full text with its marks.
    func shownReadingRules(tag: String, surah: Int, ayah: Int, text: String, hiddenRules: Set<String>,
                           reading: Set<QiraahReadingRule>) -> [QiraahReadingRule?] {
        guard !reading.isEmpty, let pack = pack(for: tag) else { return [] }
        let rules = pack.rules[surah]?[ayah] ?? [:]
        var keyOf: [Character: String] = [:]
        for entry in pack.legend { keyOf[entry.letter] = entry.key }
        let units = Array(text.utf16)
        let tokens = Self.tokenSpans(in: units, beginnerSpacing: false)
        var found = Self.readingLayer(reading, rules: rules, legend: keyOf, exactLetters: pack.exactLetters,
                                      in: units, spelled: units, tokens: tokens, beginnerSpacing: false,
                                      stoppingOnAddedYa: Self.stopsOnAddedYa(tag: tag))
        for run in Self.printRuns(rules: rules, legend: keyOf, exactLetters: pack.exactLetters,
                                  hiddenRules: hiddenRules, in: units, tokens: tokens) {
            for i in run.range.location..<min(NSMaxRange(run.range), found.count) { found[i] = nil }
        }
        return found
    }

    /// The reading rules of an ayah as this riwayah recites them: the common rules read off its
    /// spelling, less the heavy colour on the letters its print marks as thin. `spelled` is `units`
    /// with its dots (the two differ only under Hide Dots).
    private static func readingLayer(_ showing: Set<QiraahReadingRule>, rules: [Int: [WordRule]], legend keyOf: [Character: String],
                                     exactLetters: Bool, in units: [UInt16], spelled: [UInt16], tokens: [(start: Int, end: Int)],
                                     beginnerSpacing: Bool, stoppingOnAddedYa: Bool) -> [QiraahReadingRule?] {
        var found = readingRules(in: spelled, tokens: tokens, beginnerSpacing: beginnerSpacing, showing: showing,
                                 stoppingOnAddedYa: stoppingOnAddedYa)
        thinningRaa(&found, where: rules, legend: keyOf, exactLetters: exactLetters, in: units, tokens: tokens)
        return found
    }

    /// Ibn Kathir and Yaqub read the ya they add to a word when they stop on it as well (فَٱتَّقُونِۦ,
    /// ٱلۡمُتَعَالِۦ); the other readers who add it drop it there (an-Nashr, the chapter of the added ya).
    /// The spelling is the same small ya for all of them, so this is the one thing the reading rules
    /// are told about the reader.
    static func stopsOnAddedYa(tag: String) -> Bool {
        switch Settings.Riwayah.canonicalTag(tag) {
        case Settings.Riwayah.buzzi, Settings.Riwayah.qunbul, Settings.Riwayah.rawh, Settings.Riwayah.ruways: return true
        default: return false
        }
    }

    /// The reading rule of every UTF-16 unit of an ayah as it is displayed. Beginner Mode's letter
    /// gaps are taken out first, since the rules read words, and the answer is laid back over them.
    private static func readingRules(in units: [UInt16], tokens: [(start: Int, end: Int)], beginnerSpacing: Bool,
                                     showing: Set<QiraahReadingRule>, stoppingOnAddedYa: Bool) -> [QiraahReadingRule?] {
        let hidden = Set(QiraahReadingRule.allCases).subtracting(showing)
        guard beginnerSpacing else {
            return QiraahReadingRules.rules(in: String(utf16CodeUnits: units, count: units.count), hiding: hidden,
                                            stoppingOnAddedYa: stoppingOnAddedYa)
        }
        var compact: [UInt16] = [], places: [Int] = []
        for (index, token) in tokens.enumerated() {
            if index > 0 {
                compact.append(0x20)
                places.append(-1)
            }
            for at in token.start..<token.end where units[at] != 0x20 && units[at] != 0xA0 {
                compact.append(units[at])
                places.append(at)
            }
        }
        let found = QiraahReadingRules.rules(in: String(utf16CodeUnits: compact, count: compact.count), hiding: hidden,
                                             stoppingOnAddedYa: stoppingOnAddedYa)
        var out = [QiraahReadingRule?](repeating: nil, count: units.count)
        for (index, rule) in found.enumerated() where places[index] >= 0 { out[places[index]] = rule }
        return out
    }

    /// Warsh thins many a raa that the common rule makes heavy, and his print colours each one. The
    /// heavy colour comes off those, and off the alif after them, whether or not his thin-raa colour
    /// is showing: the reading rules must not say heavy where the reader is light.
    private static func thinningRaa(_ found: inout [QiraahReadingRule?], where rules: [Int: [WordRule]], legend keyOf: [Character: String],
                                    exactLetters: Bool, in units: [UInt16], tokens: [(start: Int, end: Int)]) {
        for (tokenIndex, token) in tokens.enumerated() {
            for rule in rules[tokenIndex] ?? [] where keyOf[rule.letter] == "raa_muraqqaqah" {
                let ranges: [NSRange]
                if exactLetters, rule.hasExtent,
                   let extent = clusterRange(baseLo: rule.baseLo, baseHi: rule.baseHi, in: units, tokenStart: token.start, tokenEnd: token.end) {
                    ranges = [extent]
                } else {
                    ranges = paintRanges(key: "raa_muraqqaqah", in: units, tokenStart: token.start, tokenEnd: token.end)
                }
                for range in ranges {
                    var at = range.location
                    let end = min(NSMaxRange(range), found.count)
                    while at < end {
                        if found[at] == .tafkhim { found[at] = nil }
                        at += 1
                    }
                    // The alif the raa is lengthened by took its weight from it.
                    while at < min(token.end, found.count), found[at] == .tafkhim,
                          units[at] == 0x0627 || units[at] == 0x0670 || !isBase(units[at]) {
                        found[at] = nil
                        at += 1
                    }
                }
            }
        }
    }

    /// A reading rule's colour: the one Hafs's legend gives the rule of that name, the reader's own
    /// pick for it included, so one rule is one colour in every riwayah. Softened unless `full`
    /// (`ReadingRuleTone`).
    private static func readingColour(_ rule: QiraahReadingRule, full: Bool) -> UIColor {
        guard let category = TajweedLegendCategory(rawValue: rule.rawValue) else { return .label }
        let colour = UIColor(category.color)
        return full ? colour : ReadingRuleTone.soft(colour)
    }

    /// The madd al-badal of لَأٓيَٰتٖ and لِأٓدَمَ (Warsh) is on the hamza and its alif, as in ءَا. The print's font
    /// draws the whole laam alif as one glyph, so its color runs over the laam too, and so did the pack
    /// measured from it (68 words, 2026-12-24); the app's face draws the laam on its own. In وَبِالَاخِرَةِ, where
    /// the hamza is dropped, the laam carries its vowel and stays colored.
    private static func withoutLaamBeforeMaddSeat(_ range: NSRange, in units: [UInt16]) -> NSRange {
        let end = min(NSMaxRange(range), units.count)
        guard range.location < end, units[range.location] == 0x0644,
              let seat = (range.location + 1..<end).first(where: { (0x0621...0x064A).contains(units[$0]) && units[$0] != 0x0640 }),
              units[seat] == 0x0623, seat + 1 < end, units[seat + 1] == 0x0653 else { return range }
        return NSRange(location: seat, length: end - seat)
    }

    /// The face this riwayah is drawn in, resolved the way every renderer resolves it.
    private static func drawingFontName(tag: String) -> String {
        Settings.quranArabicFontName(selectedFontName: Settings.shared.fontArabic, qiraah: tag,
                                     style: Settings.shared.arabicScriptStyle)
    }

    /// `range` minus any stop-sign ornaments inside it, as the contiguous runs between them - so a rule
    /// wash colors the word's letters and marks but steps over ۖ ۗ ۘ ۙ ۚ ۛ (and the standalone ۞/۩),
    /// which are punctuation of the PAGE, not of the word (user rule: stop signs are never highlighted).
    private static func subrangesExcludingStopSigns(_ range: NSRange, in units: [UInt16]) -> [NSRange] {
        let end = min(range.location + range.length, units.count)
        var start = max(range.location, 0)
        guard start < end else { return [] }
        var runs: [NSRange] = []
        var runStart = start
        while start < end {
            if TajweedRules.stopSignUTF16.contains(units[start]) {
                if start > runStart { runs.append(NSRange(location: runStart, length: start - runStart)) }
                runStart = start + 1
            }
            start += 1
        }
        if end > runStart { runs.append(NSRange(location: runStart, length: end - runStart)) }
        return runs
    }

    // MARK: Stripped-text projection

    /// The scalar values `removingArabicDiacriticsAndSigns` deletes, derived by probing the
    /// public transform itself so the two can never drift apart. (The strip set lives file-private
    /// in Globals.swift; every stripped scalar is inside the Arabic blocks probed here.)
    private static let strippedScalarValues: Set<UInt32> = {
        var set = Set<UInt32>()
        for value: UInt32 in 0x0600...0x08FF {
            guard let scalar = UnicodeScalar(value) else { continue }
            if String(String.UnicodeScalarView([scalar])).removingArabicDiacriticsAndSigns.isEmpty {
                set.insert(value)
            }
        }
        return set
    }()

    /// `coloredFull` (painted over the fully vocalized `fullText`) re-painted onto its stripped
    /// twin `displayText`. The strip transforms are pure scalar maps - each full-text scalar is
    /// either dropped, kept, or mapped 1:1 (hamzatul-wasl seat, the dotless skeletons) - so the
    /// two texts walk in lockstep and every colored UTF-16 unit lands on its surviving letter.
    /// Nil when `displayText` is not a recognized stripped rendering of `fullText` (then the
    /// offsets would lie) or when nothing colored survives the strip.
    static func projectColors(from coloredFull: AttributedString, fullText: String,
                              onto displayText: String) -> AttributedString? {
        // Which pipeline produced the display string: tashkeel stripped, or tashkeel + dots.
        let stripped = fullText.removingArabicDiacriticsAndSigns
        guard stripped == displayText || stripped.removingArabicDots == displayText else { return nil }

        let ns = NSMutableAttributedString(string: displayText)
        ns.addAttribute(.foregroundColor, value: UIColor.label,
                        range: NSRange(location: 0, length: ns.length))

        let coloredNS = NSAttributedString(coloredFull)
        guard coloredNS.string == fullText else { return nil }

        var fullOffset = 0
        var displayOffset = 0
        var painted = false
        for scalar in fullText.unicodeScalars {
            let length = scalar.value > 0xFFFF ? 2 : 1
            let dropped = Self.strippedScalarValues.contains(scalar.value)
            if !dropped {
                // Kept scalars map 1:1 (seat/dot substitutions never change UTF-16 length).
                if fullOffset < coloredNS.length,
                   let color = coloredNS.attribute(.foregroundColor, at: fullOffset,
                                                   effectiveRange: nil) as? UIColor,
                   color != .label,
                   displayOffset + length <= ns.length {
                    ns.addAttribute(.foregroundColor, value: color,
                                    range: NSRange(location: displayOffset, length: length))
                    painted = true
                }
                displayOffset += length
            }
            fullOffset += length
        }
        guard painted, displayOffset == ns.length else { return nil }
        return AttributedString(ns)
    }

    /// The word-token spans of `displayText`'s UTF-16 units, in reading order - the
    /// same tokenization the packs' word indices were extracted with (split on
    /// space/NBSP). Under beginner spacing every letter carries an inserted single
    /// space, which turns the ORIGINAL word gaps into runs of two or more - so there
    /// only those runs separate words, and a lone space stays inside its token (the
    /// letter resolvers skip it like any other non-base unit).
    private static func tokenSpans(in units: [UInt16], beginnerSpacing: Bool) -> [(start: Int, end: Int)] {
        func isGap(_ u: UInt16) -> Bool { u == 0x20 || u == 0xA0 }
        var spans: [(start: Int, end: Int)] = []
        var i = 0
        while i < units.count {
            while i < units.count, isGap(units[i]) { i += 1 }
            guard i < units.count else { break }
            let start = i
            var lastContent = i
            while i < units.count {
                if isGap(units[i]) {
                    var j = i
                    while j < units.count, isGap(units[j]) { j += 1 }
                    if !beginnerSpacing || j - i >= 2 { break }
                    i = j   // a single inserted letter-gap inside a beginner-spaced word
                } else {
                    lastContent = i
                    i += 1
                }
            }
            spans.append((start, lastContent + 1))
        }
        return spans
    }

    // MARK: Letter resolvers

    private static func isBase(_ u: UInt16) -> Bool {
        (0x0621...0x064A).contains(u) || u == 0x0671 || u == 0x0649 || u == 0x066E || u == 0x06CC || u == 0x067E
            || u == 0x066F || u == 0x06A1 || u == 0x06BA  // dotless qaf/feh/noon (Hide Dots skeletons)
    }

    /// Everything that rides on a base letter: harakat, tanwin, sukoons, madd
    /// signs, small letters, and the imalah/taqlil dots.
    private static func isCombining(_ u: UInt16) -> Bool {
        (0x064B...0x065F).contains(u) || u == 0x0670
            || (0x06D6...0x06ED).contains(u) || u == 0x0653 || u == 0x0654 || u == 0x0655
    }

    private struct Cluster {
        let base: UInt16
        let start: Int   // utf16 index of the base
        let end: Int     // one past the last combining mark
    }

    /// The token as base-letter clusters (base + its riding marks).
    private static func clusters(in units: [UInt16], from lo: Int, to hi: Int) -> [Cluster] {
        var out: [Cluster] = []
        var i = lo
        while i < hi {
            if isBase(units[i]) {
                let s = i
                var j = i + 1
                while j < hi, !isBase(units[j]) { j += 1 }
                out.append(Cluster(base: units[i], start: s, end: j))
                i = j
            } else {
                i += 1
            }
        }
        return out
    }

    private static func range(_ from: Cluster, _ to: Cluster) -> NSRange {
        NSRange(location: from.start, length: to.end - from.start)
    }

    /// UTF-16 range of base-letter clusters [baseLo, baseHi] (INCLUSIVE) of the
    /// token. v1 packs' exclusive upper bounds are normalized at load time.
    private static func clusterRange(baseLo: Int, baseHi: Int, in units: [UInt16],
                                     tokenStart: Int, tokenEnd: Int) -> NSRange? {
        let cl = clusters(in: units, from: tokenStart, to: tokenEnd)
        guard baseLo >= 0, baseHi >= baseLo, baseLo < cl.count else { return nil }
        let hi = min(baseHi, cl.count - 1)
        return range(cl[baseLo], cl[hi])
    }

    /// Which letters of the flagged word the rule paints.
    private static func paintRanges(key: String, in units: [UInt16], tokenStart: Int, tokenEnd: Int) -> [NSRange] {
        let whole = [NSRange(location: tokenStart, length: tokenEnd - tokenStart)]
        let cl = clusters(in: units, from: tokenStart, to: tokenEnd)
        guard !cl.isEmpty else { return whole }

        func hasMark(_ c: Cluster) -> Bool {
            for k in c.start..<c.end where units[k] == 0x065C || units[k] == 0x06EA { return true }
            return false
        }

        switch key {
        case "imalah", "imalah_taqlil", "taqlil":
            // The printed dot marks the exact letter; paint its cluster plus the
            // inclined vowel glyph after it (alif / maqsura / dagger-alif rides inside).
            if let idx = cl.firstIndex(where: hasMark) {
                let next = idx + 1 < cl.count ? cl[idx + 1] : cl[idx]
                let isVowel = next.base == 0x0627 || next.base == 0x0649 || next.base == 0x0671
                return [range(cl[idx], isVowel ? next : cl[idx])]
            }
            // No mark in the text (Yaqub / Khalaf al-Ashir): the inclination is on
            // the final 'aa' - paint the last alif/maqsura cluster with its lead-in.
            if let idx = cl.lastIndex(where: { $0.base == 0x0627 || $0.base == 0x0649 || $0.base == 0x0671 }) {
                return [range(cl[max(0, idx - 1)], cl[idx])]
            }
            return whole

        case "idgham":
            // The merge happens at the word's junction: its final letter.
            return [range(cl[cl.count - 1], cl[cl.count - 1])]

        case "silah_meem":
            if let idx = cl.lastIndex(where: { $0.base == 0x0645 }) {
                return [NSRange(location: cl[idx].start, length: tokenEnd - cl[idx].start)]
            }
            return whole

        case "ha_dhamir":
            if let idx = cl.lastIndex(where: { $0.base == 0x0647 }) {
                return [NSRange(location: cl[idx].start, length: tokenEnd - cl[idx].start)]
            }
            return whole

        case "ishmam_sad":
            let sads = cl.filter { $0.base == 0x0635 }.map { range($0, $0) }
            return sads.isEmpty ? whole : sads

        case "raa_muraqqaqah":
            let ras = cl.filter { $0.base == 0x0631 }.map { range($0, $0) }
            return ras.isEmpty ? whole : ras

        case "lam_mughallazah":
            // Warsh thickens the lam after sad/ta/zha; prefer those, else any lam.
            var heavy: [NSRange] = []
            var any: [NSRange] = []
            for (i, c) in cl.enumerated() where c.base == 0x0644 {
                any.append(range(c, c))
                if i > 0, [0x0635, 0x0637, 0x0638].contains(Int(cl[i - 1].base)) {
                    heavy.append(range(c, c))
                }
            }
            return heavy.isEmpty ? (any.isEmpty ? whole : any) : heavy

        case "ghunnah_kha_ghayn":
            // The kept ghunnah sits on a noon (or tanwin) meeting kha/ghayn.
            for (i, c) in cl.enumerated() where c.base == 0x0646 {
                if i + 1 < cl.count, c.base == 0x0646, [0x062E, 0x063A].contains(Int(cl[i + 1].base)) {
                    return [range(c, c)]
                }
            }
            if let idx = cl.lastIndex(where: { $0.base == 0x0646 }) {
                return [range(cl[idx], cl[idx])]
            }
            return whole

        case "madd_badal":
            // Hamzah then a lengthened vowel (e.g. آمنوا).
            let hamzas: Set<UInt16> = [0x0621, 0x0622, 0x0623, 0x0624, 0x0625, 0x0626]
            for (i, c) in cl.enumerated() where hamzas.contains(c.base) || c.base == 0x0622 {
                if c.base == 0x0622 { return [range(c, c)] }   // madda alif carries both
                if i + 1 < cl.count, [0x0627, 0x0648, 0x064A, 0x0649].contains(Int(cl[i + 1].base)) {
                    return [range(c, cl[i + 1])]
                }
            }
            return whole

        case "madd_leen":
            // Soft waw/ya before the final letter.
            if cl.count >= 2 {
                for i in stride(from: cl.count - 2, through: 0, by: -1)
                where cl[i].base == 0x0648 || cl[i].base == 0x064A {
                    return [range(cl[max(0, i - 1)], cl[i])]
                }
            }
            return whole

        case "sakt":
            // The pause is at the word's end.
            return [range(cl[cl.count - 1], cl[cl.count - 1])]

        default:
            // khilaf_word / khilaf_harf and anything unknown: the print flags the
            // word; without a reliable letter-level diff, paint it whole.
            return whole
        }
    }

    // MARK: - Loading

    private static func load(_ name: String) -> Pack? {
        guard let json = SolidPack.json(named: name, inPack: "tajweed") ?? looseJSON(name),
              let raw = try? JSONSerialization.jsonObject(with: json) as? [String: Any] else { return nil }
        let exactLetters = (raw["v"] as? Int ?? 1) >= 2

        var rules: [Int: [Int: [Int: [WordRule]]]] = [:]
        if let rulesRaw = raw["rules"] as? [String: [String: [String: Any]]] {
            rules.reserveCapacity(rulesRaw.count)
            for (s, ayahs) in rulesRaw {
                guard let sid = Int(s) else { continue }
                var surahOut: [Int: [Int: [WordRule]]] = [:]
                for (a, words) in ayahs {
                    guard let aid = Int(a) else { continue }
                    var wordOut: [Int: [WordRule]] = [:]
                    for (wi, value) in words {
                        guard let w = Int(wi) else { continue }
                        // v1: "m" = whole word; ["m", lo, hi) = print-ink extent.
                        // v2: [["m", lo, hi], ...] with INCLUSIVE hi, several per word.
                        if let s = value as? String, let letter = s.first {
                            wordOut[w] = [WordRule(letter: letter, baseLo: -1, baseHi: -1)]
                        } else if let arr = value as? [Any] {
                            if arr.count == 3, let s = arr[0] as? String, let letter = s.first,
                               let lo = arr[1] as? Int, let hi = arr[2] as? Int {
                                wordOut[w] = [WordRule(letter: letter, baseLo: lo, baseHi: hi - 1)]
                            } else {
                                var list: [WordRule] = []
                                for entry in arr {
                                    guard let e = entry as? [Any], e.count == 3,
                                          let s = e[0] as? String, let letter = s.first,
                                          let lo = e[1] as? Int, let hi = e[2] as? Int else { continue }
                                    list.append(WordRule(letter: letter, baseLo: lo, baseHi: hi))
                                }
                                if !list.isEmpty { wordOut[w] = list }
                            }
                        }
                    }
                    if !wordOut.isEmpty { surahOut[aid] = wordOut }
                }
                if !surahOut.isEmpty { rules[sid] = surahOut }
            }
        }

        var pages: [Int: [Int: Int]] = [:]
        if let pagesRaw = raw["pages"] as? [String: [String: Int]] {
            pages.reserveCapacity(pagesRaw.count)
            for (s, ayahs) in pagesRaw {
                guard let sid = Int(s) else { continue }
                var surahOut: [Int: Int] = [:]
                surahOut.reserveCapacity(ayahs.count)
                for (a, page) in ayahs {
                    guard let aid = Int(a) else { continue }
                    surahOut[aid] = page
                }
                pages[sid] = surahOut
            }
        }

        var legend: [LegendEntry] = []
        if let legendRaw = raw["legend"] as? [[String: String]] {
            for entry in legendRaw {
                guard let c = entry["c"]?.first, let ar = entry["ar"], let en = entry["en"] else { continue }
                legend.append(LegendEntry(letter: c, key: entry["k"] ?? String(c), arabic: ar, english: en))
            }
        }
        // The print's box lists its rules in its own order; the app shows every print's in ONE order.
        legend = sortedByRule(legend, key: \.key)

        var khilaf: [Int: Set<Int>] = [:]
        if let khilafRaw = raw["khilafMarkers"] as? [String: [Int]] {
            for (s, ayahs) in khilafRaw {
                guard let sid = Int(s) else { continue }
                khilaf[sid] = Set(ayahs)
            }
        }

        guard !rules.isEmpty || !pages.isEmpty else { return nil }
        return Pack(rules: rules, pages: pages, legend: legend, khilafMarkers: khilaf,
                    exactLetters: exactLetters)
    }

    /// The pre-solidpack loose-file path, kept as a fallback: a `Tajweed<name>.json.deflate`
    /// dropped into the bundle loads without a repack step (mirrors `BetaQiraatStore`).
    private static func looseJSON(_ name: String) -> Data? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json.deflate", subdirectory: "QiraahBeta")
            ?? Bundle.main.url(forResource: name, withExtension: "json.deflate", subdirectory: "Data/QiraahBeta")
            ?? Bundle.main.url(forResource: name, withExtension: "json.deflate"),
              let blob = try? Data(contentsOf: url) else { return nil }
        return inflate(blob)
    }

    private static func inflate(_ data: Data) -> Data? {
        let capacity = max(data.count * 12, 1 << 21)
        var out = Data()
        let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: capacity)
        defer { buffer.deallocate() }
        let written = data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) -> Int in
            guard let base = raw.bindMemory(to: UInt8.self).baseAddress else { return 0 }
            return compression_decode_buffer(buffer, capacity, base, data.count, nil, COMPRESSION_ZLIB)
        }
        guard written > 0 else { return nil }
        out.append(buffer, count: written)
        return out
    }
}

/// How strongly a riwayah's reading rules are drawn. They stand on the same line as the colours of its
/// print, and those are what tell the riwayah apart: drawn softer, the reading rules leave them standing
/// out. Full strength is a switch in the legend, for a reader who reads this riwayah alone.
enum ReadingRuleTone {
    /// How far a softened colour goes toward the text's own. Abu picked it from pictures of both (2026-12-25).
    static let softness: CGFloat = 0.45

    private static let lock = NSLock()
    private static var known: [UIColor: UIColor] = [:]
    private static var lightened: [Pair: UIColor] = [:]

    private struct Pair: Hashable {
        let colour: UIColor
        let accent: UIColor?
    }
    private static var knownColors: [Color: Color] = [:]

    /// `colour` softened, in light and in dark. One instance for one colour, so it can be compared and
    /// can key a cache. A grey stays as it is: it is the quietest colour already, and a grey moved
    /// toward the text's colour is a silent letter that no longer looks silent (1.5:1 against white
    /// text, from 2.1:1).
    static func soft(_ colour: UIColor) -> UIColor {
        lock.lock()
        defer { lock.unlock() }
        if let hit = known[colour] { return hit }
        let soft = UIColor { traits in
            let own = colour.resolvedColor(with: traits)
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            var tr: CGFloat = 0, tg: CGFloat = 0, tb: CGFloat = 0, ta: CGFloat = 0
            guard own.getRed(&r, green: &g, blue: &b, alpha: &a), max(r, g, b) - min(r, g, b) >= 0.06,
                  UIColor.label.resolvedColor(with: traits).getRed(&tr, green: &tg, blue: &tb, alpha: &ta) else { return own }
            return UIColor(red: r + (tr - r) * softness, green: g + (tg - g) * softness, blue: b + (tb - b) * softness, alpha: a)
        }
        known[colour] = soft
        return soft
    }

    /// `colour` lightened, for a word whose text is the same in both and only its tajweed differs: as pale as `soft`
    /// in the dark, and in the light only as pale as large Arabic can be and still be read (3:1 on white).
    static func light(_ colour: UIColor, beside accent: UIColor? = nil) -> UIColor {
        lock.lock()
        defer { lock.unlock() }
        let pair = Pair(colour: colour, accent: accent)
        if let hit = lightened[pair] { return hit }
        let light = UIColor { traits in
            let own = colour.resolvedColor(with: traits)
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            guard own.getRed(&r, green: &g, blue: &b, alpha: &a) else { return own }
            func toward(_ share: CGFloat) -> [CGFloat] { [r, g, b].map { $0 + (1 - $0) * share } }
            func contrastOnWhite(_ parts: [CGFloat]) -> CGFloat {
                let linear = parts.map { $0 <= 0.03928 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
                return 1.05 / (0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2] + 0.05)
            }
            var share = softness
            if let accent = accent?.resolvedColor(with: traits), sharesHue(own, accent) { share = 0.55 }
            if traits.userInterfaceStyle != .dark {
                while share > 0, contrastOnWhite(toward(share)) < 3 { share -= 0.05 }
            }
            let parts = toward(max(share, 0))
            return UIColor(red: parts[0], green: parts[1], blue: parts[2], alpha: a)
        }
        lightened[pair] = light
        return light
    }

    /// Two colours an eye takes for one at a glance: both of them colours, and near each other on the wheel.
    private static func sharesHue(_ one: UIColor, _ other: UIColor) -> Bool {
        let hues = [one, other].compactMap { colour -> CGFloat? in
            var hue: CGFloat = 0, saturation: CGFloat = 0, brightness: CGFloat = 0, alpha: CGFloat = 0
            guard colour.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha), saturation > 0.15 else { return nil }
            return hue
        }
        guard hues.count == 2 else { return false }
        let apart = abs(hues[0] - hues[1])
        return min(apart, 1 - apart) < 0.08
    }

    /// The same for a view. The text's own two colours pass through.
    static func soft(_ colour: Color) -> Color {
        if colour == .primary || colour == .secondary { return colour }
        lock.lock()
        if let hit = knownColors[colour] { lock.unlock(); return hit }
        lock.unlock()
        let soft = Color(soft(UIColor(colour)))
        lock.lock()
        knownColors[colour] = soft
        lock.unlock()
        return soft
    }
}

#endif
