import XCTest
import CoreLocation
import SwiftUI
@testable import iPhone

/// The Islam tab's picture pages (2026-12-16): what they count, counted again here, so a change to the text,
/// a pack or a table that a drawing reads from cannot leave the drawing wrong.
final class IslamPicturesTests: XCTestCase {
    private func quran() async throws -> [Surah] {
        await QuranData.shared.ensureLoading()
        await QuranData.shared.waitUntilCoreLoaded()
        let quran = await QuranData.shared.quran
        XCTAssertEqual(quran.count, 114)
        return quran
    }

    // MARK: Opening on the pictures

    /// The pictures are there as a page opens (2026-12-23): its door counts them, and a second ask is the
    /// kept count, never a new one.
    @MainActor
    func testPicturesAreKeptOnceCounted() async throws {
        _ = try await quran()
        let pages: [(name: String, warm: () async -> Void)] = [
            ("duas", DuaPicturesView.warm), ("dhikr", TasbihPicturesView.warm), ("letters", QuranLettersView.warm),
            ("tajweed", TajweedPicturesView.warm), ("lessons", TajweedCoursePicturesView.warm),
            ("words", QuranWordsPicturesView.warm), ("grammar", GrammarPicturesView.warm), ("miracles", MiracleFields.warm),
            ("maps", { _ = await FigureLand.load() }), ("islam stats", IslamStatsView.warm),
        ]
        for page in pages {
            let first = Date()
            await page.warm()
            let counted = Date().timeIntervalSince(first)
            // The quickest of three: one ask can stand in line behind the Quran's own loading.
            var again = Double.infinity
            for _ in 0 ..< 3 {
                let asked = Date()
                await page.warm()
                again = min(again, Date().timeIntervalSince(asked))
            }
            print(String(format: "PICTURES %@: %.0f ms, then %.1f ms", page.name, counted * 1000, again * 1000))
            XCTAssertLessThan(again, max(0.1, counted / 4), "\(page.name) is counted again on every visit")
        }
        XCTAssertFalse(FigureLand.rings.isEmpty)
    }

    // MARK: Islam Stats

    /// The articles' figures (2026-12-20), against a count of the text made another way.
    @MainActor
    func testIslamNumbers() throws {
        let articles = IslamArticles.all
        let numbers = IslamNumbers.make(articles, citations: IslamScriptureReference.citationsByReference())
        XCTAssertEqual(numbers.pages, articles.count)
        XCTAssertGreaterThan(numbers.pages, 250)

        let words = articles.reduce(0) { sum, article in
            sum + article.sections.reduce(0) { $0 + $1.text.split(whereSeparator: \.isWhitespace).count }
        }
        // The split also breaks at the rare white space beyond ASCII (a no-break space).
        XCTAssertEqual(Double(numbers.words), Double(words), accuracy: Double(words) / 500)

        XCTAssertEqual(numbers.shelves.reduce(0) { $0 + $1.pages }, numbers.pages, "every page stands on a shelf")
        XCTAssertEqual(numbers.shelves.reduce(0) { $0 + $1.words }, numbers.words)
        XCTAssertEqual(numbers.shelves.count, IslamArticleHome.allCases.count)
        for shelf in numbers.shelves { XCTAssertNotNil(IslamView.resourceInfo(shelf.id), "\(shelf.id) opens nothing") }
        for page in numbers.longest { XCTAssertNotNil(IslamArticles.destination(for: page.id), "\(page.id) opens nothing") }

        XCTAssertEqual(numbers.surahs.count, 114)
        XCTAssertGreaterThan(numbers.quranCitations, 3_000)
        XCTAssertEqual(numbers.ayahs.count, 10)
        for ayah in numbers.ayahs {
            XCTAssertTrue((1 ... ScriptureCitations.ayahCounts[ayah.surah - 1]).contains(ayah.ayah), ayah.id)
            XCTAssertLessThanOrEqual(ayah.last, ScriptureCitations.ayahCounts[ayah.surah - 1], ayah.id)
            // The pages that name it in so many words: never more than the pages counted (a list, "Quran 2:1,
            // 2:255", is counted and not matched here), and never the pages that name a longer passage.
            let name = ayah.last > ayah.ayah ? "\(ayah.surah):\(ayah.ayah)[-\u{2013}]\(ayah.last)" : ayah.id
            let named = articles.filter { article in
                article.sections.contains { $0.text.range(of: "Quran \(name)(?![0-9]|[-\u{2013}][0-9])", options: .regularExpression) != nil }
            }.count
            XCTAssertGreaterThanOrEqual(ayah.pages, named, ayah.id)
            XCTAssertGreaterThan(named, 0, ayah.id)
        }
        XCTAssertEqual(Set(numbers.ayahs.map(\.id)).count, 10, "no ayah has two rows")
        XCTAssertGreaterThan(numbers.hadithCitations, 2_500)
        for book in numbers.books { XCTAssertNotNil(HadithCatalogBook.bySlug[book.id], book.id) }
    }

    /// A Bible verse is numbered like an ayah and is never counted as one.
    func testIslamNumbersLeaveTheBibleOut() {
        let bible = "nothing of himself (John 5:30), a great nation (Genesis 17:20), and Quran 5:30."
        XCTAssertEqual(ScriptureCitations.uncachedHits(in: bible).count, 1)
    }

    func testIslamNumbersWordCount() {
        XCTAssertEqual(IslamNumbers.wordCount(""), 0)
        XCTAssertEqual(IslamNumbers.wordCount("  one\ntwo\t three  "), 3)
        XCTAssertEqual(IslamNumbers.wordCount("قل هو الله أحد"), 4)
    }

    func testHisnNumbers() throws {
        let library = try XCTUnwrap(HisnDuasStore.shared.loaded())
        let hisn = HisnNumbers(library.entries)
        XCTAssertEqual(hisn.times.reduce(0) { $0 + $1.duas }, library.entries.count, "every dua is said some number of times")
        XCTAssertEqual(hisn.sources.map(\.id).sorted(), ["abudawud", "ahmed", "bukhari", "ibnmajah", "muslim", "nasai", "tirmidhi"])
        for source in hisn.sources {
            XCTAssertNotNil(HadithCatalogBook.bySlug[source.id], source.id)
            XCTAssertGreaterThan(source.duas, 20, "\(source.id): the references spell it another way")
        }
        for category in library.categories {
            XCTAssertEqual(category.count, library.entriesByCategory[category.id]?.count ?? 0, category.label)
        }
        // The page says most are said once, and that the repeated ones are most often the morning's and evening's.
        XCTAssertGreaterThan(try XCTUnwrap(hisn.times.first { $0.count == 1 }).duas * 2, library.entries.count)
        let repeated = Dictionary(grouping: library.entries.filter { $0.repeatCount > 1 }, by: \.categoryID).mapValues(\.count)
        let most = try XCTUnwrap(repeated.max { $0.value < $1.value })
        XCTAssertEqual(library.categories.first { $0.id == most.key }?.label, "In the morning and evening")
        XCTAssertEqual(repeated.values.filter { $0 == most.value }.count, 1)
    }

    // MARK: Arabic

    func testLetterBook() async throws {
        let book = LetterBook.make(try await quran())
        XCTAssertEqual(book.endings.reduce(0) { $0 + $1.letters.count }, 6_236, "every ayah ends on a letter")
        XCTAssertEqual(Set(LetterBook.byPlace).count, 28)
        XCTAssertEqual(LetterBook.zones.reduce(0) { $0 + $1.range.count }, 28)
        let single = book.endings.filter { Set($0.letters).count == 1 }
        XCTAssertEqual(single.count, 13, "the page names thirteen surahs that end every ayah on one letter")
        XCTAssertTrue(single.contains { $0.id == 54 }, "al-Qamar, all on raa")
        XCTAssertEqual(book.exits.keys.sorted(), Array(1 ... 16))
        // Two letters of the throat open a root almost never (the page's point): no root begins ءع or عء.
        let index = Dictionary(uniqueKeysWithValues: LetterBook.byPlace.enumerated().map { ($1, $0) })
        let hamza = try XCTUnwrap(index["ء"]), ayn = try XCTUnwrap(index["ع"])
        XCTAssertEqual(book.pairs[hamza][ayn].count + book.pairs[ayn][hamza].count, 0)
        XCTAssertGreaterThan(book.roots, 1_400)
    }

    func testGrammarBookAgreesWithTheNumbersPage() async throws {
        let book = GrammarBook.make(try await quran())
        XCTAssertEqual(book.surahs.count, 114)
        XCTAssertEqual(book.total(.fil), QuranGrammarCounts.verbTotal, "the ring's verbs are the numbers page's")
        XCTAssertEqual(book.persons.values.reduce(0, +), QuranGrammarCounts.verbTotal, "every verb has a person")
        XCTAssertEqual(book.littles.count, 21)
        XCTAssertEqual(book.persons.filter { $0.key.hasPrefix("2") }.values.reduce(0, +) > QuranGrammarCounts.verbs.command, true)
        XCTAssertEqual(book.littles.map(\.count), book.littles.map(\.count).sorted(by: >), "the wall is laid in order of size")
    }

    func testLetterMixUpsJoinBothWaysRound() {
        var haa = LetterTally.Letter(), khaa = LetterTally.Letter()
        haa.instead = ["خ": 2]
        khaa.instead = ["ح": 1, "ج": 1]
        let pairs = LetterMixUps.pairs(["ح": haa, "خ": khaa])
        XCTAssertEqual(pairs.map(\.count), [3, 1])
        XCTAssertEqual(Set([pairs[0].a, pairs[0].b]), ["ح", "خ"])
    }

    // MARK: Tajweed

    func testRuleWheelCounts() async throws {
        let book = RuleWheelBook.make(try await quran())
        func total(_ wheel: RuleWheelBook.Wheel, _ rule: RuleWheelBook.Rule? = nil) -> Int {
            RuleWheelBook.letters(wheel).filter { rule == nil || $0.rule == rule }.reduce(0) { $0 + (book.entries[wheel]?[$1.letter]?.count ?? 0) }
        }
        for wheel in RuleWheelBook.Wheel.allCases {
            XCTAssertEqual(Set(RuleWheelBook.letters(wheel).map(\.letter)).count, 28, "\(wheel) has every letter once")
        }
        XCTAssertEqual(total(.noon), 13_839)
        XCTAssertEqual(total(.noon, .turn), 562)
        XCTAssertEqual(total(.noon, .hide), 5_300)
        XCTAssertEqual(total(.laam, .sun), 2_671, "2,579 before the other letters, and 92 before a laam: al-layl's 73 and nineteen more")
        XCTAssertEqual(book.entries[.laam]?["ل"]?.count, 92, "never the name of Allah, nor alladhee")
        XCTAssertEqual(RuleWheelBook.letters(.laam).filter { $0.rule == .sun }.count, 14)
    }

    func testStopSigns() async throws {
        let counts = StopSignRoad.count(try await quran())
        XCTAssertEqual(counts["mandatory"], 21)
        XCTAssertEqual(counts["preferred"], 511)
        XCTAssertEqual(counts["permissible"], 2_083)
        XCTAssertEqual(counts["preferContinue"], 1_651)
        XCTAssertEqual(counts["stopAtOne"], 3)
    }

    // MARK: Duas

    func testRabbanaDuasAndTheirSurahs() async throws {
        let duas = await MainActor.run { DuaLibrary.shared.collections.first { $0.title == "40 Rabbana Duas" }?.items ?? [] }
        let counts = RabbanaSurahs.count(duas)
        XCTAssertEqual(counts.reduce(0, +), 40, "every Rabbana dua has a surah to stand on")
        XCTAssertEqual(counts.firstIndex(of: counts.max() ?? 0), 2, "Aal Imran has the most")
    }

    func testEveryHisnSituationHasAPlaceOnTheMosaic() throws {
        let library = try XCTUnwrap(HisnDuasStore.shared.loaded())
        var shelves: [String: Set<String>] = [:]
        for shelf in library.collections { for number in shelf.categoryNumbers { shelves[number, default: []].insert(shelf.label) } }
        for one in library.categories {
            XCTAssertNotNil(HisnMosaic.Part.of(one.number, shelves: shelves[one.number] ?? []), "\(one.number) \(one.label)")
        }
    }

    /// The book's footnote numbers once stood in the middle of some duas.
    func testNoFootnoteNumbersInTheDuas() throws {
        let library = try XCTUnwrap(HisnDuasStore.shared.loaded())
        let digits = CharacterSet(charactersIn: "0123456789٠١٢٣٤٥٦٧٨٩")
        for entry in library.entries where entry.isExcerpt {
            XCTAssertNil(entry.saidArabic.rangeOfCharacter(from: digits), "\(entry.id): \(entry.saidArabic)")
        }
    }

    // MARK: The Names

    private static let letters: [Int: [String]] = [
        1: ["رحمن"], 2: ["رحيم"], 8: ["عزيز"], 14: ["غفار", "غفر"], 15: ["قهار", "قهر"], 16: ["وهاب"], 18: ["فتاح"], 19: ["عليم"],
        26: ["سميع"], 27: ["بصير"], 30: ["لطيف"], 31: ["خبير"], 32: ["حليم"], 33: ["عظيم"], 34: ["غفور"], 35: ["شكور"], 36: ["علي"],
        37: ["كبير"], 42: ["كريم"], 44: ["مجيب"], 45: ["واسع", "وسع"], 46: ["حكيم"], 47: ["ودود"], 48: ["مجيد"], 53: ["قوي"],
        55: ["ولي"], 56: ["حميد"], 62: ["حي"], 63: ["قيوم"], 66: ["واحد", "وحد"], 70: ["مقتدر"], 78: ["متعال"], 79: ["بر"],
        80: ["تواب"], 82: ["عفو"], 83: ["رءوف", "روف"], 88: ["غني"], 100: ["قدير"], 101: ["شاكر"], 102: ["خلاق", "خلق"],
        103: ["قريب"], 104: ["مليك"],
    ]

    private func skeleton(_ word: Substring) -> String {
        String(String.UnicodeScalarView(word.unicodeScalars.filter { (0x0621 ... 0x064A).contains($0.value) && $0.value != 0x0640 || $0.value == 0x0671 }))
            .replacingOccurrences(of: "ٱ", with: "ا").replacingOccurrences(of: "أ", with: "ا").replacingOccurrences(of: "إ", with: "ا")
            .replacingOccurrences(of: "آ", with: "ا").replacingOccurrences(of: "ى", with: "ي")
    }

    private func name(_ word: Substring) -> Int? {
        let word = skeleton(word)
        for (number, spellings) in Self.letters {
            for spelling in spellings {
                for before in ["", "ال", "و", "وال", "ف", "ل", "لل", "ب"] where word == before + spelling || word == before + spelling + "ا" { return number }
            }
        }
        return nil
    }

    func testNamesSideBySideAreCountedFromTheText() async throws {
        var found: [String: String] = [:]
        for surah in try await quran() {
            for ayah in surah.ayahs {
                let words = ayah.textHafs.split(separator: " ").filter { !skeleton($0).isEmpty }
                guard words.count > 1, let first = name(words[words.count - 2]), let second = name(words[words.count - 1]) else { continue }
                found["\(surah.id):\(ayah.id)"] = "\(first)-\(second)"
            }
        }
        var listed: [String: String] = [:]
        for pair in NamePair.all { for place in pair.places { listed[place] = pair.id } }
        XCTAssertEqual(listed.count, 347, "the page says 347 ayahs, and no ayah is listed twice")
        XCTAssertEqual(NamePair.all.reduce(0) { $0 + $1.places.count }, 347)
        for (place, pair) in listed { XCTAssertEqual(found[place], pair, place) }
        let left = found.filter { listed[$0.key] == nil }
        // The Prophet (9:128) and his character (68:4), the Book (43:4), man (76:2), one in the Fire (44:49), and
        // "every creation, Knowing" (36:79), where the first word is not a name.
        XCTAssertEqual(left.keys.sorted(), ["36:79", "43:4", "44:49", "68:4", "76:2", "9:128"])
    }

    func testTheWheelHoldsEveryPairedName() async {
        let paired = Set(NamePair.all.flatMap { [$0.first, $0.second] })
        XCTAssertEqual(Set(NamePair.wheel), paired)
        XCTAssertEqual(NamePair.wheel.count, paired.count)
        for _ in 0 ..< 100 where await MainActor.run(body: { NamesViewModel.shared.namesOfAllah.isEmpty }) { try? await Task.sleep(nanoseconds: 50_000_000) }
        for number in paired {
            XCTAssertFalse(NamePair.arabic(number).isEmpty, "\(number)")
            XCTAssertFalse(NamePair.said(number).isEmpty, "\(number)")
        }
    }

    // MARK: Prayer

    /// Bukhari 788: twenty-two takbeers in four rakahs. Two sujood and one ruku in each rakah.
    func testTheStepsOfAPrayer() {
        for (rakahs, takbeers) in [(2, 11), (3, 17), (4, 22)] {
            let steps = PrayerStep.prayer(rakahs)
            XCTAssertEqual(PrayerStep.takbeers(steps), takbeers)
            XCTAssertEqual(steps.filter { $0.posture == .sujood }.count, rakahs * 2)
            XCTAssertEqual(steps.filter { $0.posture == .bowing }.count, rakahs)
            XCTAssertEqual(steps.filter(\.tasleem).map(\.posture), [.finalTashahhud])
            XCTAssertEqual(steps.filter { $0.posture == .middleTashahhud }.count, rakahs > 2 ? 1 : 0)
        }
    }

    // MARK: Zakah

    /// Bukhari 1454 (camels, sheep) and Abu Dawud 1576 (cattle).
    func testWhatAHerdOwes() {
        for (count, due) in [(39, 0), (40, 1), (120, 1), (121, 2), (200, 2), (201, 3), (399, 3), (400, 4), (520, 5)] {
            XCTAssertEqual(HerdSteps.due(.sheep, count), [due], "\(count) sheep")
        }
        for (count, due) in [(29, [0, 0]), (30, [1, 0]), (39, [1, 0]), (40, [0, 1]), (60, [2, 0]), (70, [1, 1]), (80, [0, 2]), (90, [3, 0]), (100, [2, 1])] {
            XCTAssertEqual(HerdSteps.due(.cattle, count), due, "\(count) cattle")
        }
        let camels: [(Int, [Int])] = [
            (4, [0, 0, 0, 0, 0]), (5, [1, 0, 0, 0, 0]), (10, [2, 0, 0, 0, 0]), (24, [4, 0, 0, 0, 0]), (25, [0, 1, 0, 0, 0]), (35, [0, 1, 0, 0, 0]),
            (36, [0, 0, 1, 0, 0]), (46, [0, 0, 0, 1, 0]), (61, [0, 0, 0, 0, 1]), (76, [0, 0, 2, 0, 0]), (91, [0, 0, 0, 2, 0]), (120, [0, 0, 0, 2, 0]),
            (121, [0, 0, 3, 0, 0]), (130, [0, 0, 2, 1, 0]), (140, [0, 0, 1, 2, 0]), (150, [0, 0, 0, 3, 0]),
        ]
        for (count, due) in camels { XCTAssertEqual(HerdSteps.due(.camels, count), due, "\(count) camels") }
        XCTAssertEqual(HerdSteps.thresholds(.sheep), [40, 121, 201, 400, 500])
    }

    // MARK: Inheritance

    /// Every lit square of the six shares is what the calculator gives a family that fits its words.
    func testEveryFixedShareIsWhatTheCalculatorGives() throws {
        let heirs: [FaraidHeir] = [.husband, .wives, .father, .mother, .grandfather, .maternalGrandmother, .daughters, .granddaughters, .fullSisters, .paternalSisters, .maternalSiblings]
        /// One family for each claim, in the order the rows list them. An uncle takes any remainder, so nothing is returned.
        let families: [[[FaraidHeir: Int]]] = [
            [[.husband: 1, .fullUncles: 1], [.husband: 1, .sons: 1]],
            [[.wives: 1, .fullUncles: 1], [.wives: 1, .sons: 1]],
            [[.father: 1, .sons: 1]],
            [[.mother: 1, .fullUncles: 1], [.mother: 1, .fullBrothers: 2]],
            [[.grandfather: 1, .sons: 1]],
            [[.maternalGrandmother: 1, .sons: 1]],
            [[.daughters: 1, .fullUncles: 1], [.daughters: 2, .fullUncles: 1]],
            [[.granddaughters: 1, .fullUncles: 1], [.granddaughters: 2, .fullUncles: 1], [.daughters: 1, .granddaughters: 1, .fullUncles: 1]],
            [[.fullSisters: 1, .fullUncles: 1], [.fullSisters: 2, .fullUncles: 1]],
            [[.paternalSisters: 1, .fullUncles: 1], [.paternalSisters: 2, .fullUncles: 1], [.fullSisters: 1, .paternalSisters: 1, .fullUncles: 1]],
            [[.maternalSiblings: 1, .fullUncles: 1], [.maternalSiblings: 2, .fullUncles: 1]],
        ]
        XCTAssertEqual(FixedShares.rows.count, heirs.count)
        for (index, row) in FixedShares.rows.enumerated() {
            XCTAssertEqual(row.claims.count, families[index].count, row.name)
            for (claim, family) in zip(row.claims, families[index]) {
                let award = try XCTUnwrap(Faraid.distribute(counts: family).awards.first { $0.heir == heirs[index] }, "\(row.name): \(claim.when)")
                XCTAssertEqual(award.share, FixedShares.shares[claim.share], "\(row.name): \(claim.when)")
            }
        }
        let grounds = Dictionary(grouping: FixedShares.rows.flatMap(\.claims), by: \.ground).mapValues(\.count)
        XCTAssertEqual(grounds[.children], 5)
        XCTAssertEqual(grounds[.spouses], 6)
        XCTAssertEqual(grounds[.sisters], 4)
        XCTAssertEqual(grounds[.agreed], 6)
    }

    /// The three families of "Making Them Fit", and the numbers their words name.
    func testSharesThatMustFit() {
        func shares(_ counts: [FaraidHeir: Int]) -> [FaraidHeir: Fraction] {
            Dictionary(uniqueKeysWithValues: Faraid.distribute(counts: counts).awards.map { ($0.heir, $0.share) })
        }
        let sisters = shares([.husband: 1, .fullSisters: 2])
        XCTAssertEqual(sisters[.husband], Fraction(3, 7))
        XCTAssertEqual(sisters[.fullSisters], Fraction(4, 7))
        XCTAssertEqual(shares([.wives: 1, .daughters: 2, .father: 1, .mother: 1])[.wives], Fraction(1, 9))
        let returned = shares([.mother: 1, .daughters: 1])
        XCTAssertEqual(returned[.mother], Fraction(1, 4))
        XCTAssertEqual(returned[.daughters], Fraction(3, 4))
    }

    // MARK: The calendar

    func testHijriDates() {
        XCTAssertEqual(HijriDates.gregorian.component(.year, from: HijriDates.date(1448, 9, 1)), 2027)
        for month in 1 ... 12 { XCTAssertTrue((29 ... 30).contains(HijriDates.days(inMonth: month, of: 1448))) }
        XCTAssertEqual((1 ... 12).reduce(0) { $0 + HijriDates.days(inMonth: $1, of: 1448) }, 355, "the year wheel says 355 days")
        XCTAssertEqual(HijriDates.solarMonths.count, 12)
        // Thirty-three Ramadans bring it round the solar year and home again.
        let first = HijriDates.turn(HijriDates.date(1448, 9, 1)), back = HijriDates.turn(HijriDates.date(1481, 9, 1))
        XCTAssertLessThan(abs(first - back), 0.04)
        let from = HijriDates.date(1440, 1, 1), to = HijriDates.date(1445, 1, 1)
        XCTAssertEqual(HijriDates.ramadans(from: from, to: to).count, 5)
    }

    func testTheYearsSinceTheHijrah() {
        let years = YearsSinceHijrah.notes.map(\.year)
        XCTAssertEqual(years, years.sorted(), "in the order they came")
        XCTAssertEqual(Set(years).count, years.count, "one square holds one note")
        let words = Dictionary(uniqueKeysWithValues: YearsSinceHijrah.notes.map { ($0.year, $0.words) })
        XCTAssertNotNil(words[2], "Badr")
        XCTAssertNotNil(words[256], "al-Bukhari's death")
    }

    // MARK: Around you

    func testRadar() {
        let home = CLLocation(latitude: 40, longitude: -80)
        func place(_ latitude: Double, _ longitude: Double) -> RadarPlace {
            RadarPlace(id: ObjectIdentifier(self), name: "", kind: nil, at: CLLocationCoordinate2D(latitude: latitude, longitude: longitude), from: home)
        }
        XCTAssertEqual(place(40.01, -80).bearing, 0, accuracy: 0.01)
        XCTAssertEqual(place(40, -79.99).bearing, 90, accuracy: 0.01)
        XCTAssertEqual(place(39.99, -80).bearing, 180, accuracy: 0.01)
        XCTAssertEqual(place(40, -80.01).bearing, 270, accuracy: 0.01)
        let north = place(40.01, -80)
        XCTAssertEqual(north.meters, 1_110, accuracy: 5)
        XCTAssertEqual(north.steps, 1_480)
        XCTAssertEqual(north.minutes, 13)
    }

    /// "Muslims Hair Salon" once came up among the masaajid; a masjid is never hidden for a word like it.
    func testSalonsAreNotMasajid() {
        let exclusion = PlaceLocatorProfile.masjid.exclusion
        for name in ["Muslims Hair Salon", "Al-Noor Barbershop", "Madina Barber Shop", "Noor Beauty Salon"] { XCTAssertTrue(exclusion.excludes(name: name), name) }
        for name in ["Masjid as-Salam", "Masjid Salman al-Farisi", "Islamic Center of Barberton", "Barbary Coast Masjid"] { XCTAssertFalse(exclusion.excludes(name: name), name) }
    }

    // MARK: The wallpaper

    func testWallpaperWordsAreTheMushafsOwn() async throws {
        _ = try await quran()
        let plain: [Int: String] = [5: "بسم الله الرحمن الرحيم", 6: "فاذكروني اذكركم", 7: "الا بذكر الله تطمين القلوب", 8: "ان مع العسر يسرا",
                                    9: "رب زدني علما", 10: "حسبنا الله ونعم الوكيل", 11: "لا تقنطوا من رحمه الله", 12: "ومن يتوكل علي الله فهو حسبه"]
        for words in WallpaperDesign.Words.all {
            let arabic = try XCTUnwrap(words.arabic, words.meaning)
            let last = try XCTUnwrap(arabic.unicodeScalars.last)
            XCTAssertFalse((0x06D6 ... 0x06DC).contains(last.value), "\(words.id) carries its pause sign")
            guard let expected = plain[words.id] else { continue }
            let spelled = arabic.split(separator: " ").map { skeleton($0).replacingOccurrences(of: "ة", with: "ه").replacingOccurrences(of: "ئ", with: "ي") }.joined(separator: " ")
            XCTAssertEqual(spelled, expected, words.meaning)
        }
    }

    @MainActor func testWallpaperIsMadeAtTheSizeAsked() throws {
        for pattern in WallpaperDesign.Pattern.allCases {
            let image = try XCTUnwrap(WallpaperArt.picture(WallpaperDesign(pattern: pattern, words: 1), pixels: CGSize(width: 1_206, height: 2_622)))
            XCTAssertEqual(image.size.width * image.scale, 1_206)
            XCTAssertEqual(image.size.height * image.scale, 2_622)
        }
    }

    // MARK: Your own days

    func testAYearOfSquares() {
        let months = YearSquares.lastYear(["2026-12-16": 4, "2026-02-28": 2, "2025-12-31": 9], today: "2026-12-16")
        XCTAssertEqual(months.count, 12)
        XCTAssertEqual(months.last?.days.count, 16, "days still to come have no square")
        XCTAssertEqual(months.last?.days.last?.amount, 4)
        XCTAssertEqual(months.flatMap(\.days).reduce(0) { $0 + $1.amount }, 6, "last December is past the year")
    }

    // MARK: Faith & Knowledge

    /// Every article of the seven resources opens with a scene that is drawn, and names only pages that exist.
    @MainActor
    func testEveryArticleSceneIsDrawnForARealPage() {
        for (id, placed) in ArticleScenes.opening {
            XCTAssertTrue(IslamArticles.has(id), "\(id) is no article")
            XCTAssertNotNil(ArticleScenes.all[placed.scene], "\(id) opens with \(placed.scene), which is not drawn")
            XCTAssertFalse(placed.caption.isEmpty, id)
        }
        for group in SunnahView.Entry.Group.allCases {
            let placed = ArticleScenes.sunnahs[group.rawValue]
            XCTAssertNotNil(placed, "\(group.rawValue) has no scene")
            if let placed { XCTAssertNotNil(ArticleScenes.all[placed.scene], placed.scene) }
        }
    }

    /// Every sunnah opens on the painting that suits its own subject, and no painting opens page after page.
    @MainActor
    func testEverySunnahHasItsOwnScene() {
        XCTAssertEqual(Set(ArticleScenes.sunnahPages.keys), Set(SunnahView.entries.map(\.id)))
        for (id, placed) in ArticleScenes.sunnahPages {
            XCTAssertNotNil(ArticleScenes.all[placed.scene], "\(id) opens with \(placed.scene), which is not drawn")
            XCTAssertFalse(placed.caption.isEmpty, id)
        }
        for (scene, pages) in Dictionary(grouping: ArticleScenes.sunnahPages, by: \.value.scene) {
            XCTAssertLessThanOrEqual(pages.count, 10, "\(scene) opens \(pages.map(\.key).sorted())")
        }
    }

    /// A figure an article names is one that is written, and every figure is shown in an article. Read from the
    /// articles' own source: a view-based page has no list of its blocks to ask.
    func testEveryFigureAnArticleNamesIsWritten() throws {
        let islam = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("iPhone/Islam")
        let named = try NSRegularExpression(pattern: #"(?:\.figure|ArticleFigureCard)\("(\w+)"\)"#)
        var shown = Set<String>()
        let files = FileManager.default.enumerator(at: islam, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? []
        for file in files where file.pathExtension == "swift" && !file.path.contains("/Figures/") {
            let text = try String(contentsOf: file, encoding: .utf8)
            for match in named.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                let key = String(text[Range(match.range(at: 1), in: text)!])
                shown.insert(key)
                XCTAssertNotNil(ArticleFigures.all[key], "\(file.lastPathComponent) shows \(key), which is not written")
            }
        }
        try XCTSkipIf(files.isEmpty, "the source is not beside the tests here")
        XCTAssertGreaterThan(shown.count, 120)
        XCTAssertEqual(Set(ArticleFigures.all.keys).subtracting(shown), [], "written but shown in no article")
    }

    /// A 3D model and a tool are named by a key too, and a card or a door whose key names nothing draws nothing.
    func testEveryModelAndToolAnArticleNamesExists() throws {
        let islam = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("iPhone/Islam")
        let models = try NSRegularExpression(pattern: #"(?:\.holySite|HolySiteCard)\("(\w+)"\)"#)
        let tools = try NSRegularExpression(pattern: #"\.resource\("(\w+)"\)"#)
        var shown = Set<HolySite>()
        var opened = Set<String>()
        let files = FileManager.default.enumerator(at: islam, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? []
        try XCTSkipIf(files.isEmpty, "the source is not beside the tests here")
        for file in files where file.pathExtension == "swift" {
            let text = try String(contentsOf: file, encoding: .utf8), whole = NSRange(text.startIndex..., in: text)
            for match in models.matches(in: text, range: whole) {
                let key = String(text[Range(match.range(at: 1), in: text)!])
                shown.insert(try XCTUnwrap(HolySite(rawValue: key), "\(file.lastPathComponent) shows \(key), which is no model"))
            }
            for match in tools.matches(in: text, range: whole) {
                let key = String(text[Range(match.range(at: 1), in: text)!])
                XCTAssertNotNil(IslamView.articleResource(key), "\(file.lastPathComponent) opens \(key), which is no resource")
                opened.insert(key)
            }
        }
        XCTAssertEqual(shown, Set(HolySite.allCases))
        XCTAssertTrue(opened.isSuperset(of: ["zakahCalculator", "rakahCounter"]))
    }

    /// The distances written between the three masjids are the ones between the places the map marks.
    func testTheThreeMasjidsStandAsFarApartAsTheMapSays() throws {
        guard case .map(let map)? = ArticleFigures.all["holyThree"]?.kind else { return XCTFail("no map") }
        XCTAssertEqual(map.routes.count, 3)
        for route in map.routes {
            let ends = route.points, meters = FlightGeometry.distance(from: FlightCoordinate(latitude: ends[0], longitude: ends[1]), to: FlightCoordinate(latitude: ends[2], longitude: ends[3]))
            for end in [0, 2] { XCTAssertTrue(map.places.contains { $0.latitude == ends[end] && $0.longitude == ends[end + 1] }, route.name) }
            let said = route.apart.replacingOccurrences(of: ",", with: "").split { !$0.isNumber }.compactMap { Double($0) }
            XCTAssertEqual(said[0], meters / 1000, accuracy: 1.5, route.name)
            XCTAssertEqual(said[1], meters / 1609.344, accuracy: 1.5, route.name)
        }
    }

    /// What the figures draw stands inside its own scale, and no two of its parts share a name.
    func testFiguresStandInsideTheirScales() {
        for (key, figure) in ArticleFigures.all {
            switch figure.kind {
            case .map(let map):
                for place in map.places {
                    XCTAssertTrue((map.south ... map.north).contains(place.latitude) && (map.west ... map.east).contains(place.longitude), "\(key): \(place.name) is off its map")
                }
                for route in map.routes { XCTAssertTrue(route.points.count >= 4 && route.points.count % 2 == 0, key) }
                XCTAssertEqual(Set(map.places.map(\.id)).count, map.places.count, key)
            case .lives(let lives):
                for row in lives.rows { XCTAssertTrue(row.from >= lives.from && row.to <= lives.to && row.from <= row.to, "\(key): \(row.name) runs off its scale") }
                XCTAssertEqual(Set(lives.rows.map(\.id)).count, lives.rows.count, key)
            case .ring(let ring):
                for part in ring.parts { XCTAssertTrue(part.to > part.from && part.to - part.from <= 1, "\(key): \(part.name)") }
            case .kin(let kin):
                let ids = Set(kin.people.map(\.id))
                XCTAssertEqual(ids.count, kin.people.count, key)
                for person in kin.people {
                    XCTAssertTrue((0 ... 1).contains(person.x), "\(key): \(person.name)")
                    XCTAssertTrue(ids.isSuperset(of: person.parents), "\(key): \(person.name) hangs from nobody")
                }
            case .bars(let bars): XCTAssertFalse(bars.bars.isEmpty, key); XCTAssertTrue(bars.bars.allSatisfy { $0.value >= 0 }, key)
            case .steps(let steps): XCTAssertFalse(steps.steps.isEmpty, key)
            case .dots(let dots): XCTAssertFalse(dots.groups.isEmpty, key)
            case .special: break
            case .dominoes(let dominoes):
                XCTAssertTrue((0 ... 7).contains(dominoes.fallen) && Set(1 ... 7).isSuperset(of: Set(dominoes.here).union(dominoes.stops.keys)), key)
            case .grid(let grid): XCTAssertTrue(grid.rows.allSatisfy { $0.holds.count == grid.columns.count }, key)
            case .dial(let dial): XCTAssertTrue(dial.band.contains(dial.value) && (dial.from ... dial.to).contains(dial.band.lowerBound) && (dial.from ... dial.to).contains(dial.band.upperBound), key)
            case .reach(let reach): XCTAssertGreaterThan(reach.rings.count, 1, key)
            case .nature(let nature): XCTAssertFalse(nature.words.isEmpty, key)
            case .ask(let ask): XCTAssertTrue((1 ... 5).contains(ask.questions.count) && !ask.end.isEmpty && ask.questions.allSatisfy { $0.out != $0.on }, key)
            case .cycle(let cycle):
                XCTAssertTrue((3 ... 6).contains(cycle.stages.count) && Set(cycle.stages.map(\.name)).count == cycle.stages.count, key)
                for stage in cycle.stages { XCTAssertNotNil(UIImage(systemName: stage.symbol), "\(key): \(stage.symbol)") }
            case .stack(let stack): XCTAssertTrue((3 ... 7).contains(stack.levels.count) && stack.levels.allSatisfy { $0.says.count <= 9 }, key)
            case .overlap(let overlap): XCTAssertFalse(overlap.both.isEmpty || overlap.left.holds.isEmpty || overlap.right.holds.isEmpty, key)
            case .between(let between): XCTAssertFalse(between.rows.isEmpty, key)
            case .years(let years): XCTAssertTrue(zip(years.moments, years.moments.dropFirst()).allSatisfy { $0.year <= $1.year } && years.moments.count >= 3, "\(key) is out of order")
            case .share(let share): XCTAssertTrue(share.parts.count >= 2 && share.parts.allSatisfy { $0.value > 0 }, key)
            case .bands(let bands):
                for band in bands.columns.flatMap(\.bands) { XCTAssertTrue(band.from < band.to && band.from >= 0 && band.to <= Double(bands.levels.count - 1), "\(key) runs off its levels") }
            case .plans(let plans):
                XCTAssertTrue(plans.plans.count % 2 == 0, "\(key): two plans to a row")
                XCTAssertTrue(plans.plans.flatMap(\.spots).allSatisfy { (0.05 ... 0.95).contains($0.x) && (0.1 ... 0.95).contains($0.y) }, key)
            case .sides(let sides): XCTAssertFalse(sides.rows.isEmpty, key)
            case .links(let links): XCTAssertTrue(links.rows.allSatisfy { $0.links.count == links.heads.count && $0.links.allSatisfy("ox?2".contains) }, key)
            case .split(let split): XCTAssertTrue((2 ... 4).contains(split.branches.count), key)
            case .pairs(let pairs): XCTAssertTrue(pairs.rows.count >= 2 && pairs.rows.allSatisfy { !$0.left.isEmpty && !$0.right.isEmpty }, key)
            case .mentions(let mentions): XCTAssertFalse(mentions.counts.isEmpty, key)
            case .drawing(let drawing): XCTAssertFalse(drawing.words.isEmpty, key)
            }
        }
    }

    /// The columns of a word stand on real surahs, and never on more ayahs than one has.
    func testWordsAreCountedInsideTheirSurahs() async throws {
        let quran = try await quran()
        let ayahs = Dictionary(uniqueKeysWithValues: quran.map { ($0.id, $0.numberOfAyahs) })
        XCTAssertEqual(QuranMentions.surahNames.count, 114)
        for (key, word) in QuranMentions.words {
            for (surah, count) in word.counts { XCTAssertTrue(count > 0 && count <= ayahs[surah] ?? 0, "\(key): \(count) in surah \(surah)") }
        }
        func total(_ key: String) -> Int? { QuranMentions.words[key]?.counts.values.reduce(0, +) }
        // Said once each in these ayahs, so the ayahs are the count every concordance gives.
        XCTAssertEqual(total("zakah"), 32); XCTAssertEqual(total("hell"), 77); XCTAssertEqual(total("lastday"), 70); XCTAssertEqual(total("injil"), 12)
        XCTAssertEqual(FigureMentions("musa").counts.count, ProphetFacts.named("musa")?.surahs.count)
    }

    /// Abu, 2026-12-22: "add more diagrams in all articles". Every article of the catalog draws something, the
    /// long ones at least twice.
    @MainActor func testEveryArticleHasItsDiagrams() {
        var drawn: [String: Int] = [:]
        for pages in FigureHomes.pages.values { for page in pages { drawn[page, default: 0] += 1 } }
        // A prophet's short page draws his row of the 114 surahs by his name (`ProphetMentionsSection`).
        for prophet in ProphetFacts.all where !prophet.pillars.isEmpty {
            XCTAssertNotNil(ArticleFigures.all["named" + prophet.key.prefix(1).uppercased() + prophet.key.dropFirst()], prophet.key)
            drawn[prophet.pillars, default: 0] += 1
        }
        // The Textual Comparison draws its own charts, and Tajweed Foundations theirs (`TajweedArt`).
        let bare = IslamArticles.all.filter { !$0.id.hasPrefix("Tajweed") && !$0.id.hasPrefix("QiraahMaster") && !$0.id.hasPrefix("RiwayahNarrator") && $0.id != "QiraatTextAnalysisView" && (drawn[$0.id] ?? 0) < 2 }
        XCTAssertEqual(bare.map(\.id).sorted(), [], "fewer than two figures")
        let signs = PropheciesView.entries.map { "Prophecy-" + $0.id } + ProphetMiraclesView.entries.map { "ProphetMiracle-" + $0.id }
        // Its cards already say all that can be said of it in words.
        XCTAssertEqual(signs.filter { drawn[$0] == nil }, ["Prophecy-jews-and-stones"])
        XCTAssertEqual((MiraclesStore.shared.library()?.articles ?? []).map { "Miracle-" + $0.slug }.filter { drawn[$0] == nil }, [])
    }

    /// The bars of how often each prophet is named are the Quran's own counts.
    func testNamedBarsMatchTheProphets() throws {
        guard case .bars(let bars)? = ArticleFigures.all["namedBars"]?.kind else { return XCTFail("namedBars is not bars") }
        for bar in bars.bars {
            let name = bar.name.replacingOccurrences(of: " \u{FDFA}", with: "")
            guard let prophet = ProphetFacts.all.first(where: { $0.name.filter(\.isLetter) == name.filter(\.isLetter) }) else { XCTFail("\(bar.name) is no prophet of the list"); continue }
            XCTAssertEqual(Int(bar.value), prophet.times, bar.name)
        }
    }

    /// Every one of the seven resources has its door, and every page of pictures in Islam Stats a section.
    func testFaithPicturesDoors() {
        XCTAssertEqual(FaithPictures.faith.count, 7)
        XCTAssertEqual(FaithPictures.proofs.count, 6)
        for home in IslamArticleHome.allCases { XCTAssertNotNil(FaithPictures(home: home), home.rawValue) }
        XCTAssertEqual(SunnahClock.counts.values.reduce(0, +), SunnahView.entries.count, "every sunnah has its dot")
        XCTAssertEqual(SunnahClock.counts.count, SunnahView.Entry.Group.allCases.count)
    }

    /// Every part the seven pages name as a door is drawn in its figure, where a finger can reach it, and
    /// opens an article that exists.
    @MainActor
    func testEveryDoorOfTheFaithPagesOpens() throws {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("iPhone/Islam/Figures")
        guard let faith = try? String(contentsOf: folder.appendingPathComponent("FaithPicturesPages.swift"), encoding: .utf8),
              let proofs = try? String(contentsOf: folder.appendingPathComponent("ProofPicturesPages.swift"), encoding: .utf8) else { throw XCTSkip("the source is not beside the tests here") }
        let text = faith + proofs
        let figures = try NSRegularExpression(pattern: #"FaithFigure\("(\w+)", opens: \[(.*?)\]\)"#), pairs = try NSRegularExpression(pattern: #""([^"]+)": "([^"]+)""#)
        func part(_ range: NSRange, _ text: String) -> String { String(text[Range(range, in: text)!]) }
        var doors = 0
        for match in figures.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            let key = part(match.range(at: 1), text), list = part(match.range(at: 2), text)
            var drawn: Set<String> = []
            switch ArticleFigures.all[key]?.kind {
            case .map(let map)?: drawn = Set(map.places.filter { !$0.note.isEmpty }.map(\.name) + map.regions.filter { !$0.note.isEmpty }.map(\.name))
            case .lives(let lives)?: drawn = Set(lives.rows.map(\.name))
            case .ring(let ring)?: drawn = Set(ring.parts.map(\.name))
            case .kin(let kin)?: drawn = Set(kin.people.map(\.id))
            case .bars(let bars)?: drawn = Set(bars.bars.map(\.name))
            case .steps(let steps)?: drawn = Set(steps.steps.map(\.name))
            case .grid(let grid)?: drawn = Set(grid.columns)
            default: XCTFail("\(key) has no parts a finger opens")
            }
            for pair in pairs.matches(in: list, range: NSRange(list.startIndex..., in: list)) {
                var name = part(pair.range(at: 1), list)
                for (written, letter) in [(#"\u{FDFA}"#, "\u{FDFA}"), (#"\u{2018}"#, "\u{2018}"), (#"\u{2019}"#, "\u{2019}"), (#"\u{00FC}"#, "\u{00FC}")] { name = name.replacingOccurrences(of: written, with: letter) }
                XCTAssertTrue(drawn.contains(name), "\(key): no \(name) to tap")
                XCTAssertTrue(PicturePage.exists(part(pair.range(at: 2), list)), "\(key): \(name) opens nothing")
                doors += 1
            }
        }
        XCTAssertGreaterThan(doors, 120)
        // The pages a figure is read in, named under it.
        let reads = try NSRegularExpression(pattern: #"\("([\w-]+)", "[^"]+"\)"#), lists = try NSRegularExpression(pattern: #"reads: \[(.*?)\]\)"#)
        var named = 0
        for list in lists.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            let row = part(list.range(at: 1), text)
            for read in reads.matches(in: row, range: NSRange(row.startIndex..., in: row)) {
                XCTAssertTrue(PicturePage.exists(part(read.range(at: 1), row)), "\(part(read.range(at: 1), row)) opens nothing")
                named += 1
            }
        }
        XCTAssertGreaterThan(named, 45)
    }

    /// The charts of the Proofs & Dawah pages that name their pages in code.
    @MainActor func testProofChartsOpenRealPages() {
        for item in ProphecyLag.items { XCTAssertNotNil(PicturePage.prophecy("Prophecy-" + item.id), item.id) }
        XCTAssertEqual(Set(ProphecyLag.items.map(\.id)).count, ProphecyLag.items.count)
        for slug in SkyToSea.slugs { XCTAssertNotNil(PicturePage.miracle("Miracle-" + slug), slug) }
        XCTAssertEqual(Set(SkyToSea.slugs).count, SkyToSea.slugs.count)
        XCTAssertEqual(DominoRun.claims.count, FigureDominoes.names.count)
        for claim in DominoRun.claims { XCTAssertTrue(IslamArticles.has(claim.page), claim.page) }
        XCTAssertEqual(Set(PropheciesPicturesView.places.places.map(\.name)), Set(PropheciesPicturesView.placePages.keys))
        for page in PropheciesPicturesView.placePages.values { XCTAssertNotNil(PicturePage.prophecy(page), page) }
        for slug in MiracleArticle.figures.keys { XCTAssertNotNil(PicturePage.miracle("Miracle-" + slug), slug) }
    }

    /// Every page of the signs libraries opens with a scene that is drawn, and no scene is kept for a page that is gone.
    @MainActor func testEverySignOpensWithAScene() throws {
        for entry in PropheciesView.entries { try assertScene("Prophecy-" + entry.id) }
        for entry in ProphetMiraclesView.entries { try assertScene("ProphetMiracle-" + entry.id) }
        let miracles = try XCTUnwrap(MiraclesStore.shared.library()).articles
        for article in miracles { try assertScene("Miracle-" + article.slug) }
        XCTAssertEqual(Set(ArticleScenes.prophecies.keys).subtracting(PropheciesView.entries.map(\.id)), [])
        XCTAssertEqual(Set(ArticleScenes.prophetMiracles.keys).subtracting(ProphetMiraclesView.entries.map(\.id)), [])
        XCTAssertEqual(Set(ArticleScenes.quranMiracles.keys).subtracting(miracles.map(\.slug)), [])
        for home in [IslamArticleHome.proving, .domino, .religions] {
            for entry in IslamArticleCatalog.groups(for: home).flatMap(\.entries) { try assertScene(entry.id) }
        }
    }

    private func assertScene(_ article: String) throws {
        let placed = try XCTUnwrap(ArticleScenes.placed(for: article), "\(article) opens with no picture")
        XCTAssertNotNil(ArticleScenes.all[placed.scene], "\(article): \(placed.scene) is not drawn")
        XCTAssertFalse(placed.caption.isEmpty, article)
    }

    /// A timeline's years on a ruler only when its stops say them, in order, in one era.
    func testYearRuler() {
        func ruler(_ whens: [String]) -> ArticleYearRuler? { ArticleYearRuler(moments: whens.map { ArticleMoment($0, "x") }, accent: .green) }
        XCTAssertEqual(ruler(["2 AH", "12 AH (633 CE) \u{B7} Abu Bakr", "c. 25 AH"])?.years, [2, 12, 25])
        XCTAssertNil(ruler(["Then", "First", "7 AH"]))
        XCTAssertNil(ruler(["7 AH", "5 AH", "9 AH"]), "out of order")
        XCTAssertNil(ruler(["7 AH", "7 AH", "7 AH"]), "no length")
        XCTAssertNil(ruler(["Around the 10th century BCE", "586 BCE and 70 CE", "Around 637 CE", "72 AH (691 CE)"]), "it begins before its first CE year")
        XCTAssertEqual(ArticleCountDots.columns(2, rows: [["Fajr", "2"], ["Dhuhr", "4"], ["Asr", "4"]]), [1])
        XCTAssertEqual(ArticleCountDots.columns(2, rows: [["A", "3319"], ["B", "3477"], ["C", "3124"]]), [])
    }

    // MARK: The Atlas

    /// Every place of the articles' maps is on it once, is somewhere on the map, and opens pages that exist.
    @MainActor func testTheAtlas() {
        let places = AtlasPlace.all
        XCTAssertGreaterThan(places.count, 80)
        XCTAssertEqual(Set(places.prefix(2).map(\.name)), ["Makkah", "Madinah"])
        XCTAssertEqual(Set(places.map(\.id)).count, places.count, "one name, one place")
        for place in places {
            XCTAssertTrue(AtlasWindow.world.holds(place), "\(place.name) is off the map")
            XCTAssertFalse(place.pages.isEmpty, "\(place.name) is on no page")
            for page in place.pages {
                XCTAssertTrue(PicturePage.exists(page), "\(place.name): \(page)")
                XCTAssertNotEqual(PicturePage.title(page), page, "\(page) has no title")
            }
        }
        let drawn = ArticleFigures.all.values.reduce(0) { sum, figure in
            if case .map(let map) = figure.kind, !map.isLocal { return sum + map.places.filter { !$0.atlas.isEmpty }.count }
            return sum
        }
        XCTAssertEqual(places.reduce(0) { $0 + $1.maps }, drawn, "every dot of every map is counted")
        // Rerun Scripts/build_islam_corpus.py after moving a figure.
        XCTAssertEqual(Set(FigureHomes.pages.keys).subtracting(ArticleFigures.all.keys), [])
        XCTAssertEqual(Set(ArticleFigures.all.keys).subtracting(FigureHomes.pages.keys), [])
    }

    // MARK: Tajweed's own pages

    /// The marks behind the pages' charts, against a count of the text made another way.
    func testTajweedMarkCounts() async throws {
        let quran = try await quran()
        let marks = TajweedMarkBook.make(quran), text = quran.flatMap(\.ayahs).map(\.textHafs)
        func count(_ value: UInt32) -> Int { text.reduce(0) { $0 + $1.unicodeScalars.lazy.filter { $0.value == value }.count } }
        XCTAssertEqual(marks.sukoon, count(0x06E1))
        XCTAssertEqual(marks.circle, count(0x0652))
        XCTAssertEqual(marks.stopOnly, count(0x06E0))
        XCTAssertEqual(marks.stacked, [count(0x064B), count(0x064C), count(0x064D)])
        XCTAssertEqual(marks.staggered, [count(0x0657), count(0x065E), count(0x0656)])
        // One word has two of them, and is started once (ٱلِٱسۡمُ, 49:11).
        XCTAssertEqual(marks.starts.reduce(0, +), count(0x0671) - 1, "every connecting hamza starts with something")
        XCTAssertEqual(marks.starts[2], 322)
        for letter in TajweedMarkBook.bouncing {
            // By scalar: a letter that carries another mark beside its sukoon is another Character.
            let value = letter.unicodeScalars.first!.value
            let bounced = text.reduce(0) { sum, ayah in
                let scalars = Array(ayah.unicodeScalars.map(\.value))
                return sum + zip(scalars, scalars.dropFirst()).filter { $0 == value && $1 == 0x06E1 }.count
            }
            XCTAssertEqual(marks.inside[letter], bounced, String(letter))
        }
        // al-Ikhlas ends on a dal four times, al-Falaq on a qaf, a baa and a dal.
        XCTAssertEqual(TajweedMarkBook.make(quran.filter { $0.id == 112 }).ending, ["د": 4])
        XCTAssertEqual(TajweedMarkBook.make(quran.filter { $0.id == 113 }).ending.values.reduce(0, +), 5)
        XCTAssertEqual(marks.ending["ق"], 40, "the qaf of 42:2 is said by its name, which ends in a faa")
    }

    /// How a word that opens on Hamzatul-WaSl is started: the cases its page teaches, and its exceptions.
    func testWhatAConnectingHamzaStartsWith() {
        func starts(_ word: String) -> [Int] {
            TajweedMarkBook.make(texts: [word]).starts
        }
        for word in ["ٱلۡكِتَٰبُ", "ٱلرَّحۡمَٰنِ", "ٱللَّهُ", "وَٱلَّذِينَ", "ٱلِٱسۡمُ", "ٱلۡعَنَتَ"] { XCTAssertEqual(starts(word), [1, 0, 0], word) }
        for word in ["ٱهۡدِنَا", "ٱسۡمُهُۥ", "ٱبۡنُ", "ٱمۡرُؤٌاْ", "ٱمۡشُواْ", "ٱقۡضُوٓاْ", "ٱبۡنُواْ", "ٱئۡتُونِي", "ٱتَّقُواْ", "ٱلۡتَقَى", "وَٱلۡعَنۡهُمۡ", "وَٱلۡغَوۡاْ", "فَٱهۡدُوهُمۡ"] { XCTAssertEqual(starts(word), [0, 1, 0], word) }
        for word in ["ٱذۡكُرُواْ", "ٱتۡلُ", "ٱسۡتُضۡعِفُواْ", "ٱضۡطُرَّ", "وَٱعۡبُدُواْ"] { XCTAssertEqual(starts(word), [0, 0, 1], word) }
    }

    // MARK: Painted wallpapers

    func testEveryWallpaperSceneIsDrawn() {
        for scene in WallpaperDesign.scenes { XCTAssertNotNil(ArticleScenes.all[scene], scene) }
        XCTAssertEqual(Set(WallpaperDesign.scenes).count, WallpaperDesign.scenes.count)
    }

    // MARK: Fitting words

    /// A tile's name is set at the size its longest word fits whole; a short name keeps its own size.
    func testALongWordShrinksInsteadOfBreaking() {
        let width: CGFloat = 56
        XCTAssertEqual(WordFit.size("Son", from: 11, weight: .medium, width: width), 11)
        for name in ["Verstorben", "Echtgenotes", "Vollbürtige Schwestern", "மாணவர்கள்", "Vefat eden"] {
            let size = WordFit.size(name, from: 11, weight: .medium, width: width)
            let longest = name.split(separator: " ").map { DataTextWidth.widest([String($0)], size: size, weight: .medium) }.max() ?? 0
            XCTAssertLessThanOrEqual(longest, width + 1, name)
            XCTAssertGreaterThan(size, 7.5, name)
        }
        // A soft hyphen is a place the word may break, so each half is measured alone.
        XCTAssertGreaterThan(WordFit.size("Halb\u{AD}schwestern", from: 11, weight: .medium, width: width),
                             WordFit.size("Halbschwestern", from: 11, weight: .medium, width: width))
    }

    /// The models' pictures are finished ones in the app (`SitePicture`), so that no page builds a model to show
    /// one. A model that has changed since needs its picture drawn again.
    func testTheModelsPicturesAreTheModels() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("SitePictures", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for site in HolySite.allCases {
            let shipped = try XCTUnwrap(UIImage(named: SitePicture.name(site)), "\(site) has no picture")
            XCTAssertNotNil(UIImage(named: SitePicture.name(site) + " Tile"), "\(site) has no small picture")
            let drawn = try XCTUnwrap(SitePicture.make(site))
            try drawn.pngData()?.write(to: folder.appendingPathComponent("\(site.rawValue).png"))
            let (a, b) = (try Self.shades(shipped), try Self.shades(drawn))
            let apart = zip(a, b).map { abs(Double($0) - Double($1)) }.reduce(0, +) / Double(a.count)
            XCTAssertLessThan(apart, 4, "\(site)'s picture is not its model any more: python3 Scripts/site_pictures.py \(folder.path)")
        }
    }

    /// A picture as 80 by 50 greys, small enough that the grain of a compressed file does not count.
    private static func shades(_ image: UIImage) throws -> [UInt8] {
        let picture = try XCTUnwrap(image.cgImage)
        var greys = [UInt8](repeating: 0, count: 80 * 50)
        try greys.withUnsafeMutableBytes { bytes in
            let context = try XCTUnwrap(CGContext(data: bytes.baseAddress, width: 80, height: 50, bitsPerComponent: 8, bytesPerRow: 80,
                                                  space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
            context.interpolationQuality = .high
            context.draw(picture, in: CGRect(x: 0, y: 0, width: 80, height: 50))
        }
        return greys
    }
}
