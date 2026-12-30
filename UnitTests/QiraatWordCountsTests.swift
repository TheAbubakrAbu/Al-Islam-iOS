import XCTest
@testable import iPhone

/// The counts behind Riwayah Statistics, The Bare Letters and a surah's Qiraah Stats (QiraatWordCounts.json.xz).
final class QiraatWordCountsTests: XCTestCase {

    private func pack() throws -> QiraatWordCounts { try XCTUnwrap(QiraatWordCounts.shared) }

    func testThePackHoldsEveryRiwayahAndSurah() throws {
        let pack = try pack()
        XCTAssertEqual(pack.hafsWords, 77_430)
        XCTAssertEqual(pack.hafsSurahs.count, 114)
        XCTAssertEqual(pack.hafsSurahs.reduce(0, +), 77_430)
        XCTAssertEqual(Set(pack.riwayat.map(\.tag)), Set(QiraatRoster.voices.map(\.tag)).subtracting([Settings.Riwayah.hafsTag]))
        for riwayah in pack.riwayat {
            XCTAssertEqual(riwayah.surahs.count, 114, riwayah.tag)
            XCTAssertEqual(riwayah.surahs.reduce(.init(), +), riwayah.total, riwayah.tag)
            for (surah, count) in riwayah.surahs.enumerated() {
                XCTAssertLessThanOrEqual(count.said, pack.hafsSurahs[surah], "\(riwayah.tag) \(surah + 1)")
            }
        }
    }

    /// The Riwayah Statistics tables are typed in the page (the article index reads them there).
    func testTheStatisticsPageSaysWhatThePackCounted() throws {
        let pack = try pack()
        for (row, tag) in zip(QiraatTextAnalysis.rows, QiraatCountNumbers.rowTags) {
            guard let riwayah = pack.riwayah(tag) else {
                XCTAssertEqual(tag, Settings.Riwayah.hafsTag)
                XCTAssertEqual(row.alike, 77_430)
                continue
            }
            XCTAssertEqual(row.words, riwayah.words, tag)
            XCTAssertEqual(row.byRule, riwayah.total.rules, tag)
            XCTAssertEqual(row.otherForm, riwayah.total.word, tag)
            XCTAssertEqual(row.letters, riwayah.total.bare, tag)
            XCTAssertEqual(row.alike + row.byRule + row.otherForm, 77_430, tag)
        }
        for pair in pack.pairs {
            XCTAssertTrue(QiraatTextAnalysis.pairs.contains { $0.alike == 77_430 - pair.said && $0.otherForm == pair.word }, pair.first)
        }
    }

    /// Every place the bare letters part has its cities and its page, and each reader keeps to a copy.
    func testEveryPlaceTheLettersPartIsExplained() throws {
        let pack = try pack()
        let city = pack.places.filter { $0.kind == .city }
        XCTAssertEqual(city.count, 44)
        XCTAssertEqual(pack.places.count, 49)
        for place in city {
            XCTAssertFalse(place.cities.isEmpty, place.reference)
            XCTAssertNotNil(place.page, place.reference)
        }
        for place in pack.places {
            XCTAssertFalse(place.readers.isEmpty, place.reference)
            XCTAssertFalse(place.hafsEnglish.isEmpty, place.reference)
            XCTAssertFalse(place.otherEnglish.isEmpty, place.reference)
        }
        // 2:116: the copy of Sham has no waw, and Ibn Amir's two narrators read it so.
        let waw = try XCTUnwrap(pack.places.first { $0.reference == "2:116" })
        XCTAssertEqual(waw.cities, [.sham])
        XCTAssertEqual(Set(waw.readers), [Settings.Riwayah.hisham, Settings.Riwayah.ibnDhakwan])
        // 9:100: the copy of Makkah adds min.
        XCTAssertEqual(pack.places.first { $0.reference == "9:100" }?.cities, [.makkah])
    }

    /// Every word read as another word or form has its English somewhere.
    func testEveryReadingHasItsEnglish() throws {
        let meanings = try pack().meanings
        XCTAssertEqual(meanings.words, meanings.row + meanings.elsewhere + meanings.same)
        XCTAssertEqual(meanings.words, 2_295)
        var missing: [String] = []
        QiraatVariantsStore.shared.walk { surah, ayah, juncture, _ in
            if juncture.readings.contains(where: { $0.english.trimmingCharacters(in: .whitespaces).isEmpty }) { missing.append("\(surah):\(ayah)") }
        }
        XCTAssertEqual(missing, [])
    }

    /// A surah's list holds that surah's places and no other's.
    func testASurahsPlaces() {
        let numbers = QiraatWordNumbers.make()
        let places = QiraatPlaceSet.surah(2).places(in: numbers)
        XCTAssertFalse(places.isEmpty)
        XCTAssertTrue(places.allSatisfy { $0.surah == 2 })
        XCTAssertEqual((1...114).map { QiraatPlaceSet.surah($0).places(in: numbers).count }.reduce(0, +), numbers.places.count)
    }

    /// The Legend's notes on a riwayah: whether al-Fatihah's basmalah has a number is what its own text says,
    /// and every rule a print colors says what Hafs does there.
    @MainActor func testTheLegendNotesMatchTheTexts() async throws {
        for voice in QiraatRoster.voices where voice.tag != Settings.Riwayah.hafsTag {
            let ways = QiraahOwnWay.ways(of: voice.tag)
            XCTAssertEqual(Set(ways.map(\.id)).count, ways.count, voice.tag)
            XCTAssertNotNil(ways.first { $0.id == "surahs" }, voice.tag)
            for entry in QiraahTajweedStore.shared.legend(for: voice.tag) {
                XCTAssertNotNil(QiraahTajweedStore.hafsBeside[entry.key], "\(voice.tag) \(entry.key)")
            }
            let numbered = QiraatTextAnalysis.countingTraditions.first { $0.1 == QiraatTextAnalysis.rows[QiraatCountNumbers.rowTags.firstIndex(of: voice.tag) ?? 0].ayahs }
            let kufanOrMakkan = [6_236, 6_220].contains(numbered?.1 ?? 0)
            XCTAssertEqual(ways.first { $0.id == "fatihah" }?.hafs == nil, kufanOrMakkan, voice.tag)
        }
    }

    /// Hafs's own ways in the Legend, and who does otherwise, are what the twenty texts say.
    @MainActor func testHafssOwnWaysMatchTheTexts() async throws {
        typealias R = Settings.Riwayah
        typealias Others = QiraahOwnWay.OfTheOthers
        let loaded = await QuranData.shared.qiraatTexts()
        try XCTSkipUnless(loaded, "the riwayah texts did not load")
        let ways = QiraahOwnWay.ways(of: R.hafsTag)
        XCTAssertEqual(Set(ways.map(\.id)).count, ways.count)
        XCTAssertTrue(ways.allSatisfy { $0.hafs == nil })

        func bare(_ word: String) -> String {
            String(String.UnicodeScalarView(word.unicodeScalars.map { [0x0622, 0x0623, 0x0625, 0x0671].contains($0.value) ? "ا" : $0 }
                .filter { (0x0621...0x064A).contains($0.value) && $0.value != 0x0640 }))
        }
        func words(_ surah: Int, _ tag: String) throws -> [String] {
            let surah = try XCTUnwrap(QuranData.shared.quran.first { $0.id == surah })
            let isBeta = Settings.Riwayah.allOptions.contains { $0.tag == tag && $0.beta }
            return surah.ayahs.compactMap { ayah -> String? in
                if isBeta { return BetaQiraatStore.shared.text(tag: tag, surah: surah.id, ayah: ayah.id) }
                return ayah.existsInQiraah(tag, surahID: surah.id) ? ayah.textArabic(for: tag, surahID: surah.id) : nil
            }.flatMap { $0.split(whereSeparator: \.isWhitespace).map(String.init) }
        }
        func has(_ word: String, _ mark: UInt32) -> Bool { word.unicodeScalars.contains { $0.value == mark } }
        /// The narrators whose word, the one after or before others where it needs them, passes `test`.
        func who(_ surah: Int, _ letters: String, next: String? = nil, all: Bool = false, _ test: (String) -> Bool) throws -> Set<String> {
            var found: Set<String> = []
            for voice in QiraatRoster.voices {
                let words = try words(surah, voice.tag)
                let hits = words.indices.filter { bare(words[$0]).contains(letters)
                    && (next == nil || words.indices.contains($0 + 1) && bare(words[$0 + 1]).hasPrefix(next!)) }.map { words[$0] }
                XCTAssertFalse(hits.isEmpty, "\(voice.tag) \(surah) \(letters)")
                if all ? hits.allSatisfy(test) : hits.contains(where: test) { found.insert(voice.tag) }
            }
            return found
        }
        let hafs: Set<String> = [R.hafsTag]
        let smallSeen: UInt32 = 0x06DC, dammah: UInt32 = 0x064F

        // The four pauses.
        for (surah, letters, next) in [(18, "عوجا", "قيما"), (36, "مرقدنا", "هذا"), (75, "من", "راق"), (83, "بل", "ران")] {
            XCTAssertEqual(try who(surah, letters, next: next) { has($0, smallSeen) }, hafs, letters)
        }
        // The hamzah kept, the waw in its place, the haa.
        XCTAssertEqual(try who(41, "عجمي") { $0.contains("ءَأَ") }, Set(Others.bothHamzahs))
        XCTAssertEqual(try who(112, "كف") { bare($0) == "كفوا" && !has($0, 0x0624) }, hafs)
        for surah in [2, 5, 18, 21, 25, 31, 45] {
            XCTAssertEqual(try who(surah, "هز", all: false) { bare($0) == "هزوا" && !has($0, 0x0624) }, hafs, "\(surah)")
        }
        XCTAssertEqual(try who(25, "فيه", next: "مهانا") { has($0, 0x06E6) }, hafs.union(Others.longHaa))
        XCTAssertEqual(try who(18, "نيه", next: "الا") { $0.unicodeScalars.last?.value == dammah }, hafs)
        XCTAssertEqual(try who(48, "عليه", next: "الله") { has($0, dammah) }, hafs)
        // The noon of 12:11, the two saads, the two vowels.
        XCTAssertEqual(try who(12, "منا", next: "على") { !has($0, 0x06EC) && bare($0).hasPrefix("تا") }, Set([R.ibnWardan, R.ibnJammaz]))
        let first = try who(2, "ويبصط") { !has($0, smallSeen) }, second = try who(7, "بصطة") { !has($0, smallSeen) }
        XCTAssertEqual(first.intersection(second), Set(Others.saad))
        // 30:39's المضعفون holds the same letters and is another word.
        XCTAssertEqual(try who(30, "ضعف", all: true) { $0.contains("ضَ") || bare($0).hasPrefix("المض") }, hafs.union(Others.fathah))
        // The one tilt, and who tilts a hundred words or more.
        XCTAssertEqual(QiraatRuleCounts.rows.filter { $0.kind == "lean" }.map { $0.words[QiraatRoster.voice(R.hafsTag)!.index] }.reduce(0, +), 1)
        XCTAssertEqual(Set(Others.tilt), [R.warsh, R.duri, R.susi, R.ibnDhakwan, R.khalaf, R.khallad, R.abuHarith, R.duriKisai, R.ishaq, R.idris])
    }

    /// Riwayah Statistics names each reader by pill: `rowTags` holds the order of the tables, and the two totals a
    /// counting tradition may have are the ones its readers' rows print.
    func testRiwayahStatisticsNamesEveryRowByItsReader() {
        typealias R = Settings.Riwayah
        let tags = QiraatCountNumbers.rowTags, rows = QiraatTextAnalysis.rows
        XCTAssertEqual(tags.count, rows.count)
        XCTAssertEqual(Set(tags).count, tags.count)
        let ayahs = Dictionary(uniqueKeysWithValues: zip(tags, rows.map(\.ayahs)))
        for (tag, row) in zip(tags, rows) {
            XCTAssertTrue(R.option(for: tag).displayLabel(omitsDefaultSuffix: true).contains(row.narrator), "\(tag) \(row.narrator)")
        }
        XCTAssertEqual(QiraatTextAnalysis.pairs.count * 2, tags.count)
        for (index, pair) in QiraatTextAnalysis.pairs.enumerated() {
            for row in rows[(index * 2)...(index * 2 + 1)] {
                XCTAssertTrue(pair.narrators.contains(row.narrator.components(separatedBy: " ʿan ")[0]), "\(pair.imam) \(row.narrator)")
            }
        }
        var named: [String] = []
        for tradition in QiraatTextAnalysis.countingTraditions {
            for group in QiraatCountersRow.groups(tradition.1) {
                XCTAssertFalse(group.tags.isEmpty, tradition.0)
                for tag in group.tags { XCTAssertEqual(ayahs[tag], group.total, tag) }
                named += group.tags
            }
        }
        XCTAssertEqual(named.sorted(), tags.sorted(), "every reader in one tradition, once")
    }

    /// The spelling cards of Riwayat on the Page: the names they write become the right pills.
    func testSpellingCardsNameTheirReaders() {
        typealias R = Settings.Riwayah
        func read(_ names: String) -> (tags: [String], rest: String?) { RiwayahSpelling(names, arabic: "", note: "").readers }
        XCTAssertEqual(read("Ḥamzah, Yaʿqūb").tags, [R.khalaf, R.khallad, R.ruways, R.rawh])
        XCTAssertEqual(read("Ḥafṣ and most readings").tags, [R.hafsTag])
        XCTAssertEqual(read("Ḥafṣ and most readings").rest, "and most readings")
        XCTAssertEqual(read("ad-Dūrī, ad-Dūrī from al-Kisāʾī").tags, [R.duri, R.duriKisai])
        XCTAssertEqual(read("Khalaf from Ḥamzah, Khalaf al-ʿĀshir").tags, [R.khalaf, R.ishaq, R.idris])
        XCTAssertTrue(read("After a kasrah, 1:7").tags.isEmpty)
        XCTAssertEqual(read("After a kasrah, 1:7").rest, "After a kasrah, 1:7")
    }
}
