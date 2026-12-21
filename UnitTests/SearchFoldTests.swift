import XCTest
@testable import iPhone

/// Latin accents in search: `String.foldingLatinDiacritics` and every fold that carries it (Abu,
/// 2026-09-29: "Sunan Abī Dāwūd 3331, allow me to search this up with diacritics, so strip it").
final class SearchFoldTests: XCTestCase {

    func testFoldsAcademicTransliteration() {
        XCTAssertEqual("Sunan Abī Dāwūd".foldingLatinDiacritics, "Sunan Abi Dawud")
        XCTAssertEqual("Ṣaḥīḥ al-Bukhārī".foldingLatinDiacritics, "Sahih al-Bukhari")
        XCTAssertEqual("Jāmiʿ at-Tirmidhī".foldingLatinDiacritics, "Jami at-Tirmidhi")
        XCTAssertEqual("Nasāʾī".foldingLatinDiacritics, "Nasai")
        XCTAssertEqual("ʻUmar ibn al-Khaṭṭāb".foldingLatinDiacritics, "Umar ibn al-Khattab")
        XCTAssertEqual("Mûsa, Ibrâhîm, Muḥammad ﷺ".foldingLatinDiacritics, "Musa, Ibrahim, Muhammad ﷺ")
        XCTAssertEqual("ẒĀHIR, ḌUḤĀ".foldingLatinDiacritics, "ZAHIR, DUHA")
    }

    /// A pasted "ā" can arrive as "a" plus a combining macron.
    func testDecomposedAccentsFold() {
        XCTAssertEqual("Abi\u{0304} Da\u{0304}wu\u{0304}d".foldingLatinDiacritics, "Abi Dawud")
    }

    /// What a search field hands on: the query without the invisible marks that only steer direction.
    /// A right-to-left mark in front of "angels" (the keyboard's own doing, with an Arabic keyboard
    /// active) matched no ayah, and the Quran fold keeps such a mark to this day (2026-11-19).
    @MainActor
    func testSearchFieldsDropInvisibleDirectionMarks() {
        XCTAssertEqual("\u{200F}angels".removingInvisibleDirectionMarks, "angels")
        XCTAssertEqual("\u{200E}2:255\u{200E}".removingInvisibleDirectionMarks, "2:255")
        XCTAssertEqual("\u{202B}الملائكة\u{202C}".removingInvisibleDirectionMarks, "الملائكة")
        XCTAssertEqual("\u{2067}faith\u{2069}\u{FEFF}\u{200B}".removingInvisibleDirectionMarks, "faith")
        XCTAssertEqual("\u{061C}ملك".removingInvisibleDirectionMarks, "ملك")
        // Nothing else moves: letters, vowel marks, spaces, operators, and the joiners that spell words.
        let kept = "بِسْمِ ٱللَّهِ & mercy | \"the angels\" می\u{200C}خواهم"
        XCTAssertEqual(kept.removingInvisibleDirectionMarks, kept)
        XCTAssertEqual("".removingInvisibleDirectionMarks, "")
        // The reason the field has to: the fold itself lets the mark through.
        XCTAssertNotEqual(Settings.shared.cleanSearch("\u{200F}angels", whitespace: true), "angels")
    }

    /// Arabic keeps every mark (its own folds decide what they mean), and plain text comes back as is.
    func testArabicAndPlainTextPassThrough() {
        let arabic = "سُنَن أَبِي داوُد ١٥"
        XCTAssertEqual(arabic.foldingLatinDiacritics, arabic)
        let plain = "Sunan Abi Dawud 3331, 'A'ishah (may Allah be pleased with her)"
        XCTAssertEqual(plain.foldingLatinDiacritics, plain)
    }

    /// The Encyclopedia's byte fold and `IslamArticles.fold` must agree byte for byte ("-auditPacks").
    func testByteFoldMatchesStringFold() {
        let samples = [
            "Ṣaḥīḥ al-Bukhārī", "Jāmiʿ at-Tirmidhī 2664", "ʿĀʾishah (may Allah be pleased with her)",
            "Abi\u{0304} Da\u{0304}wu\u{0304}d", "İstanbul", "Mûsa, Ibrâhîm", "سُنَن أَبِي داوُد", "Plain text, 42.",
        ]
        for sample in samples {
            var bytes: [UInt8] = []
            HadeethEncStore.foldEnglish(sample, into: &bytes)
            XCTAssertEqual(bytes, Array(IslamArticles.fold(sample).utf8), sample)
        }
        XCTAssertEqual(IslamArticles.fold("Ṣaḥīḥ al-Bukhārī"), "sahih al bukhari")
    }

    /// The Quran search fold reads accents in the same single pass as its Arabic folds.
    @MainActor
    func testCleanSearchFoldsAccents() {
        let settings = Settings.shared
        XCTAssertEqual(settings.cleanSearch("Mūsā"), "musa")
        XCTAssertEqual(settings.cleanSearch("ʿImrān", whitespace: true), "imran")
        XCTAssertEqual(settings.cleanSearch("Al-Fātiḥah"), settings.cleanSearch("Al-Fatihah"))
    }

    /// The highlighter finds the accented word for a plain query and paints exactly the letters that
    /// matched: from the Ā the query's "a" folded onto, not the ʿayn mark before it (whole-word snapping
    /// was withdrawn on 2026-10-20).
    @MainActor
    func testHighlightFindsAccentedWord() {
        XCTAssertEqual(HighlightedSnippet.normalizeForSearchText("Ṣaḥīḥ", trimWhitespace: true), "sahih")
        let source = "Narrated ʿĀʾishah: the Prophet said"
        let spans = HighlightedSnippet.matchSpans(in: source, term: "aishah", guaranteeMatch: false)
        XCTAssertEqual(spans.count, 1)
        if let span = spans.first, let range = Range(span, in: source) {
            XCTAssertEqual(String(source[range]), "Āʾishah")
        }
    }

    /// No book's English search text still carries a letter the fold would change, so a plain query
    /// reaches every narration.
    func testPackSearchTextIsFolded() {
        for book in HadithCatalogBook.all {
            guard let url = HadithPack.bundledURL(book.slug), let pack = HadithPack(slug: book.slug, url: url) else {
                XCTFail("\(book.slug) did not open")
                continue
            }
            // Built with the fold the app queries with (Hadith-JSON-Engine's tools/pack/build.sh).
            XCTAssertTrue(pack.foldMatchesApp, "\(book.slug) was packed with another fold")
            var unfolded = 0
            pack.scanSearchFolds(in: 0..<pack.rows.count, isArabic: false) { _, fold in
                guard fold.contains(where: { $0 >= 0xC3 && ($0 <= 0xCD || $0 == 0xE1) }) else { return }
                if String(decoding: fold, as: UTF8.self).unicodeScalars.contains(where: LatinFold.affects) { unfolded += 1 }
            }
            XCTAssertEqual(unfolded, 0, book.slug)
        }
    }

    /// A narration spelled with accents is found by its plain spelling, through the same sweep the
    /// Hadith tab runs.
    func testPlainQueryFindsAccentedNarration() {
        var checked = 0
        for slug in ["tirmidhi", "muslim", "mishkat_almasabih"] {
            guard let url = HadithPack.bundledURL(slug), let pack = HadithPack(slug: slug, url: url) else {
                XCTFail("\(slug) did not open")
                continue
            }
            var found = 0
            for row in 0..<pack.rows.count where found < 3 {
                let strings = pack.strings(row: row)
                let words = (strings.text + " " + strings.narrator).split(whereSeparator: \.isWhitespace)
                guard let word = words.first(where: { word in
                    word.unicodeScalars.contains { LatinFold.base($0) != nil }
                        && HadithFold.english(String(word).foldingLatinDiacritics).count >= 3
                }) else { continue }
                let query = HadithFold.query(String(word))
                XCTAssertEqual(pack.matchingRows(in: row..<(row + 1), query: query, limit: 1), [row],
                               "\(slug) row \(row): \(word)")
                found += 1
            }
            checked += found
        }
        XCTAssertGreaterThan(checked, 0, "no accented narration found to check")
    }

    /// The packs' fold (`HadithFold.english`, copied from the engine) and the app's `LatinFold` read
    /// every Latin letter alike, so what the Hadith search finds is what the highlighter paints.
    func testPackFoldAgreesWithAppFold() {
        let strip = CharacterSet.punctuationCharacters.union(.symbols).union(.nonBaseCharacters)
        var disagreements: [String] = []
        for range: ClosedRange<UInt32> in [0x0020...0x036F, 0x1E00...0x1EFF] {
            for value in range {
                guard let scalar = Unicode.Scalar(value) else { continue }
                let app = String(String(scalar).foldingLatinDiacritics.unicodeScalars.filter { !strip.contains($0) }).lowercased()
                if HadithFold.english(String(scalar)) != app { disagreements.append(String(format: "U+%04X", value)) }
            }
        }
        XCTAssertEqual(disagreements, [])
        XCTAssertEqual(HadithFold.english("Sunan Abī Dāwūd, ʿĀʾishah, Muħammad"), "sunan abi dawud aishah muhammad")
    }
}

/// The hadith search's Match button (Abu, 2026-10-31: "Hadith search should support some things that
/// Quran search supports like exact match"): the word-edge rule the byte sweep applies to the prebuilt
/// folds (`HadithMatchRule`) and Exact's letter-for-letter check on the row's own text
/// (`HadithSearchFilters.LetterMatch`). Pure functions, no pack opened.
final class HadithMatchRuleTests: XCTestCase {

    // MARK: Word edges on the fold

    func testContainsFindsAnywhere() {
        // Inside a longer word, at a word's start or buried in it: anywhere.
        XCTAssertTrue(HadithMatchRule.contains.occurs("merc", in: "the mercies of allah"))
        XCTAssertTrue(HadithMatchRule.contains.occurs("mercy", in: "showmercy to them"))
        XCTAssertTrue(HadithMatchRule.contains.occurs("رب", in: "اربعة"))
        XCTAssertFalse(HadithMatchRule.contains.occurs("patience", in: "the mercies of allah"))
    }

    func testWholeWordNeedsBothEdges() {
        let rule = HadithMatchRule.wholeWord
        XCTAssertTrue(rule.occurs("mercy", in: "the mercy of allah"))
        XCTAssertFalse(rule.occurs("merc", in: "the mercies of allah"), "a leading edge alone is not a whole word")
        XCTAssertFalse(rule.occurs("mercy", in: "showmercy to them"), "a trailing edge alone is not a whole word")
        // The span's own edges count as word edges.
        XCTAssertTrue(rule.occurs("mercy", in: "mercy of allah"))
        XCTAssertTrue(rule.occurs("mercy", in: "of allah mercy"))
        XCTAssertTrue(rule.occurs("mercy", in: "mercy"))
        // A phrase needle: edges at the phrase's ends only.
        XCTAssertTrue(rule.occurs("mercy of", in: "the mercy of allah"))
        XCTAssertFalse(rule.occurs("mercy of", in: "the mercy offered"))
    }

    /// A hit the rule turns down is stepped over by one byte, so a real hit later in the row is found.
    func testRefusedHitStepsForwardOneByte() {
        XCTAssertTrue(HadithMatchRule.wholeWord.occurs("رب", in: "اربعة رب"))
        XCTAssertTrue(HadithMatchRule.wholeWord.occurs("ab", in: "xab ab"))
        XCTAssertTrue(HadithMatchRule.wholeWord.occurs("aa", in: "aaa aa"))
        XCTAssertFalse(HadithMatchRule.wholeWord.occurs("aa", in: "aaa aaa"))
        XCTAssertTrue(HadithMatchRule.startsWith.occurs("an", in: "banana and"))
    }

    func testStartsWithAndEndsWith() {
        XCTAssertTrue(HadithMatchRule.startsWith.occurs("merc", in: "the mercies of allah"))
        XCTAssertFalse(HadithMatchRule.startsWith.occurs("ercies", in: "the mercies of allah"))
        XCTAssertTrue(HadithMatchRule.endsWith.occurs("ies", in: "the mercies of allah"))
        XCTAssertFalse(HadithMatchRule.endsWith.occurs("merci", in: "the mercies of allah"))
        XCTAssertTrue(HadithMatchRule.endsWith.occurs("allah", in: "the mercies of allah"))
    }

    /// The English fold keeps its newlines and tabs, and a no-break space survives as C2 A0.
    func testEveryWhitespaceIsAWordEdge() {
        XCTAssertTrue(HadithMatchRule.wholeWord.occurs("mercy", in: "narrated abu hurairah\nmercy\tis wide"))
        XCTAssertTrue(HadithMatchRule.wholeWord.occurs("mercy", in: "his\u{00A0}mercy\u{00A0}is wide"))
        XCTAssertFalse(HadithMatchRule.wholeWord.occurs("mercy", in: "his\u{00A0}mercyis wide"))
    }

    func testEmptyNeedleAndShortFoldNeverMatch() {
        XCTAssertFalse(HadithMatchRule.wholeWord.occurs("", in: "mercy"))
        XCTAssertFalse(HadithMatchRule.contains.occurs("mercy of allah", in: "mercy"))
        XCTAssertFalse(HadithMatchRule.wholeWord.occurs("mercy", in: ""))
    }

    // MARK: The filters

    func testMatchFoldsIntoTheSession() {
        var filters = HadithSearchFilters()
        XCTAssertFalse(filters.hasSessionFilters)
        filters.match = .wholeWord
        XCTAssertTrue(filters.hasSessionFilters)
        XCTAssertEqual(filters.activeCount, 1)
        XCTAssertEqual(filters.activeCount(in: .oneChapter), 1)
        XCTAssertEqual(filters.needles(for: "mercy").rule, .wholeWord)
        XCTAssertEqual(filters.highlightWordRule(for: "mercy"), .wholeWord)
        filters.match = .exact
        XCTAssertEqual(filters.needles(for: "mercy").rule, .wholeWord, "Exact is whole words on the fold, letters on the row")
        XCTAssertEqual(filters.highlightWordRule(for: "mercy"), .wholeWord)
        filters.match = .startsWith
        XCTAssertEqual(filters.needles(for: "mer").rule, .startsWith)
        XCTAssertEqual(filters.highlightWordRule(for: "mercy"), .startsWith)
        filters.resetSession()
        XCTAssertEqual(filters.match, .contains)
        XCTAssertFalse(filters.hasSessionFilters)
        XCTAssertEqual(filters.needles(for: "mercy").rule, .contains)
        XCTAssertEqual(filters.highlightWordRule(for: "mercy"), .anywhere)
    }

    // MARK: Exact: letter for letter on the row

    func testExactEnglishKeepsCapitals() {
        let capital = HadithSearchFilters.LetterMatch("Mercy", words: .phrase)
        XCTAssertTrue(capital.matches(arabic: "", english: ["Narrated Abu Hurairah:", "The Mercy of Allah is wide."]))
        XCTAssertFalse(capital.matches(arabic: "", english: ["Narrated Abu Hurairah:", "The mercy of Allah is wide."]))
        let small = HadithSearchFilters.LetterMatch("mercy", words: .phrase)
        XCTAssertTrue(small.matches(arabic: "", english: ["", "The mercy of Allah is wide."]))
        XCTAssertFalse(small.matches(arabic: "", english: ["", "The mercies of Allah are wide."]))
        // Punctuation around a word is not a letter; the words of a phrase stay consecutive.
        let phrase = HadithSearchFilters.LetterMatch("mercy of Allah", words: .phrase)
        XCTAssertTrue(phrase.matches(arabic: "", english: ["", "\"The mercy of Allah,\" he said."]))
        XCTAssertFalse(phrase.matches(arabic: "", english: ["", "The mercy of the Lord, Allah."]))
    }

    /// A Latin query reads the narrator line and the narration together, as the fold stores them.
    func testExactEnglishSpansNarratorAndText() {
        let all = HadithSearchFilters.LetterMatch("Hurairah mercy", words: .allWords)
        XCTAssertTrue(all.matches(arabic: "", english: ["Narrated Abu Hurairah:", "The mercy of Allah is wide."]))
        XCTAssertFalse(all.matches(arabic: "", english: ["Narrated Abu Hurairah:", "The Mercy of Allah is wide."]))
        let any = HadithSearchFilters.LetterMatch("Hurairah patience", words: .anyWord)
        XCTAssertTrue(any.matches(arabic: "", english: ["Narrated Abu Hurairah:", "The mercy of Allah is wide."]))
        XCTAssertFalse(any.matches(arabic: "", english: ["Narrated Anas:", "The mercy of Allah is wide."]))
    }

    /// Marks go, letter forms stay: أ and ا, ة and ه, ى and ي are different letters here.
    func testExactArabicKeepsLetterFormsAndDropsMarks() {
        let taMarbuta = HadithSearchFilters.LetterMatch("رحمة", words: .phrase)
        XCTAssertTrue(taMarbuta.matches(arabic: "إِنَّ رَحْمَةَ اللَّهِ وَاسِعَةٌ", english: []))
        XCTAssertFalse(taMarbuta.matches(arabic: "إِنَّ رَحْمَهُ اللَّهُ", english: []))
        XCTAssertFalse(taMarbuta.matches(arabic: "بِرَحْمَةِ اللَّهِ", english: []), "a prefixed word is not the whole word")

        let hamza = HadithSearchFilters.LetterMatch("أربعة", words: .phrase)
        XCTAssertTrue(hamza.matches(arabic: "عَلَى أَرْبَعَةٍ", english: []))
        XCTAssertFalse(hamza.matches(arabic: "عَلَى اربعة", english: []))

        let maqsurah = HadithSearchFilters.LetterMatch("على", words: .phrase)
        XCTAssertTrue(maqsurah.matches(arabic: "عَلَى أَرْبَعَةٍ", english: []))
        XCTAssertFalse(maqsurah.matches(arabic: "علي بن أبي طالب", english: []))

        // A query typed with tashkeel matches the same letters written bare.
        let vocalized = HadithSearchFilters.LetterMatch("رَحْمَة", words: .phrase)
        XCTAssertTrue(vocalized.matches(arabic: "رحمة الله", english: []))
    }

    func testExactArabicReadsTheArabicOnly() {
        let arabic = HadithSearchFilters.LetterMatch("رحمة", words: .phrase)
        XCTAssertFalse(arabic.matches(arabic: "", english: ["", "رحمة"]))
        let english = HadithSearchFilters.LetterMatch("mercy", words: .phrase)
        XCTAssertFalse(english.matches(arabic: "mercy", english: ["", ""]))
    }
}

/// Hide Tashkeel and Signs for the hadiths' Arabic (2026-12-13): the spans a search worked out over the
/// full text are moved onto the stripped text, so a cross-language or windowed match still paints the
/// right letters, and a span that held only marks is dropped.
@MainActor
final class HadithTashkeelSpanTests: XCTestCase {

    func testSpansFollowTheStrippedText() {
        let settings = Settings.shared
        let was = settings.hideHadithTashkeel
        defer { settings.hideHadithTashkeel = was }

        let full = "قَالَ رَسُولُ ٱللَّهِ"
        let word = (full as NSString).range(of: "رَسُولُ")
        let markOnly = NSRange(location: 1, length: 1)

        settings.hideHadithTashkeel = false
        XCTAssertEqual(HadithTashkeel.shown(full, spans: [word, markOnly]).text, full)
        XCTAssertEqual(HadithTashkeel.shown(full, spans: [word, markOnly]).spans, [word, markOnly])

        settings.hideHadithTashkeel = true
        let shown = HadithTashkeel.shown(full, spans: [word, markOnly])
        XCTAssertEqual(shown.text, "قال رسول الله")
        XCTAssertEqual(shown.spans.map { (shown.text as NSString).substring(with: $0) }, ["رسول"])
        // A span past the end is dropped, not trapped on.
        XCTAssertTrue(HadithTashkeel.shown(full, spans: [NSRange(location: 40, length: 3)]).spans.isEmpty)
    }

    /// Beginner Mode and Hide Dots for the hadiths (2026-12-20): the spans ride through the dotless swap
    /// and the letter spacing onto the very letters they held, never the gap after the last one, and
    /// a search's own text (`spacing: false`, `dots: false`) is left as the search matched it.
    func testSpansFollowBeginnerSpacingAndHiddenDots() {
        let settings = Settings.shared
        let was = (settings.hideHadithTashkeel, settings.hideHadithDots, settings.hadithBeginnerMode)
        defer { (settings.hideHadithTashkeel, settings.hideHadithDots, settings.hadithBeginnerMode) = was }

        let full = "قَالَ رَسُولُ ٱللَّهِ"
        let word = (full as NSString).range(of: "رَسُولُ")

        settings.hideHadithTashkeel = true
        settings.hideHadithDots = false
        settings.hadithBeginnerMode = true
        let spaced = HadithTashkeel.shown(full, spans: [word])
        XCTAssertEqual(spaced.text, "ق ا ل   ر س و ل   ا ل ل ه")
        XCTAssertEqual(spaced.spans.map { (spaced.text as NSString).substring(with: $0) }, ["ر س و ل"])
        XCTAssertEqual(HadithTashkeel.shown(full, spacing: false), "قال رسول الله")

        settings.hideHadithDots = true
        let dotless = HadithTashkeel.shown(full, spans: [word])
        XCTAssertEqual(dotless.text, "قال رسول الله".removingArabicDots.beginnerSpaced)
        XCTAssertEqual(dotless.spans.map { (dotless.text as NSString).substring(with: $0) }, ["ر س و ل"])
        XCTAssertEqual(HadithTashkeel.shown(full, dots: false, spacing: false), "قال رسول الله")

        // The settings page's samples vary one switch at a time.
        XCTAssertEqual(Settings.hadithLetters("بِالنِّيَّاتِ", tashkeel: true, dots: false, beginner: true), "ب ا ل ن ي ا ت")
    }

    // MARK: Exact Letters

    private func letters(_ words: String..., without: [String] = [], any: Bool = false) throws -> SearchLetters {
        try XCTUnwrap(SearchLetters(words.map { .init($0) }, excluded: without.map { .init($0) }, any: any))
    }

    /// Exact Letters (Abu, 2026-12-20: "if I search up أن I don't want example of ان showing up and vice
    /// versa where basically no letter gets replaced").
    func testExactLettersReplaceNoLetter() throws {
        XCTAssertTrue(try letters("أن").hold(in: "أَنَّ ٱللَّهَ"))
        XCTAssertFalse(try letters("أن").hold(in: "إِنَّ ٱللَّهَ"))
        XCTAssertFalse(try letters("أن").hold(in: "ان الله"))
        XCTAssertFalse(try letters("ان").hold(in: "أن الله"))
        XCTAssertTrue(try letters("ان").hold(in: "ان الله"))
        XCTAssertFalse(try letters("رحمه").hold(in: "رَحۡمَة"))
        XCTAssertFalse(try letters("على").hold(in: "علي"))
        // Tashkeel, the mushaf's signs and capitals are no letters.
        XCTAssertTrue(try letters("الله").hold(in: "ٱللَّهِ"))
        XCTAssertTrue(try letters("mercy").hold(in: "Mercy"))
        // One letter written two ways: the wasl alif, the madd's alif, the hamza over a tatweel.
        XCTAssertTrue(try letters("آمنوا").hold(in: "ءَامَنُواْ"))
        XCTAssertTrue(try letters("شيئا").hold(in: "شَيۡـًٔا"))
        // The small alif reads with an alif or without one.
        XCTAssertTrue(try letters("الكتاب").hold(in: "ٱلۡكِتَٰبُ"))
        XCTAssertTrue(try letters("الرحمن").hold(in: "ٱلرَّحۡمَٰنِ"))
        XCTAssertTrue(try letters("الرحمان").hold(in: "ٱلرَّحۡمَٰنِ"))
    }

    func testExactLettersHoldTheMatchRuleAndTheWithoutWords() throws {
        let whole = try XCTUnwrap(SearchLetters([.init("أن", startsWord: true, endsWord: true)]))
        XCTAssertTrue(whole.hold(in: "قال أن يفعل"))
        XCTAssertFalse(whole.hold(in: "أنزل"))
        XCTAssertFalse(try letters("قال", without: ["أن"]).hold(in: "قال أن يفعل"))
        XCTAssertTrue(try letters("قال", without: ["أن"]).hold(in: "قال ان يفعل"))
        XCTAssertTrue(try letters("أن", "قال", any: true).hold(in: "قال ان"))
        XCTAssertFalse(try letters("أن", "قال").hold(in: "قال ان"))
        XCTAssertNil(SearchLetters([.init("ًٌ")]))
    }

    /// What is lit is what was typed, whole letters with the marks on them.
    func testExactLettersLightWhatWasTyped() throws {
        let text = "إِنَّ أَنَّ أَن"
        XCTAssertEqual(try letters("أن").ranges(in: text).map { String(text[$0]) }, ["أَنَّ", "أَن"])
        let book = "ذَٰلِكَ ٱلۡكِتَٰبُ"
        XCTAssertEqual(try letters("الكتاب").ranges(in: book).map { String(book[$0]) }, ["ٱلۡكِتَٰبُ"])
    }

    /// Against the shipped Quran: أن and إن never answer for each other, and together they are what the
    /// ordinary search finds.
    @MainActor
    func testExactLettersNarrowTheQuranSearch() async throws {
        let data = QuranData.shared
        await data.waitUntilLoaded()
        data.ensureVerseSearchIndex()
        for await ready in data.$isVerseSearchReady.values where ready { break }
        let snapshot = try XCTUnwrap(data.verseSearchSnapshot())

        var filters = QuranSearchFilters()
        filters.exactLetters = true
        func found(_ word: String, exact: Bool) -> Set<String> {
            let scope = filters.scope(surahs: snapshot.surahs, letters: exact ? filters.letters(for: word) : nil)
            return Set(snapshot.search(term: word, limit: .max, scope: scope).map { "\($0.surah):\($0.ayah)" })
        }
        let plain = found("إن", exact: false), below = found("إن", exact: true), above = found("أن", exact: true)
        XCTAssertFalse(below.isEmpty)
        XCTAssertFalse(above.isEmpty)
        XCTAssertLessThan(below.count, plain.count)
        XCTAssertTrue(below.isSubset(of: plain))
        // 108:1 opens with إِنَّآ and has no أن; 72:1 has both. 2:6 has إِنَّ, and أن inside ءَأَنذَرۡتَهُمۡ.
        XCTAssertTrue(below.contains("108:1"))
        XCTAssertFalse(above.contains("108:1"))
        XCTAssertTrue(below.contains("72:1") && above.contains("72:1"))
        XCTAssertTrue(below.contains("2:6") && above.contains("2:6"))
        // The mushaf writes إِسۡرَٰٓءِيلَ with a hamza on the line, so the everyday spelling is another word here.
        XCTAssertTrue(found("إسرائيل", exact: true).isEmpty)
        for word in ["الكتاب", "الرحمن", "آمنوا", "في", "على", "شيئا", "إسرءيل", "موسى"] {
            let exact = found(word, exact: true)
            XCTAssertFalse(exact.isEmpty, "\(word) finds nothing with Exact Letters")
        }
    }

    // MARK: A chart's callout and the finger

    /// Abu, 2026-12-20: "Sometimes the popover is covered by my finger so be smart about it".
    func testACalloutStaysClearOfTheFinger() {
        let size = CGSize(width: 140, height: 40), width: CGFloat = 340
        func origin(x: CGFloat, top: CGFloat, finger: CGPoint?, roof: CGFloat = -200) -> CGPoint {
            DataCalloutLayout.origin(of: size, width: width, x: x, top: top, ceiling: nil, finger: finger, roof: roof)
        }
        /// A callout too wide to stand on either side of a finger in the middle may touch its edge.
        func covered(_ origin: CGPoint, by finger: CGPoint) -> Bool {
            let side = DataCalloutLayout.fingerSide - 16
            return origin.x < finger.x + side && origin.x + size.width > finger.x - side
                && origin.y + size.height > finger.y - DataCalloutLayout.fingertip
        }

        // No finger (a tap has lifted, VoiceOver): over what it marks, as before.
        XCTAssertEqual(origin(x: 170, top: 100, finger: nil), CGPoint(x: 100, y: 54))
        // A finger well below leaves it there.
        XCTAssertEqual(origin(x: 170, top: 100, finger: CGPoint(x: 170, y: 160)), CGPoint(x: 100, y: 54))
        // On the mark itself, it rises over the fingertip.
        let on = CGPoint(x: 170, y: 104)
        XCTAssertEqual(origin(x: 170, top: 100, finger: on).y, 20)
        // Wherever the finger is, and however little room there is over it, it is never underneath.
        for roof in [CGFloat(-200), 0] {
            for x in stride(from: CGFloat(0), through: width, by: 10) {
                for y in stride(from: CGFloat(0), through: 200, by: 10) {
                    let finger = CGPoint(x: x, y: y)
                    let place = origin(x: x, top: y, finger: finger, roof: roof)
                    XCTAssertFalse(covered(place, by: finger), "covered at \(finger), roof \(roof)")
                    XCTAssertGreaterThanOrEqual(place.x, 0)
                    XCTAssertLessThanOrEqual(place.x + size.width, width)
                }
            }
        }
    }
}
