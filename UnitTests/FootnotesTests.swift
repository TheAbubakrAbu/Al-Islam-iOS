import SwiftUI
import XCTest
@testable import iPhone

/// The footnotes: the two English translations' (`TranslationFootnotes`), the hadiths' (`EnglishHadithNotes`), and the numbers
/// drawn in a text (`FootnoteStyle`). Which words are a note was read by eye when the two files were built
/// (Scripts/build_translation_notes.py, build_clear_quran.py, build_hadith_notes.py); here is that the app reads them so.
final class FootnotesTests: XCTestCase {
    /// The text with its numbers written in, as "word‹1›".
    private func written(_ text: String, _ marks: [FootnoteMark]) -> String {
        let out = NSMutableString(string: text)
        for mark in marks.sorted(by: { ($0.offset, $0.number) > ($1.offset, $1.number) }) { out.insert("‹\(mark.number)›", at: mark.offset) }
        return out as String
    }

    // MARK: The two English translations

    /// The ayahs whose notes do not sit in the app's text as they should, and how many ayahs and notes there are.
    /// `onPassages` counts the notes with no number, which come first and name the passage they are on.
    private func audit(_ translation: TranslationFootnotes, _ line: KeyPath<Ayah, String>) async
        -> (wrong: [String], ayahs: Int, notes: Int, onPassages: Int) {
        let data = QuranData.shared
        await data.waitUntilLoaded()
        var ayahs = 0, notes = 0, onPassages = 0, wrong: [String] = []
        for surah in data.quran {
            for ayah in surah.ayahs {
                let text = ayah[keyPath: line]
                guard let found = translation.notes(surah: surah.id, ayah: ayah.id, text: text) else { continue }
                ayahs += 1
                notes += found.notes.count
                let ns = text as NSString
                let offsets = found.marks.map(\.offset)
                let letter = { (at: Int) in CharacterSet.letters.contains(Unicode.Scalar(ns.character(at: at)) ?? " ") }
                let whole = found.notes.prefix { $0.number == nil }, numbered = found.notes.dropFirst(whole.count)
                onPassages += whole.count
                let fits = found.marks.map(\.number) == Array(1..<(numbered.count + 1)) && numbered.map(\.number) == found.marks.map(\.number)
                    && whole.allSatisfy { $0.text.hasPrefix("On the passage “") && $0.text.contains("”: ") }
                    && offsets == offsets.sorted() && offsets.allSatisfy { $0 > 0 && $0 <= ns.length }
                    // A number stands right after a word or its punctuation, never after a space or inside the word.
                    && offsets.allSatisfy { ns.substring(with: NSRange(location: $0 - 1, length: 1)) != " " }
                    && offsets.allSatisfy { $0 == ns.length || !letter($0) || !letter($0 - 1) }
                let read = found.notes.allSatisfy { !$0.text.isEmpty && !$0.text.contains("\u{FFFD}") && !$0.text.hasPrefix("[") }
                if !fits || !read { wrong.append("\(surah.id):\(ayah.id)") }
            }
        }
        XCTAssertEqual(ayahs, translation.counts.ayahs)
        XCTAssertEqual(notes, translation.counts.notes)
        return (wrong, ayahs, notes, onPassages)
    }

    func testEveryNoteOfSaheehInternational() async throws {
        XCTAssertNotNil(TranslationFootnotes.saheeh.version)
        let found = await audit(.saheeh, \.textEnglishSaheeh)
        XCTAssertEqual(found.wrong, [])
        XCTAssertEqual(found.ayahs, 1610)
        XCTAssertEqual(found.notes, 1901)
        XCTAssertEqual(found.onPassages, 0)
    }

    func testEveryNoteOfTheClearQuran() async throws {
        let found = await audit(.clearQuran, \.textEnglishMustafa)
        XCTAssertEqual(found.wrong, [])
        XCTAssertEqual(found.ayahs, 1148)
        XCTAssertEqual(found.notes, 1270 + 64)
        XCTAssertEqual(found.onPassages, 64)
    }

    func testAyatAlKursi() async throws {
        await QuranData.shared.waitUntilLoaded()
        let text = try XCTUnwrap(QuranData.shared.ayah(surah: 2, ayah: 255)).textEnglishSaheeh
        let found = try XCTUnwrap(TranslationFootnotes.saheeh.notes(surah: 2, ayah: 255, text: text))
        XCTAssertEqual(found.notes.count, 6)
        XCTAssertEqual(found.notes[1].text, "Dependent on none for His existence while being the sustainer and administrator of all created existence.")
        XCTAssertTrue(written(text, found.marks).hasSuffix("the Most High,‹5› the Most Great.‹6›"))
        // Another wording than the marks were placed in: the notes, and no number in the wrong place.
        let other = try XCTUnwrap(TranslationFootnotes.saheeh.notes(surah: 2, ayah: 255, text: text + " "))
        XCTAssertEqual(other.marks, [])
        XCTAssertEqual(other.notes.map(\.number), Array(repeating: nil, count: 6))
        XCTAssertNil(TranslationFootnotes.saheeh.notes(surah: 112, ayah: 9, text: ""))
    }

    /// The Clear Quran reads as the book does: the wording an older online copy had, and the spaces its ebook leaves
    /// beside words in italics.
    func testTheClearQuranReadsAsTheBook() async throws {
        await QuranData.shared.waitUntilLoaded()
        func text(_ surah: Int, _ ayah: Int) throws -> String { try XCTUnwrap(QuranData.shared.ayah(surah: surah, ayah: ayah)).textEnglishMustafa }
        func notes(_ surah: Int, _ ayah: Int) throws -> TranslationFootnotes.Ayah {
            try XCTUnwrap(TranslationFootnotes.clearQuran.notes(surah: surah, ayah: ayah, text: text(surah, ayah)))
        }
        XCTAssertTrue(try text(3, 165).contains("suffered casualties ˹at Uḥud˺"))
        XCTAssertEqual(try text(100, 1), "By the galloping, panting horses,")
        XCTAssertTrue(try written(text(2, 104), notes(2, 104).marks).hasPrefix(
            "O believers! Do not say, “Râ’ina.” [Herd us!] But say, “Unẓurna,” [Tend to us!] and listen ˹attentively˺.‹1›"))
        XCTAssertTrue(try written(text(2, 2), notes(2, 2).marks).hasPrefix("This is the Book! There is no doubt about it‹1›—a guide"))
        XCTAssertEqual(try notes(1, 7).notes.first?.text, "It is customary to say “Âmîn” or “Amen” at the end of this sûrah.")
        XCTAssertEqual(try notes(2, 194).notes.first?.text.contains("the 1st, 7th, 11th, and 12th months"), true)
    }

    /// The book's notes on a heading, which the app does not have: first under the passage's first ayah, with no
    /// number, and the ayah's own notes still count from 1. And what a note says to see elsewhere in the book.
    func testTheClearQuransNotesOnAPassage() async throws {
        await QuranData.shared.waitUntilLoaded()
        func notes(_ surah: Int, _ ayah: Int) throws -> TranslationFootnotes.Ayah {
            let text = try XCTUnwrap(QuranData.shared.ayah(surah: surah, ayah: ayah)).textEnglishMustafa
            return try XCTUnwrap(TranslationFootnotes.clearQuran.notes(surah: surah, ayah: ayah, text: text))
        }
        let retaliation = try notes(2, 178)
        XCTAssertEqual(retaliation.notes.first, Footnote(number: nil, text: "On the passage “Law of Retaliation”: The closest heirs of the victim of an intentional killing have the right to demand the execution of the killer through legal channels. They also have the right to waive the punishment as an act of charity."))
        XCTAssertEqual(retaliation.notes.dropFirst().first?.number, 1)
        XCTAssertEqual(retaliation.marks.first?.number, 1)
        XCTAssertEqual(retaliation.marks.count, retaliation.notes.count - 1)
        // An ayah with nothing but the note on its passage.
        let uhud = try notes(3, 121)
        XCTAssertEqual(uhud.notes.map(\.number), [nil])
        XCTAssertEqual(uhud.marks, [])
        XCTAssertTrue(uhud.notes[0].text.hasPrefix("On the passage “The Battle of Uḥud”: Uḥud is the name of the location"))
        XCTAssertTrue(try notes(4, 15).notes[0].text.contains("later abrogated by 24:2"))
        XCTAssertTrue(try notes(2, 1).notes[0].text.contains("no one knows their actual meaning except Allah.”]"))
        XCTAssertTrue(try notes(4, 11).notes.contains { $0.text.contains("1. Less than a male’s share.") && $0.text.contains("3. An equal share.") })
    }

    // MARK: The hadiths

    /// Every entry fits the book that ships, and nothing of a hadith is lost: its words are the narration's, the
    /// notes' and the signs taken out.
    @MainActor
    func testEveryHadithNoteFitsItsBook() throws {
        XCTAssertEqual(EnglishHadithNotes.entries.count, 13)
        var hadiths = 0, notes = 0
        for (slug, entries) in EnglishHadithNotes.entries {
            let book = try XCTUnwrap(HadithCatalogBook.bySlug[slug], slug)
            let data = try XCTUnwrap(HadithStore.shared.book(book), slug)
            for (id, entry) in entries {
                let text = try XCTUnwrap(data.hadith(numbered: id), "\(slug) \(id)").allText
                guard let parts = EnglishHadithNotes.parts(entry, narrator: text.narrator, text: text.text) else {
                    XCTFail("\(slug) \(id) no longer fits: run Scripts/build_hadith_notes.py")
                    continue
                }
                hadiths += 1
                notes += parts.notes.count
                XCTAssertFalse(parts.text.text.isEmpty, "\(slug) \(id)")
                XCTAssertEqual(parts.text.text, parts.text.text.trimmingCharacters(in: .whitespacesAndNewlines), "\(slug) \(id)")
                XCTAssertFalse(parts.notes.contains { $0.text.isEmpty || $0.text.hasPrefix("*") }, "\(slug) \(id)")
                for line in [parts.narrator, parts.text] {
                    let source = (line == parts.narrator ? text.narrator : text.text) as NSString
                    for piece in line.pieces {
                        XCTAssertEqual((line.text as NSString).substring(with: NSRange(location: piece.place, length: piece.stored.length)),
                                       source.substring(with: piece.stored), "\(slug) \(id)")
                    }
                    XCTAssertTrue(line.marks.allSatisfy { $0.offset >= 0 && $0.offset <= line.text.utf16.count }, "\(slug) \(id)")
                }
            }
        }
        XCTAssertGreaterThan(hadiths, 1200)
        XCTAssertGreaterThan(notes, 1200)
    }

    @MainActor
    private func parts(_ slug: String, _ id: Int) throws -> (stored: (arabic: String, narrator: String, text: String), parts: EnglishHadithNotes.Parts) {
        let data = try XCTUnwrap(HadithStore.shared.book(try XCTUnwrap(HadithCatalogBook.bySlug[slug])))
        let text = try XCTUnwrap(data.hadith(numbered: id)).allText
        return (text, try XCTUnwrap(EnglishHadithNotes.parts(slug: slug, idInBook: id, narrator: text.narrator, text: text.text)))
    }

    @MainActor
    func testANumberedHadith() throws {
        let (_, found) = try parts("mishkat_almasabih", 805)
        XCTAssertEqual(found.notes.count, 6)
        XCTAssertEqual(found.notes[1], Footnote(number: 2, text: "Verse 8"))
        XCTAssertEqual(found.text.marks.map(\.number), [1, 2, 3, 4, 5, 6])
        let text = written(found.text.text, found.text.marks)
        XCTAssertTrue(text.contains("the best of judges?”‹2› he should say"), text)
        XCTAssertTrue(text.hasSuffix("one of those who testify to that.”"), text)
        XCTAssertFalse(found.startsOpen)
    }

    /// The first note has no mark in the text, and keeps its number beside the second's.
    @MainActor
    func testANoteWithNoMark() throws {
        let (_, found) = try parts("nasai", 114)
        XCTAssertEqual(found.notes.map(\.number), [1, 2])
        XCTAssertEqual(found.text.marks.map(\.number), [2])
        XCTAssertTrue(found.notes[1].text.hasPrefix("Part of this narration preceded"), found.notes[1].text)
    }

    /// A chapter's heading in an-Nasa'i holds the mark of the note under its first hadith; other headings' marks
    /// lost their notes, and a year or a place in brackets is no mark.
    @MainActor
    func testAMarkInAChapterHeading() throws {
        let heading = HeadingNoteMarks.split("The Command To Wash In Between The Fingers (Al-Asabi')[1]")
        XCTAssertEqual(written(heading.text, heading.marks), "The Command To Wash In Between The Fingers (Al-Asabi')‹1›")
        XCTAssertEqual(try parts("nasai", 104).parts.notes.map(\.number), [1])
        let inside = HeadingNoteMarks.split("Of Wool) [1] In the Masjid")
        XCTAssertEqual(written(inside.text, inside.marks), "Of Wool)‹1› In the Masjid")
        XCTAssertEqual(HeadingNoteMarks.split("who (1) believe not in Allah (2) nor (V.53:19)").text, "who believe not in Allah nor (V.53:19)")
        XCTAssertEqual(HeadingNoteMarks.split("Different Reports Concerning That[2]").marks, [])
        XCTAssertEqual(HeadingNoteMarks.split("What is said (Ch. 2)").text, "What is said (Ch. 2)")
        var raised = 0, signs = 0
        for slug in ["nasai", "bukhari", "ibnmajah"] {
            for (heading, _) in HadithChapterHeadingIndex.shared.allHeadings(slug: slug) {
                for text in [heading.english, heading.openingEnglish] {
                    let shown = HeadingNoteMarks.split(text)
                    raised += shown.marks.count
                    signs += text == shown.text ? 0 : 1
                    XCTAssertNil(shown.text.range(of: #"\[\d\]"#, options: .regularExpression), shown.text)
                }
            }
        }
        XCTAssertEqual(raised, 13)
        XCTAssertLessThan(signs, 25)
    }

    /// A caution stands open; a mark whose note the source lost is not drawn.
    @MainActor
    func testACautionAndALostNote() throws {
        let caution = try parts("malik", 1856).parts
        XCTAssertTrue(caution.startsOpen)
        XCTAssertEqual(caution.notes.map(\.number), [nil])
        XCTAssertTrue(caution.text.text.hasSuffix("\"It is harmful.\""), caution.text.text)
        let lost = try parts("ibnmajah", 1000)
        XCTAssertTrue(lost.stored.text.contains("*"))
        XCTAssertFalse(lost.parts.text.text.contains("*"))
        XCTAssertEqual(lost.parts.notes, [])
        XCTAssertEqual(lost.parts.text.marks, [])
    }

    /// What a search found in the stored text is painted on the same words, in the narration or in its note.
    @MainActor
    func testASearchKeepsItsWords() throws {
        let (stored, found) = try parts("mishkat_almasabih", 805)
        let source = stored.text as NSString
        for (word, inNote) in [("resurrection", nil), ("transmitted", nil), ("Verse 40", 3)] as [(String, Int?)] {
            let span = source.range(of: word)
            XCTAssertNotEqual(span.location, NSNotFound, word)
            let body = found.text.spans([span]).map { (found.text.text as NSString).substring(with: $0) }
            let notes = found.noteLines.map { line in line.spans([span]).map { (line.text as NSString).substring(with: $0) } }
            XCTAssertEqual(body, inNote == nil ? [word] : [], word)
            XCTAssertEqual(notes.firstIndex { !$0.isEmpty }, inNote, word)
            if let inNote { XCTAssertEqual(notes[inNote], [word]) }
        }
    }

    /// A book rewritten with another number of words is drawn as it is stored.
    @MainActor
    func testAnEntryThatNoLongerFitsIsIgnored() throws {
        let (stored, _) = try parts("mishkat_almasabih", 805)
        XCTAssertNil(EnglishHadithNotes.parts(slug: "mishkat_almasabih", idInBook: 805, narrator: stored.narrator, text: stored.text + " More"))
        XCTAssertNil(EnglishHadithNotes.parts(slug: "bukhari", idInBook: 1, narrator: "", text: ""))
    }

    /// The four ways a sign stands: on a word, by itself, between two words, and in the narrator's line.
    func testWhereASignStood() throws {
        func parts(_ json: [String: Any], _ narrator: String, _ text: String) throws -> EnglishHadithNotes.Parts {
            try XCTUnwrap(EnglishHadithNotes.parts(try XCTUnwrap(EnglishHadithNotes.Entry(json)), narrator: narrator, text: text))
        }
        let found = try parts(["w": [2, 9], "n": [[5, 2, 0, 1, "*", 1, 2, "**"], [7, 2, 1, 4, "1"]], "x": [1, 3, "*"]],
                              "He said:*", "One word ** two*three four1 * first 1. second")
        XCTAssertEqual(found.narrator.text, "He said:")
        XCTAssertEqual(found.narrator.marks, [FootnoteMark(offset: 8, number: 1)])
        XCTAssertEqual(written(found.text.text, found.text.marks), "One word‹1› two three four‹2›")
        XCTAssertEqual(found.notes, [Footnote(number: 1, text: "first"), Footnote(number: 2, text: "second")])

        // A sign a space parts from its word, before a comma.
        let parted = try parts(["w": [0, 6], "n": [[4, 2, 1, 2, "[1]"]]], "", "The day [1], ended. [1] Friday")
        XCTAssertEqual(written(parted.text.text, parted.text.marks), "The day‹1›, ended.")

        // A sign with no note, before the first word.
        XCTAssertEqual(try parts(["w": [0, 3], "x": [1, 0, "*"]], "", "* He came").text.text, "He came")

        // A note in the middle, on lines of its own.
        let middle = try parts(["w": [0, 7], "n": [[2, 3, 1, 1, "*"]]], "", "The hadith*\n* a note\nIts source.")
        XCTAssertEqual(written(middle.text.text, middle.text.marks), "The hadith‹1›\nIts source.")
        XCTAssertEqual(middle.notes, [Footnote(number: 1, text: "a note")])
    }

    // MARK: Drawing

    // MARK: The numbers that are in the text already, and the taps

    /// QuranEnc writes the marks "[1]" into the translation and opens each note's line with the same mark, and a text's
    /// numbers may start above 1.
    func testBracketedNotesAreTakenApart() {
        let line = "Dan apabila dibacakan[4] kepada mereka ayat-ayat Kami[5]."
        let marks = FootnoteStyle.bracketedNumbers(in: line)
        XCTAssertEqual(marks.map(\.number), [4, 5])
        XCTAssertEqual(marks.map { (line as NSString).substring(with: $0.range) }, ["[4]", "[5]"])

        let written = "[4] The first note, which cites 2:255 [1] in the middle.\n[5] The second,\nover two lines."
        let notes = FootnoteStyle.apart(written, numbers: FootnoteStyle.bracketedNumbers(in: written), keepsMark: true)
        XCTAssertEqual(notes.map(\.number), [4, 5])
        XCTAssertEqual(notes.map(\.mark), ["[4]", "[5]"])
        XCTAssertEqual(notes.map(\.text), ["The first note, which cites 2:255 [1] in the middle.", "The second,\nover two lines."])
    }

    func testANoteWithNoNumberStaysWhole() {
        let notes = FootnoteStyle.apart(" One note. ", numbers: [], keepsMark: true)
        XCTAssertEqual(notes, [Footnote(number: nil, text: "One note.")])
        let led = "Of the editor: \n\u{00B9} The first."
        let apart = FootnoteStyle.apart(led, numbers: FootnoteStyle.raisedNumbers(in: led), keepsMark: false)
        XCTAssertEqual(apart.map(\.number), [nil, 1])
        XCTAssertEqual(apart.map(\.text), ["Of the editor:", "The first."])
    }

    func testRaisedNumbersAreRead() {
        XCTAssertEqual(FootnoteStyle.raisedNumbers(in: "a\u{00B9} b\u{00B9}\u{2070} c").map(\.number), [1, 10])
    }

    /// A tap on a number opens that note, and says where the number stands so its card can point there.
    func testANumberIsALinkToItsNote() throws {
        let url = try XCTUnwrap(FootnoteStyle.link(12, at: 57))
        XCTAssertEqual(FootnoteStyle.tapped(url), FootnoteStyle.Tapped(number: 12, place: 57))
        XCTAssertNil(FootnoteStyle.tapped(try XCTUnwrap(URL(string: "https://quran.com/2/255"))))

        let line = "He created man[1] from clay."
        let linked = FootnoteStyle.linking(AttributedString(line), source: line, numbers: FootnoteStyle.bracketedNumbers(in: line), accent: .green)
        XCTAssertEqual(String(linked.characters), line)
        let tappable = linked.runs.compactMap { run in run.link.map { (String(linked[run.range].characters), $0) } }
        // The word before the number is part of the target: a raised digit alone is too small for a finger.
        XCTAssertEqual(tappable.map(\.0).joined(), "man[1]")
        XCTAssertEqual(Set(tappable.compactMap { FootnoteStyle.tapped($0.1)?.number }), [1])
    }

    func testNumbersAreDrawnAfterThePaint() {
        XCTAssertEqual(FootnoteStyle.raised(1234567890), "¹²³⁴⁵⁶⁷⁸⁹⁰")
        let source = "The Most High, the Most Great."
        var painted = AttributedString(source)
        if let range = painted.range(of: "Great") { painted[range].foregroundColor = .red }
        let marked = FootnoteStyle.marked(painted, source: source, marks: [FootnoteMark(offset: 30, number: 2), FootnoteMark(offset: 14, number: 1)],
                                          accent: .green)
        XCTAssertEqual(String(marked.characters), "The Most High,\u{2060}¹ the Most Great.\u{2060}²")
        XCTAssertEqual(marked.runs.filter { $0.foregroundColor == .red }.map { String(marked.characters[$0.range]) }, ["Great"])
        XCTAssertEqual(marked.runs.filter { $0.foregroundColor == .green }.count, 2)
        XCTAssertEqual(FootnoteStyle.numbers(in: "أحمد² و¹² ثم"), [NSRange(location: 4, length: 1), NSRange(location: 7, length: 2)])
        // A place outside the text draws nothing and loses nothing.
        XCTAssertEqual(String(FootnoteStyle.marked(painted, source: source, marks: [FootnoteMark(offset: 99, number: 1)], accent: .green).characters), source)
    }
}
