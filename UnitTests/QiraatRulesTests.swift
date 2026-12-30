#if os(iOS)
import XCTest
@testable import iPhone

/// The rules of a reading in an ayah (2026-12-29), each on a word whose readings are well known.
final class QiraatRulesTests: XCTestCase {
    private typealias R = Settings.Riwayah
    private static var tags: [String] { QiraatRoster.voices.map(\.tag) }

    @MainActor
    private func entries(_ surah: Int, _ ayah: Int, tags: [String] = QiraatRulesTests.tags) async throws -> [QiraatRuleEntry] {
        let loaded = await QuranData.shared.qiraatTexts()
        try XCTSkipUnless(loaded, "the riwayah texts did not load")
        let place = await QiraatPlaceBuilder.build(surah: surah, hafsAyah: ayah, tags: tags.filter { !$0.isEmpty },
                                                   everyDifference: true, quranData: .shared)
        return QiraatRuleEntry.entries(place.rules, tags: tags)
    }

    /// Who does `kind` on the word that `holds` these letters, by how he does it.
    private func who(_ entries: [QiraatRuleEntry], _ kind: QiraatRuleKind, _ holds: String) -> [QiraatRuleWay: Set<String>] {
        func bare(_ text: String) -> String {
            // Any alif is an alif, whichever hamzah or sign a print sets on it.
            String(String.UnicodeScalarView(text.unicodeScalars.map { [0x0622, 0x0623, 0x0625, 0x0671].contains($0.value) ? "ا" : $0 }
                .filter { (0x0621...0x064A).contains($0.value) && $0.value != 0x0640 || $0.value == 0x20 }))
        }
        var found: [QiraatRuleWay: Set<String>] = [:]
        for group in entries.first(where: { $0.kind == kind })?.groups ?? [] where group.words.contains(where: { bare($0.text).contains(holds) }) {
            for row in group.rows { found[row.way, default: []].formUnion(row.tags) }
        }
        return found
    }

    private func imam(_ tag: String) -> Set<String> {
        let voice = QiraatRoster.voice(tag)!
        return Set(QiraatRoster.voices.filter { $0.imam == voice.imam }.map(\.tag))
    }

    @MainActor
    func testTheHamzah() async throws {
        let eased = imam(R.ibnWardan).union([R.warsh, R.susi])
        let at1 = try await entries(2, 3)
        XCTAssertEqual(who(at1, .hamzah, "يومنون"), [.turned: eased])
        // Naql: Warsh alone, and Khalaf's held breath at the same word.
        let opening = try await entries(23, 1)
        XCTAssertEqual(who(opening, .moved, "قد"), [.plain: [R.warsh]])
        XCTAssertEqual(who(opening, .sakt, "قد"), [.plain: [R.khalaf]])
        // Everyone's word, and Ibn Kathir's reading of it.
        let at2 = try await entries(2, 185)
        XCTAssertEqual(who(at2, .moved, "قران"), [.plain: imam(R.buzzi)])
        let at3 = try await entries(98, 6)
        XCTAssertEqual(at3.first { $0.kind == .added }.map { Set($0.groups.flatMap(\.rows).flatMap(\.tags)) },
                       [R.warsh, R.qaloon, R.ibnDhakwan])
        // A word of its own is no hamzah eased: إِحۡسَٰنًا and حُسۡنًا, أَعۡلَمُ and ٱعۡلَمۡ, فَأَسۡرِ and فَٱسۡرِ.
        for (surah, ayah, holds) in [(46, 15, "حسنا"), (2, 259, "اعلم"), (11, 81, "فاسر"), (42, 37, "كبير"), (19, 19, "هب")] {
            let found = try await entries(surah, ayah)
            for kind in [QiraatRuleKind.hamzah, .moved, .added] { XCTAssertEqual(who(found, kind, holds), [:], "\(surah):\(ayah) \(kind)") }
        }
        // Naql onto the end of the ayah before, whatever vowel he gives the seen.
        let at4 = try await entries(90, 5)
        XCTAssertEqual(who(at4, .moved, "ايحسب"), [.plain: [R.warsh]])
        // Hafs begins an ayah there and Warsh does not; and a word before it that is itself read two ways.
        for (surah, ayah, holds) in [(18, 24, "الا"), (29, 2, "احسب"), (44, 51, "امين"), (106, 2, "ايل")] {
            let found = try await entries(surah, ayah)
            XCTAssertEqual(who(found, .moved, holds), [.plain: [R.warsh]], "\(surah):\(ayah)")
        }
        // After a tanween, whose noon is not written, though the word has another ending or vowel of its own.
        for (surah, ayah, holds) in [(34, 5, "اليم"), (45, 11, "اليم"), (43, 5, "ان"), (3, 80, "ايامركم"), (7, 164, "الى")] {
            let found = try await entries(surah, ayah)
            XCTAssertEqual(who(found, .moved, holds), [.plain: [R.warsh]], "\(surah):\(ayah)")
        }
        // The zay doubled for the hamzah, and the second of two softened where another reader drops the first.
        for (surah, ayah) in [(2, 260), (15, 44), (43, 15)] {
            let found = try await entries(surah, ayah)
            XCTAssertEqual(who(found, .hamzah, "جز"), [.turned: imam(R.ibnWardan)], "\(surah):\(ayah)")
        }
        for (surah, ayah) in [(15, 61), (54, 41)] {
            let found = try await entries(surah, ayah)
            let met = who(found, .hamzah, "جا")
            XCTAssertTrue(met[.softened]?.contains(R.warsh) ?? false); XCTAssertTrue(met[.turned]?.contains(R.qaloon) ?? false)
        }
        // The raa of رَءَا leans alone before a joined word, and the hamzah of وَنَـَٔا alone.
        let leaners = imam(R.khalaf).union([R.shubah]).union(imam(R.ishaq))
        for (surah, ayah) in [(6, 77), (6, 78), (18, 53)] {
            let found = who(try await entries(surah, ayah), .lean, "رء")
            XCTAssertEqual(found[.full], leaners, "\(surah):\(ayah)")
        }
        let turnedAway = try await entries(17, 83)
        XCTAssertTrue(who(turnedAway, .lean, "نا")[.full]?.contains(R.shubah) ?? false)
        // What a print signs is eased, whatever English the readings table gives the word.
        let everySoftener = imam(R.ibnWardan).union([R.qaloon, R.duri, R.susi])
        for (surah, ayah) in [(3, 66), (4, 109), (47, 38)] {
            let found = who(try await entries(surah, ayah), .hamzah, "نتم")
            XCTAssertEqual(found[.softened], everySoftener, "\(surah):\(ayah)"); XCTAssertEqual(found[.turned], [R.warsh], "\(surah):\(ayah)")
        }
        for (surah, ayah, holds) in [(3, 146, "ن"), (12, 105, "ن"), (36, 19, "ن")] {
            let found = who(try await entries(surah, ayah), .hamzah, holds)
            XCTAssertTrue(found[.softened]?.isSuperset(of: imam(R.ibnWardan)) ?? false, "\(surah):\(ayah)")
        }
        let witness = try await entries(6, 19), secure = try await entries(67, 16)
        XCTAssertTrue(who(witness, .hamzah, "نكم")[.softened]?.isSuperset(of: imam(R.buzzi)) ?? false)
        XCTAssertTrue(who(secure, .hamzah, "منتم").values.contains { $0.contains(R.qunbul) })
        for (surah, ayah, holds) in [(3, 80, "يامركم"), (10, 81, "جيتم")] {
            let turned = who(try await entries(surah, ayah), .hamzah, holds)[.turned] ?? []
            XCTAssertTrue(turned.isSuperset(of: imam(R.ibnWardan).union([R.susi])), "\(surah):\(ayah)")
        }
        let despaired = try await entries(12, 80), founded = try await entries(9, 109), prophethood = try await entries(3, 79)
        XCTAssertEqual(who(despaired, .hamzah, "استيس"), [.turned: [R.buzzi]])
        XCTAssertEqual(who(founded, .moved, "سس"), [.plain: [R.warsh]])
        XCTAssertEqual(who(prophethood, .added, "النبو"), [.plain: [R.warsh, R.qaloon]])
        // رَبَأَتۡ is not رَبَتۡ with a hamzah added.
        for ayah in [(22, 5), (41, 39)] {
            let found = try await entries(ayah.0, ayah.1)
            XCTAssertEqual(who(found, .added, "رب"), [:])
        }
        for (surah, ayah) in [(18, 89), (18, 92), (20, 77), (26, 52), (38, 63), (40, 46)] {
            let joined = try await entries(surah, ayah)
            for kind in [QiraatRuleKind.hamzah, .moved] {
                for holds in ["تبع", "اسر", "اتخذن", "ادخل"] { XCTAssertEqual(who(joined, kind, holds), [:], "\(surah):\(ayah) \(holds)") }
            }
        }
    }

    @MainActor
    func testTheLean() async throws {
        let found = who(try await entries(2, 120), .lean, "الهد")
        XCTAssertEqual(found[.slight], [R.warsh])
        XCTAssertEqual(found[.full], imam(R.khalaf).union(imam(R.abuHarith)).union(imam(R.ishaq)))
        // Hafs's one lean.
        let at5 = try await entries(11, 41)
        XCTAssertTrue(who(at5, .lean, "مجر")[.full]?.contains(R.hafsTag) ?? false)
    }

    @MainActor
    func testThePronouns() async throws {
        let fatihah = try await entries(1, 7)
        let meem = who(fatihah, .meem, "عليهم")
        XCTAssertEqual(meem[.joined], imam(R.buzzi).union(imam(R.ibnWardan)))
        XCTAssertEqual(meem[.either], [R.qaloon])
        XCTAssertEqual(who(fatihah, .dammah, "عليهم"), [.plain: imam(R.khalaf).union(imam(R.ruways))])
        let at6 = try await entries(2, 2)
        XCTAssertEqual(who(at6, .pronoun, "فيه"), [.plain: imam(R.buzzi)])
        // Before a hamzah Warsh joins it too, and one before a joining alif is nobody's.
        let at7 = try await entries(2, 6)
        XCTAssertTrue(who(at7, .meem, "عليهم")[.joined]?.contains(R.warsh) ?? false)
    }

    @MainActor
    func testMerging() async throws {
        let at8 = try await entries(2, 8)
        XCTAssertEqual(who(at8, .noHum, "من يقول"), [.plain: [R.khalaf]])
        // Hafs and Ibn Kathir (and Ruways) keep the thal of ٱتَّخَذۡتُمُ; the rest merge it.
        let took = who(try await entries(2, 51), .merging, "اتخذتم")[.plain] ?? []
        XCTAssertTrue(took.contains(R.warsh)); XCTAssertTrue(took.contains(R.shubah))
        XCTAssertTrue(took.isDisjoint(with: imam(R.buzzi).union([R.hafsTag])))
        let at9 = try await entries(2, 267)
        XCTAssertEqual(who(at9, .doubled, "تيمموا"), [.plain: [R.buzzi]])
        let at10 = try await entries(2, 105)
        XCTAssertEqual(who(at10, .hum, "خير"), [.plain: imam(R.ibnWardan)])
    }

    @MainActor
    func testLettersAndTheBreath() async throws {
        let at11 = try await entries(2, 3)
        XCTAssertEqual(at11.first { $0.kind == .laam }?.groups.flatMap(\.rows).flatMap(\.tags), [R.warsh])
        let at12 = try await entries(2, 4)
        XCTAssertEqual(at12.first { $0.kind == .raa }?.groups.flatMap(\.rows).flatMap(\.tags), [R.warsh])
        let at13 = try await entries(4, 87)
        XCTAssertTrue(who(at13, .sad, "اصدق")[.plain]?.isSuperset(of: imam(R.khalaf).union(imam(R.abuHarith))) ?? false)
        // Hafs's own four pauses.
        for (surah, ayah) in [(75, 27), (83, 14), (36, 52)] {
            let at14 = try await entries(surah, ayah)
            XCTAssertTrue(at14.first { $0.kind == .sakt }?.groups.contains { $0.rows.contains { $0.tags.contains(R.hafsTag) } } ?? false,
                          "\(surah):\(ayah)")
        }
        let at15 = try await entries(2, 1)
        XCTAssertEqual(who(at15, .sakt, "الم"), [.plain: imam(R.ibnWardan)])
    }

    @MainActor
    func testTheYaaAtTheEnd() async throws {
        let at16 = try await entries(2, 41)
        XCTAssertTrue(who(at16, .addedYaa, "فاتقون")[.plain]?.isSuperset(of: imam(R.ruways)) ?? false)
        let open = who(try await entries(2, 30), .openYaa, "اني")[.plain] ?? []
        XCTAssertTrue(open.isSuperset(of: [R.qaloon, R.warsh])); XCTAssertFalse(open.contains(R.hafsTag))
    }

    /// What one rule does to a word is no news of another: a joined meem is no merge left out, and a haa that is gone
    /// into the next is no pronoun left short.
    @MainActor
    func testOneRuleIsNotListedAsAnother() async throws {
        let at17 = try await entries(2, 10)
        XCTAssertNil(at17.first { $0.kind == .merging && $0.groups.contains { $0.words.contains { $0.text.contains("مَّرَضٞ") } } })
        let at18 = try await entries(2, 37)
        XCTAssertEqual(who(at18, .pronoun, "انه"), [:])
        // Warsh's print doubles the letter as Khalaf's does, and his hum stays.
        let at19 = try await entries(2, 8)
        XCTAssertFalse(who(at19, .noHum, "من")[.plain]?.contains(R.warsh) ?? false)
        // Others have the choice of a pause at 69:28 too.
        let at20 = try await entries(69, 28)
        XCTAssertNil(at20.first { $0.kind == .sakt && $0.groups.contains { $0.words.contains { $0.text.contains("هۡۜ") } } })
    }

    /// The places the first passes over the whole Quran had wrong, each by one word.
    @MainActor
    func testPlacesThatWereWrongOnce() async throws {
        func all(_ entries: [QiraatRuleEntry], _ kind: QiraatRuleKind, _ holds: String) -> Set<String> {
            who(entries, kind, holds).values.reduce(into: []) { $0.formUnion($1) }
        }
        // Another word, not a hamzah eased, moved or added.
        for (surah, ayah, holds) in [(37, 123, "الياس"), (37, 153, "اصطف"), (2, 132, "وص")] {
            let found = try await entries(surah, ayah)
            for kind in [QiraatRuleKind.hamzah, .moved, .added] { XCTAssertEqual(who(found, kind, holds), [:], "\(surah):\(ayah) \(kind)") }
        }
        // إِذۡ أَدۡبَرَ to Warsh too, with his naql; إِذَا دَبَرَ to those who have another word.
        let left = try await entries(74, 33)
        XCTAssertEqual(all(left, .moved, "دبر"), [R.warsh]); XCTAssertEqual(all(left, .hamzah, "دبر"), [])
        // A word whose letters differ in something else too is still eased by whoever eases it, and by no one else.
        let settle = try await entries(29, 58)
        XCTAssertEqual(all(settle, .hamzah, "لنبوي"), imam(R.ibnWardan))
        let taken = try await entries(57, 15)
        XCTAssertEqual(all(taken, .hamzah, "خذ"), imam(R.ibnWardan).union([R.warsh, R.susi]))
        // A vowel given to the laam of "al", with the tanween before it merged in.
        let first = try await entries(53, 50)
        XCTAssertTrue(all(first, .moved, "ول").isSuperset(of: [R.warsh, R.qaloon, R.duri, R.susi]))
        // Two hamzahs that meet across the end of an ayah are no naql.
        let across = try await entries(14, 28)
        XCTAssertTrue(all(across, .hamzah, "لم").contains(R.duri)); XCTAssertEqual(all(across, .moved, "لم"), [])
        // Abu Jafar's texts write بَعۡدَمَا as one word, and his meem before it is joined all the same.
        let whims = try await entries(13, 37)
        XCTAssertTrue(who(whims, .meem, "اهواءهم")[.joined]?.isSuperset(of: imam(R.ibnWardan)) ?? false)
        // Khalaf's print leaves this pause unmarked.
        let springs = try await entries(54, 12)
        XCTAssertEqual(who(springs, .sakt, "الارض"), [.plain: imam(R.khalaf)])
        // A yaa that is only written.
        let own = try await entries(10, 15)
        XCTAssertEqual(all(own, .addedYaa, "تلق"), [])
    }

    /// Nothing everyone does is listed, and no reader stands in two rows of one word.
    @MainActor
    func testARuleIsListedOnlyWhereTheReadersPart() async throws {
        for (surah, ayah) in [(1, 7), (2, 6), (2, 20), (2, 282), (18, 86), (71, 23)] {
            for entry in try await entries(surah, ayah) {
                for group in entry.groups {
                    let named = group.rows.flatMap(\.tags)
                    XCTAssertEqual(named.count, Set(named).count, "\(surah):\(ayah) \(entry.kind)")
                    XCTAssertFalse(group.rows.count == 1 && named.count == Self.tags.count, "\(surah):\(ayah) \(entry.kind)")
                    XCTAssertFalse(group.words.isEmpty)
                }
            }
        }
        // Two who read alike have nothing between them.
        let alike = try await entries(1, 2, tags: [R.hafsTag, R.shubah])
        XCTAssertTrue(alike.isEmpty, "\(alike)")
    }

    /// Every rule on the page has words, each in the ayah it names, and the ayah has the rule.
    @MainActor
    func testThePagesExamplesHaveTheirRule() async throws {
        XCTAssertEqual(Set(QiraatRulesView.parts.flatMap(\.kinds)), Set(QiraatRuleKind.allCases))
        XCTAssertEqual(QiraatRulesView.parts.flatMap(\.kinds).count, QiraatRuleKind.allCases.count)
        for kind in QiraatRuleKind.allCases {
            let examples = QiraatRulesView.examples[kind] ?? []
            XCTAssertFalse(examples.isEmpty, kind.rawValue)
            for example in examples {
                let text = QuranData.shared.ayah(surah: example.surah, ayah: example.ayah)?.rawArabicText(surahId: example.surah, qiraahOverride: "") ?? ""
                XCTAssertTrue(text.contains(example.text), "\(kind.rawValue) \(example.id)")
                let found = try await entries(example.surah, example.ayah)
                XCTAssertTrue(found.contains { $0.kind == kind }, "\(kind.rawValue) \(example.id)")
            }
            XCTAssertFalse(QiraatRuleTable.rows(kind).isEmpty, kind.rawValue)
        }
    }

    /// The counts on the page are the finder's own: one row for each way, twenty numbers in each.
    func testTheCountsCoverEveryRule() {
        for row in QiraatRuleCounts.rows {
            XCTAssertNotNil(QiraatRuleKind(rawValue: row.kind)); XCTAssertNotNil(QiraatRuleWay(rawValue: row.way))
            XCTAssertEqual(row.words.count, 20, row.kind)
        }
        XCTAssertEqual(Set(QiraatRuleCounts.rows.map(\.kind)), Set(QiraatRuleKind.allCases.map(\.rawValue)))
    }
}
#endif
