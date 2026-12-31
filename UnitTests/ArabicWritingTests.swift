import SwiftUI
import XCTest
@testable import iPhone

/// The Arabic outside the Quran in the mushaf's writing (`ArabicWriting`): its punctuation, its sukoon and its madd. An
/// ayah comes out as it went in, a letter the mushaf writes and does not read keeps its sign, and what is copied stays
/// as it is stored. The rules: Docs/Quran/Quran Spelling and Letter Colors.md, section 6.
final class ArabicWritingTests: XCTestCase {
    private let all: ArabicWriting.Style = [.signs, .typing, .sukoon, .madd]

    private func check(_ cases: [(typed: String, written: String)], _ style: ArabicWriting.Style, extent: ArabicWriting.Extent = .whole,
                       line: UInt = #line) {
        for (typed, written) in cases {
            XCTAssertEqual(ArabicWriting.written(typed, style, extent: extent), written, typed, line: line)
        }
    }

    // MARK: The Quran

    /// Every ayah of all twenty readings, each also with its آ taken apart, as a face with no such glyph is given it.
    func testNoAyahChanges() async throws {
        let data = QuranData.shared
        await data.waitUntilLoaded()
        let options = Settings.Riwayah.allOptions
        XCTAssertEqual(options.count, 20)
        for option in options {
            var checked = 0, changed: [String] = []
            for surah in data.quran {
                for ayah in surah.ayahs {
                    let text = option.beta ? BetaQiraatStore.shared.text(tag: option.tag, surah: surah.id, ayah: ayah.id)
                        : ayah.textArabic(for: option.tag, surahID: surah.id)
                    guard let text, !text.isEmpty else { continue }
                    checked += 1
                    for typed in [text, text.decomposingAlefMadda] where ArabicWriting.written(typed, all) != typed {
                        changed.append("\(surah.id):\(ayah.id)")
                    }
                }
            }
            XCTAssertGreaterThan(checked, 6200, option.label)
            XCTAssertEqual(changed, [], option.label)
        }
        BetaQiraatStore.shared.unloadAll()
    }

    // MARK: Sukoon

    func testTheSukoonIsTheMushafs() {
        check([
            ("عَنْهُ", "عَنۡهُ"), ("مِنْ", "مِنۡ"), ("الْحَمْدُ", "الۡحَمۡدُ"), ("يَوْمِ", "يَوۡمِ"), ("عَلَيْهِ", "عَلَيۡهِ"),
        ], .sukoon)
    }

    /// The round mark says a letter is not read, so it stays on the letters that are not.
    func testASilentLetterKeepsItsRoundMark() {
        for word in ["كَفَرُواْ", "أُوْلَئِكَ", "أُوْلُو", "أُوْلِي"] {
            XCTAssertEqual(ArabicWriting.written(word, all), word)
        }
        // The first, whose waw is read.
        check([("الأُوْلَى", "الأُولَى")], .sukoon)
    }

    /// The mushaf writes nothing on a long vowel.
    func testALongVowelLosesItsSukoon() {
        check([("فِيْ", "فِي"), ("قُوْلُوا", "قُولُوا"), ("إِيْمَانًا", "إِيمَانًا")], .sukoon)
    }

    /// A mark that is being shown is not a word.
    func testALetterByItselfKeepsItsMark() {
        for shown in ["بْ", "ْ", "نْ"] { XCTAssertEqual(ArabicWriting.written(shown, all), shown) }
    }

    // MARK: Madd

    func testTheMaddIsTheMushafs() {
        check([
            ("آمَنَ", "ءَامَنَ"), ("الآخِرَةِ", "الأٓخِرَةِ"), ("بِآيَةٍ", "بِـَٔايَةٍ".mushafOrder), ("رَآهُ", "رَءَاهُ"),
            ("القُرْآنَ", "القُرْءَانَ"), ("آدم", "ءادم"),
            // "By Allah?" and "now?" are ayahs' words too: ءَآللَّهُ (10:59) and ءَآلۡـَٰٔنَ (10:51).
            ("آللَّهِ", "ءَآللَّهِ"), ("آلْآنَ", "ءَآلْأٓنَ"),
        ], .madd)
    }

    /// The mushaf's own madd sign is typed with the same two characters.
    func testTheMaddSignStays() {
        for word in ["مَآ", "لَآ", "جَآءَ", "ٱلضَّآلِّينَ", "السَّمَآءِ"] {
            XCTAssertEqual(ArabicWriting.written(word.decomposingAlefMadda, .madd), word.decomposingAlefMadda, word)
        }
    }

    // MARK: A vowel typed after its alif

    /// Seven of the hadith books type the vowel of a laam after the alif that follows it, which draws it on the alif.
    func testAVowelGoesBackToItsLetter() {
        for (typed, written) in [
            ("لاَ", "لَا"), ("الصَّلاَةِ", "الصَّلَاةِ"), ("رَجُلاً", "رَجُلًا"), ("شَيئاً", "شَيئًا"), ("هُدىً", "هُدًى"),
            // The doubling comes before the vowel, whichever way it was typed.
            ("إِلا\u{64E}\u{651}", "إِل\u{651}\u{64E}ا"), ("إِلا\u{651}\u{64E}", "إِل\u{651}\u{64E}ا"), ("إِل\u{651}ا\u{64E}", "إِل\u{651}\u{64E}ا"),
            ("He said لاَ to them", "He said لَا to them"),
        ] {
            // By the characters: two orders of the same marks are equal to `==`.
            XCTAssertEqual(Array(ArabicWriting.written(typed, .typing).utf16), Array(written.utf16), typed)
        }
    }

    /// A letter with a vowel of its own keeps it, and a long vowel is given none. سَبِيلاَۢ is Warsh's (4:136).
    func testAnAlifKeepsAVowelThatIsNoOneElses() {
        for word in ["وادْعُواَ", "اَللَّهِ", "وَاَللَّهِ", "لأَنَّ", "لَا", "إِلَّا", "سَبِيلاَۢ"] {
            XCTAssertEqual(Array(ArabicWriting.written(word, .typing).utf16), Array(word.utf16), word)
        }
    }

    /// A laam and its alif are one shape on the screen, so a span that ends between them takes both.
    func testASpanInsideALaamAlifTakesAllOfIt() {
        let text = "قَالَ لاَ إِلَهَ"
        let laam = (text as NSString).range(of: "لاَ")
        for span in [laam, NSRange(location: laam.location, length: 1), NSRange(location: laam.location + 1, length: 2)] {
            let out = ArabicWriting.written(text, spans: [span], .typing)
            XCTAssertEqual(out.spans.map { (out.text as NSString).substring(with: $0) }, ["لَا"])
        }
    }

    /// With no switch, and in a sentence of English too, which keeps its own commas.
    func testAVowelIsSetRightEverywhere() {
        let settings = Settings.shared
        let kept = (settings.quranicSukoon, settings.quranicMadd, settings.hideIslamTashkeel, settings.hideHadithTashkeel)
        defer { (settings.quranicSukoon, settings.quranicMadd, settings.hideIslamTashkeel, settings.hideHadithTashkeel) = kept }
        (settings.quranicSukoon, settings.quranicMadd, settings.hideIslamTashkeel, settings.hideHadithTashkeel) = (false, false, false, false)
        for shown in ["وَلاَ".shownTashkeel, "وَلاَ".shownTashkeel(searched: true), "وَلاَ".shownProseTashkeel, HadithTashkeel.shown("وَلاَ", spacing: false)] {
            XCTAssertEqual(shown, "وَلَا")
        }
        XCTAssertEqual("The new crescent , هِلاَل".shownProseTashkeel, "The new crescent , هِلَال")
        XCTAssertEqual("وَلاَ".sentTashkeel, "وَلاَ")
    }

    // MARK: Other slips of the typing

    /// The blessings were given their vowels and no sukoon, beside words that have theirs.
    func testABlessingHasItsSukoonWhereTheTextHasSukoons() {
        check([
            ("عَنْ أَنَسٍ رَضِيَ اللَّهُ عَنهُ", "عَنْ أَنَسٍ رَضِيَ اللَّهُ عَنْهُ"), ("مِنْ وَعَلَيهِمَا فَعَنهَا", "مِنْ وَعَلَيْهِمَا فَعَنْهَا"),
            // Riyad as-Salihin writes no sukoon at all.
            ("عَن أَنَسٍ رَضِيَ اللَّهُ عَنهُ", "عَن أَنَسٍ رَضِيَ اللَّهُ عَنهُ"),
        ], .typing)
        check([("عَنْ أَنَسٍ صَلَّى اللَّهُ عَلَيهِ", "عَنۡ أَنَسٍ صَلَّى اللَّهُ عَلَيۡهِ")], all)
    }

    /// Bulugh al-Maram types some three hundred last vowels after a space.
    func testAFloatingMarkJoinsItsWord() {
        check([
            ("رَوَاهُ مُسْلِم ٌ .", "رَوَاهُ مُسۡلِمٌ."), ("سَعْد ٍقَالَ", "سَعۡدٍ قَالَ"),
            // The letter has its vowel already, or the mark has no letter.
            ("عَهْدِ ِرَسُولِ", "عَهۡدِ رَسُولِ"), ("خَادِمًا َ يَخْدُمُ", "خَادِمًا يَخۡدُمُ"), ("ابْنٍ، ٍوَابْنِ", "ابۡنٍ، وَابۡنِ"),
            ("The fatha َ is a stroke", "The fatha َ is a stroke"),
        ], all)
        let text = "عَنْ سَعْد ٍ قَالَ"
        let out = ArabicWriting.written(text, spans: [(text as NSString).range(of: "سَعْد"), (text as NSString).range(of: "قَالَ")], all)
        XCTAssertEqual(out.spans.map { (out.text as NSString).substring(with: $0) }, ["سَعۡدٍ", "قَالَ"])
    }

    /// Some of the hadiths' explanations stretch a word. A stroke that carries a mark stays, as in the mushaf's كـَلَّا and بِـَٔايَةٍ.
    func testAStretchedWordIsDrawnTogether() {
        check([
            ("أَسْـأَلُـكَ", "أَسۡأَلُكَ"), ("اللّهُـمَّ", "اللّهُمَّ"), ("كـَلَّا", "كـَلَّا"), ("لِّـجِبۡرِيلَ", "لِّـجِبۡرِيلَ"),
            ("بِـَٔايَةٍ", "بِـَٔايَةٍ"), ("ـبـ", "ـبـ"), ("بـبـب", "بـبـب"), ("ا.هـ", "ا.هـ"),
        ], all)
    }

    /// Fifteen thousand yaas are typed without their dots, as Egypt prints them. The mushaf's text and the other books have them.
    func testAYaaWithAVowelHasItsDots() {
        check([
            ("رَضِىَ", "رَضِيَ"), ("شَىْءٍ", "شَيۡءٍ"), ("عَلَىَّ", "عَلَيَّ"), ("أُبَىٍّ", "أُبَيٍّ"), ("يَدَىِ", "يَدَيِ"), ("هَدْىٌ", "هَدۡيٌ"),
            ("خَطَايَاىَ", "خَطَايَايَ"), ("مَوْلاَىَ", "مَوۡلَايَ"), ("عَمَّىَّ", "عَمَّيَّ"),
            // Lengthening a kasra, or before a hamza.
            ("أَبِى", "أَبِي"), ("فِى", "فِي"), ("إِنِّى", "إِنِّي"), ("شَىءٍ", "شَيءٍ"), ("يَأْتِى", "يَأۡتِي"),
            // There the ى only carries the hamza.
            ("امرىء", "امرىء"), ("هَانِىءٍ", "هَانِىءٍ"),
            // An alif maqsurah, bare, or with a vowel that is a slip.
            ("مُوسَى", "مُوسَى"), ("هُدًى", "هُدًى"), ("هُدىً", "هُدًى"), ("عَلَىَ", "عَلَىَ"), ("يَحْيَىِ", "يَحۡيَىِ"), ("حَتَّىَّ", "حَتَّىَّ"),
        ], all)
    }

    func testAMarkTypedTwiceIsWrittenOnce() {
        check([("قَوْلِهِِ", "قَوۡلِهِ"), ("نَزَلَتْْ", "نَزَلَتۡ"), ("يَعْمَُرَ", "يَعۡمَُرَ")], all)
    }

    // MARK: Punctuation

    func testASignLeansOnTheWordBeforeIt() {
        check([
            ("بْنُ حَسَّانَ ، حَدَّثَنَا", "بْنُ حَسَّانَ، حَدَّثَنَا"),
            ("مَاؤُهُ, الحِلُّ", "مَاؤُهُ، الحِلُّ"),
            ("قَالَ،ثُمَّ", "قَالَ، ثُمَّ"),
            ("قَالَ :\" أَكْثَرْتُ عَلَيْكُمْ \"", "قَالَ: «أَكْثَرْتُ عَلَيْكُمْ»"),
            ("( ثَلَاثًا )", "(ثَلَاثًا)"),
            ("رَقْمُ 12 , وَمُسْلِمٌ 45 .", "رَقْمُ 12، وَمُسْلِمٌ 45."),
            // al-Bukhari's long strokes, typed with the letter that joins two others.
            ("عَائِشَةَ ـ رَضِيَ اللَّهُ عَنْهَا ـ أَنَّ", "عَائِشَةَ - رَضِيَ اللَّهُ عَنْهَا - أَنَّ"),
            ("وَسَلَّمَ -فِي البَحْرِ", "وَسَلَّمَ - فِي البَحْرِ"),
        ], .signs)
    }

    /// Guessing where a missing quote stood would end a saying in the wrong place.
    func testAnUnpairedQuoteIsLeft() {
        check([("قَالَ \"نَعَمْ", "قَالَ \"نَعَمْ")], .signs)
        check([("قَالَ \"نَعَمْ", "قَالَ «نَعَمْ")], .signs, extent: .opening)
        check([("قَالَ \"نَعَمْ\" ثُمَّ", "قَالَ \"نَعَمْ\" ثُمَّ")], .signs, extent: .passage)
    }

    func testReferencesAndEnglishAreLeft() {
        for text in ["2 : 255", "The word عَنْ, then \"more\" .", "Hello , world", ""] {
            XCTAssertEqual(ArabicWriting.written(text, .signs), text)
        }
    }

    // MARK: An editor's notes

    /// Bulugh al-Maram as it is stored: a number after a word, and the notes run on behind the hadith.
    private let noted = "وَحَسَّنَهُ أَحْمَدُ 1\u{200F} وَصَحَّحَهُ \"اِبْنُ حِبَّانَ\" 2\u{200F} .\u{200F}\u{200F}1 \u{200F}- صحيح.\u{200F} رواه أبو داود (83)\u{200F}، والنسائي 12\u{200F} .\u{200F} \u{200F}2 \u{200F}- حسن.\u{200F}"

    func testAFootnotesNumberIsRaisedAndItsNoteHasALine() {
        XCTAssertEqual(ArabicWriting.written(noted, .signs).replacingOccurrences(of: "\u{200F}", with: ""),
                       "وَحَسَّنَهُ أَحْمَدُ¹ وَصَحَّحَهُ «اِبْنُ حِبَّانَ»².\n¹ صحيح. رواه أبو داود (83)، والنسائي 12.\n² حسن.")
        XCTAssertEqual(ArabicWriting.written("1 \u{200F}- .\u{200F} ضعيف", .signs), "¹ ضعيف")
        // A number in brackets, a year and a reference are no marks.
        for text in ["(الأنعام: 1\u{200F})", "سَنَةَ 256\u{200F} .", "2 : 255"] {
            XCTAssertFalse(ArabicWriting.written(text, .signs).contains { "¹²³⁴⁵⁶⁷⁸⁹⁰".contains($0) }, text)
        }
    }

    func testTheNotesAreDrawnApart() throws {
        let ns = noted as NSString
        let spans = [ns.range(of: "أَحْمَدُ"), ns.range(of: "والنسائي")]
        let parts = try XCTUnwrap(HadithNotes.split(noted, spans: spans))
        XCTAssertEqual(parts.body + parts.notes, noted)
        XCTAssertEqual(parts.bodySpans.map { (parts.body as NSString).substring(with: $0) }, ["أَحْمَدُ"])
        XCTAssertEqual(parts.noteSpans.map { (parts.notes as NSString).substring(with: $0) }, ["والنسائي"])
        XCTAssertTrue(ArabicWriting.written(parts.notes, .signs).hasPrefix("¹ صحيح."))
        XCTAssertTrue(ArabicWriting.written(parts.body, .signs).replacingOccurrences(of: "\u{200F}", with: "").hasSuffix("»²."))
        XCTAssertNil(HadithNotes.split("عَنْ أَنَسٍ قَالَ 1 .", spans: []))
        // A paint across the cut keeps the text in one piece.
        XCTAssertNil(HadithNotes.split(noted, spans: [NSRange(location: 0, length: ns.length)]))
    }

    /// Every hadith with notes on the shelf: each note on a line of its own, and no other book touched.
    @MainActor
    func testTheShelfsNotes() throws {
        var noted = 0, raised: [String: Int] = [:]
        for book in HadithCatalogBook.all {
            let data = try XCTUnwrap(HadithStore.shared.book(book), book.slug)
            for hadith in data.hadiths {
                let arabic = hadith.arabic
                guard arabic.contains("\u{200F}") else { continue }
                let written = ArabicWriting.written(arabic, .signs)
                if written.contains(where: { "¹²³⁴⁵⁶⁷⁸⁹⁰".contains($0) }) { raised[book.slug, default: 0] += 1 }
                guard let parts = HadithNotes.split(arabic, spans: []) else { continue }
                noted += 1
                XCTAssertTrue(ArabicWriting.written(parts.notes, .signs).first.map { "¹²³⁴⁵⁶⁷⁸⁹".contains($0) } == true, "\(book.slug) \(hadith.idInBook)")
            }
        }
        XCTAssertGreaterThan(noted, 1700)
        // Abu Dawud 286 has a note's number too, and lost the note.
        XCTAssertEqual(Set(raised.keys), ["bulugh_almaram", "abudawud"])
        XCTAssertEqual(raised["abudawud"], 1)
    }

    // MARK: The English beside it

    /// The translations came with a backtick for five signs (Scripts/hadith_english_signs.py). A pack built again
    /// without that pass brings them back.
    @MainActor
    func testNoBacktickIsLeftInTheEnglish() throws {
        for book in HadithCatalogBook.all {
            let data = try XCTUnwrap(HadithStore.shared.book(book), book.slug)
            let left = data.hadiths.filter { let text = $0.allText; return text.text.contains("`") || text.narrator.contains("`") }
            XCTAssertEqual(left.map(\.idInBook), [], book.slug)
        }
    }

    /// The name is found however it is typed, and the whole of it is painted.
    func testANameWithItsAynIsFound() {
        let text = "Narrated \u{02BF}Aisha: the Ka\u{02BF}ba"
        for (term, painted) in [("aisha", "Aisha"), ("Aisha", "Aisha"), ("kaba", "Ka\u{02BF}ba"), ("ka'ba", "Ka\u{02BF}ba")] {
            let spans = HighlightedSnippet.matchSpans(in: text, term: term, guaranteeMatch: false)
            XCTAssertEqual(spans.count, 1, term)
            XCTAssertEqual(spans.first.map { (text as NSString).substring(with: $0).replacingOccurrences(of: "\u{02BF}A", with: "A") }, painted, term)
        }
    }

    // MARK: Spans

    /// A span worked out over the stored text lies over the same word in the written one.
    func testSpansFollowTheirWords() throws {
        let text = "قَالَ :\" آمَنَ بِاللَّهِ , وَالْيَوْمِ الآخِرِ \" ."
        let words = ["آمَنَ", "بِاللَّهِ", "وَالْيَوْمِ", "الآخِرِ"]
        let spans = words.map { (text as NSString).range(of: $0) }
        let out = ArabicWriting.written(text, spans: spans, all)
        XCTAssertEqual(out.text, "قَالَ: «ءَامَنَ بِاللَّهِ، وَالۡيَوۡمِ الأٓخِرِ».")
        XCTAssertEqual(out.spans.map { (out.text as NSString).substring(with: $0) }, words.map { ArabicWriting.written($0, all) })
        XCTAssertEqual(ArabicWriting.written(text, all), out.text)
    }

    // MARK: In the app

    /// The words the chain hands over keep the quote that opens them.
    func testTheChainCutKeepsTheQuoteWithItsWords() throws {
        let text = "عَنْ أَنَسٍ، قَالَ \" إِنَّمَا الأَعْمَالُ \""
        let cut = (text as NSString).range(of: "إِنَّمَا").location
        let parts = try XCTUnwrap(HadithChainCut.split(text, at: cut, spans: []))
        XCTAssertEqual(parts.chain, "عَنْ أَنَسٍ، قَالَ")
        XCTAssertEqual(ArabicWriting.written(parts.matn, .signs), "«إِنَّمَا الأَعْمَالُ»")
    }

    /// On for everyone from the start: a reader who never opens the settings sees the mushaf's writing.
    func testBothAreOnFromTheStart() throws {
        let settings = Settings.shared
        let kept = (settings.quranicSukoon, settings.quranicMadd, settings.hideIslamTashkeel, settings.hideHadithTashkeel)
        defer { (settings.quranicSukoon, settings.quranicMadd, settings.hideIslamTashkeel, settings.hideHadithTashkeel) = kept }
        for key in ["quranicSukoon", "quranicMadd"] where UserDefaults.standard.object(forKey: key) == nil {
            XCTAssertTrue(key == "quranicSukoon" ? settings.quranicSukoon : settings.quranicMadd, key)
        }
        (settings.hideIslamTashkeel, settings.hideHadithTashkeel) = (false, false)
        let typed = "آمَنْتُ , بِهِ"

        (settings.quranicSukoon, settings.quranicMadd) = (true, true)
        XCTAssertEqual(typed.shownTashkeel, "ءَامَنۡتُ، بِهِ")
        XCTAssertEqual(HadithTashkeel.shown(typed, spacing: false), typed.shownTashkeel)
        // A search paints its term by the letters, so they stay as they are typed.
        XCTAssertEqual(typed.shownTashkeel(searched: true), "آمَنۡتُ، بِهِ")
        XCTAssertEqual(HadithTashkeel.shown(typed, dots: false, spacing: false), "آمَنۡتُ، بِهِ")
        // What leaves the app is spelled as it is stored.
        XCTAssertEqual(typed.sentTashkeel, typed)
        XCTAssertEqual(HadithTashkeel.sentName(typed), typed)

        (settings.quranicSukoon, settings.quranicMadd) = (false, false)
        XCTAssertEqual(typed.shownTashkeel, "آمَنْتُ، بِهِ")
        XCTAssertEqual(HadithTashkeel.shown(typed, spacing: false), "آمَنْتُ، بِهِ")
    }
}

private extension String {
    /// The order the mushaf types a hamza on the line in: the stroke, the hamza, its fatha.
    var mushafOrder: String { replacingOccurrences(of: "\u{064E}\u{0654}", with: "\u{0654}\u{064E}") }
}

/// A yaa typed without its dots (رَضِىَ, شَىْءٍ, أَبِى) is a yaa to every search and to the page. Until 2026-12-25 the searches
/// read it as an alif: رضي الله missed 5,821 hadiths, and شيء stood in the index as شا.
final class DotlessYaaTests: XCTestCase {
    private func book(_ slug: String) throws -> HadithPack {
        try XCTUnwrap(HadithPack.bundledURL(slug).flatMap { HadithPack(slug: slug, url: $0) }, slug)
    }

    private func spans(of typed: String, in text: String) -> [String] {
        HighlightedSnippet.matchRanges(of: typed, in: text).map { String(text[$0]) }
    }

    func testWhatIsAYaaAndWhatIsNot() {
        for (typed, meant) in [("رَضِىَ", "رَضِيَ"), ("شَىْءٍ", "شَيْءٍ"), ("عَلَىَّ", "عَلَيَّ"), ("أَبِى", "أَبِي"), ("فِى", "فِي"), ("إِنِّى", "إِنِّي"),
                               ("امرىء", "امريء"), ("خَطَايَاىَ", "خَطَايَايَ"), ("النَّبِىِّ", "النَّبِيِّ")] {
            XCTAssertEqual(Array(ArabicWriting.dottingYaas(typed).utf16), Array(meant.utf16), typed)
        }
        for kept in ["عَلَى", "صَلَّى", "مُوسَىٰ", "هُدىً", "عَلَىَ", "يَحْيَىِ", "حَتَّىَّ", "على", "رضى", "بُشۡرَٰىَ", "ى", "", "Yahya"] {
            XCTAssertEqual(Array(ArabicWriting.dottingYaas(kept).utf16), Array(kept.utf16), kept)
        }
    }

    /// The packs are folded by `HadithFold` alone, so it has the rule in its own words. One rule all the same, and it
    /// moves nothing: the same length in UTF-8 as in UTF-16.
    func testBothCopiesOfTheRuleAgree() throws {
        var dotted = 0
        for slug in ["bukhari", "bulugh_almaram", "riyad_assalihin", "virtues_quran"] {
            let pack = try book(slug)
            for row in stride(from: 0, to: pack.rows.count, by: 3) {
                let text = pack.strings(row: row).arabic
                let read = ArabicWriting.dottingYaas(text)
                guard Array(read.utf8) == Array(String(HadithFold.dottingYaas(text)).utf8), read.utf8.count == text.utf8.count,
                      read.utf16.count == text.utf16.count else { return XCTFail("\(slug) row \(row)") }
                if Array(read.utf8) != Array(text.utf8) { dotted += 1 }
            }
        }
        XCTAssertGreaterThan(dotted, 1_500)
    }

    /// Every pack was folded with the fold the app has: Scripts/refold_hadith_packs.py after a change to it.
    func testThePacksHoldTheFoldOfToday() throws {
        for entry in HadithCatalogBook.all {
            let pack = try book(entry.slug)
            XCTAssertTrue(pack.foldMatchesApp, entry.slug)
            for row in stride(from: 0, to: pack.rows.count, by: max(1, pack.rows.count / 40)) {
                let word = pack.strings(row: row).arabic.split(whereSeparator: \.isWhitespace).prefix(6).joined(separator: " ")
                let query = HadithFold.query(word)
                guard query.isArabic, !query.isEmpty else { continue }
                XCTAssertEqual(pack.matchingRows(in: row..<(row + 1), query: query, limit: 1), [row], "\(entry.slug) row \(row)")
            }
        }
    }

    func testTheBlessingIsFoundHoweverTheBookTypesIt() throws {
        let pack = try book("bukhari")
        let all = 0..<pack.rows.count
        let found = Set(pack.matchingRows(in: all, query: HadithFold.query("رضي الله"), limit: .max))
        let typedWithout = all.filter { pack.strings(row: $0).arabic.contains("رَضِىَ اللَّهُ") }
        XCTAssertGreaterThan(typedWithout.count, 2_000)
        XCTAssertTrue(found.isSuperset(of: typedWithout), "\(typedWithout.filter { !found.contains($0) }.prefix(5))")
        // Typed without its dots it finds the same ones, and with a word that is always an alif beside it.
        XCTAssertTrue(Set(pack.matchingRows(in: all, query: HadithFold.query("رضى الله"), limit: .max)).isSuperset(of: found))
        XCTAssertEqual(HadithFold.query("رضى الله تعالى عنه").spellings, ["رضا الله تعالا عنه", "رضي الله تعالا عنه"])
        XCTAssertEqual(HadithFold.query("صلى الله على محمد").spellings, ["صلا الله علا محمد"])
    }

    func testAChapterIsFoundByItsNameAsItIsWritten() async throws {
        let entry = try XCTUnwrap(HadithCatalogBook.all.first { $0.slug == "bukhari" })
        let opened = await HadithStore.shared.openOffMain(entry)
        let data = try XCTUnwrap(opened)
        for name in ["بدء الوحي", "المغازي", "العمل في الصلاة"] {
            XCTAssertTrue(data.chapters.contains { data.matches($0, HadithFold.query(name)) }, name)
        }
    }

    func testTheRankedSearchReadsBothSpellings() throws {
        let query = try XCTUnwrap(HadithRankedSearch.parse("رضى الله", vocabulary: nil))
        XCTAssertEqual(query.tokens.first?.variant, Array("رضي".utf8))
        XCTAssertNil(try XCTUnwrap(HadithRankedSearch.parse("صلى الله", vocabulary: nil)).tokens.first?.variant)
    }

    func testWhatWasFoundIsPainted() {
        XCTAssertEqual(spans(of: "رضي", in: "عَنْ عُمَرَ رَضِىَ اللَّهُ عَنْهُ"), ["رَضِىَ"])
        XCTAssertEqual(spans(of: "رضى", in: "عَنْ عُمَرَ رَضِيَ اللَّهُ عَنْهُ"), ["رَضِيَ"])
        XCTAssertEqual(spans(of: "رضى الله", in: "عَنْ عُمَرَ رَضِيَ اللَّهُ عَنْهُ"), ["رَضِيَ اللَّهُ"])
        XCTAssertEqual(spans(of: "على", in: "عَلَى عَلِيٍّ"), ["عَلَى"])
    }

    /// Exact Letters holds a reader to the letters the page shows, which are the dotted ones.
    func testExactLettersReadsThePage() throws {
        let typed = try XCTUnwrap(SearchLetters([SearchLetters.Term("رضي")]))
        let text = "عَنْ عُمَرَ رَضِىَ اللَّهُ عَنْهُ"
        XCTAssertTrue(typed.hold(in: text))
        XCTAssertEqual(typed.ranges(in: text).map { String(text[$0]) }, ["رَضِىَ"])
        XCTAssertFalse(try XCTUnwrap(SearchLetters([SearchLetters.Term("علي")])).hold(in: "عَلَى الْمِنْبَرِ"))
    }

    func testTheArticlesAndExplanationsReadItToo() {
        XCTAssertEqual(IslamArticles.fold("شَىْءٍ"), "شي")
        var bytes: [UInt8] = []
        HadeethEncStore.foldArabic("شَىْءٍ رَضِىَ عَلَى", into: &bytes)
        XCTAssertEqual(String(decoding: bytes, as: UTF8.self), HadithFold.arabic("شَىْءٍ رَضِىَ عَلَى"))
    }
}

/// The tafsirs quote the Quran in the mushaf's spelling (Scripts/tafsir_quran_words.py), are drawn like the hadiths around
/// it, and are searched in everyday spelling.
final class TafsirArabicTests: XCTestCase {
    private func found(_ query: String, in text: String) -> String? {
        ArabicFind.ranges(of: query, in: text).first.map { (text as NSString).substring(with: $0) }
    }

    private func text(_ slug: String, _ surah: Int, _ ayah: Int) throws -> String {
        let pack = try XCTUnwrap(TafsirPack(slug: slug, url: try XCTUnwrap(TafsirPack.bundledURL(slug))))
        return try XCTUnwrap(pack.entry(surah: surah, ayah: ayah)).content
    }

    private func quotes(_ text: String) -> [String] {
        let pattern = try? NSRegularExpression(pattern: "﴿[^﴿﴾]*﴾|\\{[^{}]*\\}")
        return pattern?.matches(in: text, range: NSRange(location: 0, length: (text as NSString).length))
            .map { (text as NSString).substring(with: $0.range) } ?? []
    }

    func testEverydaySpellingFindsTheMushafs() {
        let ayah = "وَأَقِيمُواْ ٱلصَّلَوٰةَ وَءَاتُواْ ٱلزَّكَوٰةَ يَٰٓأَيُّهَا ٱلَّذِينَ ءَامَنُواْ إِنَّ ٱلۡأٓخِرَةَ خَيۡرٞ يَٰبَنِيٓ إِسۡرَٰٓءِيلَ وَٱلَّيۡلِ إِذَا سَجَىٰ شَيۡـٔٗا مَسۡـُٔولٗا نِعۡمَتَ ٱللَّهِ هَٰذَا ٱلۡكِتَٰبُ"
        for (typed, page) in [("الصلاة", "ٱلصَّلَوٰةَ"), ("الزكاة", "ٱلزَّكَوٰةَ"), ("يا أيها الذين آمنوا", "يَٰٓأَيُّهَا ٱلَّذِينَ ءَامَنُواْ"),
                              ("امنوا", "ءَامَنُواْ"), ("الآخرة", "ٱلۡأٓخِرَةَ"), ("بني اسرائيل", "بَنِيٓ إِسۡرَٰٓءِيلَ"), ("الليل", "ٱلَّيۡلِ"),
                              ("شيئا", "شَيۡـٔٗا"), ("مسؤولا", "مَسۡـُٔولٗا"), ("نعمة الله", "نِعۡمَتَ ٱللَّهِ"), ("هذا الكتاب", "هَٰذَا ٱلۡكِتَٰبُ"),
                              ("ٱلۡكِتَٰبُ", "ٱلۡكِتَٰبُ")] {
            XCTAssertEqual(found(typed, in: ayah).map { Array($0.unicodeScalars) }, Array(page.unicodeScalars), typed)
        }
    }

    func testTheScholarsWordsAreFoundToo() {
        let prose = "قَالَ آدَمُ: يَا أَيُّهَا النَّاسُ، رَضِىَ اللَّهُ عَنْهُ الْإِيمَانُ مُوسَى أَبُو دَاوُدَ الأنبياء"
        for (typed, page) in [("ادم", "آدَمُ"), ("يا ايها", "يَا أَيُّهَا"), ("رضي الله", "رَضِىَ اللَّهُ"), ("الايمان", "الْإِيمَانُ"),
                              ("ابو داود", "أَبُو دَاوُدَ"), ("الانبياء", "الأنبياء")] {
            XCTAssertEqual(found(typed, in: prose).map { Array($0.unicodeScalars) }, Array(page.unicodeScalars), typed)
        }
        for absent in ["كتاب", "موسي", "", " "] { XCTAssertNil(found(absent, in: prose), absent) }
    }

    /// Two notes in a row stand apart by a narrow space, which is not a letter of the phrase around them.
    func testAPhraseIsFoundAcrossTwoNotes() {
        let page = TafsirNotes.split("الطرق [[في ج: الطريق.]] [[زيادة من أ.]] ثم قال").text
        XCTAssertTrue(page.contains("\u{202F}"), page)
        XCTAssertNotNil(found("الطرق ثم قال", in: page), page)
    }

    /// The encyclopedia quotes the mushaf, whose small alif a reader types as a full one or not at all.
    func testTheEncyclopediaIsSearchedInEverydaySpelling() {
        for (typed, id) in [("الرحمن", "10911"), ("الحياة", "3695")] {
            XCTAssertTrue(HadeethEncStore.shared.search(typed, limit: 1_000).contains { "\($0.id)" == id }, typed)
        }
        let page = IslamArticle.searchable(id: "x", title: "", passages: [
            .init(heading: "", anchor: "body", text: "قال تعالى: ﴿يَوۡمَ ٱلۡقِيَٰمَةِ﴾"),
        ])
        for typed in ["القيامة", "القيمة", "تعالى"] {
            XCTAssertEqual(IslamArticleSearch.sectionHits(typed, articleID: "x", page: page).count, 1, typed)
        }
    }

    func testAQuotedAyahIsSpelledAsInTheMushaf() throws {
        XCTAssertTrue(try text("ar-tafsir-as-saadi", 2, 6).contains("إِنَّ ٱلَّذِينَ كَفَرُواْ"))
        XCTAssertTrue(try text("ar-tafsir-al-tabari", 2, 6).contains("سَوَآءٌ عَلَيۡهِمۡ ءَأَنذَرۡتَهُمۡ أَمۡ لَمۡ تُنذِرۡهُمۡ لَا يُؤۡمِنُونَ"))
        XCTAssertTrue(try text("en-tafsir-ibn-kathir", 2, 7).contains("خَتَمَ ٱللَّهُ"))
        let introductions = QuranPackLoader.surahInfo(surah: 2).map { "\($0)" }.joined()
        XCTAssertTrue(introductions.contains("وَٱتَّبَعُواْ مَا تَتۡلُواْ ٱلشَّيَٰطِينُ"), "the surah's Arabic introduction")
    }

    /// A quote that is another imam's reading is not Hafs misspelled.
    func testAnotherReadingStaysAsItIsWritten() throws {
        let all = quotes(try text("ar-tafsir-ibn-kathir", 1, 4))
        XCTAssertTrue(all.contains("﴿مَلِك يَوْمِ الدِّينِ﴾"), all.prefix(4).joined(separator: " "))
        XCTAssertTrue(all.contains { $0.hasPrefix("﴿مَٰلِكِ") })
    }

    /// The writer dresses the scholar's words and passes over the ayahs, but for the space before a closing bracket.
    func testTheWriterLeavesTheAyahsAlone() throws {
        var read = 0
        for slug in ["ar-tafsir-ibn-kathir", "ar-tafsir-al-tabari", "ar-tafsir-as-saadi"] {
            for ayah in [1, 30, 102, 177, 255, 282] {
                let book = try text(slug, 2, ayah)
                let page = ArabicWriting.written(book, [.signs, .typing, .sukoon, .madd])
                let before = quotes(book), after = quotes(page)
                XCTAssertEqual(before.count, after.count, "\(slug) 2:\(ayah)")
                for (a, b) in zip(before, after) where a.contains("\u{0671}") && !a.contains("\u{0652}") {
                    read += 1
                    XCTAssertEqual(Array(a.filter { $0 != " " }.unicodeScalars), Array(b.filter { $0 != " " }.unicodeScalars), "\(slug) 2:\(ayah)")
                }
            }
        }
        XCTAssertGreaterThan(read, 100)
    }

    /// The Uthmani faces claimed characters they have no shape for, and drew a white disc for each
    /// (Scripts/font_standins.py, Scripts/tafsir_english_slips.py).
    func testNothingInAnEnglishTafsirIsDrawnAsADisc() throws {
        for name in [Settings.hafsUthmaniFontName, Settings.hafsUthmaniProseFontName, Settings.hafsUthmaniApartFontName, Settings.hafsUthmaniProseApartFontName] {
            let font = try XCTUnwrap(UIFont(name: name, size: 17))
            for code: UniChar in [0x0610, 0x0613, 0x06A9, 0x06BE, 0x06C1, 0x06C3, 0x06CC, 0x06F1] {
                var sign = [code], glyph: [CGGlyph] = [0]
                XCTAssertFalse(CTFontGetGlyphsForCharacters(font, &sign, &glyph, 1), "\(name) claims U+\(String(code, radix: 16))")
            }
            var letters: [UniChar] = [0x0643, 0x064A, 0x0647, 0x0629, 0x0649, 0x0671], glyphs = [CGGlyph](repeating: 0, count: 6)
            XCTAssertTrue(CTFontGetGlyphsForCharacters(font, &letters, &glyphs, 6), name)
        }
        let page = try text("en-tafsir-maarif-ul-quran", 56, 1)
        XCTAssertTrue(page.contains("\u{062A}\u{064E}\u{0634}\u{062A}\u{064E}\u{0643}\u{0650}\u{064A}"), "typed with Urdu's yaa and kaf in the source")
        XCTAssertFalse(page.unicodeScalars.contains { QuranicInline.isUrduLetter($0.value) })
    }

    func testTheSignAfterANameStandsOnItsOwn() throws {
        let line = "that Ibn Masud \u{0613} said, عَنۡ عُمَر\u{0613} قَالَ"
        XCTAssertEqual(ArabicInline.loneSigns(in: line), [NSRange(location: 15, length: 1)], "not the one over an Arabic name")
        let string = NSMutableAttributedString(string: line, attributes: [.font: UIFont.systemFont(ofSize: 17)])
        ArabicInline.apply(to: string)
        XCTAssertGreaterThan(try XCTUnwrap(string.attribute(.kern, at: 15, effectiveRange: nil) as? CGFloat), 8)
        XCTAssertEqual((string.string as NSString).character(at: 14), 0x00A0, "it stays with the name")
        let verse = NSMutableAttributedString(string: "the poet says بعینہٖ یہ, and so on in English", attributes: [.font: UIFont.systemFont(ofSize: 17)])
        ArabicInline.apply(to: verse)
        var length = NSRange()
        let face = verse.attribute(.font, at: 14, effectiveRange: &length) as? UIFont
        XCTAssertEqual(length.length, ("بعینہٖ یہ" as NSString).length, "a verse of Urdu is in one face")
        XCTAssertFalse([Settings.hafsUthmaniFontName, Settings.hafsUthmaniProseFontName].contains(face?.fontName ?? ""))
    }

    // MARK: Arabic inside English (`ArabicInline`)

    /// Abu, 2026-12-29, of an ayah in a sentence: "this looks chopped ... do not mess up the spacing between lines".
    func testArabicInASentenceKeepsTheEnglishLines() throws {
        let font = UIFont.systemFont(ofSize: 17), style = NSMutableParagraphStyle()
        style.lineSpacing = 4
        for arabic in ["وَأَقِيمُواْ ٱلصَّلَوٰةَ وَءَاتُواْ ٱلزَّكَوٰةَ", "حَجّ", "أُمَّة", "أُلُوهِيَّة", "ٱلۡمُؤۡمِنُونَ", "بۡ",
                       "قَالُواْ يَٰٓأَبَانَا ٱسۡتَغۡفِرۡ لَنَا ذُنُوبَنَآ إِنَّا كُنَّا خَٰطِـِٔينَ"] {
            let text = "The Arabic \(arabic) is quoted here in the middle of an English sentence, which is a good deal longer than it is."
            let string = NSMutableAttributedString(string: text, attributes: [.font: font, .paragraphStyle: style])
            ArabicInline.apply(to: string)
            let lines = try XCTUnwrap(string.attribute(.inlineArabicLines, at: 0, effectiveRange: nil) as? InlineArabicLines)
            XCTAssertEqual(lines.pitch, font.lineHeight, accuracy: 0.7, arabic)
            let size = try XCTUnwrap(string.attribute(.font, at: 11, effectiveRange: nil) as? UIFont).pointSize
            XCTAssertGreaterThan(size, 17, "\(arabic) is still larger than the English")
        }
    }

    // MARK: The editors' notes (`TafsirNotes`)

    func testANoteBecomesANumberOnTheWordBeforeIt() {
        func split(_ text: String) -> (String, [String]) {
            let parts = TafsirNotes.split(text)
            return (parts.text, parts.notes)
        }
        let joiner = "\u{2060}", gap = "\u{202F}"
        for (book, page, notes) in [
            ("قال [[في ج: فقال.]] ربنا", "قال\(joiner)¹ ربنا", ["في ج: فقال."]),
            // Two notes on one word are not note 12, and a sign that closes the sentence stays on the word.
            ("قال [[أ]] [[ب]] .", "قال\(joiner)¹\(gap)².", ["أ", "ب"]),
            ("﴿كَفَرُواْ﴾ [[أ]]، ثم", "﴿كَفَرُواْ﴾\(joiner)¹، ثم", ["أ"]),
            // The sentence had its full stop before the note.
            ("آمين. [[أ]] .\n\nثم", "آمين.\(joiner)¹\n\nثم", ["أ"]),
            // A note on a line of its own belongs to the line above.
            ("قال\n\n[[أ]]\n\nثم", "قال\(joiner)¹\n\nثم", ["أ"]),
            // The first of the three closes a bracket of the note's own.
            ("قال [[زيادة من [ج]]] ثم", "قال\(joiner)¹ ثم", ["زيادة من [ج]"]),
            ("قال [[لم يغلق ثم", "قال [[لم يغلق ثم", []),
            ("لا شيء [هنا] فيه", "لا شيء [هنا] فيه", []),
        ] as [(String, String, [String])] {
            let result = split(book)
            XCTAssertEqual(Array(result.0.unicodeScalars), Array(page.unicodeScalars), "\(book) gave \(result.0)")
            XCTAssertEqual(result.1, notes, book)
        }
        let twelve = (1...12).map { "كلمة [[\($0)]]" }.joined(separator: " ")
        XCTAssertEqual(TafsirNotes.numbers(in: TafsirNotes.split(twelve).text).map(\.number), Array(1...12))
        XCTAssertTrue(TafsirNotes.numbers(in: "م² and 10³").isEmpty, "a raised number of the text's own")
    }

    func testCopiedTafsirsHaveNoNotes() {
        XCTAssertEqual(TafsirNotes.without("قال [[أ]] ربنا.\n\n* *\n\nثم [[ب]] قال"), "قال ربنا.\n\nثم قال")
    }

    /// Every note of both editions is lifted out, and is listed under the number it has in the text.
    func testEveryNoteOfTheEditionsIsBehindItsNumber() throws {
        for (slug, expected) in [("ar-tafsir-ibn-kathir", 31_000), ("ar-tafsir-al-tabari", 20_500)] {
            let pack = try XCTUnwrap(TafsirPack(slug: slug, url: try XCTUnwrap(TafsirPack.bundledURL(slug))))
            var count = 0
            for surah in 1...114 {
                var ayah = 1
                while let entry = pack.entry(surah: surah, ayah: ayah) {
                    let parts = TafsirNotes.split(entry.content)
                    count += parts.notes.count
                    if parts.text.contains("[[") || parts.text.contains("]]") { XCTFail("\(slug) \(surah):\(ayah) still has a note in it") }
                    if TafsirNotes.numbers(in: parts.text).map(\.number) != Array(0..<parts.notes.count).map({ $0 + 1 }) {
                        XCTFail("\(slug) \(surah):\(ayah): the numbers and the notes do not agree")
                    }
                    ayah = max(ayah, entry.groupEnd) + 1
                }
            }
            XCTAssertGreaterThan(count, expected, slug)
        }
    }

    func testTheFindBarFindsWordsInTheNotesAndAcrossANumber() {
        let passage = "قَالَ الْإِمَامُ [[في ج: الحافظ]] أَحْمَدُ رَحِمَهُ اللَّهُ"
        XCTAssertEqual(TafsirMarkdownView.matchCount(markdown: passage, query: "الإمام أحمد"), 1, "the number stands between the two words")
        XCTAssertEqual(TafsirMarkdownView.matchCount(markdown: passage, query: "الحافظ"), 1, "a word of a note")
        XCTAssertEqual(TafsirMarkdownView.matchCount(markdown: passage, query: "في"), 1)
        XCTAssertEqual(TafsirMarkdownView.matchCount(markdown: passage, query: "الشافعي"), 0)
    }

    func testThePageColorsTheAyahsUntilASearch() throws {
        let passage = "قَالَ تَعَالَى {إِنَّ ٱلَّذِينَ كَفَرُواْ} أَيْ [[في ج: أي]] جَحَدُوا"
        func color(of word: String, searching query: String) throws -> UIColor {
            let page = TafsirMarkdownView.document(markdown: passage, searchText: query, accent: .red, alignment: .right, currentMatchIndex: nil).text
            let at = (page.string as NSString).range(of: word)
            XCTAssertNotEqual(at.location, NSNotFound, word)
            return try XCTUnwrap(page.attribute(.foregroundColor, at: at.location, effectiveRange: nil) as? UIColor)
        }
        XCTAssertEqual(try color(of: "﴿", searching: ""), UIColor(.red), "as-Saadi's { } are the Quran's own brackets on the page")
        XCTAssertEqual(try color(of: "كَفَرُواْ", searching: ""), UIColor(.red))
        XCTAssertEqual(try color(of: "¹", searching: ""), UIColor(.red))
        XCTAssertNotEqual(try color(of: "كَفَرُواْ", searching: "قال"), UIColor(.red), "the accent is the search's then")
        XCTAssertEqual(ArabicPassage.bracketed("{7}{خَتَمَ ٱللَّهُ}"), "﴿7﴾ ﴿خَتَمَ ٱللَّهُ﴾")
        XCTAssertEqual(try color(of: "¹", searching: "قال"), UIColor(.red))
    }

    /// The two stand side by side in half of Maarif's paragraphs, and the writer gives both the mushaf's sukoon.
    func testOnlyTheAyahOfAnEnglishParagraphIsColored() throws {
        let passage = "The verse إِنَّ ٱلَّذِينَ كَفَرُواْ was explained by the Prophet «مَنْ يُرِدِ اللَّهُ» in these words."
        let page = TafsirMarkdownView.document(markdown: passage, searchText: "", accent: .red, alignment: .natural, currentMatchIndex: nil).text
        var colored: [String] = []
        page.enumerateAttribute(.quotedAyah, in: NSRange(location: 0, length: page.length)) { value, range, _ in
            if value != nil { colored.append((page.string as NSString).substring(with: range)) }
        }
        // A phrase this short is held on one line by no-break spaces.
        XCTAssertEqual(colored.map { $0.replacingOccurrences(of: "\u{00A0}", with: " ") }, ["إِنَّ ٱلَّذِينَ كَفَرُواْ"])
    }

    func testTheHadithEncyclopediaQuotesTheMushaf() throws {
        let library = try XCTUnwrap(HadeethEncStore.shared.library())
        var quoted = 0, everyday: [String] = []
        for entry in library.entries {
            guard let hadith = HadeethEncStore.shared.hadith(for: entry) else { XCTFail(entry.id); continue }
            let texts = [hadith.arabic.title, hadith.arabic.intro, hadith.arabic.body, hadith.arabic.explanation, hadith.arabic.reference]
            for quote in quotes((texts + hadith.arabic.benefits).joined(separator: "\n")) where quote.hasPrefix("﴿") {
                quoted += 1
                // The everyday sukoon: its words were never looked up. Over an alif or a waw it is the mushaf's own sign for a
                // letter that is not said, كَفَرُواْ and أُوْلَٰٓئِكَ.
                let signs = Array(quote.unicodeScalars)
                if zip(signs, signs.dropFirst()).contains(where: { $1 == "\u{0652}" && $0 != "ا" && $0 != "و" }) {
                    everyday.append("\(entry.id) \(quote)")
                }
            }
        }
        XCTAssertGreaterThan(quoted, 650)
        XCTAssertEqual(everyday, [])
    }

    func testAnAyahTakesTheMushafsFaceAndTheProseTheReaders() {
        let line = "قَالَ تَعَالَىٰ: ﴿إِنَّ ٱلَّذِينَ كَفَرُواْ﴾ أَيۡ جَحَدُوا"
        func face(of word: String, in line: String, _ face: String) -> String? {
            let string = NSMutableAttributedString(string: line, attributes: [.font: UIFont.systemFont(ofSize: 17)])
            ArabicPassage.apply(to: string, size: 17, face: face)
            let at = (line as NSString).range(of: word)
            return (string.attribute(.font, at: at.location, effectiveRange: nil) as? UIFont)?.fontName
        }
        let prose = Settings.hafsUthmaniProseFontName, mushaf = Settings.hafsUthmaniFontName
        XCTAssertEqual(face(of: "كَفَرُواْ", in: line, prose), mushaf)
        XCTAssertEqual(face(of: "أَيۡ", in: line, prose), prose)
        XCTAssertEqual(face(of: "كَفَرُواْ", in: line, Settings.systemArabicFontName), mushaf)
        XCTAssertNotEqual(face(of: "أَيۡ", in: line, Settings.systemArabicFontName), mushaf)
        XCTAssertEqual(face(of: "خَتَمَ", in: "خَتَمَ ٱللَّهُ", prose), mushaf, "an ayah on a line of its own")
        for bracket in ["﴿", "﴾"] {
            for (reader, drawn) in [(prose, prose), (Settings.systemArabicFontName, prose), (Settings.indopakFontName, Settings.indopakFontName)] {
                XCTAssertEqual(face(of: bracket, in: "قوله: ﴿لَا يُؤۡمِنُونَ (٦)﴾ أي", reader), drawn, "\(bracket) in \(reader)")
            }
        }
    }
}
