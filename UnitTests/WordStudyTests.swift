import XCTest
@testable import iPhone

/// The word card's tokens and the riwayat comparisons' spelling key (Quality Guide, Phase 8).
final class WordStudyTests: XCTestCase {

    /// K10: a space carrying a mark (" ۚ", ad-Duri's and as-Susi's 4:44) is cut the same way by the
    /// token list and the UTF-16 ranges a tap is read from. `split` saw one whitespace Character
    /// there, so every word after it was one off.
    func testTokensMatchRangesAcrossAMarkedSpace() {
        // اُ۬لسَّبِيلَ ۚ وَاَللَّهُ
        let text = "\u{0627}\u{064F}\u{06EC}\u{0644}\u{0633}\u{064E}\u{0651}\u{0628}\u{0650}\u{064A}\u{0644}\u{064E} \u{06DA} \u{0648}\u{064E}\u{0627}\u{064E}\u{0644}\u{0644}\u{064E}\u{0651}\u{0647}\u{064F}"
        let ranges = WordTokens.ranges(in: text)
        let tokens = WordTokens.tokens(in: text)
        XCTAssertEqual(ranges.count, 3)
        XCTAssertEqual(tokens, ranges.map { (text as NSString).substring(with: $0) })
        XCTAssertEqual(WordTokens.count(in: text), ranges.count)
        XCTAssertEqual(tokens[1], "\u{06DA}")
    }

    /// The card's coloured word is cut from the painted ayah by TOKEN, never by the raw text's
    /// offsets. Under the Dot notation each hamzat al-wasl is three characters where the raw text
    /// has one, so a raw range sat two characters early per wasl before the word: the last word of
    /// 58:5 showed "ذَابٌ مّ" and of 6:2 a stray mark and "تَمْتَرُو" (Abu, 2026-11-16).
    func testStyledWordIsCutByTokenUnderTheDotNotation() throws {
        let data = QuranData.shared
        for (sid, aid) in [(58, 5), (6, 2), (1, 2)] {
            let surah = try XCTUnwrap(data.quran.first { $0.id == sid })
            let ayah = try XCTUnwrap(surah.ayahs.first { $0.id == aid })
            let raw = ayah.rawArabicText(surahId: sid, qiraahOverride: "")
            let dot = ayah.displayArabicText(surahId: sid, clean: false, removeDots: false, qiraahOverride: "", waslSign: .dot)
            let styled = try XCTUnwrap(
                TajweedStore.shared.attributedText(surah: sid, ayah: aid, text: raw, removeArabicDots: false, waslSign: .dot),
                "\(sid):\(aid) painted nothing"
            )
            let rawRanges = WordTokens.ranges(in: raw)
            let shown = WordTokens.tokens(in: dot)
            XCTAssertEqual(shown.count, rawRanges.count, "\(sid):\(aid) the notation changed the word count")
            for index in shown.indices {
                let cut = try XCTUnwrap(WordTokens.styledToken(index, in: styled, expecting: rawRanges.count))
                XCTAssertEqual(String(cut.characters), shown[index], "\(sid):\(aid) word \(index + 1)")
            }
            // What the card did before: the raw range, read off the painted text, is another word.
            let last = try XCTUnwrap(rawRanges.last)
            XCTAssertNotEqual(NSAttributedString(styled).attributedSubstring(from: last).string, shown[shown.count - 1],
                              "\(sid):\(aid) no wasl before the last word: pick another ayah")
            // A painted text that counts its words differently is refused, not cut on a guess.
            XCTAssertNil(WordTokens.styledToken(0, in: styled, expecting: rawRanges.count + 1))
        }
    }

    /// K4: two prints read alike when only the silent letter ring (kept by Hafs's text alone), a stop
    /// sign, or the marks' byte order differ. A vowel is a reading.
    func testSpellingKey() {
        // كَفَرُواْ, كَفَرُوا
        XCTAssertEqual(QiraahSpelling.key("\u{0643}\u{064E}\u{0641}\u{064E}\u{0631}\u{064F}\u{0648}\u{0627}\u{0652}"),
                       QiraahSpelling.key("\u{0643}\u{064E}\u{0641}\u{064E}\u{0631}\u{064F}\u{0648}\u{0627}"))
        // بِأَعۡدَآئِكُمۡۚ, بِأَعۡدَآئِكُمۡ
        XCTAssertEqual(QiraahSpelling.key("\u{0628}\u{0650}\u{0623}\u{064E}\u{0639}\u{06E1}\u{062F}\u{064E}\u{0622}\u{0626}\u{0650}\u{0643}\u{064F}\u{0645}\u{06E1}\u{06DA}"),
                       QiraahSpelling.key("\u{0628}\u{0650}\u{0623}\u{064E}\u{0639}\u{06E1}\u{062F}\u{064E}\u{0622}\u{0626}\u{0650}\u{0643}\u{064F}\u{0645}\u{06E1}"))
        // shadda then fatha, fatha then shadda
        XCTAssertEqual(QiraahSpelling.key("\u{0644}\u{0651}\u{064E}"), QiraahSpelling.key("\u{0644}\u{064E}\u{0651}"))
        // a stop sign standing as a word of its own leaves no double space
        XCTAssertEqual(QiraahSpelling.key("\u{0628}\u{064E} \u{06DA} \u{0648}\u{064E}"), QiraahSpelling.key("\u{0628}\u{064E} \u{0648}\u{064E}"))
        // مَٰلِكِ, مَلِكِ
        XCTAssertNotEqual(QiraahSpelling.key("\u{0645}\u{064E}\u{0670}\u{0644}\u{0650}\u{0643}\u{0650}"),
                          QiraahSpelling.key("\u{0645}\u{064E}\u{0644}\u{0650}\u{0643}\u{0650}"))
    }

    /// The word card names the sign printed on the tapped word (Abu, 2026-12-06), read off the app's
    /// own Hafs text: the two triplets of 2:2, a stop on 2:255, the sajdah of 96:19, the sakt of 75:27,
    /// the ۞ that opens 2:142 on its first word, and nothing on a bare word.
    func testTheWordCardFindsTheSignOnTheWord() throws {
        func keys(_ surah: Int, _ ayah: Int, _ index: Int) throws -> [String] {
            let found = try XCTUnwrap(QuranData.shared.ayah(surah: surah, ayah: ayah))
            let tokens = WordTokens.tokens(in: found.rawArabicText(surahId: surah, qiraahOverride: ""))
            return WordSigns.signs(tokens: tokens, index: index).map(\.key)
        }
        XCTAssertEqual(try keys(2, 2, 3), ["stopAtOne"])     // رَيۡبَۛ
        XCTAssertEqual(try keys(2, 2, 4), ["stopAtOne"])     // فِيهِۛ
        XCTAssertEqual(try keys(2, 2, 1), [])                // ٱلۡكِتَٰبُ
        XCTAssertEqual(try keys(2, 255, 6), ["permissible"]) // ٱلۡقَيُّومُۚ
        XCTAssertEqual(try keys(96, 19, 4), ["sujood"])      // وَٱقۡتَرِب۩
        XCTAssertEqual(try keys(75, 27, 1), ["shortPause"])  // مَنۡۜ
        XCTAssertEqual(try keys(2, 142, 1), ["hizb"])        // ۞ سَيَقُولُ
    }

    /// A stop mark a riwayah text sets apart (" ۚ ") belongs to the word before it, never after.
    func testAStandaloneStopMarkBelongsToTheWordBeforeIt() {
        let tokens = ["\u{0628}\u{064E}", "\u{06DA}", "\u{0648}\u{064E}"]
        XCTAssertEqual(WordSigns.signs(tokens: tokens, index: 0).map(\.key), ["permissible"])
        XCTAssertEqual(WordSigns.signs(tokens: tokens, index: 2).map(\.key), [])
    }

    /// The small seen is a short pause only where a word ends on it. Over a saad inside a word it
    /// says how the saad is read (as a seen in 2:245 and 7:69; a saad, with the seen allowed, in
    /// 52:37), and until 2026-12-08 the card told the reader to pause in the middle of those three
    /// words. The five words that end on the sign keep it, and no other word of the Quran has it.
    func testASmallSeenInsideAWordIsNotAShortPause() async throws {
        let data = QuranData.shared
        await data.waitUntilLoaded()
        var pauses: [String] = []
        var insideAWord: [String] = []
        for surah in data.quran {
            for ayah in surah.ayahs {
                let tokens = WordTokens.tokens(in: ayah.rawArabicText(surahId: surah.id, qiraahOverride: ""))
                for index in tokens.indices where tokens[index].unicodeScalars.contains(where: { $0.value == 0x06DC }) {
                    let keys = WordSigns.signs(tokens: tokens, index: index).map(\.key)
                    if keys.contains("shortPause") {
                        pauses.append("\(surah.id):\(ayah.id)")
                    } else {
                        insideAWord.append("\(surah.id):\(ayah.id)")
                    }
                }
            }
        }
        XCTAssertEqual(pauses, ["18:1", "36:52", "69:28", "75:27", "83:14"])
        XCTAssertEqual(insideAWord, ["2:245", "7:69", "52:37"])

        // A seen set apart after the word, as a riwayah text may print it, is still that word's pause.
        let apart = ["\u{0645}\u{064E}\u{0646}\u{06E1}", "\u{06DC}", "\u{0631}\u{064E}\u{0627}\u{0642}\u{0656}"]
        XCTAssertEqual(WordSigns.signs(tokens: apart, index: 0).map(\.key), ["shortPause"])
        // The stop sign on بَصۜۡطَةٗۖ stays when its seen goes.
        let stature = ["\u{0628}\u{064E}\u{0635}\u{06DC}\u{06E1}\u{0637}\u{064E}\u{0629}\u{0657}\u{06D6}"]
        XCTAssertEqual(WordSigns.signs(tokens: stature, index: 0).map(\.key), ["preferContinue"])
    }

    // MARK: The page the card opens on

    private func opening(_ start: WordMeaningSheet.WordStudyTab? = nil, last: String?, qiraat: Bool = true) -> WordMeaningSheet.WordStudyTab {
        WordMeaningSheet.openingTab(start: start, remembered: last, offersQiraat: qiraat)
    }

    func testCardOpensOnTheLastPage() {
        for tab in WordMeaningSheet.WordStudyTab.allCases {
            XCTAssertEqual(opening(last: tab.rawValue), tab)
        }
        XCTAssertEqual(opening(last: nil), .meaning)
        XCTAssertEqual(opening(last: "a page that is gone"), .meaning)
    }

    /// Qiraat leaves the card with its switch, so a card left there opens on Meaning, not on an empty page.
    func testCardLeftOnQiraatOpensOnMeaningOnceQiraatIsOff() {
        XCTAssertEqual(opening(last: "qiraat", qiraat: false), .meaning)
        XCTAssertEqual(opening(last: "tajweed", qiraat: false), .tajweed)
    }

    /// Quran Words opens every word on its Root page, wherever the reader left the card.
    func testADoorsOwnPageComesFirst() {
        XCTAssertEqual(opening(.root, last: "tajweed"), .root)
        XCTAssertEqual(opening(.meaning, last: "tajweed"), .meaning)
    }

    // MARK: - Share Word

    @MainActor
    private func shared(_ surahID: Int, _ ayahID: Int, _ token: Int, meaning: String = "") throws -> SharedWord {
        let surah = try XCTUnwrap(QuranData.shared.quran.first { $0.id == surahID })
        let ayah = try XCTUnwrap(surah.ayahs.first { $0.id == ayahID })
        let text = WordTokens.tokens(in: ayah.rawArabicText(surahId: surahID, qiraahOverride: ""))[token]
        return try XCTUnwrap(SharedWord.make(surah: surah, ayah: ayah, token: token, text: text, meaning: meaning))
    }

    /// The last word of 2:35: every part is there to choose, and turning them all off leaves the word.
    @MainActor
    func testAWordIsSharedWithThePartsChosen() throws {
        let word = try shared(2, 35, 17, meaning: "the wrongdoers")
        XCTAssertEqual(word.root?.filter { !$0.isWhitespace }, "ظلم")
        XCTAssertFalse(word.rules.isEmpty)
        XCTAssertFalse(word.grammar.isEmpty)
        XCTAssertGreaterThan(word.rootUses, 300)

        var parts = SharedWord.Parts()
        let usual = word.composed(parts)
        XCTAssertTrue(usual.hasPrefix(word.text))
        XCTAssertTrue(usual.contains("the wrongdoers"))
        XCTAssertTrue(usual.hasSuffix(word.reference))
        XCTAssertFalse(usual.contains(word.ayahText), "the ayah goes only when it is asked for")

        parts.ayah = true
        XCTAssertTrue(word.composed(parts).contains(word.ayahText))

        let none = SharedWord.Parts(transliteration: false, meaning: false, tajweed: false, root: false, grammar: false,
                                    ayah: false, reference: false)
        XCTAssertEqual(word.composed(none), word.text)
    }

    /// A particle has no root, so nothing is said of one; a place past the ayah's end is no word.
    @MainActor
    func testAWordWithoutARootSaysNothingOfOne() throws {
        let min = try shared(2, 35, 16)
        XCTAssertNil(min.root)
        XCTAssertFalse(min.composed(SharedWord.Parts()).contains("Root"))
        XCTAssertNil(SharedWord.make(surah: min.surah, ayah: min.ayah, token: 99, text: "", meaning: ""))
    }

    /// A chip gives a rule's length once: "Madd Letters (2 Counts)" already has it.
    func testAChipSaysALengthOnce() {
        func chip(_ english: String, _ counts: String?) -> String {
            SharedWord.Rule(id: "", name: "", english: english, counts: counts, color: .red).chip
        }
        XCTAssertEqual(chip("Madd Letters (2 Counts)", "2 counts"), "Madd Letters (2 Counts)")
        XCTAssertEqual(chip("Heavy Letter", nil), "Heavy Letter")
        XCTAssertTrue(chip("Ending Madd", "2, 4, or 6 counts").hasSuffix("2, 4, or 6 counts"))
    }

    /// Every design draws the card, and each part makes it taller. In the longest ayah too.
    @MainActor
    func testTheCardIsDrawnInEveryDesign() throws {
        let word = try shared(2, 35, 17, meaning: "the wrongdoers")
        var bare = SharedWord.Parts(), full = SharedWord.Parts()
        bare.tajweed = false; bare.root = false; bare.grammar = false
        full.ayah = true
        for backdrop in ShareBackdrop.allCases {
            let small = ShareWordSheet.drawImage(ShareWordSheet.renderInput(word, parts: bare, backdrop: backdrop))
            let large = ShareWordSheet.drawImage(ShareWordSheet.renderInput(word, parts: full, backdrop: backdrop))
            XCTAssertGreaterThan(small.size.width, 200)
            XCTAssertEqual(small.size.width, large.size.width, "\(backdrop)")
            XCTAssertGreaterThan(large.size.height, small.size.height + 100, "\(backdrop)")
        }
        let long = try shared(2, 282, 5)
        XCTAssertGreaterThan(ShareWordSheet.drawImage(ShareWordSheet.renderInput(long, parts: full, backdrop: .classic)).size.height, 1000)
    }
}
