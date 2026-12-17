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
}
