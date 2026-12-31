import XCTest
@testable import iPhone

/// The reading rules of the other riwayat (madd, ghunnah, qalqalah and the rest), read off each text's
/// own spelling by `QiraahReadingRules` and drawn under the print's colours by `QiraahTajweedStore`.
final class QiraahReadingRulesTests: XCTestCase {
    private var tags: [String] { QiraatRoster.voices.map(\.tag) }

    /// The riwayat's text columns load only when something asks for them (as in `QiraatMaddTests`).
    @MainActor
    private func withRiwayahColumns(_ body: () async throws -> Void) async throws {
        let quranData = QuranData.shared
        await quranData.waitUntilLoaded()
        let settings = Settings.shared
        let previous = settings.showQiraahDetails
        let loaded = quranData.surah(1)?.ayahs.first?.textWarsh != nil
        if !loaded {
            settings.showQiraahDetails = true
            quranData.reloadForQiraahAvailabilityChange()
            let deadline = Date().addingTimeInterval(20)
            while quranData.surah(1)?.ayahs.first?.textWarsh == nil, Date() < deadline { try await Task.sleep(nanoseconds: 50_000_000) }
        }
        let outcome: Result<Void, Error>
        do { outcome = .success(try await body()) } catch { outcome = .failure(error) }
        if !loaded {
            settings.showQiraahDetails = previous
            quranData.reloadForQiraahAvailabilityChange()
        }
        try outcome.get()
    }

    /// Every ayah of one riwayah in its own numbering, as (surah, ayah, text).
    @MainActor
    private func ayahs(of tag: String) -> [(surah: Int, ayah: Int, text: String)] {
        QuranData.shared.quran.flatMap { surah in
            surah.ayahs.filter { $0.existsInQiraah(tag, surahID: surah.id) }
                .map { (surah.id, $0.id, $0.rawArabicText(surahId: surah.id, qiraahOverride: tag)) }
        }
    }

    /// The pause signs, the sajdah line and the rub mark: neither painter owns them.
    private func isOrnament(_ unit: UInt16) -> Bool {
        (0x06D6...0x06DB).contains(unit) || unit == 0x06DE || unit == 0x06E9 || unit == 0x06E4
    }

    /// The rule of the `index`th letter of a phrase (letters only: no marks, no tatweel).
    private func rule(_ text: String, letter index: Int, stoppingOnAddedYa: Bool = false) -> QiraahReadingRule? {
        let units = Array(text.utf16)
        let letters = units.indices.filter { (0x0621...0x064A).contains(units[$0]) && units[$0] != 0x0640 || units[$0] == 0x0671 }
        return QiraahReadingRules.rules(in: text, stoppingOnAddedYa: stoppingOnAddedYa)[letters[index]]
    }

    /// The rule of the last `unit` of a phrase: a small letter, which `rule(_:letter:)` does not count.
    private func rule(_ text: String, last unit: UInt16, stoppingOnAddedYa: Bool = false) -> QiraahReadingRule? {
        let units = Array(text.utf16)
        guard let index = units.lastIndex(of: unit) else {
            XCTFail("no such letter")
            return nil
        }
        return QiraahReadingRules.rules(in: text, stoppingOnAddedYa: stoppingOnAddedYa)[index]
    }

    // MARK: Hafs is the answer key

    /// On Hafs's own text the reading rules say what Hafs's painter paints, letter for letter, in all but
    /// these ayahs. Each is one the painter gets wrong or treats as a special case of Hafs alone: the lam
    /// of the Name after a tanween (7:164, 11:31, light when read on), a small ya that is a consonant
    /// (7:196, 25:49, 46:33, 75:40), the tanween's seat under the sajdah line (19:58, 32:15, 38:24), the
    /// pronoun's small ya at an ayah's end (75:16, 80:24, 27:36), the eased hamzah's alif (41:44) and
    /// لِيَسُـُٔواْ (17:7).
    @MainActor
    func testHafsReadsAsItsOwnPainterPaints() async throws {
        let data = QuranData.shared
        await data.waitUntilLoaded()
        let store = TajweedStore.legendExamples
        var differ: [String: Int] = [:]
        var painted = 0
        for surah in data.quran {
            for ayah in surah.ayahs {
                let text = ayah.rawArabicText(surahId: surah.id, qiraahOverride: "")
                let units = Array(text.utf16)
                let theirs = store.wordPainters(surah: surah.id, ayah: ayah.id, text: text,
                                                wordRange: NSRange(location: 0, length: units.count), stopping: true)
                let mine = QiraahReadingRules.rules(in: text)
                XCTAssertEqual(theirs.count, units.count)
                XCTAssertEqual(mine.count, units.count)
                for index in units.indices where index < theirs.count && index < mine.count && !isOrnament(units[index]) {
                    if mine[index] != nil { painted += 1 }
                    if theirs[index]?.category.rawValue != mine[index]?.rawValue { differ["\(surah.id):\(ayah.id)", default: 0] += 1 }
                }
            }
        }
        XCTAssertEqual(differ, [
            "7:164": 3, "7:196": 4, "11:31": 3, "17:7": 1, "19:58": 1, "25:49": 3, "27:36": 1,
            "32:15": 1, "38:24": 1, "41:44": 2, "46:33": 3, "75:16": 2, "75:40": 3, "80:24": 2,
        ])
        XCTAssertGreaterThan(painted, 150_000)
    }

    // MARK: What a page writes its own way

    /// The Madani pages write ٱلَّذِينَ with one lam and no shaddah, and that lam is read: only a letter
    /// before a doubled one is dropped.
    func testASingleLamIsRead() {
        // Qalun 2:3 وَالذِينَ يُؤۡمِنُونَ
        let phrase = "\u{0648}\u{064E}\u{0627}\u{0644}\u{0630}\u{0650}\u{064A}\u{0646}\u{064E} \u{064A}\u{064F}\u{0624}\u{06E1}\u{0645}\u{0650}\u{0646}\u{064F}\u{0648}\u{0646}\u{064E}"
        XCTAssertEqual(rule(phrase, letter: 1), .hamzatWaslSilent)
        XCTAssertNil(rule(phrase, letter: 2))
        XCTAssertEqual(rule(phrase, letter: 4), .maddNatural)
    }

    /// Warsh moves a hamzah's vowel onto the lam before it. The alif left after the lam is a seat that is
    /// not read (اِ۬لَارۡضِ) or the long vowel the hamzah had (بِالَاخِرَةِ): the two are written alike.
    func testWarshsAlifAfterTheArticle() {
        // Warsh 2:10 فِي اِ۬لَارۡضِ قَالُوٓاْ
        let seat = "\u{0641}\u{0650}\u{064A} \u{0627}\u{0650}\u{06EC}\u{0644}\u{064E}\u{0627}\u{0631}\u{06E1}\u{0636}\u{0650} \u{0642}\u{064E}\u{0627}\u{0644}\u{064F}\u{0648}\u{0653}\u{0627}\u{0652}"
        XCTAssertEqual(rule(seat, letter: 1), .droppedLetter)      // the ya of فِي before the joining alif
        XCTAssertEqual(rule(seat, letter: 2), .hamzatWaslSilent)
        XCTAssertEqual(rule(seat, letter: 4), .droppedLetter)
        XCTAssertEqual(rule(seat, letter: 5), .tafkhim)
        // Warsh 2:3 قَبۡلِكَ وَبِالَاخِرَةِ هُمۡ
        let long = "\u{0642}\u{064E}\u{0628}\u{06E1}\u{0644}\u{0650}\u{0643}\u{064E} \u{0648}\u{064E}\u{0628}\u{0650}\u{0627}\u{0644}\u{064E}\u{0627}\u{062E}\u{0650}\u{0631}\u{064E}\u{0629}\u{0650} \u{0647}\u{064F}\u{0645}\u{06E1}"
        XCTAssertEqual(rule(long, letter: 6), .hamzatWaslSilent)
        XCTAssertEqual(rule(long, letter: 8), .maddNatural)
    }

    /// As-Susi merges a word's last letter into the next word's first: the page leaves it bare and
    /// doubles the next one, and the bare letter is written and not read.
    func testSusisMergedLastLetter() {
        // as-Susi 2:29 وَإِذۡ قَال رَّبُّكَ
        let phrase = "\u{0648}\u{064E}\u{0625}\u{0650}\u{0630}\u{06E1} \u{0642}\u{064E}\u{0627}\u{0644} \u{0631}\u{0651}\u{064E}\u{0628}\u{0651}\u{064F}\u{0643}\u{064E}"
        XCTAssertEqual(rule(phrase, letter: 4), .maddNatural)
        XCTAssertEqual(rule(phrase, letter: 5), .droppedLetter)
    }

    /// As-Susi merges a و or a ي that ends a word into the same letter opening the next (هُوَ وَٱلۡمَلَٰٓئِكَةُ,
    /// يَأۡتِيَ يَوۡمٞ). His page leaves it bare before a shaddah. After a dammah or a kasrah it looks like a long
    /// vowel and is none: a long vowel never merges.
    func testSusisMergedWawAndYa() {
        // as-Susi 3:18 هُو وَّاَلۡمَلَٰٓئِكَةُ
        let waw = "\u{0647}\u{064F}\u{0648} \u{0648}\u{0651}\u{064E}\u{0627}\u{064E}\u{0644}\u{06E1}\u{0645}\u{064E}\u{0644}\u{064E}\u{0670}\u{0653}\u{0626}\u{0650}\u{0643}\u{064E}\u{0629}\u{064F}"
        XCTAssertEqual(rule(waw, letter: 1), .droppedLetter)
        // as-Susi 2:252 يَاتِي يَّوۡمٞ
        let ya = "\u{064A}\u{064E}\u{0627}\u{062A}\u{0650}\u{064A} \u{064A}\u{0651}\u{064E}\u{0648}\u{06E1}\u{0645}\u{065E}"
        XCTAssertEqual(rule(ya, letter: 3), .droppedLetter)
        // as-Susi 11:65 خِزۡي يَّوۡمِئِذٍ: after a resting letter, where it could never be long
        let rested = "\u{062E}\u{0650}\u{0632}\u{06E1}\u{064A} \u{064A}\u{0651}\u{064E}\u{0648}\u{06E1}\u{0645}\u{0650}\u{0626}\u{0650}\u{0630}\u{064D}"
        XCTAssertEqual(rule(rested, letter: 2), .droppedLetter)
        // فِي يَوۡمٖ in every text: before a ya with no shaddah the long ya is read
        XCTAssertEqual(rule("\u{0641}\u{0650}\u{064A} \u{064A}\u{064E}\u{0648}\u{06E1}\u{0645}\u{0656}", letter: 1), .maddNatural)
    }

    /// Abu Jafar hides the noon before خ and غ, where the others read it clearly: his page leaves it bare.
    func testAbuJafarsNoonBeforeKha() {
        // Ibn Wardan 2:73 يَهۡبِطُ مِن خَشۡيَةِ
        let phrase = "\u{064A}\u{064E}\u{0647}\u{06E1}\u{0628}\u{0650}\u{0637}\u{064F} \u{0645}\u{0650}\u{0646} \u{062E}\u{064E}\u{0634}\u{06E1}\u{064A}\u{064E}\u{0629}\u{0650}"
        XCTAssertEqual(rule(phrase, letter: 5), .ikhfaaHeavy)
    }

    /// Al-Bazzi doubles the ت of some verbs when he reads on. After a noon or a tanween the noon is still
    /// hidden, as before any ت: two resting letters meet there, and nothing merges (an-Nashr, the chapter of
    /// al-Bazzi's doubled ت). The shaddah must not make the noon look merged away.
    func testTheNoonBeforeADoubledTaIsHidden() {
        // al-Bazzi 11:3 وَإِن تَّوَلَّوۡاْ
        let noon = "\u{0648}\u{064E}\u{0625}\u{0650}\u{0646} \u{062A}\u{0651}\u{064E}\u{0648}\u{064E}\u{0644}\u{0651}\u{064E}\u{0648}\u{06E1}\u{0627}\u{0652}"
        XCTAssertEqual(rule(noon, letter: 2), .ikhfaaLight)
        XCTAssertNil(rule(noon, letter: 3))
        // al-Bazzi and Ruways 92:14 نَارٗا تَّلَظَّىٰ: the tanween's own sign takes the color
        let tanween = "\u{0646}\u{064E}\u{0627}\u{0631}\u{0657}\u{0627} \u{062A}\u{0651}\u{064E}\u{0644}\u{064E}\u{0638}\u{0651}\u{064E}\u{0649}\u{0670}"
        XCTAssertEqual(QiraahReadingRules.rules(in: tanween)[4], .ikhfaaLight)
    }

    /// لِأَهَبَ is read لِيَهَبَ by Warsh, Abu Amr and Yaqub: its alif is written for the hamzah and read as a ya.
    /// It has a vowel and stands before a vowelled letter, which no joining alif does.
    func testTheAlifReadAsAYaIsRead() {
        // Warsh, Ruways and Rawh 19:18 لِاَهَبَ
        let phrase = "\u{0644}\u{0650}\u{0627}\u{064E}\u{0647}\u{064E}\u{0628}\u{064E}"
        XCTAssertNil(rule(phrase, letter: 1))
        // Abu Amr's page writes a joining alif the same way, before a letter with no vowel: 12:21 لِاِمۡرَأَتِهِۦ
        let joined = "\u{0644}\u{0650}\u{0627}\u{0650}\u{0645}\u{06E1}\u{0631}\u{064E}\u{0623}\u{064E}\u{062A}\u{0650}\u{0647}\u{0650}\u{06E6}"
        XCTAssertEqual(rule(joined, letter: 1), .hamzatWaslSilent)
    }

    /// Qalun and Abu Jafar ease the second hamzah of أَرَأَيۡتَ, written as a small alif under a dot. It is a
    /// letter of its own, and takes nothing from the heavy raa before it.
    func testAnEasedHamzahAfterAHeavyRaaIsNotHeavy() {
        // Qalun 10:59 أَرَٰ۬يۡتُم
        let phrase = "\u{0623}\u{064E}\u{0631}\u{064E}\u{0670}\u{06EC}\u{064A}\u{06E1}\u{062A}\u{064F}\u{0645}"
        let rules = QiraahReadingRules.rules(in: phrase)
        XCTAssertEqual(rules[2], .tafkhim)
        XCTAssertNil(rules[4])
        XCTAssertNil(rules[5])
    }

    /// A raa stopped on is heavy after an alif, but after a leaned alif it stays thin: the lean is still
    /// heard at the stop (an-Nashr, the chapter of the raas).
    func testTheLastRaaAfterALeanedAlifIsThin() {
        // Hafs مِنَ ٱلنَّارِ
        let plain = "\u{0645}\u{0650}\u{0646}\u{064E} \u{0671}\u{0644}\u{0646}\u{0651}\u{064E}\u{0627}\u{0631}\u{0650}"
        XCTAssertEqual(rule(plain, letter: 5), .maddSukoon)
        XCTAssertEqual(rule(plain, letter: 6), .tafkhim)
        // Warsh 2:166 مِنَ اَ۬لنّ۪ارِۖ, his dot of taqlil under the noon
        let warsh = "\u{0645}\u{0650}\u{0646}\u{064E} \u{0627}\u{064E}\u{06EC}\u{0644}\u{0646}\u{0651}\u{06EA}\u{0627}\u{0631}\u{0650}\u{06D6}"
        XCTAssertEqual(rule(warsh, letter: 5), .maddSukoon)
        XCTAssertNil(rule(warsh, letter: 6))
        // ad-Duri of al-Kisai 2:167 مِنَ ٱلنّٜارِ, the sign of imalah on the noon
        let duri = "\u{0645}\u{0650}\u{0646}\u{064E} \u{0671}\u{0644}\u{0646}\u{0651}\u{065C}\u{0627}\u{0631}\u{0650}"
        XCTAssertEqual(rule(duri, letter: 5), .maddSukoon)
        XCTAssertNil(rule(duri, letter: 6))
    }

    /// Two hamzahs meeting between two words: the second is eased, and the page writes it as an alif
    /// with a dot, like a joining alif. It keeps its own vowel, where a joining alif takes the vowel
    /// before it, and it is read, so it is not greyed.
    func testAnEasedSecondHamzahIsRead() {
        // Ruways 2:142 مَن يَشَآءُ اِ۪لَىٰ
        let ruways = "\u{0645}\u{064E}\u{0646} \u{064A}\u{064E}\u{0634}\u{064E}\u{0627}\u{0653}\u{0621}\u{064F} \u{0627}\u{0650}\u{06EA}\u{0644}\u{064E}\u{0649}\u{0670}"
        XCTAssertEqual(rule(ruways, letter: 4), .maddConnected)
        XCTAssertNil(rule(ruways, letter: 6))
        // Ibn Wardan 2:12 ءَامَنَ اَ۬لسُّفَهَآءُۗ اَ۬لَا: the first alif joins, the second is the eased hamzah
        let wardan = "\u{0621}\u{064E}\u{0627}\u{0645}\u{064E}\u{0646}\u{064E} \u{0627}\u{064E}\u{06EC}\u{0644}\u{0633}\u{0651}\u{064F}\u{0641}\u{064E}\u{0647}\u{064E}\u{0627}\u{0653}\u{0621}\u{064F}\u{06D7} \u{0627}\u{064E}\u{06EC}\u{0644}\u{064E}\u{0627}"
        XCTAssertEqual(rule(wardan, letter: 4), .hamzatWaslSilent)
        XCTAssertNil(rule(wardan, letter: 11))
        // Ibn Wardan 27:32 يَٰأَيُّهَا اَ۬لۡمَلَؤُاْ اَ۬فۡتُونِي: the silent alif after the hamzah does not hide it
        let council = "\u{064A}\u{064E}\u{0670}\u{0623}\u{064E}\u{064A}\u{0651}\u{064F}\u{0647}\u{064E}\u{0627} \u{0627}\u{064E}\u{06EC}\u{0644}\u{06E1}\u{0645}\u{064E}\u{0644}\u{064E}\u{0624}\u{064F}\u{0627}\u{0652} \u{0627}\u{064E}\u{06EC}\u{0641}\u{06E1}\u{062A}\u{064F}\u{0648}\u{0646}\u{0650}\u{064A}"
        XCTAssertEqual(rule(council, letter: 5), .hamzatWaslSilent)
        XCTAssertEqual(rule(council, letter: 10), .droppedLetter)
        XCTAssertNil(rule(council, letter: 11))
        // A joining alif after a hamzah still joins when it carries that hamzah's vowel: Ibn Wardan 2:12 هُمُ اُ۬لسُّفَهَآءُ وَلَٰكِن
        let joined = "\u{0647}\u{064F}\u{0645}\u{064F} \u{0627}\u{064F}\u{06EC}\u{0644}\u{0633}\u{0651}\u{064F}\u{0641}\u{064E}\u{0647}\u{064E}\u{0627}\u{0653}\u{0621}\u{064F} \u{0648}\u{064E}\u{0644}\u{064E}\u{0670}\u{0643}\u{0650}\u{0646}"
        XCTAssertEqual(rule(joined, letter: 2), .hamzatWaslSilent)
    }

    /// Warsh moves a hamzah's vowel onto the letter before it and the page leaves the hamzah's alif
    /// with the small circle alone: a seat that is not read. A bare waw after it is the long vowel.
    func testWarshsEmptiedHamzahSeat() {
        // Warsh 2:268 فَقَدُ ا۟وتِيَ
        let given = "\u{0641}\u{064E}\u{0642}\u{064E}\u{062F}\u{064F} \u{0627}\u{06DF}\u{0648}\u{062A}\u{0650}\u{064A}\u{064E}"
        XCTAssertNil(rule(given, letter: 2))                       // the dal carries the hamzah's dammah: no qalqalah
        XCTAssertEqual(rule(given, letter: 3), .droppedLetter)
        XCTAssertEqual(rule(given, letter: 4), .maddNatural)
        // Warsh 2:160 وَهُمۡ كُفَّارٌ ا۟وْلَٰٓئِكَ: the waw after this seat has its own sign and is not read either
        let those = "\u{0648}\u{064E}\u{0647}\u{064F}\u{0645}\u{06E1} \u{0643}\u{064F}\u{0641}\u{0651}\u{064E}\u{0627}\u{0631}\u{064C} \u{0627}\u{06DF}\u{0648}\u{0652}\u{0644}\u{064E}\u{0670}\u{0653}\u{0626}\u{0650}\u{0643}\u{064E}"
        XCTAssertEqual(rule(those, letter: 7), .droppedLetter)
        XCTAssertEqual(rule(those, letter: 8), .droppedLetter)
    }

    /// The Madani pages keep the rest sign on a ط that goes by half into the doubled ت after it. It has no
    /// bounce there, and stays a heavy letter that is heard, as Hafs's bare one does.
    func testATaaGoneIntoADoubledTaHasNoBounce() {
        // Qalun 5:30 لَئِنۢ بَسَطۡتَّ
        let hand = "\u{0644}\u{064E}\u{0626}\u{0650}\u{0646}\u{06E2} \u{0628}\u{064E}\u{0633}\u{064E}\u{0637}\u{06E1}\u{062A}\u{0651}\u{064E}"
        XCTAssertEqual(rule(hand, letter: 5), .tafkhim)
        // A heavy letter's marks wear its color.
        XCTAssertEqual(rule(hand, last: 0x06E1), .tafkhim)
        // Hafs 5:28 لَئِنۢ بَسَطتَ
        let hafs = "\u{0644}\u{064E}\u{0626}\u{0650}\u{0646}\u{06E2} \u{0628}\u{064E}\u{0633}\u{064E}\u{0637}\u{062A}\u{064E}"
        XCTAssertEqual(rule(hafs, letter: 5), .tafkhim)
        // Anywhere else a resting ط bounces: أَطۡعَمَهُم
        let fed = "\u{0623}\u{064E}\u{0637}\u{06E1}\u{0639}\u{064E}\u{0645}\u{064E}\u{0647}\u{064F}\u{0645}"
        XCTAssertEqual(rule(fed, letter: 1), .qalqalah)
    }

    /// The ya a reader adds to a word is the same small ya on every page. Ibn Kathir and Yaqub say it
    /// when they stop on the word as well, so the ayah ends on a long vowel: no ending madd before it,
    /// no bounce, and a raa that is thin under its kasrah. The others drop it at a stop and end on the
    /// letter before it.
    func testTheAddedYaAtAStop() {
        // Rawh 13:34 كَانَ عِقَابِۦ
        let rawh = "\u{0643}\u{064E}\u{0627}\u{0646}\u{064E} \u{0639}\u{0650}\u{0642}\u{064E}\u{0627}\u{0628}\u{0650}\u{06E6}"
        XCTAssertEqual(rule(rawh, letter: 5), .maddSukoon)
        XCTAssertEqual(rule(rawh, letter: 6), .qalqalah)
        XCTAssertNil(rule(rawh, last: 0x06E6))
        XCTAssertEqual(rule(rawh, letter: 5, stoppingOnAddedYa: true), .maddNatural)
        XCTAssertNil(rule(rawh, letter: 6, stoppingOnAddedYa: true))
        XCTAssertEqual(rule(rawh, last: 0x06E6, stoppingOnAddedYa: true), .maddNaturalMiniature)
        // al-Bazzi 40:14 يَوۡمَ ٱلتَّلَاقِۦ: the qaf keeps its kasrah, and its weight in place of the bounce
        let meeting = "\u{064A}\u{064E}\u{0648}\u{06E1}\u{0645}\u{064E} \u{0671}\u{0644}\u{062A}\u{0651}\u{064E}\u{0644}\u{064E}\u{0627}\u{0642}\u{0650}\u{06E6}"
        XCTAssertEqual(rule(meeting, letter: 8), .qalqalah)
        XCTAssertEqual(rule(meeting, letter: 7, stoppingOnAddedYa: true), .maddNatural)
        XCTAssertEqual(rule(meeting, letter: 8, stoppingOnAddedYa: true), .tafkhim)
        // al-Bazzi 89:4 وَٱلَّيۡلِ إِذَا يَسۡرِۦ
        let night = "\u{0648}\u{064E}\u{0671}\u{0644}\u{0651}\u{064E}\u{064A}\u{06E1}\u{0644}\u{0650} \u{0625}\u{0650}\u{0630}\u{064E}\u{0627} \u{064A}\u{064E}\u{0633}\u{06E1}\u{0631}\u{0650}\u{06E6}"
        XCTAssertEqual(rule(night, letter: 10), .tafkhim)
        XCTAssertNil(rule(night, letter: 10, stoppingOnAddedYa: true))
        // Warsh 14:17 وَخَافَ وَعِيدِۦ: he adds it only when he reads on
        let threat = "\u{0648}\u{064E}\u{062E}\u{064E}\u{0627}\u{0641}\u{064E} \u{0648}\u{064E}\u{0639}\u{0650}\u{064A}\u{062F}\u{0650}\u{06E6}"
        XCTAssertEqual(rule(threat, letter: 6), .maddSukoon)
        XCTAssertEqual(rule(threat, letter: 7), .qalqalah)
        XCTAssertNil(rule(threat, last: 0x06E6))
        // The ya of the pronoun is dropped at a stop by every reader: al-Bazzi 40:14 مِنۡ أَمۡرِهِۦ
        let command = "\u{0645}\u{0650}\u{0646}\u{06E1} \u{0623}\u{064E}\u{0645}\u{06E1}\u{0631}\u{0650}\u{0647}\u{0650}\u{06E6}"
        XCTAssertNil(rule(command, last: 0x06E6, stoppingOnAddedYa: true))
        // So is the waw of the plural meem: al-Bazzi 47:1 أَضَلَّ أَعۡمَٰلَهُمُۥ
        let deeds = "\u{0623}\u{064E}\u{0636}\u{064E}\u{0644}\u{0651}\u{064E} \u{0623}\u{064E}\u{0639}\u{06E1}\u{0645}\u{064E}\u{0670}\u{0644}\u{064E}\u{0647}\u{064F}\u{0645}\u{064F}\u{06E5}"
        XCTAssertNil(rule(deeds, last: 0x06E5, stoppingOnAddedYa: true))
        XCTAssertNil(rule(deeds, last: 0x06E5))
    }

    /// The readers the app reads that way, and that it reaches the colours a word's card lists.
    @MainActor
    func testWhoStopsOnTheAddedYa() async throws {
        let stoppers: Set<String> = [Settings.Riwayah.buzzi, Settings.Riwayah.qunbul, Settings.Riwayah.rawh, Settings.Riwayah.ruways]
        for tag in tags {
            XCTAssertEqual(QiraahTajweedStore.stopsOnAddedYa(tag: tag), stoppers.contains(tag), tag)
        }
        try await withRiwayahColumns {
            let rawh = Settings.Riwayah.rawh
            let store = QiraahTajweedStore.shared
            try XCTSkipUnless(store.isAvailable(tag: rawh), "no Rawh pack")
            // Rawh 13:34 ends كَانَ عِقَابِۦ: the alif before the ba is an ordinary long vowel, not an ending madd
            let row = try XCTUnwrap(ayahs(of: rawh).first { $0.surah == 13 && $0.ayah == 34 })
            let units = Array(row.text.utf16)
            let ya = try XCTUnwrap(units.lastIndex(of: 0x06E6))
            let alif = try XCTUnwrap(units[..<ya].lastIndex(of: 0x0627))
            XCTAssertEqual(QiraahReadingRules.rules(in: row.text)[alif], .maddSukoon, "read as the others stop")
            let shown = store.shownReadingRules(tag: rawh, surah: row.surah, ayah: row.ayah, text: row.text,
                                                hiddenRules: [], reading: Set(QiraahReadingRule.allCases))
            XCTAssertEqual(shown[alif], .maddNatural)
        }
    }

    /// Warsh, as-Susi and Abu Jafar turn a resting hamzah after a joining alif into a long vowel, the
    /// one the vowel before it asks for, and the page writes it on the hamzah's seat.
    func testAChangedHamzahAfterAJoiningAlifIsALongVowel() {
        // Warsh 7:76 يَٰصَٰلِحُ اُ۪يتِنَا, said صَالِحُوتِنَا
        let bring = "\u{064A}\u{064E}\u{0670}\u{0635}\u{064E}\u{0670}\u{0644}\u{0650}\u{062D}\u{064F} \u{0627}\u{064F}\u{06EA}\u{064A}\u{062A}\u{0650}\u{0646}\u{064E}\u{0627}"
        XCTAssertEqual(rule(bring, letter: 4), .hamzatWaslSilent)
        XCTAssertEqual(rule(bring, letter: 5), .maddNatural)
        // Warsh 2:282 اِ۬لذِي اِ۟وتُمِنَ, said ٱلَّذِيتُمِنَ: the ya before the alif is dropped, the waw is the long vowel
        let trusted = "\u{0627}\u{0650}\u{06EC}\u{0644}\u{0630}\u{0650}\u{064A} \u{0627}\u{0650}\u{06DF}\u{0648}\u{062A}\u{064F}\u{0645}\u{0650}\u{0646}\u{064E}"
        XCTAssertEqual(rule(trusted, letter: 3), .droppedLetter)
        XCTAssertEqual(rule(trusted, letter: 5), .maddNatural)
        // Warsh 6:71 اَ۬لۡهُدَى اَ۪يتِنَا, said ٱلۡهُدَاتِنَا
        let guidance = "\u{0627}\u{064E}\u{06EC}\u{0644}\u{06E1}\u{0647}\u{064F}\u{062F}\u{064E}\u{0649} \u{0627}\u{064E}\u{06EA}\u{064A}\u{062A}\u{0650}\u{0646}\u{064E}\u{0627}"
        XCTAssertEqual(rule(guidance, letter: 6), .maddNatural)
        // Ibn Jammaz 7:76 يَٰصَٰلِحُ اُ۪ىُتِنَا: Abu Jafar's page puts a dammah on the seat that is said as a waw
        let jafar = "\u{064A}\u{064E}\u{0670}\u{0635}\u{064E}\u{0670}\u{0644}\u{0650}\u{062D}\u{064F} \u{0627}\u{064F}\u{06EA}\u{0649}\u{064F}\u{062A}\u{0650}\u{0646}\u{064E}\u{0627}"
        XCTAssertEqual(rule(jafar, letter: 5), .maddNatural)
        XCTAssertEqual(rule(jafar, last: 0x064F), .maddNatural)
        // Ibn Jammaz 6:71 اَ۬لۡهُدَى اَ۪ىٰتِنَا and 2:282 اِ۬لذِي اِ۟وۧتُمِنَ: where it writes a small letter after the
        // seat, that letter is the long vowel
        let small = "\u{0627}\u{064E}\u{06EC}\u{0644}\u{06E1}\u{0647}\u{064F}\u{062F}\u{064E}\u{0649} \u{0627}\u{064E}\u{06EA}\u{0649}\u{0670}\u{062A}\u{0650}\u{0646}\u{064E}\u{0627}"
        XCTAssertNil(rule(small, letter: 6))
        XCTAssertEqual(rule(small, last: 0x0670), .maddNaturalMiniature)
        let smallYa = "\u{0627}\u{0650}\u{06EC}\u{0644}\u{0630}\u{0650}\u{064A} \u{0627}\u{0650}\u{06DF}\u{0648}\u{06E7}\u{062A}\u{064F}\u{0645}\u{0650}\u{0646}\u{064E}"
        XCTAssertEqual(rule(smallYa, letter: 5), .droppedLetter)
        XCTAssertEqual(rule(smallYa, last: 0x06E7), .maddNaturalMiniature)
    }

    // MARK: Every text

    /// Every madd sign on every page is one of the kinds of madd. The one word left is Qunbul's
    /// ٱلَّذَيۡٓنِّ (41:28), whose sign al-Bazzi's page does not have.
    @MainActor
    func testEveryMaddSignHasItsKind() async throws {
        try await withRiwayahColumns {
            var left: [String] = []
            for tag in tags {
                let rows = ayahs(of: tag)
                for (index, row) in rows.enumerated() {
                    let words = QiraatWordDiff.tokens(of: row.text).map(\.text)
                    let next = index + 1 < rows.count && rows[index + 1].surah == row.surah
                        ? QiraatWordDiff.tokens(of: rows[index + 1].text).first?.text : nil
                    for word in QiraatMaddFinder.letters(in: words, next: next).unplaced {
                        left.append("\(tag) \(row.surah):\(row.ayah) \(words[word])")
                    }
                }
            }
            XCTAssertEqual(left.count, 1, left.joined(separator: "\n"))
            XCTAssertTrue(left.first?.hasPrefix("\(Settings.Riwayah.qunbul) 41:28 ") ?? false, left.joined(separator: "\n"))
        }
    }

    /// How many stretches of each rule each text has. A change to the rules or to a text moves these,
    /// and the move has to be one that was meant. `TEST_RUNNER_READING_COUNTS=1` prints the table.
    @MainActor
    func testHowOftenEachRuleComes() async throws {
        try await withRiwayahColumns {
            var table: [String: [Int]] = [:]
            for tag in tags {
                var counts = [QiraahReadingRule: Int]()
                let stops = QiraahTajweedStore.stopsOnAddedYa(tag: tag)
                for row in ayahs(of: tag) {
                    var last: QiraahReadingRule?
                    for rule in QiraahReadingRules.rules(in: row.text, stoppingOnAddedYa: stops) {
                        if let rule, rule != last { counts[rule, default: 0] += 1 }
                        last = rule
                    }
                }
                table[tag] = QiraahReadingRule.allCases.map { counts[$0] ?? 0 }
            }
            if ProcessInfo.processInfo.environment["READING_COUNTS"] != nil {
                for tag in tags { print("counts: \"\(tag)\": \(table[tag] ?? [])," ) }
            }
            XCTAssertEqual(table, Self.counts)
            // The pages with no sign on the separated madd are the ones the Legend draws it as two counts on.
            let separated = QiraahReadingRule.allCases.firstIndex(of: .maddSeparated) ?? 0
            for tag in tags {
                XCTAssertEqual(table[tag]?[separated] == 0, LegendHeldMadd.pagesWithoutSeparatedSign.contains(tag), tag)
            }
        }
    }

    /// Lam shamsiyah, dropped, joining hamzah, merge without ghunnah, merge with ghunnah, ghunnah, light
    /// ikhfa, heavy ikhfa, iqlab, qalqalah, heavy, natural madd, small-letter madd, madd for a stop,
    /// separated, connected, necessary: in `QiraahReadingRule.allCases` order.
    private static let counts: [String: [Int]] = [
        "Warsh an Nafi": [2596, 10092, 13258, 4762, 832, 9666, 4436, 873, 1059, 3718, 25007, 28915, 10882, 4545, 3966, 2029, 187],
        "Qalun an Nafi": [2596, 8906, 13258, 4762, 832, 9668, 4436, 873, 1059, 3841, 25286, 30356, 11657, 4545, 0, 2002, 132],
        "al-Bazzi an Ibn Kathir": [2598, 8891, 13262, 4749, 9, 8864, 4463, 873, 575, 3850, 25274, 30484, 18663, 4543, 0, 1935, 155],
        "Qunbul an Ibn Kathir": [2598, 8897, 13262, 4750, 9, 8864, 4463, 874, 575, 3844, 25275, 30463, 18655, 4543, 0, 1969, 138],
        "ad-Duri an Abi Amr": [2595, 9180, 13255, 4757, 832, 9675, 4461, 874, 1056, 3742, 25008, 28196, 10662, 4553, 3157, 1911, 139],
        "as-Susi an Abi Amr": [2595, 10147, 13255, 4835, 966, 9874, 4461, 874, 1134, 3742, 24874, 31520, 11574, 4554, 0, 1911, 139],
        "Hisham an Ibn Amir": [2596, 9099, 13249, 4755, 832, 9674, 4428, 874, 1058, 3738, 25273, 28213, 10667, 4557, 3209, 1958, 132],
        "Ibn Dhakwan an Ibn Amir": [2596, 8956, 13250, 4754, 832, 9671, 4431, 873, 1058, 3814, 25234, 28236, 10595, 4557, 3210, 1962, 130],
        "": [2598, 8894, 13252, 4763, 832, 9688, 4424, 877, 1058, 3834, 25273, 28227, 10585, 4543, 3220, 1949, 134],
        "Shubah an Asim": [2598, 8910, 13254, 4764, 832, 9685, 4433, 878, 1059, 3840, 25233, 28231, 10590, 4543, 3229, 1959, 134],
        "Khalaf an Hamzah": [2598, 9120, 13253, 4767, 832, 7251, 4428, 878, 1058, 3746, 25024, 28244, 10556, 4547, 3232, 1952, 143],
        "Khallad an Hamzah": [2598, 9133, 13253, 4767, 832, 9688, 4428, 878, 1058, 3740, 25024, 28244, 10554, 4547, 3232, 1952, 144],
        "Abu al-Harith an al-Kisai": [2598, 9135, 13253, 4772, 832, 9700, 4429, 878, 1058, 3731, 25026, 28251, 10576, 4543, 3234, 1951, 138],
        "ad-Duri an al-Kisai": [2598, 9129, 13253, 4772, 832, 9700, 4429, 878, 1058, 3731, 24978, 28251, 10576, 4543, 3234, 1951, 138],
        "Ibn Wardan an Abi Jafar": [2595, 8922, 13255, 4760, 9, 8865, 4445, 1084, 578, 3835, 25279, 31378, 17905, 4540, 0, 1968, 137],
        "Ibn Jammaz an Abi Jafar": [2595, 8922, 13255, 4760, 9, 8867, 4445, 1084, 578, 3836, 25278, 31378, 17909, 4540, 0, 1968, 136],
        "Ruways an Yaqub": [2596, 8920, 13253, 4763, 832, 9670, 4474, 878, 1059, 3827, 25277, 30621, 11589, 4467, 0, 1957, 136],
        "Rawh an Yaqub": [2596, 8917, 13253, 4764, 832, 9676, 4467, 878, 1058, 3826, 25276, 30619, 11597, 4466, 0, 1956, 134],
        "Ishaq an Khalaf al-Ashir": [2598, 9061, 13252, 4770, 832, 9686, 4429, 878, 1059, 3739, 25030, 28251, 10574, 4543, 3234, 1951, 138],
        "Idris an Khalaf al-Ashir": [2598, 9061, 13252, 4770, 832, 9686, 4429, 878, 1059, 3739, 25030, 28251, 10574, 4543, 3234, 1951, 138],
    ]

    // MARK: The two layers together

    /// The reading rules go under the print's colours: every letter the print colours keeps that colour,
    /// more letters are coloured than before, and an empty set of rules is the print alone.
    @MainActor
    func testThePrintsColoursStayOnTop() async throws {
        try await withRiwayahColumns {
            let warsh = Settings.Riwayah.warsh
            let store = QiraahTajweedStore.shared
            try XCTSkipUnless(store.isAvailable(tag: warsh), "no Warsh pack")
            let every = QiraahReadingLayer(rules: Set(QiraahReadingRule.allCases))
            var covered = 0, added = 0
            for row in ayahs(of: warsh) where row.surah == 2 && row.ayah <= 40 {
                let alone = store.attributedText(tag: warsh, surah: row.surah, ayah: row.ayah, displayText: row.text)
                let both = store.attributedText(tag: warsh, surah: row.surah, ayah: row.ayah, displayText: row.text, reading: every)
                let none = store.attributedText(tag: warsh, surah: row.surah, ayah: row.ayah, displayText: row.text, reading: QiraahReadingLayer(rules: []))
                XCTAssertEqual(alone.map { NSAttributedString($0) }, none.map { NSAttributedString($0) })
                let under = try XCTUnwrap(both.map { NSAttributedString($0) }, "\(row.surah):\(row.ayah)")
                let units = Array(row.text.utf16)
                XCTAssertEqual(under.length, units.count)
                let over = alone.map { NSAttributedString($0) }
                for index in units.indices where !isOrnament(units[index]) && units[index] != 0x20 {
                    let after = under.attribute(.foregroundColor, at: index, effectiveRange: nil) as? UIColor
                    guard let over, let before = over.attribute(.foregroundColor, at: index, effectiveRange: nil) as? UIColor,
                          before != .label else {
                        if after != .label { added += 1 }
                        continue
                    }
                    covered += 1
                    XCTAssertEqual(after, before, "\(row.surah):\(row.ayah) unit \(index)")
                }
            }
            XCTAssertGreaterThan(covered, 100)
            XCTAssertGreaterThan(added, 1_000)
        }
    }

    /// Warsh thins the raa of بِالَاخِرَةِ, and his print colours it. With that colour hidden the raa is
    /// plain, never the heavy colour the common rule would give it.
    @MainActor
    func testWarshsThinRaaIsNotHeavy() async throws {
        try await withRiwayahColumns {
            let warsh = Settings.Riwayah.warsh
            let store = QiraahTajweedStore.shared
            try XCTSkipUnless(store.isAvailable(tag: warsh), "no Warsh pack")
            let row = try XCTUnwrap(ayahs(of: warsh).first { $0.surah == 2 && $0.ayah == 3 })
            let units = Array(row.text.utf16)
            // the raa of the word after قَبۡلِكَ
            // the raa of بِالَاخِرَةِ: a ba with a kasrah, the alif, the lam with a fathah, the alif, then خِرَ
            let word: [UInt16] = [0x0628, 0x0650, 0x0627, 0x0644, 0x064E, 0x0627, 0x062E, 0x0650, 0x0631]
            let start = try XCTUnwrap(units.indices.first { $0 + word.count <= units.count && Array(units[$0..<($0 + word.count)]) == word })
            let raa = start + word.count - 1
            XCTAssertEqual(QiraahReadingRules.rules(in: row.text)[raa], .tafkhim, "the common rule alone")
            let shown = store.shownReadingRules(tag: warsh, surah: row.surah, ayah: row.ayah, text: row.text,
                                                hiddenRules: ["raa_muraqqaqah"], reading: Set(QiraahReadingRule.allCases))
            XCTAssertNil(shown[raa])
            let painted = try XCTUnwrap(store.attributedText(tag: warsh, surah: row.surah, ayah: row.ayah, displayText: row.text,
                                                             hiddenRules: ["raa_muraqqaqah"],
                                                             reading: QiraahReadingLayer(rules: Set(QiraahReadingRule.allCases))))
            XCTAssertEqual(NSAttributedString(painted).attribute(.foregroundColor, at: raa, effectiveRange: nil) as? UIColor, .label)
        }
    }

    /// Off until the reader turns it on, and then each rule follows the switch of Hafs's rule of that name.
    @MainActor
    func testTheSwitchIsOffAndFollowsHafsRules() {
        let settings = Settings.shared
        let wasOn = settings.showRiwayahReadingRules, qalqalah = settings.showTajweedQalqalah
        defer {
            settings.showRiwayahReadingRules = wasOn
            settings.showTajweedQalqalah = qalqalah
        }
        XCTAssertEqual(UserDefaults.standard.object(forKey: "showRiwayahReadingRules") as? Bool ?? false, wasOn)
        settings.showRiwayahReadingRules = false
        XCTAssertNil(settings.riwayahReadingRules)
        let off = settings.tajweedCategoryVisibilitySignature
        settings.showRiwayahReadingRules = true
        settings.showTajweedQalqalah = true
        XCTAssertTrue(settings.riwayahReadingRules?.rules.contains(.qalqalah) ?? false)
        XCTAssertNotEqual(settings.tajweedCategoryVisibilitySignature, off, "a flip repaints what bakes colours in")
        settings.showTajweedQalqalah = false
        XCTAssertFalse(settings.riwayahReadingRules?.rules.contains(.qalqalah) ?? true)
        XCTAssertEqual(QiraahReadingRule.allCases.map(\.rawValue), TajweedLegendCategory.allCases.map(\.rawValue))
    }

    // MARK: Soft, or in full colour

    /// Full Color is off until the reader turns it on, it rides with the rules to every painter, and a
    /// flip repaints what a hidden rule repaints.
    @MainActor
    func testFullColorIsOffAndRepaints() {
        let settings = Settings.shared
        let wasOn = settings.showRiwayahReadingRules, wasFull = settings.riwayahReadingRulesFullColor
        defer {
            settings.showRiwayahReadingRules = wasOn
            settings.riwayahReadingRulesFullColor = wasFull
        }
        XCTAssertEqual(UserDefaults.standard.object(forKey: "riwayahReadingRulesFullColor") as? Bool ?? false, wasFull)
        settings.showRiwayahReadingRules = true
        settings.riwayahReadingRulesFullColor = false
        let soft = settings.tajweedCategoryVisibilitySignature
        XCTAssertEqual(settings.riwayahReadingRules?.fullColor, false)
        settings.riwayahReadingRulesFullColor = true
        XCTAssertEqual(settings.riwayahReadingRules?.fullColor, true)
        XCTAssertNotEqual(settings.tajweedCategoryVisibilitySignature, soft, "a flip repaints what bakes colours in")
    }

    /// A reading rule's letter is drawn part of the way to the text's colour, in light and in dark, and in
    /// Hafs's own colour with Full Color on. A grey stays the grey it is, and the letters the print
    /// colours are the same either way.
    @MainActor
    func testReadingRulesAreSoftUntilFullColor() async throws {
        try await withRiwayahColumns {
            let warsh = Settings.Riwayah.warsh
            let store = QiraahTajweedStore.shared
            try XCTSkipUnless(store.isAvailable(tag: warsh), "no Warsh pack")
            let row = try XCTUnwrap(ayahs(of: warsh).first { $0.surah == 2 && $0.ayah == 32 })
            let every = Set(QiraahReadingRule.allCases)
            func painted(_ reading: QiraahReadingLayer?) throws -> NSAttributedString {
                NSAttributedString(try XCTUnwrap(store.attributedText(tag: warsh, surah: row.surah, ayah: row.ayah,
                                                                      displayText: row.text, reading: reading)))
            }
            let alone = try painted(nil)
            let soft = try painted(QiraahReadingLayer(rules: every))
            let full = try painted(QiraahReadingLayer(rules: every, fullColor: true))

            func parts(_ colour: UIColor, dark: Bool) -> [CGFloat] {
                var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
                colour.resolvedColor(with: UITraitCollection(userInterfaceStyle: dark ? .dark : .light)).getRed(&r, green: &g, blue: &b, alpha: &a)
                return [r, g, b]
            }
            func colour(_ text: NSAttributedString, at index: Int) throws -> UIColor {
                try XCTUnwrap(text.attribute(.foregroundColor, at: index, effectiveRange: nil) as? UIColor)
            }

            let shown = store.shownReadingRules(tag: warsh, surah: row.surah, ayah: row.ayah, text: row.text,
                                                hiddenRules: [], reading: every)
            let heavy = try XCTUnwrap(shown.firstIndex(of: .tafkhim), "a heavy letter the print leaves plain")
            let silent = try XCTUnwrap(shown.firstIndex(of: .hamzatWaslSilent), "a joining hamzah")
            for dark in [false, true] {
                let text: CGFloat = dark ? 1 : 0
                let strong = parts(try colour(full, at: heavy), dark: dark)
                XCTAssertEqual(strong, parts(UIColor(TajweedLegendCategory.tafkhim.color), dark: dark), "Hafs's own colour")
                let gentle = parts(try colour(soft, at: heavy), dark: dark)
                for (own, drawn) in zip(strong, gentle) {
                    XCTAssertEqual(drawn, own + (text - own) * ReadingRuleTone.softness, accuracy: 0.005, dark ? "dark" : "light")
                }
                XCTAssertNotEqual(gentle, strong)
                // Hafs's grey, unless the reader has given the rule a colour of their own.
                let grey = parts(try colour(full, at: silent), dark: dark)
                if (grey.max() ?? 0) - (grey.min() ?? 0) < 0.06 {
                    XCTAssertEqual(parts(try colour(soft, at: silent), dark: dark), grey, "a grey is not softened")
                }
            }

            var printed = 0
            for index in 0..<alone.length {
                let before = try colour(alone, at: index)
                guard before != .label else { continue }
                printed += 1
                XCTAssertEqual(try colour(soft, at: index), before, "unit \(index)")
                XCTAssertEqual(try colour(full, at: index), before, "unit \(index)")
            }
            XCTAssertGreaterThan(printed, 0)
        }
    }
}
