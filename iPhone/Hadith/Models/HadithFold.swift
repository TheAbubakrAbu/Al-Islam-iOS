import Foundation

// The search fold, and the fingerprints that keep it honest.
//
// THIS FILE IS THE ORIGINAL. `tools/pack/build.sh` copies it verbatim into
// Al-Islam-iOS/iPhone/Hadith/Models/HadithFold.swift: edit it HERE, never there.
//
// Why it exists in two places at all: the packs ship text that was folded at BUILD time, and a query
// is only ever found in that text if the query folds through the exact same rules at RUN time. The
// packer (this repo) and the app (the other one) must therefore agree scalar for scalar. Copying one
// file is the cheapest way to guarantee that, and `fingerprint` below is the alarm if the copy ever
// drifts: the packer stamps it into every pack, and the app refuses to trust the prebuilt search text
// unless its own fold produces the same value.
//
// The rules themselves are the ones the app has always used for hadith search:
//   English  Latin accents folded ("Ṣaḥīḥ" is "sahih"), strip punctuation/symbols/marks, lowercase
//   Arabic   canonical letter folds and mark stripping, then whitespace collapsing

enum HadithFold {

    // MARK: English

    /// Punctuation, symbols, and combining marks - dropped so "aishah" matches "'A'ishah" and
    /// "ﷺ" never sits between a query and its match.
    private static let englishStripSet: CharacterSet =
        CharacterSet.punctuationCharacters.union(.symbols).union(.nonBaseCharacters)

    /// The English fold: Latin accents folded, then strip, then lowercase. No whitespace collapsing
    /// (the app's highlighter twin doesn't collapse either, and a query folded the same way lines up
    /// with it).
    static func english(_ text: String) -> String {
        var kept = String.UnicodeScalarView()
        kept.reserveCapacity(text.unicodeScalars.count)
        for scalar in text.unicodeScalars where !latinDropped.contains(scalar.value) {
            let plain = latinBase[scalar.value] ?? scalar
            if !englishStripSet.contains(plain) { kept.append(plain) }
        }
        return String(kept).lowercased()
    }

    // MARK: Latin accents

    /// ʻ ʼ ʾ ʿ, the marks academic transliteration writes for 'ayn and hamza ("Jāmiʿ", "Nasāʾī").
    /// They are letters, not punctuation, so the strip keeps them; dropped here so "jami" finds "Jāmiʿ".
    private static let latinDropped: Set<UInt32> = [0x02BB, 0x02BC, 0x02BE, 0x02BF]

    /// The plain letter of every accented Latin letter ("ā" -> "a", "Ṣ" -> "S"), so "sahih" finds a
    /// translation that writes "Ṣaḥīḥ" and the other way round. It is the first scalar of the letter's
    /// canonical decomposition, kept when that is an ASCII letter, over Latin-1 Supplement, Latin
    /// Extended-A and -B and Latin Extended Additional; plus the letters romanizations use that have no
    /// decomposition (ı ł ø đ ħ). Unicode never changes a decomposition once assigned, so this table,
    /// tools/fold.py's and the app's `LatinFold` are the same table.
    private static let latinBase: [UInt32: UnicodeScalar] = {
        var table: [UInt32: UnicodeScalar] = [:]
        for value in Array(UInt32(0x00C0)...0x024F) + Array(UInt32(0x1E00)...0x1EFF) {
            guard let scalar = UnicodeScalar(value),
                  let first = String(scalar).decomposedStringWithCanonicalMapping.unicodeScalars.first,
                  first != scalar, first.isASCII, first.properties.isAlphabetic else { continue }
            table[value] = first
        }
        let undecomposed: [(UInt32, UnicodeScalar)] = [
            (0x0131, "i"), (0x0141, "L"), (0x0142, "l"), (0x00D8, "O"), (0x00F8, "o"),
            (0x0110, "D"), (0x0111, "d"), (0x0126, "H"), (0x0127, "h"),
        ]
        for (value, plain) in undecomposed { table[value] = plain }
        return table
    }()

    // MARK: Arabic

    /// Canonical Arabic search folds: hamza carriers to bare letters, dagger alif to alif, alif
    /// maqsurah to alif, teh marbuta to heh. A `nil` value means "drop this scalar".
    private static let canonicalMap: [UnicodeScalar: UnicodeScalar?] = {
        let pairs: [(UInt32, UInt32?)] = [
            (0x0670, 0x0627),   // dagger alif -> alif
            (0x0671, 0x0627),   // hamzatul-wasl -> alif
            (0x0623, 0x0627),   // أ
            (0x0625, 0x0627),   // إ
            (0x0622, 0x0627),   // آ
            (0x0672, 0x0627),   // ٲ
            (0x0673, 0x0627),   // ٳ
            (0x0675, 0x0627),   // ٵ
            (0x0624, 0x0648),   // ؤ -> و
            (0x0626, 0x064A),   // ئ -> ي
            (0x0621, nil),      // bare hamza - dropped
            (0x0674, nil),      // high hamza - dropped
            (0x0676, 0x0648),   // ٶ -> و
            (0x0677, 0x0648),   // ٷ -> و
            (0x0678, 0x064A),   // ٸ -> ي
            (0x06E5, 0x0648),   // ۥ -> و
            (0x06E6, 0x064A),   // ۦ -> ي
            (0x0649, 0x0627),   // alif maqsurah -> alif
            (0x0629, 0x0647),   // teh marbuta -> heh
        ]
        var map: [UnicodeScalar: UnicodeScalar?] = [:]
        for (key, value) in pairs {
            guard let scalar = UnicodeScalar(key) else { continue }
            map.updateValue(value.flatMap { UnicodeScalar($0) }, forKey: scalar)
        }
        return map
    }()

    /// Punctuation/symbols/marks dropped from Arabic, minus the boolean-search operators the app's
    /// query parser owns.
    private static let unwantedSet: CharacterSet = {
        var set = CharacterSet.punctuationCharacters.union(.symbols).union(.nonBaseCharacters)
        set.remove(charactersIn: "&|!#")
        return set
    }()

    /// Tashkeel, Quranic annotation signs, and the loose marks.
    private static let stripScalars: Set<UnicodeScalar> = {
        var set = Set<UnicodeScalar>()
        for value in 0x064B...0x065F { if let scalar = UnicodeScalar(value) { set.insert(scalar) } }
        for value in 0x06D6...0x06ED { if let scalar = UnicodeScalar(value) { set.insert(scalar) } }
        for value in [0x0670, 0x0657, 0x0674, 0x0656] {
            if let scalar = UnicodeScalar(value) { set.insert(scalar) }
        }
        return set
    }()

    /// The text with every alif maqsurah that is certainly a yaa typed without its dots written as one:
    /// رَضِىَ, شَىْءٍ, أَبِى. Several of the books type it so, and the fold below makes an alif maqsurah an alif
    /// (for هُدَى), so شَىْءٍ was indexed as شا and a search for رضي الله missed 5,821 hadiths (2026-12-25).
    ///
    /// It is a yaa when it carries a vowel of its own, lengthens a kasra, or has a hamza after it. Not where
    /// the vowel is a slip on a real alif maqsurah (عَلَىَ, يَحْيَىِ, حَتَّىَّ), not in هُدىً, whose fathatan is the letter's
    /// before it, and never beside a dagger alif or a Quranic sign. One scalar for one, both two bytes in
    /// UTF-8, so no offset into a fold moves. (The app's `ArabicWriting.isYaa` is the same rule.)
    static func dottingYaas(_ text: String) -> String.UnicodeScalarView {
        let maqsurah: UnicodeScalar = "\u{0649}", yaa: UnicodeScalar = "\u{064A}"
        guard text.unicodeScalars.contains(maqsurah) else { return text.unicodeScalars }
        var scalars = Array(text.unicodeScalars)
        for index in scalars.indices where scalars[index] == maqsurah && isYaa(index, in: scalars) { scalars[index] = yaa }
        return String.UnicodeScalarView(scalars)
    }

    private static func isYaa(_ index: Int, in scalars: [UnicodeScalar]) -> Bool {
        let fathatan: UInt32 = 0x064B, fatha: UInt32 = 0x064E, kasra: UInt32 = 0x0650, shaddah: UInt32 = 0x0651
        func isVowel(_ value: UInt32) -> Bool { (0x064B...0x0652).contains(value) }
        func isQuranic(_ value: UInt32) -> Bool {
            (0x06D6...0x06ED).contains(value) || (0x08F0...0x08F2).contains(value) || [0x0656, 0x0657, 0x065E].contains(value)
        }
        func isMark(_ value: UInt32) -> Bool { (0x064B...0x065F).contains(value) || value == 0x0670 || isQuranic(value) }

        var end = index + 1
        while end < scalars.count, isVowel(scalars[end].value) { end += 1 }
        let own = scalars[index + 1..<end].map(\.value)
        let next = end < scalars.count ? scalars[end].value : 0x20
        guard !isMark(next) else { return false }
        var start = index
        while start > 0, isMark(scalars[start - 1].value) || scalars[start - 1].value == 0x0640 { start -= 1 }
        let before = scalars[start..<index].map(\.value)
        guard !before.contains(where: { $0 == 0x0670 || isQuranic($0) }) else { return false }
        guard own.contains(where: { $0 != fathatan }) else {
            return before.contains(kasra) || (own.isEmpty && next == 0x0621)
        }
        // After an alif it is always a yaa (مَوْلاَىَ, خَطَايَاىَ), whatever that alif was given.
        let letter = start > 0 ? scalars[start - 1].value : 0x20
        guard (0x0621...0x064A).contains(letter), letter != 0x0627, before.contains(fatha) else { return true }
        if own.contains(shaddah) { return letter != 0x062A || !before.contains(shaddah) }
        return !own.contains(fatha) && !(own.contains(kasra) && letter == 0x064A)
    }

    /// The Arabic fold: the canonical letter folds and whitespace collapsing, then the diacritic and
    /// sign strip - in that order, because the second pass reads what the first one produced. A yaa typed
    /// without its dots is read as a yaa first (`dottingYaas`).
    static func arabic(_ text: String) -> String {
        var built = String.UnicodeScalarView()
        built.reserveCapacity(text.unicodeScalars.count)
        for scalar in dottingYaas(text) {
            if let mapped = canonicalMap[scalar] {
                guard let replacement = mapped else { continue }
                if unwantedSet.contains(replacement) { continue }
                built.append(replacement)
            } else {
                if unwantedSet.contains(scalar) { continue }
                built.append(scalar)
            }
        }

        let collapsed = String(built).lowercased()
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")

        var out = String.UnicodeScalarView()
        out.reserveCapacity(collapsed.unicodeScalars.count)
        for scalar in collapsed.unicodeScalars {
            if scalar.value == 0x0671 {
                out.append(UnicodeScalar(0x0627)!)
            } else if !stripScalars.contains(scalar) {
                out.append(scalar)
            }
        }
        return String(out)
    }

    // MARK: Queries

    /// Whether the text carries Arabic script - the same script test the search screens use to decide
    /// which field a query can possibly match.
    static func isArabicScript(_ text: String) -> Bool {
        text.unicodeScalars.contains {
            (0x0600...0x06FF).contains($0.value)
                || (0x0750...0x077F).contains($0.value)
                || (0x08A0...0x08FF).contains($0.value)
        }
    }

    /// A folded query, kept as UTF-8 bytes: matching runs as a byte search inside a decompressed
    /// pack block, so a keystroke never allocates a String per hadith.
    struct Query {
        /// The folded query, UTF-8.
        let bytes: [UInt8]
        /// Arabic queries are matched against the Arabic fold only, Latin ones against the English -
        /// the script-aware rule the search screens have always applied.
        let isArabic: Bool
        /// The folded query as text, for the paths that still match Strings (chapter names).
        let folded: String
        /// What was typed, trimmed: how a fold that could be read two ways (رضى) is told from one that cannot.
        let typed: String

        var isEmpty: Bool { bytes.isEmpty }
    }

    /// Fold a raw query the way its script demands.
    static func query(_ raw: String) -> Query {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let isArabic = isArabicScript(trimmed)
        let folded = isArabic ? arabic(trimmed) : english(trimmed)
        return Query(bytes: Array(folded.utf8), isArabic: isArabic, folded: folded, typed: trimmed)
    }

    // MARK: Fingerprints

    /// FNV-1a, 64-bit. Deliberately NOT Swift's `Hasher`, which is seeded per process and would give a
    /// different answer in the packer than in the app - the one thing a fingerprint must never do.
    static func fingerprint(of text: String) -> UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01B3
        }
        return hash
    }

    /// Strings chosen to exercise every rule above: hamza carriers, dagger alif, alif maqsurah, teh
    /// marbuta, a yaa without its dots, tashkeel, Quranic signs, the salawat ligature, apostrophes, punctuation, digits,
    /// whitespace collapsing, and Latin accents (precomposed, combining, the 'ayn and hamza marks, a
    /// dotted capital I, and letters with no decomposition). Change a fold rule and at least one of
    /// these changes with it.
    static let probes: [String] = [
        "إنَّمَا الْأَعْمَالُ بِالنِّيَّاتِ",
        "قَالَ رَسُولُ اللَّهِ ﷺ",
        "ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ",
        "الصَّلَاةُ خَيْرٌ مِنَ النَّوْمِ",
        "أَبُو هُرَيْرَةَ، ؤ، ئ، ء، ٱ، ى، ة، ٰ",
        "رَضِىَ شَىْءٍ أَبِى امرىء مَوْلاَىَ عَلَىَّ | عَلَى عَلَىَ يَحْيَىِ حَتَّىَّ هُدىً صلى مُوسَىٰ",
        "مَنْ كَانَ يُؤْمِنُ بِاللَّهِ وَالْيَوْمِ الْآخِرِ",
        "Narrated 'A'ishah (may Allah be pleased with her):",
        "The Messenger of Allah (ﷺ) said: \"Actions are (judged) by motives (niyyah)\"",
        "Mu'adh ibn Jabal - [of His] - Abu Dawud 1:23",
        "  doubled   spaces\tand\ttabs\nand\nnewlines  ",
        "MiXeD CaSe, punctuation!? and symbols +=%$#@ and digits 0123456789",
        "Ṣaḥīḥ al-Bukhārī, Jāmiʿ at-Tirmidhī, an-Nasāʾī, ʻUmar, Abi\u{0304} Da\u{0304}wu\u{0304}d, İbrāhīm, Muħammad, Øre, ß",
        "",
    ]

    /// One value standing for the whole fold: every probe run through BOTH folds, hashed. The packer
    /// writes it into each pack; the app checks its own against it before trusting prebuilt text.
    static var foldFingerprint: UInt64 {
        var joined = ""
        for probe in probes {
            joined += arabic(probe)
            joined += "\u{1}"
            joined += english(probe)
            joined += "\u{2}"
        }
        return fingerprint(of: joined)
    }

    /// The fingerprint of a daily-card blocked-word list: order-independent, so the two copies only
    /// have to agree on CONTENT. The packer stamps the list it used into the pack, and the app
    /// compares its own - a mismatch just means the app rechecks the words itself instead of trusting
    /// the precomputed flag, so an edit on one side can never produce a wrong daily card.
    static func wordListFingerprint(_ words: Set<String>) -> UInt64 {
        fingerprint(of: words.map { $0.lowercased() }.sorted().joined(separator: "\n"))
    }
}
