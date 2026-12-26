import XCTest
@testable import iPhone

/// The madds of the ten: what the finder finds in the app's own texts, and how long each reader holds it.
final class QiraatMaddTests: XCTestCase {
    private var tags: [String] { QiraatRoster.voices.map(\.tag) }

    /// The riwayat's text columns load only when something asks for them (as in `QiraatPlaceTests`).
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

    /// The madds of one place as the Explorer lists them, reader by reader.
    @MainActor
    private func spots(_ surah: Int, _ ayah: Int, _ tags: [String]) async throws -> [String: [QiraatMaddSpot]] {
        await QiraatPlaceBuilder.build(surah: surah, hafsAyah: ayah, tags: tags, everyDifference: false, quranData: .shared).madds
    }

    private func words(_ spots: [QiraatMaddSpot]?, _ kind: QiraatMaddKind) -> [String] {
        (spots ?? []).filter { $0.kind == kind }.map(\.text)
    }

    // MARK: The dot of ishmam

    /// The texts type the print's dot in place of the kasrah where a reader begins it with the lips rounded
    /// (ق۬يلَ, س۬يٓءَ). The ya after that letter is as long as after any kasrah, so its joined madd is counted;
    /// the dot of an eased hamzah and a dotted letter that keeps its vowel make no long ya.
    func testTheYaAfterTheDotOfIshmamIsLong() {
        func kinds(_ words: [String]) -> [QiraatMaddKind] { QiraatMaddFinder.madds(in: words).map(\.kind) }
        // س۬يٓءَ, س۬يٓـَٔتۡ, وَج۬اْيٓءَ: one joined madd each, as with the kasrah (سِيٓءَ).
        XCTAssertEqual(kinds(["\u{0633}\u{06EC}\u{064A}\u{0653}\u{0621}\u{064E}"]), [.muttasil])
        XCTAssertEqual(kinds(["\u{0633}\u{06EC}\u{064A}\u{0653}\u{0640}\u{0654}\u{064E}\u{062A}\u{06E1}"]), [.muttasil])
        XCTAssertEqual(kinds(["\u{0648}\u{064E}\u{062C}\u{06EC}\u{0627}\u{0652}\u{064A}\u{0653}\u{0621}\u{064E}"]), [.muttasil])
        XCTAssertEqual(kinds(["\u{0633}\u{0650}\u{064A}\u{0653}\u{0621}\u{064E}"]), [.muttasil])
        // ق۬يلَ before a hamzah is no madd of two words: its long ya is inside the word.
        XCTAssertEqual(kinds(["\u{0642}\u{06EC}\u{064A}\u{0644}\u{064E}", "\u{0623}\u{064E}\u{0646}"]), [])
    }

    // MARK: The lengths

    /// Ash-Shatibi's measure and ad-Durrah's, as al-Qadi gives them (al-Wafi 73 to 83, al-Budur 1/16 to 20).
    func testHowLongEachReaderHoldsIt() {
        func lengths(_ kind: QiraatMaddKind) -> [[Int]: Set<String>] {
            Dictionary(uniqueKeysWithValues: QiraatMaddLengths.holds(kind, tags).map { ($0.length.counts, Set($0.tags)) })
        }
        typealias R = Settings.Riwayah
        let warshAndHamzah: Set = [R.warsh, R.khalaf, R.khallad], asim: Set = [R.hafsTag, R.shubah]
        XCTAssertEqual(lengths(.muttasil), [[6]: warshAndHamzah, [4, 5]: asim, [4]: Set(tags).subtracting(warshAndHamzah).subtracting(asim)])
        XCTAssertEqual(lengths(.munfasil), [
            [6]: warshAndHamzah, [4, 5]: asim,
            [4]: [R.hisham, R.ibnDhakwan, R.abuHarith, R.duriKisai, R.ishaq, R.idris],
            [2, 4]: [R.qaloon, R.duri],
            [2]: [R.buzzi, R.qunbul, R.susi, R.ibnWardan, R.ibnJammaz, R.ruways, R.rawh],
        ])
        XCTAssertEqual(lengths(.lazim), [[6]: Set(tags)])
        XCTAssertEqual(lengths(.badal), [[2, 4, 6]: [R.warsh], [2]: Set(tags).subtracting([R.warsh])])
        XCTAssertEqual(lengths(.lin), [[4, 6]: [R.warsh]])
    }

    /// Twelve rows: the imams, with Nafi's and Abu Amr's two narrators apart, and all twenty once.
    func testTheTableHasEveryReaderOnce() {
        let rows = QiraatMaddLengths.rows
        XCTAssertEqual(rows.count, 12)
        XCTAssertEqual(rows.flatMap(\.tags).count, 20)
        XCTAssertEqual(Set(rows.flatMap(\.tags)), Set(tags))
        XCTAssertEqual(rows.filter { $0.tags.count == 1 }.map { $0.tags[0] }.sorted(),
                       [Settings.Riwayah.warsh, Settings.Riwayah.qaloon, Settings.Riwayah.duri, Settings.Riwayah.susi].sorted())
    }

    // MARK: The finder

    /// Every word the page gives as an example stands in the ayah it names.
    @MainActor
    func testEveryExampleIsInItsAyah() async throws {
        await QuranData.shared.waitUntilLoaded()
        let lists = [QiraatMaddsView.muttasil, QiraatMaddsView.munfasil, QiraatMaddsView.lazim, QiraatMaddsView.badal, QiraatMaddsView.lin]
            + (QiraatMaddsView.changed + QiraatMaddsView.kept + QiraatMaddsView.stronger).map(\.words)
        for word in lists.joined() {
            let text = try XCTUnwrap(QuranData.shared.ayah(surah: word.surah, ayah: word.ayah)).rawArabicText(surahId: word.surah, qiraahOverride: "")
            XCTAssertTrue(text.unicodeScalars.map(\.value).description.contains(String(word.text.unicodeScalars.map(\.value).description.dropFirst().dropLast())), word.id)
        }
    }

    /// Where Warsh stretches the vowel after a hamzah, and where every road from him stops at two.
    @MainActor
    func testWarshsBadalAndItsExceptions() async throws {
        let warsh = Settings.Riwayah.warsh
        try await withRiwayahColumns {
            func badal(_ surah: Int, _ ayah: Int) async throws -> Set<Int> {
                Set(try await spots(surah, ayah, [warsh])[warsh]?.filter { $0.kind == .badal }.map(\.word) ?? [])
            }
            func word(_ text: String, _ surah: Int, _ ayah: Int) throws -> Int {
                let ayah = try XCTUnwrap(QuranData.shared.ayah(surah: surah, ayah: ayah)).rawArabicText(surahId: surah, qiraahOverride: "")
                return try XCTUnwrap(ayah.split(separator: " ").firstIndex { $0.unicodeScalars.elementsEqual(text.unicodeScalars) || $0.contains(text) }, text)
            }
            for example in QiraatMaddsView.badal + QiraatMaddsView.changed.flatMap(\.words) {
                let found = try await badal(example.surah, example.ayah)
                let last = try word(String(example.text.split(separator: " ").last ?? ""), example.surah, example.ayah)
                XCTAssertTrue(found.contains(last), "\(example.id): \(found)")
            }
            // Not the two taught both ways, which he does stretch by one of them.
            for example in QiraatMaddsView.kept.dropLast().flatMap(\.words) + QiraatMaddsView.stronger.flatMap(\.words) {
                let found = try await badal(example.surah, example.ayah)
                let first = try word(String(example.text.split(separator: " ").first ?? ""), example.surah, example.ayah)
                XCTAssertFalse(found.contains(first), example.id)
            }
            let his = try await spots(2, 20, [warsh])[warsh]
            XCTAssertEqual(words(his, .lin).count, 1)
            let left = try await spots(18, 58, [warsh])[warsh]
            XCTAssertTrue(words(left, .lin).isEmpty, "mawʾilan is left out")
        }
    }

    /// The madds only some read: the joined mim, Nafi's an-nabiʾ, al-Bazzi's doubled ta, a dropped hamzah.
    @MainActor
    func testMaddsOnlySomeHave() async throws {
        typealias R = Settings.Riwayah
        let compared = [R.warsh, R.qaloon, R.buzzi, R.qunbul, R.duri, R.rawh]
        try await withRiwayahColumns {
            func entry(_ surah: Int, _ ayah: Int, _ kind: QiraatMaddKind) async throws -> QiraatMaddEntry? {
                QiraatMaddEntry.entries(try await spots(surah, ayah, compared), tags: [R.hafsTag] + compared).first { $0.kind == kind }
            }
            // 2:14: two separated madds for all, and the mim before إِنَّمَا for those who join it.
            let mim = try await entry(2, 14, .munfasil)
            XCTAssertEqual(mim?.groups.count, 2)
            XCTAssertEqual(mim?.groups.first?.isEveryone, true)
            XCTAssertEqual(mim?.groups.first?.words.count, 2)
            XCTAssertEqual(mim?.groups.last?.tags, [R.warsh, R.buzzi, R.qunbul])
            // 33:1: يَٰٓأَيُّهَا ٱلنَّبِيُّ, and Nafi's ٱلنَّبِيٓءُ alone has the joined madd.
            let prophet = try await entry(33, 1, .muttasil)
            XCTAssertEqual(prophet?.readers, [R.warsh, R.qaloon])
            // 2:267: وَلَا تَّيَمَّمُواْ is al-Bazzi's.
            let ta = try await entry(2, 267, .lazim)
            XCTAssertEqual(ta?.readers, [R.buzzi])
            // 7:34: جَآءَ أَجَلُهُمۡ, one of the two hamzahs dropped by Qalun, al-Bazzi and Abu Amr.
            let dropped = try await entry(7, 34, .munfasil)
            XCTAssertEqual(Set(dropped?.dropped ?? []), [R.qaloon, R.buzzi, R.duri])
            // 2:2 and 1:1 have none at all, or none but the opening letters.
            let none = QiraatMaddEntry.entries(try await spots(1, 2, compared), tags: [R.hafsTag] + compared)
            XCTAssertTrue(none.isEmpty)
        }
    }

    /// The page's "how many words have each": Hafs's text for three, Warsh's for his two.
    @MainActor
    func testHowOftenTheyCome() async throws {
        try await withRiwayahColumns {
            let quranData = QuranData.shared
            var hafs: [QiraatMaddKind: Int] = [:], warsh: [QiraatMaddKind: Int] = [:]
            for surah in quranData.quran {
                for ayah in surah.ayahs {
                    let tokens = QiraatWordDiff.tokens(of: ayah.rawArabicText(surahId: surah.id, qiraahOverride: ""))
                    let side = QiraatPlaceBuilder.side(tag: Settings.Riwayah.warsh, surah: surah.id, hafsAyah: ayah.id, quranData: quranData)
                    let spots = QiraatMaddSpot.spots(hafsTokens: tokens, sides: [side])
                    for spot in spots[Settings.Riwayah.hafsTag] ?? [] { hafs[spot.kind, default: 0] += 1 }
                    for spot in spots[Settings.Riwayah.warsh] ?? [] { warsh[spot.kind, default: 0] += 1 }
                }
            }
            print("river: hafs \(hafs) warsh \(warsh)")
            XCTAssertEqual(hafs[.munfasil], QiraatMaddLengths.words[.munfasil])
            XCTAssertEqual(hafs[.muttasil], QiraatMaddLengths.words[.muttasil])
            XCTAssertEqual(hafs[.lazim], QiraatMaddLengths.words[.lazim])
            XCTAssertEqual(warsh[.badal], QiraatMaddLengths.words[.badal])
            XCTAssertEqual(warsh[.lin], QiraatMaddLengths.words[.lin])
        }
    }
}
