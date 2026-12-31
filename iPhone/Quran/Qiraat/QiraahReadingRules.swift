import Foundation

// The reading rules of a riwayah, read off its own spelling: the madds, the nasal sounds, the bounce,
// the heavy letters and the silent ones. Hafs has a painter of his own (`TajweedStore`); the other
// nineteen texts are typed in the same notation, where a bare noon, an open tanween, a small meem and
// the madd sign each say how the letter is read, so one reader of that notation serves them all.
//
// Nothing here knows a riwayah by name. What differs between readers is in their texts: Khalaf's noon
// merging into و and ي with no ghunnah is a shaddah on those letters, and a reader who keeps the
// separated madd short has no madd sign over it. The one thing no text says is handed in by the
// caller: whether the reader says the ya he adds to a word when he stops on it (`stoppingOnAddedYa`).

/// The rules, under the names of Hafs's legend (`TajweedLegendCategory` has the same raw values).
enum QiraahReadingRule: String, CaseIterable {
    case lamShamsiyah, droppedLetter, hamzatWaslSilent, idghamBilaGhunnah
    case idghamGhunnah, generalGhunnah, ikhfaaLight, ikhfaaHeavy, iqlaab
    case qalqalah, tafkhim
    case maddNatural, maddNaturalMiniature, maddSukoon, maddSeparated, maddConnected, maddNecessary

    /// A set of rules as one number, for a cache key.
    static func mask(_ rules: Set<QiraahReadingRule>) -> Int {
        allCases.enumerated().reduce(0) { rules.contains($1.element) ? $0 | (1 << $1.offset) : $0 }
    }
}

/// The reading rules to draw on a riwayah's text, and how strongly. Whatever keeps a painted ayah (a
/// cache key, a composed page's settings) keeps this whole value, so a change of strength repaints
/// exactly what a change of rules does.
struct QiraahReadingLayer: Hashable {
    let rules: Set<QiraahReadingRule>
    /// As strong as the print's own colours. False draws them softened toward the text's colour, so
    /// what the print colours stands out (Abu, 2026-12-25: "I lowkey like B but have a setting so if a
    /// person really just wants to only read that qiraah they can have A").
    var fullColor = false

    /// For a cache key.
    var mask: String { "\(QiraahReadingRule.mask(rules))\(fullColor ? "f" : "")" }
}

enum QiraahReadingRules {
    // MARK: - The page as written

    /// A letter of the text with the marks on it. The small letters (the dagger alif, the small waw and
    /// ya) stand as letters of their own.
    private struct Glyph {
        let base: UInt16
        /// Where the letter is in the text, in UTF-16 units, and one past the last mark on it.
        let at: Int
        var end: Int
        let word: Int
        var marks: [UInt16] = []
        var places: [Int] = []

        func has(_ mark: UInt16) -> Bool { marks.contains(mark) }
        func place(of mark: UInt16) -> Int? { marks.firstIndex(of: mark).map { places[$0] } }
        var whole: NSRange { NSRange(location: at, length: end - at) }
        var letter: NSRange { NSRange(location: at, length: 1) }

        var isSmall: Bool { base == 0x0670 || base == 0x06E5 || base == 0x06E6 || base == 0x06E7 }
        var isTatweel: Bool { base == 0x0640 }
        var doubled: Bool { has(0x0651) }
        var resting: Bool { has(0x06E1) }
        /// The circle or the upright zero over a letter that is written and not read.
        var silenced: Bool { has(0x0652) || has(0x06E0) }
        var maddah: Bool { has(0x0653) }
        var fathah: Bool { has(0x064E) || has(0x064B) || has(0x0657) || has(0x065C) || has(0x06EA) }
        var dammah: Bool { has(0x064F) || has(0x064C) || has(0x065E) }
        /// The tanween of a fathah: stopped on, it is read as an alif.
        var fathatan: Bool { has(0x064B) || has(0x0657) || (has(0x064E) && smallMeem != nil) }
        var kasrah: Bool { has(0x0650) || has(0x064D) || has(0x0656) }
        var vowelled: Bool { fathah || dammah || kasrah }
        /// The tanween written open or with the small meem: the one that hides, merges or turns.
        var openTanween: UInt16? { marks.first { $0 == 0x065E || $0 == 0x0657 || $0 == 0x0656 } }
        var stackedTanween: UInt16? { marks.first { $0 == 0x064B || $0 == 0x064C || $0 == 0x064D } }
        var smallMeem: Int? { place(of: 0x06E2) ?? place(of: 0x06ED) }
        var isHamzah: Bool { base == 0x0621 || (0x0623...0x0626).contains(base) || has(0x0654) || has(0x0655) }
        /// No mark at all that gives it a sound.
        var bare: Bool { !vowelled && !doubled && !resting && !silenced && !maddah }
        /// The vowel alone, with its tanween: what decides a raa's weight.
        var opened: Bool { has(0x064E) || has(0x064B) || has(0x0657) || has(0x064F) || has(0x064C) || has(0x065E) }
        /// Leaned toward the ya: the dot of imalah or of taqlil in place of the fathah.
        var leaned: Bool { has(0x065C) || has(0x06EA) }
        var isLong: Bool { base == 0x0627 || base == 0x0648 || base == 0x064A || base == 0x0649 || base == 0x06CC }
        /// A sign that gives the letter a sound or a rest, as against a pause sign or a small meem.
        var unsigned: Bool { !marks.contains(where: QiraahReadingRules.isSign) }
    }

    /// The vowels, the shaddah, the rest signs, the madd sign and the small letters.
    private static func isSign(_ mark: UInt16) -> Bool {
        (0x064B...0x065F).contains(mark) || mark == 0x0670 || mark == 0x06E1 || (0x06E5...0x06E7).contains(mark)
    }

    private static func isTanween(_ mark: UInt16) -> Bool {
        mark == 0x064B || mark == 0x064C || mark == 0x064D || mark == 0x0656 || mark == 0x0657 || mark == 0x065E
    }

    private static func isPause(_ unit: UInt16) -> Bool {
        (0x06D6...0x06DB).contains(unit) || unit == 0x06DE || unit == 0x06E9 || unit == 0x06E4
    }

    private static func glyphs(_ units: [UInt16]) -> [Glyph] {
        var out: [Glyph] = []
        var word = 0
        var gap = true
        for (at, unit) in units.enumerated() {
            if unit == 0x20 || unit == 0xA0 {
                if !gap { word += 1 }
                gap = true
                continue
            }
            if isPause(unit) { continue }
            let letter = (0x0621...0x064A).contains(unit) || unit == 0x0671 || unit == 0x066E || unit == 0x06CC
                || unit == 0x0670 || unit == 0x06E5 || unit == 0x06E6 || unit == 0x06E7
            if letter {
                gap = false
                out.append(Glyph(base: unit, at: at, end: at + 1, word: word))
            } else if !out.isEmpty, !gap {
                out[out.count - 1].marks.append(unit)
                out[out.count - 1].places.append(at)
                out[out.count - 1].end = at + 1
            }
        }
        // The Madani pages type a tanween that turns to a meem after its alif: سَمِيعاَۢ. The signs belong
        // to the letter before the alif, as every other text types them (سَمِيعَۢا).
        for index in out.indices.dropFirst() where out[index].base == 0x0627 && out[index].marks.count == 2 {
            let alif = out[index]
            guard alif.marks[0] == 0x064E, alif.marks[1] == 0x06E2 || alif.marks[1] == 0x06ED,
                  out[index - 1].word == alif.word, !out[index - 1].vowelled, !out[index - 1].resting else { continue }
            out[index - 1].marks += alif.marks
            out[index - 1].places += alif.places
            out[index].marks = []
            out[index].places = []
            out[index].end = alif.at + 1
        }
        return out
    }

    // MARK: - The rules

    private struct Paint {
        var rule: [QiraahReadingRule?]
        var rank: [Int]
        let hidden: Set<QiraahReadingRule>
        init(_ count: Int, hiding hidden: Set<QiraahReadingRule>) {
            rule = Array(repeating: nil, count: count)
            rank = Array(repeating: 0, count: count)
            self.hidden = hidden
        }
        mutating func put(_ what: QiraahReadingRule, _ range: NSRange, _ priority: Int) {
            guard range.location >= 0, !hidden.contains(what) else { return }
            for index in range.location..<min(NSMaxRange(range), rule.count) where priority >= rank[index] {
                rule[index] = what
                rank[index] = priority
            }
        }
    }

    /// Which of two rules a letter shows when both claim it: Hafs's own order (`PaintPriority`).
    private enum Rank {
        static let tafkhim = 1, dropped = 2, lamShamsiyah = 3, qalqalah = 4, merged = 6, ikhfaa = 7, iqlaab = 8
        static let withoutGhunnah = 9, ghunnah = 10, natural = 12, tiny = 13, ending = 17
        static let joined = 21, separated = 22, necessary = 23, wasl = 50, smallMeem = 51, lastRaa = 52
    }

    private static let heavy: Set<UInt16> = [0x062E, 0x0635, 0x0636, 0x0637, 0x0638, 0x063A, 0x0642]
    private static let bounce: Set<UInt16> = [0x0642, 0x0637, 0x0628, 0x062C, 0x062F]
    private static let sun: Set<UInt16> = [0x062A, 0x062B, 0x062F, 0x0630, 0x0631, 0x0632, 0x0633, 0x0634, 0x0635, 0x0636,
                                            0x0637, 0x0638, 0x0644, 0x0646]
    private static let hiddenHeavy: Set<UInt16> = [0x0635, 0x0636, 0x0637, 0x0638, 0x0642]
    private static let hiddenLight: Set<UInt16> = [0x062A, 0x062B, 0x062C, 0x062F, 0x0630, 0x0632, 0x0633, 0x0634, 0x0641, 0x0643]

    /// The rule each UTF-16 unit of `text`, a whole ayah, is read by; nil where the letter is read
    /// plainly. The ayah is read on from word to word and stopped on at its end. A rule in `hidden` is
    /// left out, and a letter it had shows the rule under it.
    ///
    /// `stoppingOnAddedYa` is the one thing the spelling cannot say. The ya a reader adds to a word
    /// (فَٱتَّقُونِۦ, ٱلۡمُتَعَالِۦ) is written the same small ya in every text, but Ibn Kathir and Yaqub read it
    /// when they stop as well, and the others only when they read on.
    static func rules(in text: String, hiding hidden: Set<QiraahReadingRule> = [],
                      stoppingOnAddedYa: Bool = false) -> [QiraahReadingRule?] {
        let units = Array(text.utf16)
        let page = glyphs(units)
        var paint = Paint(units.count, hiding: hidden)
        let last = lastHeard(page, addedYa: stoppingOnAddedYa)
        let opening = openings(page)
        heavyLetters(page, last: last, opening: opening, into: &paint)
        silentLetters(page, opening: opening, into: &paint)
        bounces(page, last: last, into: &paint)
        nasals(page, into: &paint)
        madds(units, page, last: last, into: &paint)
        return paint.rule
    }

    // MARK: What is read and what is not

    /// A joining alif: ٱ, or on the Madani and Basri pages an alif that opens its word under a vowel and
    /// a dot (اَ۬لرَّحۡمَٰنِ, اُ۟عۡبُدُواْ, اِ۪سۡتَوۡقَدَ), where the vowel is the one it is joined by.
    private static func isJoiningAlif(_ page: [Glyph], _ index: Int) -> Bool {
        let glyph = page[index]
        if glyph.base == 0x0671 { return true }
        guard glyph.base == 0x0627, index == 0 || page[index - 1].word != glyph.word else { return false }
        guard let dot = glyph.marks.firstIndex(where: { $0 == 0x06EC || $0 == 0x06EA || $0 == 0x06DF }), dot > 0 else { return false }
        guard let vowel = glyph.marks[..<dot].first(where: { $0 == 0x064E || $0 == 0x064F || $0 == 0x0650 }) else { return false }
        return hamzahVowel(before: index, page).map { $0 == vowel } ?? true
    }

    /// The vowel a hamzah that ends the word before `index` is read on with, or nil when that word
    /// ends in no hamzah. Two hamzahs that meet between two words are eased or turned by Nafi, Ibn
    /// Kathir, Abu Amr, Abu Jafar and Ruways, and the second is written like a joining alif
    /// (يَشَآءُ اِ۪لَىٰ, ٱلسُّفَهَآءُ اَ۬لَا). It keeps its own vowel, where a joining alif has the vowel it is
    /// joined by (شَآءَ اَ۬للَّهُ), so the vowel tells the two apart; the Complex's pages type the dot
    /// before the vowel as well, the others in either order.
    private static func hamzahVowel(before index: Int, _ page: [Glyph]) -> UInt16? {
        var before = index - 1
        // نَشَٰٓؤُاْ اِ۪نَّكَ: the silent alif after the hamzah stands between.
        if before > 0, page[before].base == 0x0627, page[before].has(0x0652), page[before - 1].word == page[before].word { before -= 1 }
        guard before >= 0, page[before].isHamzah else { return nil }
        let hamzah = page[before]
        // Read on, a tanween meets the joining alif with a kasrah.
        if hamzah.openTanween != nil || hamzah.stackedTanween != nil { return 0x0650 }
        return hamzah.marks.first { $0 == 0x064E || $0 == 0x064F || $0 == 0x0650 }
    }

    /// The alif left standing where Warsh moved a hamzah's vowel onto the word before it and dropped
    /// the hamzah: قَدُ ا۟وتِيَ, كُفَّارٌ ا۟وْلَٰٓئِكَ. Written under the small round zero and not read. After
    /// a word that ends in a hamzah the same alif is the eased second hamzah (جَآءَ ا۟لَ), which is read.
    private static func isMovedHamzahSeat(_ page: [Glyph], _ index: Int) -> Bool {
        let glyph = page[index]
        guard glyph.base == 0x0627, glyph.marks == [0x06DF], index > 0, page[index - 1].word != glyph.word else { return false }
        return hamzahVowel(before: index, page) == nil && !page[index - 1].isHamzah
    }

    /// An alif inside its word that joins the word's first part to the rest and is not read: the alif
    /// of بِاللَّهِ and وَالشَّمۡسِ on the pages that write no ٱ. The Madani pages leave it bare; the Basri
    /// ones write on it the vowel it would begin with (وَاَلَّذِينَ, لِاِمۡرَأَتِهِۦ), which no alif that is
    /// read ever has. A long alif before a letter with no vowel would be under the madd sign.
    private static func isInnerJoiningAlif(_ page: [Glyph], _ index: Int) -> Bool {
        let glyph = page[index]
        guard glyph.base == 0x0627, index > 0, page[index - 1].word == glyph.word,
              index + 1 < page.count, page[index + 1].word == glyph.word else { return false }
        if glyph.marks.count == 1, glyph.marks[0] == 0x064E || glyph.marks[0] == 0x064F || glyph.marks[0] == 0x0650 {
            // A joining alif is there to reach a letter with no vowel. Before a vowelled one it is the alif of
            // لِاَهَبَ, written for the hamzah and read as a ya by Warsh, Abu Amr and Yaqub (لِيَهَبَ, 19:19).
            let next = page[index + 1]
            return !next.vowelled || next.doubled
        }
        guard glyph.marks.isEmpty, !isDroppedHamzahSeat(page, index) else { return false }
        let next = page[index + 1]
        // Warsh's article after its lam took a hamzah's vowel: وَالَارۡضِ, بِالَاخِرَةِ, فَالَٰنَ. Only the
        // one-letter words stand before it, so وَالِدٖ and فَالِقُ are not taken for it.
        if next.base == 0x0644, next.vowelled, !next.doubled, index + 2 < page.count, page[index + 2].word == glyph.word,
           page[index + 2].base == 0x0627 || page[index + 2].base == 0x0670, !page[index + 2].vowelled {
            var lead = index - 1
            while lead >= 0, page[lead].word == glyph.word {
                let letter = page[lead]
                guard [0x0648, 0x0641, 0x0628, 0x0643, 0x0644, 0x062A, 0x0623].contains(letter.base), letter.vowelled, !letter.doubled else { return false }
                lead -= 1
            }
            return index - lead <= 4
        }
        // A long alif before a last letter gone into the next word is read: Susi's قَال رَّبِّ.
        if next.marks.isEmpty, index + 2 >= page.count || page[index + 2].word != glyph.word { return false }
        return standsBeforeNoVowel(page, index)
    }

    /// A bare alif after a vowel and before a letter that rests or is doubled: no long vowel stands
    /// there without the madd sign.
    private static func standsBeforeNoVowel(_ page: [Glyph], _ index: Int) -> Bool {
        let next = page[index + 1]
        guard !next.isSmall, !next.isHamzah, !next.vowelled || next.doubled, !next.maddah, !next.silenced else { return false }
        // قَالُواْ's alif has the circle; an alif after a tanween is that tanween's seat.
        let before = page[index - 1]
        return before.vowelled && before.openTanween == nil && before.stackedTanween == nil && before.smallMeem == nil
    }

    /// The alif left standing where a hamzah gave its vowel to the lam of the article and dropped, as
    /// Warsh reads: اَ۬لَارۡضِ, اَ۬لِانسَٰنُ, اَ۬لُاولَىٰ. Written and not read, and no joining alif.
    private static func isDroppedHamzahSeat(_ page: [Glyph], _ index: Int) -> Bool {
        let glyph = page[index]
        guard glyph.base == 0x0627, glyph.marks.isEmpty, index > 1, index + 1 < page.count,
              page[index + 1].word == glyph.word, page[index - 2].word == glyph.word else { return false }
        let lam = page[index - 1]
        guard lam.base == 0x0644, lam.vowelled else { return false }
        let article = page[index - 2]
        guard article.base == 0x0644 || article.base == 0x0627 || article.base == 0x0671 else { return false }
        // After a kasrah or a dammah an alif is never a long vowel: اَ۬لِانسَٰنُ, اَ۬لُامُورُ.
        if lam.has(0x0650) || lam.has(0x064F) { return true }
        guard !lam.doubled else { return false }
        if standsBeforeNoVowel(page, index) { return true }
        // Before a vowel it is long only in the words that had a long hamzah: اَ۬لَاخِرَةِ, not اَ۬لَاذ۪ىٰ.
        var letters: [Unicode.Scalar] = []
        var at = index
        while at < page.count, page[at].word == glyph.word {
            if !page[at].isSmall, !page[at].isTatweel, let scalar = Unicode.Scalar(page[at].base) { letters.append(scalar) }
            at += 1
        }
        return !QiraatMaddFinder.longAfterArticle.contains(String(String.UnicodeScalarView(letters)))
    }

    /// The alif of أَنَا, dropped when read on. Most pages put the upright zero on it; the Madani ones
    /// leave it bare. Nafi and Abu Jafar keep it before a hamzah with a fathah or a dammah, where it is
    /// read like any long alif.
    private static func isAna(_ page: [Glyph], _ index: Int) -> Bool {
        let glyph = page[index]
        guard glyph.base == 0x0627, glyph.marks.isEmpty, index >= 2, index + 1 < page.count,
              page[index + 1].word != glyph.word, page[index - 2].word == glyph.word else { return false }
        let next = page[index + 1]
        if next.isHamzah, !isJoiningAlif(page, index + 1), next.has(0x064E) || next.has(0x064F) { return false }
        let noon = page[index - 1], hamzah = page[index - 2]
        guard noon.base == 0x0646, noon.marks == [0x064E], hamzah.base == 0x0623, hamzah.marks == [0x064E] else { return false }
        if index == 2 || page[index - 3].word != glyph.word { return true }
        let lead = page[index - 3]
        return (lead.base == 0x0648 || lead.base == 0x0641) && lead.marks == [0x064E] && (index == 3 || page[index - 4].word != glyph.word)
    }

    /// The ي or و a resting hamzah sat on, straight after the joining alif that opens its word, where
    /// the reader turns that hamzah into a long vowel (اُ۪يتِنَا, اِ۟وتُمِنَ). Abu Jafar's page puts a dammah on
    /// the seat that is said as a waw (اُ۪ىُتِنَا); where it writes a small letter after the seat (اَ۪ىٰتِنَا,
    /// اِ۟وۧتُمِنَ), that small letter is the long vowel and the seat is not.
    private static func isChangedHamzahSeat(_ page: [Glyph], _ index: Int) -> Bool {
        let glyph = page[index]
        guard glyph.base == 0x064A || glyph.base == 0x0649 || glyph.base == 0x0648,
              glyph.marks.isEmpty || glyph.marks == [0x064F],
              index > 0, page[index - 1].base == 0x0627, page[index - 1].word == glyph.word, isJoiningAlif(page, index - 1),
              index + 1 < page.count, page[index + 1].word == glyph.word else { return false }
        return !page[index + 1].isSmall
    }

    /// The seat of a tanween: the alif or ya written after it and read only at a stop.
    private static func isTanweenSeat(_ page: [Glyph], _ index: Int) -> Bool {
        let glyph = page[index]
        guard glyph.base == 0x0627 || glyph.base == 0x0649, !glyph.vowelled, !glyph.doubled, !glyph.maddah, index > 0 else { return false }
        let before = page[index - 1]
        return before.word == glyph.word && before.fathatan
    }

    /// The letter a reader meets next after `index` when he reads on, past what is written and not said.
    private static func heard(after index: Int, _ page: [Glyph]) -> Int? {
        var next = index + 1
        while next < page.count {
            let glyph = page[next]
            let skipped = (glyph.isTatweel && !glyph.isHamzah) || glyph.silenced || isJoiningAlif(page, next)
                || isInnerJoiningAlif(page, next) || isTanweenSeat(page, next) || isDroppedHamzahSeat(page, next) || isAna(page, next)
                || isMovedHamzahSeat(page, next)
            if !skipped { return next }
            next += 1
        }
        return nil
    }

    /// The last letter said when the ayah is stopped on: past the small letters, a letter under the
    /// silent circle and the alif a tanween is written on. With `addedYa`, the small ya a reader adds
    /// after a kasrah is said at the stop and is itself the last letter; the ya of the pronoun (بِهِۦ) is
    /// dropped at a stop by every reader.
    private static func lastHeard(_ page: [Glyph], addedYa: Bool) -> Int? {
        var index = page.count - 1
        if addedYa, index > 0, page[index].base == 0x06E6, page[index - 1].word == page[index].word,
           page[index - 1].base != 0x0647, page[index - 1].has(0x0650) {
            return index
        }
        while index >= 0 {
            let glyph = page[index]
            let unread = glyph.isSmall || glyph.isTatweel || glyph.has(0x0652)
                || ((glyph.base == 0x0648 || glyph.base == 0x064A) && glyph.has(0x06E0)) || isTanweenSeat(page, index)
            if !unread { return index }
            index -= 1
        }
        return nil
    }

    /// The letter said before `index` in its own word.
    private static func heard(before index: Int, _ page: [Glyph]) -> Int? {
        var before = index - 1
        while before >= 0, page[before].word == page[index].word {
            let glyph = page[before]
            let unread = glyph.isSmall || glyph.isTatweel || isTanweenSeat(page, before)
                || ((glyph.base == 0x0648 || glyph.base == 0x064A) && glyph.has(0x06E0))
            if !unread { return before }
            before -= 1
        }
        return nil
    }

    /// The words that are the opening letters of a surah (الٓمٓ, طه): no letter of theirs has a vowel.
    private static func openings(_ page: [Glyph]) -> Set<Int> {
        var vowelled: Set<Int> = [], all: Set<Int> = []
        for glyph in page {
            all.insert(glyph.word)
            if glyph.vowelled || glyph.doubled || glyph.resting || glyph.isSmall { vowelled.insert(glyph.word) }
        }
        return all.subtracting(vowelled)
    }

    // MARK: Silent letters

    private static func isName(_ page: [Glyph], lam index: Int) -> Bool {
        // ٱللَّهِ, لِلَّهِ: a lam, the doubled lam with a fathah, then ha. The first lam is the one asked about.
        guard index + 2 < page.count, page[index].base == 0x0644, page[index + 1].base == 0x0644, page[index + 1].doubled,
              page[index + 1].has(0x064E), page[index + 1].word == page[index].word else { return false }
        var ha = index + 2
        while ha < page.count, page[ha].isSmall { ha += 1 }
        // The ha has its vowel, or stands bare where as-Susi merges it into the next word: ٱللَّه هُّوَ.
        guard ha < page.count, page[ha].base == 0x0647, page[ha].word == page[index].word,
              page[ha].vowelled || page[ha].marks.isEmpty else { return false }
        // The name ends its word, but for ٱللَّهُمَّ.
        let after = ha + 1 < page.count && page[ha + 1].word == page[ha].word ? page[ha + 1] : nil
        return after == nil || (after!.base == 0x0645 && after!.doubled)
    }

    private static func silentLetters(_ page: [Glyph], opening: Set<Int>, into paint: inout Paint) {
        for (index, glyph) in page.enumerated() {
            if isJoiningAlif(page, index) {
                // Begun on, the first letter of an ayah is read.
                if index > 0 { paint.put(.hamzatWaslSilent, glyph.whole, Rank.wasl) }
            } else if isInnerJoiningAlif(page, index) {
                paint.put(.hamzatWaslSilent, glyph.whole, Rank.wasl)
            } else if glyph.has(0x0652) || isMovedHamzahSeat(page, index) {
                paint.put(.droppedLetter, glyph.whole, Rank.dropped)
            }
            // The lam of the article before a sun letter.
            if glyph.base == 0x0644, glyph.marks.isEmpty, index > 0, index + 1 < page.count,
               isJoiningAlif(page, index - 1) || isInnerJoiningAlif(page, index - 1),
               page[index + 1].word == glyph.word, page[index + 1].doubled, sun.contains(page[index + 1].base),
               !isName(page, lam: index) {
                paint.put(.lamShamsiyah, glyph.whole, Rank.lamShamsiyah)
            }
        }
        unmarkedLetters(page, opening: opening, into: &paint)
    }

    /// A letter with no sign on it is written and not said: a consonant gone into the letter after it
    /// (قَد تَّبَيَّنَ), a long vowel dropped before a joining alif (فِي ٱلۡأَرۡضِ), the alif a tanween sits on
    /// (عَلِيمًا), which is read only when stopped on.
    private static func unmarkedLetters(_ page: [Glyph], opening: Set<Int>, into paint: inout Paint) {
        let lastLetter = page.lastIndex { !$0.isSmall && !$0.isTatweel }
        for (index, glyph) in page.enumerated() where !glyph.isSmall && !glyph.isTatweel {
            // The alif under the upright zero is dropped when read on (أَنَا۠); stopped on, it is read.
            if glyph.base == 0x0627, glyph.has(0x06E0) {
                if index != lastLetter { paint.put(.droppedLetter, glyph.letter, Rank.dropped) }
                continue
            }
            // A resting hamzah after a joining alif is a long vowel for Warsh, as-Susi and Abu Jafar, said
            // as the vowel before it asks and written on the hamzah's seat: يَٰصَٰلِحُ اُ۪يتِنَا is صَالِحُوتِنَا, and
            // ٱلَّذِي اِ۟وتُمِنَ is ٱلَّذِيتُمِنَ.
            if isChangedHamzahSeat(page, index) {
                paint.put(.maddNatural, glyph.whole, Rank.natural)
                continue
            }
            guard glyph.marks.isEmpty, !opening.contains(glyph.word) else { continue }
            if isJoiningAlif(page, index) || isInnerJoiningAlif(page, index) { continue }
            if isDroppedHamzahSeat(page, index) || isAna(page, index) {
                paint.put(.droppedLetter, glyph.letter, Rank.dropped)
                continue
            }
            let next = index + 1 < page.count ? page[index + 1] : nil
            // كـَلَّا: the vowel is typed on the line drawn after its letter.
            if let next, next.isTatweel, !next.isHamzah, !next.unsigned, next.word == glyph.word { continue }
            // The waw a small alif stands on: ٱلصَّلَوٰةَ.
            if glyph.base == 0x0648, let next, next.base == 0x0670, next.word == glyph.word {
                paint.put(.droppedLetter, glyph.letter, Rank.wasl)
                continue
            }
            // Warsh's قَدُ ا۟وتِيَ: the hamzah's dammah went onto the word before, and its long waw is read.
            if glyph.base == 0x0648, index > 0, isMovedHamzahSeat(page, index - 1) {
                paint.put(.maddNatural, glyph.letter, Rank.natural)
                continue
            }
            // The first lam of the name is part of it.
            if glyph.base == 0x0644, isName(page, lam: index) { continue }
            // As-Susi's هُو وَّٱلَّذِينَ, يَاتِي يَّوۡمٞ and خِزۡي يَّوۡمِئِذٍ: a و or a ي that gave up its vowel and went into
            // the same letter opening the next word. It looks like a long vowel and is none: a long vowel
            // never merges (فِي يَوۡمٖ), so the shaddah after it says which it is.
            if glyph.base == 0x0648 || glyph.base == 0x064A, let after = heard(after: index, page),
               page[after].word != glyph.word, page[after].base == glyph.base, page[after].doubled {
                paint.put(.droppedLetter, glyph.letter, Rank.wasl)
                continue
            }
            if glyph.base == 0x0627 || glyph.base == 0x0649 || glyph.base == 0x064A || glyph.base == 0x06CC {
                if isTanweenSeat(page, index) {
                    if index == lastLetter {
                        paint.put(.maddNatural, glyph.letter, Rank.natural)
                    } else if page[index - 1].has(0x0657), let after = heard(after: index, page),
                              page[after].base == 0x0644 || page[after].base == 0x0631 {
                        // Hafs's legend leaves it plain where the tanween is gone whole into a lam or a raa.
                    } else {
                        paint.put(.droppedLetter, glyph.letter, Rank.dropped)
                    }
                    continue
                }
                // A long vowel is dropped only before a joining alif; anywhere else it is read.
                guard let next, next.word != glyph.word, isJoiningAlif(page, index + 1) else { continue }
            } else if glyph.base != 0x0648 {
                // Stopped on, the last letter of the ayah rests and is read.
                if index == lastLetter { continue }
                // A consonant is gone only into a doubled letter (قَد تَّبَيَّنَ). The ط of بَسَطتَ goes in by half:
                // its heaviness is still heard, so it is not a letter left unread, as on Hafs's page
                // (2026-12-29). The Madani pages write ٱلَّذِينَ, ٱلَّتِي and ٱلَّيۡلِ with one bare lam, which is read.
                guard let after = heard(after: index, page), page[after].doubled else { continue }
            }
            paint.put(.droppedLetter, glyph.letter, Rank.dropped)
        }
    }

    // MARK: The bounce

    private static func bounces(_ page: [Glyph], last: Int?, into paint: inout Paint) {
        for (index, glyph) in page.enumerated() where bounce.contains(glyph.base) && glyph.resting && !glyph.maddah {
            // The Madani pages keep the rest sign on a ط that goes by half into the doubled ت after it (بَسَطۡتَّ,
            // أَحَطۡتُّ). It has no bounce there, and stays the heavy letter Hafs's bare one is (بَسَطتَ).
            if glyph.base == 0x0637, let after = heard(after: index, page), page[after].word == glyph.word,
               page[after].base == 0x062A, page[after].doubled {
                continue
            }
            paint.put(.qalqalah, glyph.letter, Rank.qalqalah)
            if let rest = glyph.place(of: 0x06E1) { paint.put(.qalqalah, NSRange(location: rest, length: 1), Rank.qalqalah) }
        }
        // Stopped on, the last letter of the ayah rests too.
        if let last, bounce.contains(page[last].base), !page[last].resting, !page[last].fathatan {
            paint.put(.qalqalah, page[last].letter, Rank.qalqalah)
            // وَتَبَّ (111:1): the shaddah makes that stop the strongest bounce, and wears its colour.
            if let doubled = page[last].place(of: 0x0651) { paint.put(.qalqalah, NSRange(location: doubled, length: 1), Rank.qalqalah) }
        }
    }

    // MARK: The nasal sounds

    private static func nasals(_ page: [Glyph], into paint: inout Paint) {
        for (index, glyph) in page.enumerated() {
            // A doubled noon or meem hums wherever it stands.
            if glyph.doubled, glyph.base == 0x0646 || glyph.base == 0x0645 {
                hum(glyph, into: &paint)
            }
            let noon = glyph.base == 0x0646 && glyph.bare
            let tanween = glyph.openTanween.flatMap { glyph.place(of: $0) }
            let turned = glyph.smallMeem
            // The small noon over the line: the second noon of نُـۨجِي, read and hidden like any other.
            let small = glyph.place(of: 0x06E8)
            if noon || tanween != nil || turned != nil || small != nil {
                guard let next = heard(after: index, page) else { continue }
                let target = page[next]
                // What is painted for the noon sound: the noon, or the sign of the tanween.
                let source = noon ? glyph.whole : NSRange(location: tanween ?? turned ?? small!, length: 1)
                if let meem = turned {
                    paint.put(.iqlaab, NSRange(location: meem, length: 1), Rank.smallMeem)
                    continue
                }
                switch target.base {
                case 0x0646 where target.doubled:
                    hum(target, into: &paint)
                case 0x0645 where target.doubled:
                    paint.put(.idghamBilaGhunnah, source, Rank.withoutGhunnah)
                    hum(target, into: &paint)
                case 0x064A, 0x0648:
                    // Written with a shaddah (Khalaf), the noon is gone whole and nothing hums.
                    paint.put(.idghamBilaGhunnah, source, Rank.withoutGhunnah)
                    if !target.doubled { hum(target, into: &paint) }
                case 0x0644, 0x0631:
                    if target.doubled { paint.put(.idghamBilaGhunnah, source, Rank.withoutGhunnah) }
                // Doubled or not: al-Bazzi doubles a ت after a noon that is still hidden (فَإِن تَّوَلَّوۡاْ, نَارٗا
                // تَّلَظَّىٰ; an-Nashr, the chapter of his doubled ت), and no noon merges into one of these.
                case let base where hiddenHeavy.contains(base):
                    paint.put(.ikhfaaHeavy, source, Rank.ikhfaa)
                case let base where hiddenLight.contains(base):
                    paint.put(.ikhfaaLight, source, Rank.ikhfaa)
                case 0x062E, 0x063A:
                    // Abu Jafar hides the noon before خ and غ too; his page leaves it bare there.
                    paint.put(.ikhfaaHeavy, source, Rank.ikhfaa)
                default:
                    break
                }
            } else if glyph.base == 0x0646, glyph.resting, !glyph.vowelled, !glyph.doubled,
                      let next = heard(after: index, page), page[next].word != glyph.word,
                      page[next].base == 0x064A || page[next].base == 0x0648, page[next].doubled {
                // The Madani pages keep the rest sign on a noon that merges into و or ي with its
                // ghunnah, and write the shaddah on that letter: مَنۡ يَّقُولُ.
                paint.put(.idghamBilaGhunnah, glyph.whole, Rank.withoutGhunnah)
                hum(page[next], into: &paint)
            } else if glyph.base == 0x0645, glyph.bare, let next = heard(after: index, page) {
                let target = page[next]
                if target.base == 0x0628 {
                    paint.put(.iqlaab, glyph.whole, Rank.iqlaab)
                } else if target.base == 0x0645, target.doubled {
                    paint.put(.idghamGhunnah, glyph.whole, Rank.merged)
                    hum(target, into: &paint)
                }
            }
        }
    }

    /// The ghunnah on a letter: the letter and its marks, but not an open tanween, which hides or merges
    /// into the next word by a rule of its own.
    private static func hum(_ glyph: Glyph, into paint: inout Paint) {
        var start = glyph.at
        for (mark, place) in Array(zip(glyph.marks, glyph.places)) + [(UInt16(0), glyph.end)] {
            let tanween = mark == 0x0656 || mark == 0x0657 || mark == 0x065E
            if tanween || mark == 0 {
                if place > start { paint.put(.generalGhunnah, NSRange(location: start, length: place - start), Rank.ghunnah) }
                start = place + 1
            }
        }
    }

    // MARK: Heavy letters

    private static func heavyLetters(_ page: [Glyph], last: Int?, opening: Set<Int>, into paint: inout Paint) {
        for index in page.indices where isHeavy(page, index, last: last, opening: opening) {
            let glyph = page[index]
            let rank = glyph.base == 0x0631 && index == last ? Rank.lastRaa : Rank.tafkhim
            paint.put(.tafkhim, glyph.letter, rank)
            // Stopped on, the last letter has no vowel to colour, unless the alif of its tanween is read.
            if index == last, !(glyph.smallMeem != nil && glyph.has(0x064E)) { continue }
            for (mark, place) in zip(glyph.marks, glyph.places) where isSign(mark) && !isTanween(mark) {
                paint.put(.tafkhim, NSRange(location: place, length: 1), rank)
            }
            // The small alif over the letter is its own long vowel: it shares the weight.
            var after = index + 1
            // Under the dot it is an eased hamzah, a letter of its own and not a heavy one: أَرَٰ۬يۡتَ.
            while after < page.count, page[after].word == glyph.word, page[after].base == 0x0670 || page[after].base == 0x06E7,
                  !seatsRestingHamzah(page, after), !page[after].has(0x06EC) {
                paint.put(.tafkhim, page[after].letter, rank)
                for (mark, place) in zip(page[after].marks, page[after].places) where isSign(mark) && !isTanween(mark) {
                    paint.put(.tafkhim, NSRange(location: place, length: 1), rank)
                }
                after += 1
            }
        }
    }

    /// The small alif of فَٱدَّٰرَٰءۡتُمۡ: it only seats the resting hamzah after it, and is not read.
    private static func seatsRestingHamzah(_ page: [Glyph], _ index: Int) -> Bool {
        guard page[index].base == 0x0670, !page[index].maddah, index + 1 < page.count else { return false }
        let next = page[index + 1]
        return next.base == 0x0621 && next.resting && next.word == page[index].word
    }

    private static func isHeavy(_ page: [Glyph], _ index: Int, last: Int?, opening: Set<Int>) -> Bool {
        let glyph = page[index]
        if isHeavyLetter(page, index) { return true }
        switch glyph.base {
        case 0x0631:
            // The raa among the opening letters is named with its alif: الٓر.
            if glyph.marks.isEmpty, opening.contains(glyph.word) { return true }
            return isHeavyRaa(page, index, last: last)
        case 0x0644:
            // The lam of the name of Allah, the one letter whose weight is the sound before it.
            return index > 0 && isName(page, lam: index - 1) && isHeavyName(page, lam: index)
        case 0x0627:
            // An alif takes the weight of the letter it lengthens.
            guard index > 0, page[index - 1].word == glyph.word, !glyph.has(0x06E0), !isTanweenSeat(page, index) else { return false }
            let before = page[index - 1]
            return isHeavyLetter(page, index - 1) || (before.base == 0x0631 && isHeavyRaa(page, index - 1, last: last))
        default:
            return false
        }
    }

    /// The seven raised letters. A ص under the small seen is read as a seen, a light letter, but for
    /// ٱلۡمُصَيۡطِرُونَ, where the ص is the reading and the seen only allowed.
    private static func isHeavyLetter(_ page: [Glyph], _ index: Int) -> Bool {
        let glyph = page[index]
        guard heavy.contains(glyph.base) else { return false }
        guard glyph.base == 0x0635, glyph.has(0x06DC) else { return true }
        return index + 2 < page.count && page[index + 1].base == 0x064A && page[index + 1].resting && page[index + 2].base == 0x0637
            && page[index + 2].word == glyph.word
    }

    private static func isHeavyRaa(_ page: [Glyph], _ index: Int, last: Int?) -> Bool {
        let raa = page[index]
        // Leaned toward the ya, a raa is thin.
        if raa.leaned { return false }
        if index == last {
            // Stopped on a tanween of the fathah, the raa keeps its fathah before the alif.
            if raa.fathatan { return true }
            guard var before = heard(before: index, page) else { return false }
            var judge = page[before]
            if judge.resting || judge.has(0x0652) {
                // A resting ya before it thins it (خَيۡرۡ); past any other resting letter, the vowel before decides.
                if judge.base == 0x064A { return false }
                if let earlier = heard(before: before, page) {
                    judge = page[earlier]
                    before = earlier
                }
            }
            if judge.kasrah { return false }
            if judge.opened { return true }
            // A long waw or alif before it is heavy (ٱلۡأُمُورُ, ٱلنَّارِ); a long ya is not (قَدِيرٞ).
            guard judge.base == 0x0648 || judge.base == 0x0627 || judge.base == 0x0649, judge.unsigned else { return false }
            // A leaned alif keeps its lean at a stop and the raa stays thin with it, for the readers who
            // lean it and for Warsh who leans it a little (ٱلنّٜارِ, ٱلۡأَبۡرٜارِ; an-Nashr, the chapter of the raas).
            if let lead = heard(before: before, page), page[lead].leaned { return false }
            return true
        }
        if raa.kasrah { return false }
        if raa.opened { return true }
        if raa.resting || raa.has(0x0652) {
            guard let before = heard(before: index, page) else { return false }
            // After a joining alif it is heavy whatever vowel the alif is begun or joined with.
            if isJoiningAlif(page, before) { return true }
            let judge = page[before]
            if judge.kasrah {
                // After a kasrah it is thin, unless a raised letter with no kasrah follows it in the word (قِرۡطَاسٖ).
                var after = index + 1
                while after < page.count, page[after].word == raa.word, page[after].isSmall || page[after].isTatweel { after += 1 }
                return after < page.count && page[after].word == raa.word && isHeavyLetter(page, after) && !page[after].kasrah
            }
            if judge.opened { return true }
            if judge.base == 0x0648 || judge.base == 0x0627 || judge.base == 0x0649 { return judge.unsigned }
            return false
        }
        return raa.doubled
    }

    /// Heavy after a fathah or a dammah (قَالَ ٱللَّهُ), light after a kasrah (بِٱللَّهِ, لِلَّهِ). `index` is the
    /// doubled lam; the sound that decides is the one before the name.
    private static func isHeavyName(_ page: [Glyph], lam index: Int) -> Bool {
        var before = index - 1
        // The name's first lam is silent; in لِلَّهِ it is the lam of the word before and has its kasrah.
        if before >= 0, page[before].marks.isEmpty { before -= 1 }
        while before >= 0 {
            let glyph = page[before]
            if isJoiningAlif(page, before) || isInnerJoiningAlif(page, before) {
                before -= 1
                continue
            }
            // A tanween before the name is read on with a kasrah on its noon: قَوۡمًا ٱللَّهُ.
            if glyph.kasrah || glyph.openTanween != nil || glyph.stackedTanween != nil || glyph.smallMeem != nil { return false }
            if glyph.opened { return true }
            // A long vowel that is written and dropped before the name: وَمَا ٱللَّهُ, فِي ٱللَّهِ.
            if glyph.isLong || glyph.has(0x0652) || glyph.isSmall || glyph.isTatweel {
                before -= 1
                continue
            }
            return false
        }
        // The name opens the ayah: begun on, its alif has a fathah.
        return true
    }

    // MARK: Madd

    private static func madds(_ units: [UInt16], _ page: [Glyph], last: Int?, into paint: inout Paint) {
        // The finder reads words; a word here is what stands between two gaps.
        var starts: [Int] = []
        var words: [String] = []
        var index = 0
        while index < units.count {
            while index < units.count, units[index] == 0x20 || units[index] == 0xA0 { index += 1 }
            guard index < units.count else { break }
            let start = index
            while index < units.count, units[index] != 0x20, units[index] != 0xA0 { index += 1 }
            starts.append(start)
            words.append(String(utf16CodeUnits: Array(units[start..<index]), count: index - start))
        }
        // Stopped on, the long vowel just before the ayah's last letter is held for that letter's rest:
        // the ending madd. A word that ends in a tanween's alif is stopped on that alif instead.
        var ending: Range<Int>?
        if let last, !page[last].fathatan, last == page.count - 1 || !isTanweenSeat(page, last + 1) {
            var before = last - 1
            while before >= 0, page[before].word == page[last].word,
                  (page[before].isTatweel && !page[before].isHamzah) || page[before].has(0x0652) { before -= 1 }
            if before >= 0, page[before].word == page[last].word {
                let glyph = page[before]
                ending = glyph.at..<page[last].at
                // The soft waw and ya, resting after a fathah: خَوۡفٍ, ٱلۡبَيۡتِ.
                if glyph.base == 0x0648 || glyph.base == 0x064A, glyph.resting, !glyph.maddah,
                   let earlier = heard(before: before, page), page[earlier].has(0x064E) {
                    paint.put(.maddSukoon, glyph.whole, Rank.ending)
                }
            }
        }
        for letter in QiraatMaddFinder.letters(in: words).letters {
            var range = NSRange(location: starts[letter.word] + letter.range.lowerBound, length: letter.range.count)
            switch letter.kind {
            case .natural, .tiny:
                if let last, range.location > page[last].at,
                   units[range.location] == 0x06E5 || units[range.location] == 0x06E6 {
                    // The small waw and ya a letter is lengthened by when read on (هُۥ, هِۦ, the ya a reader
                    // adds, the waw of the plural meem) are not read when that letter is stopped on.
                    continue
                }
                // A small letter written on the line (ٱلنَّبِيِّـۧنَ) takes the line with it.
                if letter.kind == .tiny, units[range.location] == 0x06E7 || units[range.location] == 0x06E6 || units[range.location] == 0x06E5 {
                    var line = range.location - 1
                    while line >= 0, isSign(units[line]), units[line] != 0x0654, units[line] != 0x0655 { line -= 1 }
                    if line >= 0, units[line] == 0x0640 {
                        range = NSRange(location: line, length: NSMaxRange(range) - line)
                    }
                }
                if let ending, ending.contains(starts[letter.word] + letter.range.lowerBound) {
                    paint.put(.maddSukoon, range, Rank.ending)
                } else {
                    paint.put(letter.kind == .tiny ? .maddNaturalMiniature : .maddNatural, range, letter.kind == .tiny ? Rank.tiny : Rank.natural)
                }
            case .muttasil: paint.put(.maddConnected, range, Rank.joined)
            case .munfasil: paint.put(.maddSeparated, range, Rank.separated)
            case .lazim: paint.put(.maddNecessary, range, Rank.necessary)
            }
        }
    }
}
