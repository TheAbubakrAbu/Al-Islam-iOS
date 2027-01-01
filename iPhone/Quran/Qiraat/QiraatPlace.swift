#if os(iOS)
import SwiftUI

// One place of the Qiraat Explorer, worked out word by word (Abu, 2026-10-09: "qiraat explorer is
// messy and hard to understand and is laggy and is ugly").
//
// The explorer used to say each difference three times: the riwayat grouped by the whole set of words
// each one changes, the Quran.com reference's readings under that, and then every riwayah's whole ayah
// (twelve near-identical cards at 1:4, each repeating one changed word). What all three were circling
// is a SITE: one word, or a short run of words, of the Hafs ayah that some riwayah reads differently.
// A place is built here as its sites, each with every way it is read, who reads it each way, and what
// the reading means where the reference says.
//
// Everything in this file runs off the main thread (the explorer's build task): the resolver, the
// alignment, the tajweed packs and the readings table are lock-guarded, and nothing here reads
// `Settings.shared`.

// MARK: - Alignment units

/// One riwayah against Hafs, cut into the units the word diff pairs them by: a word both read alike
/// once folded (the print may still flag it as read differently), or the gap between two such words.
enum QiraatAlignment {
    struct Unit: Equatable {
        /// Hafs token indices over the change's Hafs text; empty where the riwayah adds words.
        let hafs: Range<Int>
        /// Riwayah token indices over the change's riwayah text; empty where it drops words.
        let riwayah: Range<Int>
        /// Whether the unit counts as a difference under the tier: what earns a word its card.
        let isChange: Bool
        /// Whether it differs at all, down to one letter's marks: what a riwayah is shown reading
        /// once the word has a card (Nafi's يُكَذِّبُونَ at 2:10 is a letter-level change in Warsh's
        /// print, and a word-level one in ad-Duri's; both read it so).
        let differs: Bool
    }

    static func units(of change: QiraatChange, everyDifference: Bool) -> [Unit] {
        var hafsAny = Set(change.hafsWords)
        var riwayahAny = Set(change.riwayahWords)
        if everyDifference {
            hafsAny.formUnion(change.saidHafs)
            riwayahAny.formUnion(change.saidRiwayah)
        }
        let hafsCounted = everyDifference ? hafsAny : change.hafsWordLevel
        let riwayahCounted = everyDifference ? riwayahAny : change.riwayahWordLevel
        var units: [Unit] = []
        var h = 0
        var r = 0
        func gap(to hafsEnd: Int, _ riwayahEnd: Int) {
            guard hafsEnd > h || riwayahEnd > r else { return }
            let hafs = h..<hafsEnd
            let riwayah = r..<riwayahEnd
            units.append(Unit(hafs: hafs, riwayah: riwayah,
                              isChange: hafs.contains(where: hafsCounted.contains) || riwayah.contains(where: riwayahCounted.contains),
                              differs: hafs.contains(where: hafsAny.contains) || riwayah.contains(where: riwayahAny.contains)))
        }
        for (hafsIndex, riwayahIndex) in change.diff.pairs.sorted(by: { $0.key < $1.key }) {
            gap(to: hafsIndex, riwayahIndex)
            units.append(Unit(hafs: hafsIndex..<(hafsIndex + 1), riwayah: riwayahIndex..<(riwayahIndex + 1),
                              isChange: hafsCounted.contains(hafsIndex) || riwayahCounted.contains(riwayahIndex),
                              differs: hafsAny.contains(hafsIndex) || riwayahAny.contains(riwayahIndex)
                                || leans(change.diff.riwayah[riwayahIndex].text, unlike: change.diff.hafs[hafsIndex].text)))
            h = hafsIndex + 1
            r = riwayahIndex + 1
        }
        gap(to: change.diff.hafs.count, change.diff.riwayah.count)
        return units
    }

    /// The words (or runs of them) the riwayah says as Hafs does and its print writes another way.
    static func spelledOnly(_ change: QiraatChange) -> [Unit] {
        units(of: change, everyDifference: true).filter { unit in
            !unit.differs && !unit.hafs.isEmpty && !unit.riwayah.isEmpty
                && written(change.diff.hafs, unit.hafs) != written(change.diff.riwayah, unit.riwayah)
        }
    }

    static func written(_ tokens: [QiraatWordDiff.Token], _ range: Range<Int>) -> String {
        range.compactMap { tokens.indices.contains($0) ? QiraatChange.written(tokens[$0].text) : nil }.filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// Whether the riwayah inclines a vowel of the word toward "eh" (imalah, taqlil) where Hafs does not. The
    /// prints colour that apart from a word read differently, since it runs through a whole reading: under Real
    /// Differences it earns a word no card, but on a word that has one, Hamzah's مُوسٜىٰ is not Hafs's مُوسَىٰ, and 993 cards had
    /// listed him and others as reading with Hafs (2026-12-15).
    static func leans(_ word: String, unlike hafs: String) -> Bool { lean(word) != nil && lean(hafs) == nil }

    /// How far the word's vowel leans, as `QiraatLetters.Sign` has it, or nil for one that does not.
    static func lean(_ word: String) -> UInt32? {
        // The two dots a lean is written with, before the word is taken apart to see what the dot says.
        guard word.utf16.contains(where: { $0 == 0x065C || $0 == 0x06EA }) else { return nil }
        return QiraatLetters.letters(of: word).lazy.compactMap(\.dot).first { $0 == QiraatLetters.Sign.lean || $0 == QiraatLetters.Sign.slightLean }
    }
}

// MARK: - The model

/// One riwayah at the place: its text resolved through Hafs and diffed against it.
struct QiraatPlaceSide: Identifiable {
    let tag: String
    /// Nil: the riwayah does not number this ayah on its own (the basmalah in the Madani count).
    let resolved: ResolvedQiraahText?
    let change: QiraatChange?
    /// Where this Hafs ayah's words start in `change.hafsText` (a joined span's earlier ayahs first).
    let hafsBase: Int

    var id: String { tag.isEmpty ? "Hafs" : tag }
}

/// One way a site is read, and the riwayat that read it so.
struct QiraatSiteReading: Identifiable, Equatable {
    let id: Int
    /// The words as read, stop signs dropped; "" when the riwayah reads none of the site's words.
    let text: String
    /// Whose print the words come from, for the face they are set in (the prints mark differently).
    let fontTag: String
    /// Riwayah tags in the classical order; "" is Hafs, and its group is always first.
    var tags: [String]
    var english = ""
    var transliteration = ""
    /// The UTF-16 ranges of `text` to set in the accent: the letters that differ, in Hafs's reading as in the others
    /// (Abu, 2026-12-30: "you only highlight one, highlight both"). In a riwayah's own words they are the letters its
    /// print marks, or, where it marks none, those the two words disagree on; in Hafs's, the letters all of theirs
    /// answer to. Nil where nothing says which (a riwayah without print letters): the reading whole.
    var letters: [NSRange]? = nil
    /// Where the text is the same and only the tajweed differs, each in its rule's color.
    var rules: [QiraatTint.Rule] = []
    /// The reference's word on the reading's form ("This is a passive form IV verb."), or "".
    var explanation = ""
    /// Its form and root as the reference files them, or "".
    var form = ""
    /// Each changed word's own rules from the reading's print (a joined mim, a lengthened pronoun ha,
    /// an imalah), word by word: what the reference, which notes one juncture, leaves unsaid (Abu,
    /// 2026-12-09: "not each change in qiraah is mentioned for each word").
    var notes: [QiraatSiteNote] = []
    /// The reading's letters as they sound (`QiraatLetters.sound`), with what its print colours and does
    /// not write (Hisham's قِيلَ): what tells one reading from another.
    var sound: [QiraatLetters.Key] = []

    var isHafs: Bool { tags.contains(Settings.Riwayah.hafsTag) }
    /// The site's first reading: Hafs's words, read so by Hafs and by every riwayah grouped with him
    /// (Compare Two renames the groups by side and keeps the ids).
    var readsAsHafs: Bool { id == 0 }
    /// What it wears, once the letters that differ are known.
    var tint: QiraatTint.Spec? { letters.map { QiraatTint.Spec(letters: $0, rules: rules) } }
    /// The same text as Hafs, recited by another rule.
    var isOnlyTajweed: Bool { !readsAsHafs && letters?.isEmpty == true && !rules.isEmpty }
}

extension QiraatSiteReading {
    /// Wears what each of `specs` marks; with nothing to go by, the letters are not known.
    mutating func wear(_ specs: [QiraatTint.Spec]?) {
        let all = QiraatPlaceBuilder.normalized((specs ?? []).reduce(into: QiraatTint.Spec()) { total, spec in
            total.letters += spec.letters
            total.rules += spec.rules
        })
        letters = specs == nil ? nil : all.letters
        rules = all.rules
    }
}

/// One rule a reading's print colours on one of its changed words.
struct QiraatSiteNote: Identifiable, Equatable {
    /// The word as the reading has it, stop signs dropped.
    let word: String
    /// The print legend's rule key (`QiraahTajweedStore.shortDescriptions`).
    let key: String

    var id: String { word + "|" + key }

    /// What the rule does, without the legend line's closing full stop.
    var text: String {
        let line = QiraahTajweedStore.shortDescriptions[key] ?? QiraatLetters.Unwritten(rawValue: key)?.text ?? ""
        return line.hasSuffix(".") ? String(line.dropLast()) : line
    }
}

/// A word, or a short run of words, of the Hafs ayah that some riwayah reads differently.
struct QiraatSite: Identifiable {
    /// Token indices of the Hafs ayah (its own text, never a joined span's). Includes the words
    /// either side of a word some riwayah adds or drops, so every reading has words to stand on.
    let range: ClosedRange<Int>
    /// Hafs's reading first (with every riwayah that reads as Hafs here), then the others.
    var readings: [QiraatSiteReading]
    /// Per riwayah that reads the site differently: the Hafs tokens it changes (local to the ayah)...
    var changedHafs: [String: [Int]]
    /// ...and its own tokens that do the changing (over its whole text), for the tints.
    var changedRiwayah: [String: [Int]]
    /// Per riwayah: Hafs token (local) -> its own token, for the words both read alike inside the site.
    var aligned: [String: [Int: Int]]
    /// "Differs in sense" and the like, from the reference.
    var caption: String?
    /// The reference's own category code the caption is read from ("A", "BM"): the header's chips
    /// explain each part of it (`QiraatSiteTerm`).
    var category: String?
    var note = ""
    /// What the word means in English, where the readings are one word said two ways and no row explains them.
    var sameWord: String?
    /// The reference's row for it among the ayah's own (`QiraatVariantsStore.junctures`).
    var row: Int?

    var id: Int { range.lowerBound }

    /// Everyone reads the same text here, each by the tajweed of his own reading.
    var isOnlyTajweed: Bool { readings.count > 1 && readings.dropFirst().allSatisfy { !$0.rules.isEmpty && $0.letters?.isEmpty == true } }

    func reading(of tag: String) -> QiraatSiteReading? {
        readings.first { $0.tags.contains(tag) }
    }

    /// The reference renders every reading here alike (or not at all): its English is said once.
    var sharedEnglish: String? {
        let renderings = Set(readings.map(\.english))
        guard renderings.count == 1, let only = renderings.first, !only.isEmpty else { return nil }
        return only
    }

    /// The reference files the readings under one sense ("B") yet renders them in different English,
    /// each form translated word for word (43:19: "Did they witness their creation?" against "Were
    /// they shown their creation?"). The meaning is then said ONCE, as the first reading's, and each
    /// reading keeps its form note instead (Abu, 2026-12-09: "it doesn't change the meaning at all ...
    /// why are there different translations?"). 37 of the reference's 943 one-sense junctures.
    var oneMeaning: String? {
        guard category?.first == "B", sharedEnglish == nil else { return nil }
        let first = readings.first(where: { !$0.english.isEmpty })?.english ?? ""
        return first.isEmpty ? nil : first
    }
}

/// Everything the explorer shows at one Hafs ayah.
struct QiraatPlace {
    let surah: Int
    let hafsAyah: Int
    let everyDifference: Bool
    let hafsText: String
    let hafsTokens: [QiraatWordDiff.Token]
    let english: String
    /// The compared riwayat in the order asked (Hafs excluded: it is the reference).
    let sides: [QiraatPlaceSide]
    let sites: [QiraatSite]
    /// Riwayat with one reciter's recording of this verse both ways.
    let audioTags: [String]
    /// The reference has readings for this ayah, so its full page has something to show.
    let hasReference: Bool
    /// What the Hafs card tints: every word some riwayah changes, as the letters that differ where
    /// the riwayah's print marks them and whole otherwise (`QiraatPlaceBuilder.tints`).
    var hafsTint: QiraatTint.Spec = .none
    /// Per riwayah, what its whole-ayah card tints: its changed words, as its print's letters or whole.
    var riwayahTints: [String: QiraatTint.Spec] = [:]
    /// Every madd of the ayah, reader by reader (Hafs is ""), each found in his own text.
    var madds: [String: [QiraatMaddSpot]] = [:]
    /// Every other rule of the readings in the ayah, reader by reader, each found in his own text.
    var rules: [String: QiraatRuleSpots] = [:]
    /// Riwayat whose own text is not shown (the beta twelve, while they are off) and that the reference
    /// names on these sites, in its spelling.
    var referenceTags: [String] = []
    /// The words everyone says alike and some print writes another way, and those letters in each whole text.
    var spellings: [QiraatSpelling] = []
    var spelled: [String: [NSRange]] = [:]

    /// Whose threads the ayah's picture draws: everyone with a text here, and those the reference speaks for
    /// at every site (on the others he would be drawn beside Hafs on nobody's word).
    var threadTags: [String] {
        [Settings.Riwayah.hafsTag] + sides.filter { $0.change != nil }.map(\.tag)
            + referenceTags.filter { tag in sites.allSatisfy { $0.reading(of: tag) != nil } }
    }

    var key: String { "\(surah):\(hafsAyah)" }

    /// Every Hafs word some riwayah changes (the words; `hafsTint` is what the card draws).
    var hafsTinted: Set<Int> {
        Set(sites.flatMap { $0.changedHafs.values.joined() })
    }

    /// The words of `tag`'s own text that differ from Hafs here.
    func tinted(_ tag: String) -> Set<Int> {
        Set(sites.flatMap { $0.changedRiwayah[tag] ?? [] })
    }

    /// What `tag`'s whole-ayah card tints.
    func tint(_ tag: String) -> QiraatTint.Spec {
        riwayahTints[tag] ?? .none
    }

    /// What a whole text ("" is Hafs's) wears under a tier: with every mark counted, the letters only written otherwise too.
    func worn(_ tag: String, tier: QiraatTier) -> QiraatTint.Spec {
        var spec = tag.isEmpty ? hafsTint : tint(tag)
        if tier == .marks { spec.spelled = spelled[tag] ?? [] }
        return spec
    }

    func side(_ tag: String) -> QiraatPlaceSide? {
        sides.first { $0.tag == tag }
    }

    /// Riwayat that read some site of this ayah differently, in order.
    var differingTags: [String] {
        sides.map(\.tag).filter { tag in sites.contains { $0.changedHafs[tag] != nil || $0.changedRiwayah[tag] != nil } }
    }

    /// Riwayat with a text here that changes none of it.
    var alikeTags: [String] {
        let differing = Set(differingTags)
        return sides.filter { $0.resolved != nil && !differing.contains($0.tag) }.map(\.tag)
    }

    /// Riwayat that do not number this ayah on its own.
    var unavailableTags: [String] {
        sides.filter { $0.resolved == nil }.map(\.tag)
    }
}

/// A word that sounds the same in two prints, each of which writes it its own way.
struct QiraatSpelling: Identifiable, Equatable {
    struct Form: Equatable {
        let text: String
        /// Whose print it is from, for the face it is set in.
        let fontTag: String
        var tags: [String]
        /// The letters written otherwise, in UTF-16 over `text`.
        var letters: [NSRange] = []
    }

    /// The Hafs words it stands at.
    let range: ClosedRange<Int>
    /// Hafs's own first, or Compare Two's two sides.
    let forms: [Form]

    var id: Int { range.lowerBound * 1_000 + range.upperBound }
}

/// Two riwayat at one place, read against each other rather than against Hafs.
struct QiraatDuelPlace {
    let a: String
    let b: String
    let place: QiraatPlace
    /// The sites where the two read differently, each with exactly their two readings.
    let sites: [QiraatSite]
    /// What each side's text tints where the two part ways (`QiraatPlaceBuilder.duel`).
    let aTint: QiraatTint.Spec
    let bTint: QiraatTint.Spec
    /// The words the two say alike and write differently.
    var spellings: [QiraatSpelling] = []
    /// Their letters in each side's whole text.
    var spelled: [String: [NSRange]] = [:]

    /// A side's whole text: Hafs's own ayah, or the riwayah's text aligned to it.
    func text(_ tag: String) -> (text: String, tokens: [QiraatWordDiff.Token])? {
        if tag.isEmpty { return (place.hafsText, place.hafsTokens) }
        guard let change = place.side(tag)?.change else { return nil }
        return (change.riwayahText, change.diff.riwayah)
    }

    /// What a side's whole text wears under a tier.
    func worn(_ tag: String, tier: QiraatTier) -> QiraatTint.Spec {
        var spec = tag == a ? aTint : bTint
        if tier == .marks { spec.spelled = spelled[tag] ?? [] }
        return spec
    }

    func resolved(_ tag: String) -> ResolvedQiraahText? {
        tag.isEmpty ? nil : place.side(tag)?.resolved
    }

    func isAvailable(_ tag: String) -> Bool {
        tag.isEmpty || place.side(tag)?.resolved != nil
    }
}

// MARK: - Building a place

enum QiraatPlaceBuilder {
    /// Everything one place shows. `tags` are the riwayat compared (Hafs excluded). `annotate` adds
    /// the reference's meanings and the recordings, which the duel's place finder does not need.
    static func build(surah: Int, hafsAyah: Int, tags: [String], everyDifference: Bool,
                      quranData: QuranData, annotate: Bool = true) async -> QiraatPlace {
        let ayah = quranData.ayah(surah: surah, ayah: hafsAyah)
        let hafsText = ayah?.rawArabicText(surahId: surah, qiraahOverride: "") ?? ""
        let hafsTokens = QiraatWordDiff.tokens(of: hafsText)
        let sides = await Self.sides(surah: surah, hafsAyah: hafsAyah, tags: tags, quranData: quranData)
        var sites = Self.sites(hafsTokens: hafsTokens, sides: sides, everyDifference: everyDifference)
        var hasReference = false
        var audioTags: [String] = []
        if annotate {
            hasReference = Self.annotate(&sites, surah: surah, hafsAyah: hafsAyah)
            if QiraatVariantAudioStore.isBundled {
                audioTags = tags.filter { QiraatVariantAudioStore.shared.pair(tag: $0, surah: surah, ayah: hafsAyah) != nil }
            }
        }
        let referenceTags = annotate ? Self.addUnshown(&sites, surah: surah, hafsAyah: hafsAyah, hafsTokens: hafsTokens, shown: tags) : []
        var tints = Self.tints(hafsText: hafsText, hafsTokens: hafsTokens, sides: sides, sites: sites)
        // The words only the reference's readers read otherwise: no text of theirs is here, so the card's own letters.
        for site in sites where site.changedHafs.isEmpty && site.changedRiwayah.isEmpty {
            add(standing(site, in: hafsText, hafsTokens: hafsTokens), to: &tints.hafs)
        }
        tints.hafs = normalized(tints.hafs)
        var place = QiraatPlace(surah: surah, hafsAyah: hafsAyah, everyDifference: everyDifference,
                           hafsText: hafsText, hafsTokens: hafsTokens, english: ayah?.textEnglishSaheeh ?? "",
                           sides: sides, sites: sites, audioTags: audioTags, hasReference: hasReference,
                           hafsTint: tints.hafs, riwayahTints: tints.riwayah,
                           madds: annotate ? QiraatMaddSpot.spots(hafsTokens: hafsTokens, sides: sides) : [:],
                           rules: annotate ? QiraatRuleFinder.spots(hafsTokens: hafsTokens, sides: sides, sites: sites) : [:],
                           referenceTags: referenceTags)
        if everyDifference, annotate {
            (place.spellings, place.spelled) = spellings(hafsText: hafsText, hafsTokens: hafsTokens, sides: sides)
        }
        return place
    }

    /// Each riwayah resolved and diffed against Hafs, side by side on every core: the first place in
    /// a surah aligns it for each riwayah (about 7 ms a riwayah, optimized) and inflates any tajweed
    /// pack not yet read, which one after another held the first place back for most of a second.
    static func sides(surah: Int, hafsAyah: Int, tags: [String], quranData: QuranData) async -> [QiraatPlaceSide] {
        // Hafs's side of the alignment serves every riwayah: built once here, before the fan-out,
        // rather than by each child at the same moment.
        if let first = tags.first {
            _ = QiraahComparison.alignment(surahID: surah, tag: first, quranData: quranData)
        }
        return await withTaskGroup(of: (Int, QiraatPlaceSide).self) { group in
            for (index, tag) in tags.enumerated() {
                group.addTask {
                    (index, side(tag: tag, surah: surah, hafsAyah: hafsAyah, quranData: quranData))
                }
            }
            var ordered = [QiraatPlaceSide?](repeating: nil, count: tags.count)
            for await (index, side) in group { ordered[index] = side }
            return ordered.compactMap { $0 }
        }
    }

    static func side(tag: String, surah: Int, hafsAyah: Int, quranData: QuranData) -> QiraatPlaceSide {
        guard let resolved = QiraahAyahResolver.resolve(surahNumber: surah, ayahNumber: hafsAyah,
                                                        anchorHafsAyah: hafsAyah, optionTag: tag, clean: false) else {
            return QiraatPlaceSide(tag: tag, resolved: nil, change: nil, hafsBase: 0)
        }
        let change = QiraatChange.at(tag: tag, surah: surah, hafsAyah: hafsAyah, resolved: resolved, quranData: quranData)
        return QiraatPlaceSide(tag: tag, resolved: resolved, change: change, hafsBase: change.hafsStartByAyah[hafsAyah] ?? 0)
    }

    // MARK: Sites

    /// A unit in the ayah's own coordinates.
    private struct LocalUnit {
        /// The Hafs tokens the unit covers (clipped to the ayah); empty for added words.
        let hafs: ClosedRange<Int>?
        /// Added words: the position they sit before (0...count).
        let insertion: Int?
        /// The tokens a site around this unit must cover: added and dropped words take the words
        /// either side with them.
        let site: ClosedRange<Int>
        let riwayah: Range<Int>
        /// Counts under the tier: forms sites.
        let isChange: Bool
        /// Differs at all: decides what a riwayah reads inside a site.
        let differs: Bool

        func isInside(_ range: ClosedRange<Int>, count: Int) -> Bool {
            if let hafs { return hafs.overlaps(range) }
            guard let at = insertion else { return false }
            return (range.lowerBound < at && at <= range.upperBound)
                || (at == 0 && range.lowerBound == 0)
                || (at == count && range.upperBound == count - 1)
        }
    }

    private static func localUnits(_ side: QiraatPlaceSide, count: Int, everyDifference: Bool) -> [LocalUnit] {
        guard let change = side.change, count > 0 else { return [] }
        let base = side.hafsBase
        var out: [LocalUnit] = []
        for unit in QiraatAlignment.units(of: change, everyDifference: everyDifference) {
            if unit.hafs.isEmpty {
                // Words the riwayah adds belong to this ayah when they sit inside it, or open the
                // span (between two ayahs of a joined span they go with the earlier one).
                let at = unit.hafs.lowerBound - base
                guard (1...count).contains(at) || (at == 0 && base == 0) else { continue }
                out.append(LocalUnit(hafs: nil, insertion: at, site: max(at - 1, 0)...min(at, count - 1),
                                     riwayah: unit.riwayah, isChange: unit.isChange, differs: unit.differs))
            } else {
                let lo = unit.hafs.lowerBound - base
                let hi = unit.hafs.upperBound - 1 - base
                guard hi >= 0, lo < count else { continue }
                let hafs = max(lo, 0)...min(hi, count - 1)
                let dropped = unit.riwayah.isEmpty && unit.differs
                let site = dropped ? max(lo - 1, 0)...min(hi + 1, count - 1) : hafs
                out.append(LocalUnit(hafs: hafs, insertion: nil, site: site, riwayah: unit.riwayah,
                                     isChange: unit.isChange, differs: unit.differs))
            }
        }
        return out
    }

    private static func merged(_ ranges: [ClosedRange<Int>]) -> [ClosedRange<Int>] {
        var out: [ClosedRange<Int>] = []
        for range in ranges.sorted(by: { $0.lowerBound < $1.lowerBound }) {
            if let last = out.last, range.lowerBound <= last.upperBound {
                out[out.count - 1] = last.lowerBound...max(last.upperBound, range.upperBound)
            } else {
                out.append(range)
            }
        }
        return out
    }

    /// The word as a reading shows it: stop signs belong to the print's pauses, not the reading.
    private static func shown(_ word: String) -> String {
        QiraatTint.withoutStopSigns(word).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func sites(hafsTokens: [QiraatWordDiff.Token], sides: [QiraatPlaceSide], everyDifference: Bool) -> [QiraatSite] {
        let count = hafsTokens.count
        guard count > 0 else { return [] }
        let perSide = sides.map { side in (side, localUnits(side, count: count, everyDifference: everyDifference)) }

        var ranges = merged(perSide.flatMap { $0.1.filter(\.isChange).map(\.site) })
        guard !ranges.isEmpty else { return [] }
        // A gap is one unit. A site that cuts through one (any riwayah's, counted or not) grows over
        // all of it, or that riwayah's reading would carry words the Hafs side does not show.
        var grew = true
        while grew {
            grew = false
            for (_, units) in perSide {
                for unit in units {
                    guard let hafs = unit.hafs, hafs.count > 1 else { continue }
                    for index in ranges.indices where hafs.overlaps(ranges[index]) {
                        let union = min(hafs.lowerBound, ranges[index].lowerBound)...max(hafs.upperBound, ranges[index].upperBound)
                        if union != ranges[index] {
                            ranges[index] = union
                            grew = true
                        }
                    }
                }
            }
            if grew { ranges = merged(ranges) }
        }

        let order = Dictionary(uniqueKeysWithValues: Settings.Riwayah.allOptions.map { ($0.tag, $0.order) })
        var sites: [QiraatSite] = []
        for range in ranges {
            let hafsWords = range.map { shown(hafsTokens[$0].text) }.filter { !$0.isEmpty }.joined(separator: " ")
            // By the sound, not the spelling: Qalun's print writes a long alef on a dotted ya, and stood apart
            // from those who read exactly as he does.
            let hafsKey = QiraatLetters.sound(hafsWords)
            var readings = [QiraatSiteReading(id: 0, text: hafsWords, fontTag: Settings.Riwayah.hafsTag,
                                              tags: [Settings.Riwayah.hafsTag], sound: hafsKey)]
            var groupOfKey: [[QiraatLetters.Key]: Int] = [hafsKey: 0]
            var changedHafs: [String: [Int]] = [:]
            var changedRiwayah: [String: [Int]] = [:]
            var aligned: [String: [Int: Int]] = [:]

            for (side, units) in perSide {
                guard let change = side.change else { continue }
                let inside = units.filter { $0.isInside(range, count: count) }
                var pairs: [Int: Int] = [:]
                for unit in inside where !unit.differs {
                    if let hafs = unit.hafs, hafs.count == 1, unit.riwayah.count == 1 {
                        pairs[hafs.lowerBound] = unit.riwayah.lowerBound
                    }
                }
                if !pairs.isEmpty { aligned[side.tag] = pairs }

                // The tier chose the site; inside it, every riwayah reads what its text says.
                let changes = inside.filter(\.differs)
                guard !changes.isEmpty else {
                    readings[0].tags.append(side.tag)
                    continue
                }
                let ownTokens = Array(Set(inside.flatMap { Array($0.riwayah) })).sorted()
                let changedTokens = Set(changes.flatMap { Array($0.riwayah) })
                // The reading's words, and, for a print with letters, what to accent in them: the
                // marked letters of each changed word (whole where it marks none); a neighbour the
                // site took along stays plain. `shown` drops only stop signs, which are no cluster,
                // so the pack's cluster extents hold on the shown word.
                var text = ""
                var spec = QiraatTint.Spec()
                var key: [QiraatLetters.Key] = []
                var unwritten: [QiraatSiteNote] = []
                let hafsOf = Dictionary(uniqueKeysWithValues: changes.compactMap { unit in
                    unit.hafs.flatMap { hafs in hafs.count == 1 && unit.riwayah.count == 1 ? (unit.riwayah.lowerBound, hafs.lowerBound) : nil }
                })
                for token in ownTokens where change.diff.riwayah.indices.contains(token) {
                    let word = shown(change.diff.riwayah[token].text)
                    guard !word.isEmpty else { continue }
                    if !text.isEmpty { text += " " }
                    if let hafs = hafsOf[token], let colour = change.unwritten(word, at: hafs + side.hafsBase) {
                        key += colour.sound(word)
                        unwritten.append(QiraatSiteNote(word: word, key: colour.rawValue))
                    } else {
                        key += QiraatLetters.sound(word)
                    }
                    let at = text.utf16.count
                    if change.hasPrintLetters, changedTokens.contains(token) {
                        let rule = change.tajweedRule(token)
                        spec.mark(ownWordLetters(change, token: token, word: word, rule: rule) ?? [NSRange(location: 0, length: word.utf16.count)],
                                  at: at, rule: rule, tag: side.tag)
                    }
                    text += word
                }
                if key == hafsKey {
                    // The print flags it, but the words come out as Hafs's: nothing to show apart.
                    readings[0].tags.append(side.tag)
                    continue
                }
                changedHafs[side.tag] = changes.compactMap(\.hafs).flatMap { Array($0) }.sorted()
                changedRiwayah[side.tag] = changes.flatMap { Array($0.riwayah) }.sorted()
                if let at = groupOfKey[key] {
                    readings[at].tags.append(side.tag)
                } else {
                    groupOfKey[key] = readings.count
                    var notes = unwritten
                    for token in changedTokens.sorted() where change.diff.riwayah.indices.contains(token) {
                        let word = shown(change.diff.riwayah[token].text)
                        for ruleKey in QiraahTajweedStore.sortedByRule(change.riwayahRuleKeys[token] ?? [], key: { $0 })
                        where QiraahTajweedStore.shortDescriptions[ruleKey] != nil {
                            notes.append(QiraatSiteNote(word: word, key: ruleKey))
                        }
                    }
                    readings.append(QiraatSiteReading(id: readings.count, text: text, fontTag: side.tag, tags: [side.tag],
                                                      letters: change.hasPrintLetters && !spec.isEmpty ? spec.letters : nil,
                                                      rules: spec.rules, notes: notes, sound: key))
                }
            }

            func rank(_ tag: String) -> Int { order[tag] ?? 99 }
            for index in readings.indices { readings[index].tags.sort { rank($0) < rank($1) } }
            let others = readings.dropFirst().sorted { rank($0.tags.first ?? "") < rank($1.tags.first ?? "") }
            guard !others.isEmpty else { continue }
            var site = QiraatSite(range: range, readings: [readings[0]] + others, changedHafs: changedHafs,
                                  changedRiwayah: changedRiwayah, aligned: aligned)
            // Hafs's word wears the letters every other reading answers to, each carried from the print it is shown in.
            let carried = others.compactMap { reading in
                perSide.first { $0.0.tag == reading.fontTag }.flatMap { hafsReadingMarks(site, from: $0.0, hafsTokens: hafsTokens) }
            }
            if !carried.isEmpty { site.readings[0].wear(carried) }
            sites.append(site)
        }
        return sites
    }

    // MARK: The reference

    /// Each site's meanings from the Quran.com qiraat reference: the juncture whose words overlap the
    /// site, or the only one when the ayah has one of each. Returns whether the ayah has any.
    @discardableResult
    static func annotate(_ sites: inout [QiraatSite], surah: Int, hafsAyah: Int) -> Bool {
        let variants = QiraatVariantsStore.shared
        let junctures = variants.junctures(surah: surah, ayah: hafsAyah)
        defer { giveMeaning(&sites, surah: surah, hafsAyah: hafsAyah) }
        guard !junctures.isEmpty else { return false }
        let key = "\(surah):\(hafsAyah)"
        var used = Set<Int>()
        // A juncture the reference's builder could not place (its range -1) still names its words:
        // the site that reads one of them takes it. 43:19's عِبَادُ / عِنۡدَ came out bare (2026-12-09).
        func folded(_ text: String) -> Set<String> {
            Set(QiraatWordDiff.tokens(of: text).map(\.folded).filter { $0.count > 1 })
        }
        func readsWordsOf(_ juncture: QiraatVariantsStore.Juncture, _ site: QiraatSite) -> Bool {
            let siteWords = site.readings.reduce(into: Set<String>()) { $0.formUnion(folded($1.text)) }
            return juncture.readings.contains { !folded($0.text).isDisjoint(with: siteWords) }
        }
        for index in sites.indices {
            let range = sites[index].range
            let overlapping = junctures.first { juncture in
                !used.contains(juncture.id) && juncture.segments.contains { segment in
                    segment.key == key && (segment.range?.overlaps(range) ?? false)
                }
            }
            let unplaced = overlapping == nil ? junctures.first { juncture in
                !used.contains(juncture.id)
                    && !juncture.segments.contains { $0.key == key && $0.range != nil }
                    && readsWordsOf(juncture, sites[index])
            } : nil
            guard let juncture = overlapping ?? unplaced ?? (sites.count == 1 && junctures.count == 1 ? junctures.first : nil) else { continue }
            used.insert(juncture.id)
            sites[index].row = juncture.id
            describe(&sites[index], by: juncture)
        }
        return true
    }

    /// The riwayat whose own text is not shown (the beta twelve, while they are off), on the words the
    /// reference gives them: a place names all twenty whichever texts are on, and a word only they read
    /// differently has its card. One riwayah against another (`duel`) stays between the two.
    private static func addUnshown(_ sites: inout [QiraatSite], surah: Int, hafsAyah: Int,
                                   hafsTokens: [QiraatWordDiff.Token], shown tags: [String]) -> [String] {
        guard tags.count > 2 else { return [] }
        let known = Set(tags + [Settings.Riwayah.hafsTag])
        let others = Settings.Riwayah.allOptions.sorted { $0.order < $1.order }.map(\.tag).filter { !known.contains($0) }
        let variants = QiraatVariantsStore.shared
        let rows = variants.junctures(surah: surah, ayah: hafsAyah)
        guard !others.isEmpty, !rows.isEmpty else { return [] }
        var named = Set<String>()

        func add(_ tag: String, reading own: QiraatVariantsStore.Reading, to site: inout QiraatSite, row: QiraatVariantsStore.Juncture) {
            named.insert(tag)
            let at = site.readings.firstIndex { reading in
                reading.tags.contains { variants.reading(in: row, followedBy: $0)?.id == own.id }
            }
            if let at {
                site.readings[at].tags.append(tag)
            } else {
                var reading = QiraatSiteReading(id: (site.readings.map(\.id).max() ?? 0) + 1, text: own.text,
                                                fontTag: Settings.Riwayah.hafsTag, tags: [tag], sound: QiraatLetters.sound(own.text))
                describe(&reading, by: own)
                // Only the reference's words for it: the two spellings say which letters part.
                let marks = QiraatTint.marks(site.readings[0].text, own.text, tag: tag)
                reading.wear([marks.other])
                site.readings[0].wear([site.readings[0].tint ?? .none, marks.one])
                site.readings.append(reading)
            }
        }

        for index in sites.indices {
            guard let row = sites[index].row, rows.indices.contains(row) else { continue }
            for tag in others {
                guard let own = variants.reading(in: rows[row], followedBy: tag) else { continue }
                add(tag, reading: own, to: &sites[index], row: rows[row])
            }
        }
        let taken = Set(sites.compactMap(\.row))
        for row in rows where !taken.contains(row.id) {
            let ranges = row.segments.filter { $0.key == "\(surah):\(hafsAyah)" }.compactMap(\.range)
            guard let standard = variants.reading(in: row, followedBy: Settings.Riwayah.hafsTag),
                  others.contains(where: { variants.reading(in: row, followedBy: $0).map { $0.id != standard.id } ?? false }),
                  let low = ranges.map(\.lowerBound).min(), let high = ranges.map(\.upperBound).max(),
                  high < hafsTokens.count, !sites.contains(where: { $0.range.overlaps(low...high) }) else { continue }
            let words = (low...high).map { shown(hafsTokens[$0].text) }.filter { !$0.isEmpty }.joined(separator: " ")
            var site = QiraatSite(range: low...high, readings: [
                QiraatSiteReading(id: 0, text: words, fontTag: Settings.Riwayah.hafsTag, tags: [Settings.Riwayah.hafsTag] + tags,
                                  sound: QiraatLetters.sound(words)),
            ], changedHafs: [:], changedRiwayah: [:], aligned: [:])
            site.row = row.id
            describe(&site, by: row)
            for tag in others {
                guard let own = variants.reading(in: row, followedBy: tag) else { continue }
                if own.id == standard.id {
                    named.insert(tag)
                    site.readings[0].tags.append(tag)
                } else {
                    add(tag, reading: own, to: &site, row: row)
                }
            }
            sites.append(site)
        }
        let order = Dictionary(uniqueKeysWithValues: Settings.Riwayah.allOptions.map { ($0.tag, $0.order) })
        for site in sites.indices {
            for reading in sites[site].readings.indices {
                sites[site].readings[reading].tags.sort { order[$0] ?? 99 < order[$1] ?? 99 }
            }
        }
        sites.sort { $0.range.lowerBound < $1.range.lowerBound }
        return others.filter(named.contains)
    }

    private static func describe(_ reading: inout QiraatSiteReading, by row: QiraatVariantsStore.Reading?) {
        reading.english = row?.english ?? ""
        reading.transliteration = row?.transliteration ?? ""
        reading.explanation = QiraatVariantsStore.cleanedExplanation(row?.explanation ?? "")
        reading.form = [row?.grammaticalForm ?? "", row?.rootLetters ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// What a row of the reference says of a site: its caption and note, and each reading's own English.
    private static func describe(_ site: inout QiraatSite, by juncture: QiraatVariantsStore.Juncture) {
        site.caption = juncture.categoryCaption
        site.category = juncture.category
        site.note = juncture.note
        for reading in site.readings.indices {
            let followed = site.readings[reading].tags.lazy
                .compactMap { QiraatVariantsStore.shared.reading(in: juncture, followedBy: $0) }
                .first
            describe(&site.readings[reading], by: followed)
        }
    }

    /// The meaning of a site no row of the ayah stands at: a row that quotes its word among others, another
    /// ayah's row that explains the same two readings, or the word's own English where it is only said another
    /// way. Every word any of the twenty reads differently is one of these or has a row
    /// (`QiraatWordCounts.Meanings`).
    private static func giveMeaning(_ sites: inout [QiraatSite], surah: Int, hafsAyah: Int) {
        #if os(iOS)
        guard let counts = QiraatWordCounts.shared else { return }
        let alike = counts.alike(surah: surah, ayah: hafsAyah)
        let own = QiraatVariantsStore.shared.junctures(surah: surah, ayah: hafsAyah)
        for index in sites.indices where sites[index].category == nil && sites[index].note.isEmpty && sites[index].sameWord == nil {
            let range = sites[index].range
            if let quoting = range.lazy.compactMap({ counts.quotingRow(surah: surah, ayah: hafsAyah, token: $0) }).first,
               own.indices.contains(quoting) {
                sites[index].row = quoting
                describe(&sites[index], by: own[quoting])
                continue
            }
            let explained = alike.filter { range.contains($0.token) }
            if let first = explained.first {
                let rows = QiraatVariantsStore.shared.junctures(surah: first.surah, ayah: first.ayah)
                guard rows.indices.contains(first.row) else { continue }
                let row = rows[first.row]
                sites[index].caption = row.categoryCaption
                sites[index].category = row.category
                for reading in sites[index].readings.indices {
                    let tags = sites[index].readings[reading].tags
                    let followed = sites[index].readings[reading].isHafs ? first.hafs
                        : explained.first { !$0.tags.isDisjoint(with: tags) }?.other
                    guard let followed, row.readings.indices.contains(followed) else { continue }
                    sites[index].readings[reading].english = row.readings[followed].english
                    sites[index].readings[reading].explanation = QiraatVariantsStore.cleanedExplanation(row.readings[followed].explanation)
                }
                sites[index].note = String(localized: "The same two readings stand at \(first.surah):\(first.ayah), and their English is from there.")
            } else if let glosses = WordByWordStore.shared.glosses(surah: surah, ayah: hafsAyah) {
                let english = range.compactMap { glosses.indices.contains($0) ? glosses[$0] : nil }.filter { !$0.isEmpty }
                guard !english.isEmpty else { continue }
                sites[index].sameWord = english.joined(separator: " ")
            }
        }
        #endif
    }

    // MARK: Two riwayat

    /// The two sides at a place built for them, kept to the sites where they part ways.
    static func duel(a: String, b: String, place: QiraatPlace) -> QiraatDuelPlace {
        var kept: [QiraatSite] = []
        var aTint = QiraatTint.Spec()
        var bTint = QiraatTint.Spec()
        for site in place.sites {
            // A side that does not number this ayah is in no reading group, so it never parts ways.
            guard var readingA = site.reading(of: a), var readingB = site.reading(of: b),
                  readingA.id != readingB.id else { continue }
            readingA.tags = [a]
            readingB.tags = [b]
            // What the two part on, and nothing the others do. Against Hafs's reading a side's own letters are what
            // it was measured by, carried onto his words; two riwayat that both change the word are set against
            // each other, spelling to spelling.
            if readingA.readsAsHafs || readingB.readsAsHafs {
                let other = place.side(readingA.readsAsHafs ? b : a)
                let onHafs = other.flatMap { hafsReadingMarks(site, from: $0, hafsTokens: place.hafsTokens) }
                if readingA.readsAsHafs { readingA.wear(onHafs.map { [$0] }) } else { readingB.wear(onHafs.map { [$0] }) }
            } else {
                let marks = QiraatTint.marks(readingA.text, readingB.text, tag: QiraatAlignment.lean(readingB.text) == nil ? a : b)
                readingA.wear([marks.one])
                readingB.wear([marks.other])
            }
            var pair = site
            pair.readings = [readingA, readingB]
            kept.append(pair)
            guard !place.everyDifference else { continue }
            let tints = pairMarks(a, b, over: site.range, in: place, everyDifference: true)
            add(tints.a, to: &aTint)
            add(tints.b, to: &bTint)
        }
        // With tajweed counted, the two texts are marked from end to end.
        if place.everyDifference, !place.hafsTokens.isEmpty {
            (aTint, bTint) = pairMarks(a, b, over: 0...(place.hafsTokens.count - 1), in: place, everyDifference: true)
        }
        let written = spellings(a, b, in: place, besides: kept)
        return QiraatDuelPlace(a: a, b: b, place: place, sites: kept, aTint: normalized(aTint), bTint: normalized(bTint),
                               spellings: written.words, spelled: written.letters)
    }

    /// The words every riwayah here says alike and some print writes another way, by how each is written, and those
    /// letters in every whole text ("" is Hafs's).
    private static func spellings(hafsText: String, hafsTokens: [QiraatWordDiff.Token],
                                  sides: [QiraatPlaceSide]) -> (words: [QiraatSpelling], letters: [String: [NSRange]]) {
        var forms: [ClosedRange<Int>: [QiraatSpelling.Form]] = [:]
        var letters: [String: [NSRange]] = [:]
        let perSide = sides.compactMap { side in side.change.map { (side, $0, QiraatAlignment.units(of: $0, everyDifference: true)) } }
        for (side, change, units) in perSide {
            for unit in units where !unit.differs && !unit.hafs.isEmpty && !unit.riwayah.isEmpty {
                let low = unit.hafs.lowerBound - side.hafsBase, high = unit.hafs.upperBound - 1 - side.hafsBase
                guard low >= 0, high < hafsTokens.count else { continue }
                let theirs = QiraatAlignment.written(change.diff.riwayah, unit.riwayah)
                let hafs = QiraatAlignment.written(hafsTokens, low..<(high + 1))
                let isOtherwise = theirs != hafs
                if let at = forms[low...high]?.firstIndex(where: { $0.text == theirs }) {
                    forms[low...high]?[at].tags.append(side.tag)
                } else if isOtherwise {
                    let marks = QiraatLetterDiff.wordDiffRanges(hafsWord: hafs, riwayahWord: theirs)
                    forms[low...high, default: []].append(.init(text: theirs, fontTag: side.tag, tags: [side.tag], letters: marks.riwayah))
                }
                guard isOtherwise, let from = change.diff.riwayah[unit.riwayah].first?.range.lowerBound,
                      let to = change.diff.riwayah[unit.riwayah].last?.range.upperBound else { continue }
                let own = String(change.riwayahText[from..<to]), start = from.utf16Offset(in: change.riwayahText)
                let hafsStart = hafsTokens[low].range.lowerBound, hafsEnd = hafsTokens[high].range.upperBound
                let marks = QiraatLetterDiff.wordDiffRanges(hafsWord: String(hafsText[hafsStart..<hafsEnd]), riwayahWord: own)
                letters[side.tag, default: []] += marks.riwayah.map { NSRange(location: start + $0.location, length: $0.length) }
                letters["", default: []] += marks.hafs.map { NSRange(location: hafsStart.utf16Offset(in: hafsText) + $0.location, length: $0.length) }
            }
        }
        let words = forms.map { range, others -> QiraatSpelling in
            let hafs = QiraatAlignment.written(hafsTokens, range.lowerBound..<(range.upperBound + 1))
            let same = perSide.filter { side, change, units in
                units.contains { unit in
                    !unit.differs && unit.hafs == (range.lowerBound + side.hafsBase)..<(range.upperBound + 1 + side.hafsBase)
                        && QiraatAlignment.written(change.diff.riwayah, unit.riwayah) == hafs
                }
            }.map(\.0.tag)
            let marked = others.reduce(into: [NSRange]()) { $0 += QiraatLetterDiff.wordDiffRanges(hafsWord: hafs, riwayahWord: $1.text).hafs }
            return QiraatSpelling(range: range, forms: [.init(text: hafs, fontTag: Settings.Riwayah.hafsTag, tags: [Settings.Riwayah.hafsTag] + same,
                                                              letters: normalized(QiraatTint.Spec(letters: marked)).letters)] + others)
        }
        return (words.sorted { $0.range.lowerBound < $1.range.lowerBound }, letters.mapValues { normalized(QiraatTint.Spec(letters: $0)).letters })
    }

    /// The same for two riwayat against each other, over the words no card of theirs holds.
    private static func spellings(_ a: String, _ b: String, in place: QiraatPlace,
                                  besides sites: [QiraatSite]) -> (words: [QiraatSpelling], letters: [String: [NSRange]]) {
        let tags = [a, b]
        guard place.everyDifference, a != b, tags.allSatisfy({ $0.isEmpty || place.side($0)?.change != nil }) else { return ([], [:]) }
        let words = tags.map { tag -> [Int: (text: String, start: Int)] in
            guard let side = place.side(tag), let change = side.change else {
                return Dictionary(uniqueKeysWithValues: place.hafsTokens.enumerated().map { ($0, ($1.text, $1.range.lowerBound.utf16Offset(in: place.hafsText))) })
            }
            return change.diff.pairs.merging(change.letterPairs) { _, new in new }.reduce(into: [:]) { out, pair in
                guard change.diff.riwayah.indices.contains(pair.value) else { return }
                let token = change.diff.riwayah[pair.value]
                out[pair.key - side.hafsBase] = (token.text, token.range.lowerBound.utf16Offset(in: change.riwayahText))
            }
        }
        var found: [QiraatSpelling] = []
        var letters: [String: [NSRange]] = [:]
        for h in place.hafsTokens.indices where !sites.contains(where: { $0.range.contains(h) }) {
            guard let one = words[0][h], let other = words[1][h] else { continue }
            let texts = [one, other].map { QiraatChange.written($0.text) }
            guard texts[0] != texts[1] else { continue }
            let shown = QiraatLetterDiff.wordDiffRanges(hafsWord: texts[0], riwayahWord: texts[1])
            found.append(QiraatSpelling(range: h...h, forms: [.init(text: texts[0], fontTag: a, tags: [a], letters: shown.hafs),
                                                              .init(text: texts[1], fontTag: b, tags: [b], letters: shown.riwayah)]))
            let whole = QiraatLetterDiff.wordDiffRanges(hafsWord: one.text, riwayahWord: other.text)
            letters[a, default: []] += whole.hafs.map { NSRange(location: one.start + $0.location, length: $0.length) }
            letters[b, default: []] += whole.riwayah.map { NSRange(location: other.start + $0.location, length: $0.length) }
        }
        return (found, letters)
    }

    /// What two riwayat's whole texts wear against each other, word by word over the Hafs words of `range` ("" is
    /// Hafs): the letters where they part on both sides, as text or as a rule of tajweed. A side's own letters are
    /// measured from Hafs, so they serve where the other reads the word as he does and are carried onto its word;
    /// where both change it, their two spellings are compared. A word only one of them has is whole.
    static func pairMarks(_ a: String, _ b: String, over range: ClosedRange<Int>, in place: QiraatPlace,
                          everyDifference: Bool) -> (a: QiraatTint.Spec, b: QiraatTint.Spec) {
        let tags = [a, b]
        let sides = tags.map(place.side)
        guard zip(tags, sides).allSatisfy({ $0.isEmpty || $1?.change != nil }) else { return (.none, .none) }
        let units = sides.map { side in side?.change.map { QiraatAlignment.units(of: $0, everyDifference: everyDifference) } ?? [] }
            .map { $0.filter { everyDifference ? $0.differs : $0.isChange } }
        let changedHafs = units.map { Set($0.flatMap { Array($0.hafs) }) }
        let own = sides.map { side in side?.change.map { $0.diff.pairs.merging($0.letterPairs) { _, new in new } } ?? [:] }
        var specs = [QiraatTint.Spec(), QiraatTint.Spec()]
        /// The words of each side met below, so what is left is what no Hafs word answers to.
        var met: [Set<Int>] = [[], []]

        func word(_ side: Int, at h: Int) -> (index: Int, text: String, start: Int)? {
            guard !tags[side].isEmpty else {
                let token = place.hafsTokens[h]
                return (h, token.text, token.range.lowerBound.utf16Offset(in: place.hafsText))
            }
            guard let holder = sides[side], let change = holder.change, let index = own[side][h + holder.hafsBase],
                  change.diff.riwayah.indices.contains(index) else { return nil }
            let token = change.diff.riwayah[index]
            return (index, token.text, token.range.lowerBound.utf16Offset(in: change.riwayahText))
        }

        for h in range where place.hafsTokens.indices.contains(h) {
            let words = [word(0, at: h), word(1, at: h)]
            for side in 0...1 where !tags[side].isEmpty { if let index = words[side]?.index { met[side].insert(index) } }
            let changes = (0...1).map { side in sides[side].map { changedHafs[side].contains(h + $0.hafsBase) } ?? false }
            guard changes[0] || changes[1] else { continue }
            guard let one = words[0], let other = words[1] else {
                for side in 0...1 { if let index = words[side]?.index { specs[side].words.insert(index) } }
                continue
            }
            if changes[0], changes[1] {
                guard QiraatLetters.sound(one.text) != QiraatLetters.sound(other.text) else { continue }
                let marks = QiraatTint.marks(of: one.text, and: other.text)
                let tag = QiraatAlignment.lean(other.text) == nil ? a : b
                specs[0].mark(marks.one, at: one.start, rule: marks.rule, tag: tag)
                specs[1].mark(marks.other, at: other.start, rule: marks.rule, tag: tag)
                continue
            }
            let from = changes[0] ? 0 : 1, onto = 1 - from
            guard let holder = sides[from], let change = holder.change else { continue }
            let mine = words[from]!, theirs = words[onto]!
            let rule = change.tajweedRule(mine.index)
            for (side, word, letters) in [(from, mine, ownWordLetters(change, token: mine.index, word: mine.text, rule: rule)),
                                          (onto, theirs, carriedWordLetters(from: holder, hafsToken: h, hafsWord: theirs.text, rule: rule))] {
                if let letters {
                    specs[side].mark(letters, at: word.start, rule: rule, tag: holder.tag)
                } else if let rule {
                    specs[side].mark([NSRange(location: 0, length: word.text.utf16.count)], at: word.start, rule: rule, tag: holder.tag)
                } else {
                    specs[side].words.insert(word.index)
                }
            }
        }

        // The words a side adds, or has another number of, in a gap that touches the range.
        var left: [[(index: Int, sound: [QiraatLetters.Key])]] = [[], []]
        for side in 0...1 {
            guard let holder = sides[side], let change = holder.change else { continue }
            for unit in units[side] {
                let low = unit.hafs.lowerBound - holder.hafsBase, high = max(unit.hafs.upperBound - 1, unit.hafs.lowerBound) - holder.hafsBase
                guard low <= range.upperBound + 1, high >= range.lowerBound else { continue }
                for index in unit.riwayah where !met[side].contains(index) {
                    left[side].append((index, QiraatLetters.sound(change.diff.riwayah[index].text)))
                }
            }
        }
        for side in 0...1 {
            let theirs = left[1 - side].map(\.sound)
            for (index, sound) in left[side] where !theirs.contains(sound) { specs[side].words.insert(index) }
        }
        return (specs[0], specs[1])
    }

    // MARK: Letters

    /// The Hafs card's tint and each riwayah's: every changed word whole, or, for a riwayah whose
    /// print marks letters (`QiraatChange.hasPrintLetters`), the letters themselves: its own on its
    /// card, and on the Hafs card their counterparts in the Hafs word (`QiraatLetterDiff`, the same
    /// carrying the reader and the comparison sheet do). A Hafs word the riwayah has no word for, and
    /// a changed word its print leaves black, stay whole.
    static func tints(hafsText: String, hafsTokens: [QiraatWordDiff.Token], sides: [QiraatPlaceSide],
                      sites: [QiraatSite]) -> (hafs: QiraatTint.Spec, riwayah: [String: QiraatTint.Spec]) {
        var hafs = QiraatTint.Spec()
        var riwayah: [String: QiraatTint.Spec] = [:]
        for side in sides {
            guard let change = side.change else { continue }
            var own = QiraatTint.Spec()
            for site in sites {
                for h in site.changedHafs[side.tag] ?? [] where hafsTokens.indices.contains(h) {
                    let word = hafsTokens[h], rule = rule(of: side, at: h)
                    if let letters = carriedWordLetters(from: side, hafsToken: h, hafsWord: word.text, rule: rule) ?? (rule == nil ? nil : [NSRange(location: 0, length: word.text.utf16.count)]) {
                        hafs.mark(letters, at: word.range.lowerBound.utf16Offset(in: hafsText), rule: rule, tag: side.tag)
                    } else {
                        hafs.words.insert(h)
                    }
                }
                for token in site.changedRiwayah[side.tag] ?? [] where change.diff.riwayah.indices.contains(token) {
                    let word = change.diff.riwayah[token], rule = change.hasPrintLetters ? change.tajweedRule(token) : nil
                    if let letters = ownWordLetters(change, token: token, word: word.text, rule: rule) ?? (rule == nil ? nil : [NSRange(location: 0, length: word.text.utf16.count)]) {
                        own.mark(letters, at: word.range.lowerBound.utf16Offset(in: change.riwayahText), rule: rule, tag: side.tag)
                    } else {
                        own.words.insert(token)
                    }
                }
            }
            if !own.isEmpty { riwayah[side.tag] = normalized(own) }
        }
        return (normalized(hafs), riwayah)
    }

    /// The rule that is all `side` changes of the Hafs word `hafsToken` (local to the ayah), or nil where the text differs.
    private static func rule(of side: QiraatPlaceSide, at hafsToken: Int) -> String? {
        guard let change = side.change, change.hasPrintLetters, let own = change.letterPairs[hafsToken + side.hafsBase] else { return nil }
        return change.tajweedRule(own)
    }

    /// What the print marks on the riwayah's word `token`, as cluster extents: the letters of the rule that is all there is
    /// between it and Hafs's, else those it colours as read differently.
    private static func extents(_ change: QiraatChange, token: Int, rule: String?) -> [(lo: Int, hi: Int)]? {
        if let rule, let own = change.riwayahRuleLetters[token]?[rule], !own.isEmpty { return own }
        return change.riwayahLetters[token].flatMap { $0.isEmpty ? nil : $0 }
    }

    /// `change`'s letters inside its own word `token`, given as `word` (the token's text, or the
    /// reading's stop-sign-free copy of it; clusters are the same): the print's, or, where the print
    /// marks none, the letters the word and its Hafs counterpart disagree on. Nil when neither says
    /// anything (no print letters, or the two words agree letter for letter), which tints the word whole.
    private static func ownWordLetters(_ change: QiraatChange, token: Int, word: String, rule: String?) -> [NSRange]? {
        guard change.hasPrintLetters else { return nil }
        if let extents = extents(change, token: token, rule: rule) {
            let ranges = QiraatLetterDiff.ownLetterRanges(word: word, extents: extents)
            return ranges.isEmpty ? nil : ranges
        }
        guard let hafsToken = change.letterPairs.first(where: { $0.value == token })?.key,
              change.diff.hafs.indices.contains(hafsToken) else { return nil }
        let ranges = QiraatLetterDiff.wordDiffRanges(hafsWord: change.diff.hafs[hafsToken].text, riwayahWord: word).riwayah
        return ranges.isEmpty ? nil : ranges
    }

    /// `side`'s letters at the Hafs word `hafsToken` (local to the ayah) carried onto `hafsWord`,
    /// Hafs's own word (or a riwayah's that reads it as Hafs does, or the reading's stop-sign-free
    /// copy): the print's letters projected, or, where the print marks none, the letters the two
    /// words disagree on. Nil when the riwayah pairs no word with it or neither says anything.
    private static func carriedWordLetters(from side: QiraatPlaceSide?, hafsToken: Int, hafsWord: String, rule: String?) -> [NSRange]? {
        guard let side, let change = side.change, change.hasPrintLetters,
              let paired = change.letterPairs[hafsToken + side.hafsBase], change.diff.riwayah.indices.contains(paired)
        else { return nil }
        let riwayahWord = change.diff.riwayah[paired].text
        let ranges: [NSRange]
        if let extents = extents(change, token: paired, rule: rule) {
            ranges = QiraatLetterDiff.projectedRanges(hafsWord: hafsWord, riwayahWord: riwayahWord, extents: extents)
        } else {
            ranges = QiraatLetterDiff.wordDiffRanges(hafsWord: hafsWord, riwayahWord: riwayahWord).hafs
        }
        return ranges.isEmpty ? nil : ranges
    }

    /// Hafs's reading of `site` with `side`'s letters carried onto it: the words as the reading
    /// shows them (`shown`, joined by spaces, the way `sites` built its text), each word the side
    /// changes with the carried letters, or whole where neither the print nor the words say which.
    private static func hafsReadingMarks(_ site: QiraatSite, from side: QiraatPlaceSide,
                                         hafsTokens: [QiraatWordDiff.Token]) -> QiraatTint.Spec? {
        guard side.change?.hasPrintLetters == true else { return nil }
        let changed = Set(site.changedHafs[side.tag] ?? [])
        var at = 0
        var spec = QiraatTint.Spec()
        for h in site.range where hafsTokens.indices.contains(h) {
            let word = shown(hafsTokens[h].text)
            guard !word.isEmpty else { continue }
            if at > 0 { at += 1 }
            if changed.contains(h) {
                let rule = rule(of: side, at: h)
                spec.mark(carriedWordLetters(from: side, hafsToken: h, hafsWord: word, rule: rule) ?? [NSRange(location: 0, length: word.utf16.count)],
                          at: at, rule: rule, tag: side.tag)
            }
            at += word.utf16.count
        }
        return spec.isEmpty ? nil : spec
    }

    /// What Hafs's reading of `site` wears, where its words stand in the whole ayah.
    private static func standing(_ site: QiraatSite, in hafsText: String, hafsTokens: [QiraatWordDiff.Token]) -> QiraatTint.Spec {
        guard let tint = site.readings.first?.tint else { return QiraatTint.Spec(words: Set(site.range)) }
        var at = 0
        var spec = QiraatTint.Spec()
        for h in site.range where hafsTokens.indices.contains(h) {
            let word = shown(hafsTokens[h].text)
            guard !word.isEmpty else { continue }
            if at > 0 { at += 1 }
            let here = NSRange(location: at, length: word.utf16.count)
            let start = hafsTokens[h].range.lowerBound.utf16Offset(in: hafsText) - at
            func moved(_ range: NSRange) -> NSRange? {
                let part = NSIntersectionRange(range, here)
                return part.length > 0 ? NSRange(location: part.location + start, length: part.length) : nil
            }
            spec.letters += tint.letters.compactMap(moved)
            spec.rules += tint.rules.compactMap { rule in moved(rule.range).map { QiraatTint.Rule(range: $0, key: rule.key, tag: rule.tag) } }
            at += word.utf16.count
        }
        return spec
    }

    private static func add(_ spec: QiraatTint.Spec, to total: inout QiraatTint.Spec) {
        total.words.formUnion(spec.words)
        total.letters += spec.letters
        total.rules += spec.rules
    }

    /// The letter ranges sorted and merged (two riwayat marking one Hafs letter give it once), so
    /// equal tints compare equal and the card's layout is left alone.
    static func normalized(_ spec: QiraatTint.Spec) -> QiraatTint.Spec {
        var merged: [NSRange] = []
        for range in spec.letters.sorted(by: { $0.location < $1.location }) {
            if let last = merged.last, range.location <= NSMaxRange(last) {
                merged[merged.count - 1] = NSRange(location: last.location, length: max(NSMaxRange(last), NSMaxRange(range)) - last.location)
            } else {
                merged.append(range)
            }
        }
        // A letter whose text differs is no matter of tajweed alone, and a rule marked by two riwayat is marked once.
        var rules: [QiraatTint.Rule] = []
        for rule in spec.rules.sorted(by: { $0.range.location < $1.range.location })
        where !merged.contains(where: { NSIntersectionRange($0, rule.range).length > 0 })
            && !rules.contains(where: { $0.key == rule.key && NSIntersectionRange($0.range, rule.range).length > 0 }) {
            rules.append(rule)
        }
        return QiraatTint.Spec(words: spec.words, letters: merged, rules: rules, spelled: spec.spelled)
    }

    /// The Hafs ayahs of a surah where either side differs from Hafs under the tier: every place the
    /// two could part ways, from the place index alone.
    static func duelCandidates(surah: Int, a: String, b: String, tier: QiraatTier,
                               store: QiraatPlacesStore) -> [Int] {
        var union = Set<Int>()
        for tag in [a, b] where !tag.isEmpty {
            for (ayah, words) in store.placesOffMain(surah: surah, tag: tag)
            where QiraatPlacesStore.counts(words, tier: tier) {
                union.insert(ayah)
            }
        }
        return union.sorted()
    }

    /// Whether `a` and `b` read this Hafs ayah differently under the tier. The tier picks the words
    /// that count (a word-level change by either side); the place index then answers when one side
    /// differs there at all and the other reads it as Hafs. Where both differ at every counted word,
    /// only their texts can say whether to the same form (Warsh's print flags 2:10's يُكَذِّبُونَ at
    /// letter level, ad-Duri's at word level, and the two read it alike), so that answer is worked
    /// out once and cached.
    static func parts(surah: Int, ayah: Int, a: String, b: String, tier: QiraatTier,
                      store: QiraatPlacesStore, quranData: QuranData) async -> Bool {
        let everyDifference = tier.everyDifference
        guard a != b, !QiraatProfiles.shareOneText(a, b) else { return false }
        func entry(_ tag: String) -> [Int]? {
            tag.isEmpty ? nil : store.placesOffMain(surah: surah, tag: tag)[ayah]
        }
        let entryA = entry(a)
        let entryB = entry(b)
        let countedA = entryA.map { QiraatPlacesStore.counts($0, tier: tier) } ?? false
        let countedB = entryB.map { QiraatPlacesStore.counts($0, tier: tier) } ?? false
        // One of them writes a word as Hafs's print does and the other does not.
        if tier == .marks, a.isEmpty || b.isEmpty || countedA != countedB { return countedA || countedB }
        guard countedA || countedB else { return false }
        let anyA = Set(entryA.map { QiraatPlacesStore.wordIndices($0, everyDifference: true) } ?? [])
        let anyB = Set(entryB.map { QiraatPlacesStore.wordIndices($0, everyDifference: true) } ?? [])
        var counted = Set<Int>()
        if countedA, let entryA { counted.formUnion(QiraatPlacesStore.wordIndices(entryA, everyDifference: everyDifference)) }
        if countedB, let entryB { counted.formUnion(QiraatPlacesStore.wordIndices(entryB, everyDifference: everyDifference)) }
        if counted.contains(where: { anyA.contains($0) != anyB.contains($0) }) { return true }
        let cache = QiraatDuelPlacesCache.shared
        let key = QiraatDuelPlacesCache.key(surah: surah, ayah: ayah, a: a, b: b, tier: tier)
        if let verdict = cache.verdict(key) { return verdict }
        let place = await build(surah: surah, hafsAyah: ayah, tags: [a, b].filter { !$0.isEmpty },
                                everyDifference: everyDifference, quranData: quranData, annotate: false)
        let pair = duel(a: a, b: b, place: place)
        let verdict = !pair.sites.isEmpty || (tier == .marks && !pair.spellings.isEmpty)
        if !Task.isCancelled { cache.store(verdict: verdict, key) }
        return verdict
    }

    /// The Hafs ayahs of a surah where `a` and `b` read differently, under the tier: the caption's
    /// "place 3 of 12" and the place picker. Cached per surah and pair.
    static func duelAyahs(surah: Int, a: String, b: String, tier: QiraatTier,
                          store: QiraatPlacesStore, quranData: QuranData) async -> [Int] {
        let key = QiraatDuelPlacesCache.key(surah: surah, a: a, b: b, tier: tier)
        if let cached = QiraatDuelPlacesCache.shared.list(key) { return cached }
        var out: [Int] = []
        for ayah in duelCandidates(surah: surah, a: a, b: b, tier: tier, store: store) {
            if Task.isCancelled { return out }
            if await parts(surah: surah, ayah: ayah, a: a, b: b, tier: tier,
                           store: store, quranData: quranData) {
                out.append(ayah)
            }
        }
        guard !Task.isCancelled else { return out }
        QiraatDuelPlacesCache.shared.store(list: out, key)
        return out
    }

    /// The nearest place after (or before) an ayah where the two part ways, across surahs. Lazy: it
    /// checks the candidates in order and stops at the first, so a step never waits for a whole
    /// surah's list (a pair of one imam's narrators checks most of Al-Baqarah's 150 candidates).
    static func duelStep(from surah: Int, ayah: Int, forward: Bool, a: String, b: String, tier: QiraatTier,
                         store: QiraatPlacesStore, quranData: QuranData) async -> QiraatPlaceRef? {
        guard a != b, !QiraatProfiles.shareOneText(a, b) else { return nil }
        var current = surah
        var floor = ayah
        while (1...114).contains(current) {
            let listKey = QiraatDuelPlacesCache.key(surah: current, a: a, b: b, tier: tier)
            let known = QiraatDuelPlacesCache.shared.list(listKey)
            let pool = known ?? duelCandidates(surah: current, a: a, b: b, tier: tier, store: store)
            let ordered = forward ? pool.filter { $0 > floor } : pool.filter { $0 < floor }.reversed()
            for candidate in ordered {
                if Task.isCancelled { return nil }
                if known != nil {
                    return QiraatPlaceRef(surah: current, ayah: candidate)
                }
                if await parts(surah: current, ayah: candidate, a: a, b: b, tier: tier,
                               store: store, quranData: quranData) {
                    return QiraatPlaceRef(surah: current, ayah: candidate)
                }
            }
            current += forward ? 1 : -1
            floor = forward ? 0 : Int.max
        }
        return nil
    }
}

/// A place in the Quran by its Hafs number.
struct QiraatPlaceRef: Equatable, Hashable {
    let surah: Int
    let ayah: Int
}

/// Compare Two's findings, worked out off the main thread once each: per surah, pair and tier the
/// list of places, and per ayah whether two sides that change the same words change them alike.
final class QiraatDuelPlacesCache: @unchecked Sendable {
    static let shared = QiraatDuelPlacesCache()
    private init() {}

    private let lock = NSLock()
    private var lists: [String: [Int]] = [:]
    private var verdicts: [String: Bool] = [:]

    /// The pair is unordered: Hafs against Warsh and Warsh against Hafs part ways in the same places.
    static func key(surah: Int, ayah: Int? = nil, a: String, b: String, tier: QiraatTier) -> String {
        let pair = [Settings.Riwayah.canonicalTag(a), Settings.Riwayah.canonicalTag(b)].sorted()
        return "\(surah):\(ayah ?? 0)|\(pair[0])|\(pair[1])|\(tier.rawValue)"
    }

    func list(_ key: String) -> [Int]? {
        lock.lock(); defer { lock.unlock() }
        return lists[key]
    }

    func store(list: [Int], _ key: String) {
        lock.lock(); defer { lock.unlock() }
        lists[key] = list
    }

    func verdict(_ key: String) -> Bool? {
        lock.lock(); defer { lock.unlock() }
        return verdicts[key]
    }

    func store(verdict: Bool, _ key: String) {
        lock.lock(); defer { lock.unlock() }
        verdicts[key] = verdict
    }

    /// The beta gate changes which texts exist, and memory warnings want the space back.
    func purge() {
        lock.lock(); defer { lock.unlock() }
        lists.removeAll()
        verdicts.removeAll()
    }
}

// MARK: - Who reads it

enum QiraatReaderNames {
    /// Who reads a reading, as every qiraat list names them (Abu, 2026-11-29: "if both riwayaat of the
    /// qiraah have it write the qiraah then riwayaat. So if just hafs say hafs an assim. If hafs and
    /// shu'bah say assim (hafs and shu'bah) list all double riwayaat qiraat first then solo ones"):
    /// "Asim (Hafs and Shu'bah)" for a qiraah whose two riwayat both read it, "Warsh an Nafi" for a
    /// riwayah alone; every pair first, then every lone riwayah, each in the classical order of the
    /// ten and each pair's riwayat in the app's own order (Hafs before Shu'bah, Warsh before Qalun).
    /// The "an <imam>" form names the imam, so the two ad-Duris never need telling apart. `marksBeta`
    /// adds the word card's beta mark, once per qiraah (a qiraah is wholly beta or not).
    static func grouped(_ tags: [String], marksBeta: Bool = false) -> [String] {
        let group = Set(tags.map(Settings.Riwayah.canonicalTag))
        var pairs: [String] = []
        var solos: [String] = []
        for teacher in classicalTeacherOrder {
            let reading = Settings.Riwayah.allOptions
                .filter { $0.teacher == teacher && group.contains($0.tag) }
                .sorted { $0.order < $1.order }
            if reading.count >= 2 {
                let imam = teacher.localizedDisplay
                let first = QiraatProfiles.shortName(of: reading[0].tag).localizedDisplay
                let second = QiraatProfiles.shortName(of: reading[1].tag).localizedDisplay
                pairs.append(marksBeta && reading[0].beta
                    ? String(localized: "\(imam) (\(first) and \(second), Beta)")
                    : String(localized: "\(imam) (\(first) and \(second))"))
            } else if let one = reading.first {
                let name = one.displayLabel(omitsDefaultSuffix: true)
                solos.append(marksBeta && one.beta ? String(localized: "\(name) (Beta)") : name)
            }
        }
        return pairs + solos
    }

    /// One qiraah among the readers of a reading: its imam, which of its riwayat read so (in the app's
    /// order), and whether that is all of them.
    struct Qiraah: Identifiable, Hashable {
        let teacher: String
        let tags: [String]
        let whole: Bool
        let beta: Bool
        var id: String { teacher }

        /// "Asim" for a whole qiraah; "ad-Duri an Abi Amr" for a riwayah its twin does not share.
        var name: String {
            if whole { return teacher.localizedDisplay }
            return tags.map { Settings.Riwayah.option(for: $0).displayLabel(omitsDefaultSuffix: true) }
                .joined(separator: AppLanguage.isArabicScript ? "\u{060C} " : ", ")
        }

        /// "Hafs and Shu'bah": the riwayat a whole qiraah's chip opens to show.
        var riwayat: String {
            QiraatReaderNames.list(tags.map { QiraatProfiles.shortName(of: $0).localizedDisplay })
        }
    }

    /// Who reads a reading, by qiraah (Abu, 2026-12-01: "since now there are so many riwayaat it's hard
    /// to really keep track ... Instead of saying qiraah (riwayah + riwayah) maybe just say qiraah and if
    /// u tap on the qiraah it shows the riwayaat"): the qiraat whose riwayat all read it, then those
    /// that read it in one riwayah alone, each in the classical order of the ten. `grouped` is the
    /// same order spelled out in full, for the lists that stay sentences.
    static func qiraat(_ tags: [String]) -> [Qiraah] {
        let group = Set(tags.map(Settings.Riwayah.canonicalTag))
        var whole: [Qiraah] = []
        var partial: [Qiraah] = []
        for teacher in classicalTeacherOrder {
            let all = Settings.Riwayah.allOptions.filter { $0.teacher == teacher }.sorted { $0.order < $1.order }
            let reading = all.filter { group.contains($0.tag) }
            guard !reading.isEmpty else { continue }
            let entry = Qiraah(teacher: teacher, tags: reading.map(\.tag), whole: reading.count == all.count,
                               beta: reading.contains { $0.beta })
            if entry.whole { whole.append(entry) } else { partial.append(entry) }
        }
        return whole + partial
    }

    /// The qiraat alone, as a sentence: "Asim, al-Kisai and ad-Duri an Abi Amr".
    /// `marksBeta` names a beta qiraah "Ibn Amir (Beta)", for a sentence that stands beside the beta
    /// badges (`Text.markingBeta` colours the word).
    static func qiraatList(_ tags: [String], marksBeta: Bool = false) -> String {
        list(qiraat(tags).map { marksBeta && $0.beta ? String(localized: "\($0.name) (Beta)") : $0.name })
    }

    /// "8 riwayat", "1 riwayah": how many riwayat a `grouped` list names.
    static func count(_ tags: [String]) -> String {
        let count = Set(tags.map(Settings.Riwayah.canonicalTag)).count
        return count == 1 ? String(localized: "1 riwayah") : String(localized: "\(count) riwayat")
    }

    /// The narrator's short name, with his imam when another compared narrator shares it (the two
    /// ad-Duris, of Abu Amr and of al-Kisai). The clash is found on the English names; `display`
    /// only changes what is returned.
    static func narratorName(_ tag: String, compared: Set<String>, display: Bool = false) -> String {
        narratorName(tag, compared: compared) { display ? $0.localizedDisplay : $0 }
    }

    /// The same with each name written by `form`: `\.englishDisplay` for a page that is English in every language.
    static func narratorName(_ tag: String, compared: Set<String>, form: (String) -> String) -> String {
        let name = QiraatProfiles.shortName(of: tag)
        let clash = compared.contains { $0 != tag && QiraatProfiles.shortName(of: $0) == name }
        guard clash else { return form(name) }
        return "\(form(name)) (\(form(Settings.Riwayah.option(for: tag).teacher)))"
    }

    /// The ten in their classical order (the seven, then the three), not the menus' alphabetical one.
    static let classicalTeacherOrder: [String] = [
        Settings.Riwayah.nafiTeacher, Settings.Riwayah.ibnKathirTeacher, Settings.Riwayah.abiAmrTeacher,
        Settings.Riwayah.ibnAmirTeacher, Settings.Riwayah.asimTeacher, Settings.Riwayah.hamzahTeacher,
        Settings.Riwayah.kisaiTeacher, Settings.Riwayah.abiJafarTeacher, Settings.Riwayah.yaqubTeacher,
        Settings.Riwayah.khalafAshirTeacher,
    ]

    /// "Nafi, Ibn Kathir and ad-Duri". In Arabic the language's own list ("نافع وابن كثير"), never
    /// a Latin ", " between Arabic names.
    static func list(_ names: [String]) -> String {
        names.sentenceList { names in
            switch names.count {
            case 0: return ""
            case 1: return names[0]
            case 2: return String(localized: "\(names[0]) and \(names[1])")
            default: return String(localized: "\(names.dropLast().joined(separator: ", ")) and \(names.last ?? "")")
            }
        }
    }
}
#endif
