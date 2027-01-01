#if os(iOS)
import SwiftUI
import XCTest
@testable import iPhone

/// The figures Qiraat Stats draws, pinned. Each was counted a second time outside the app, from the
/// same tables, when the page was made (2026-12-15), and again when 62 reader lists were corrected
/// (2026-12-23); a changed table should change them knowingly.
final class QiraatNumbersTests: XCTestCase {
    private let voices = QiraatRoster.voices
    private func voice(_ tag: String) -> Int { QiraatRoster.voice(tag)!.index }
    private func imam(_ id: String) -> Int { QiraatRoster.imams.first { $0.id == id }!.index }

    // MARK: The ten

    func testTheRosterIsTenImamsWithTwoNarratorsEach() {
        XCTAssertEqual(QiraatRoster.imams.count, 10)
        XCTAssertEqual(voices.count, 20)
        for imam in QiraatRoster.imams {
            XCTAssertEqual(imam.voices.map(\.index), [imam.index * 2, imam.index * 2 + 1], imam.id)
        }
        // The colour of a narrator is his imam's city, and every city has an imam.
        XCTAssertEqual(Set(QiraatRoster.imams.map(\.city)), Set(QiraatCity.all.indices))
    }

    /// The riwayah picker, and every picture of the qiraat, wear one color for a reader: his city's (2026-12-30).
    func testEachReaderWearsHisCitysColor() {
        // By what is drawn: two dynamic colors made apart are never equal themselves.
        func drawn(_ color: Color) -> [String] {
            [UIUserInterfaceStyle.light, .dark].map { style in
                var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0
                UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: style)).getRed(&r, green: &g, blue: &b, alpha: nil)
                return String(format: "%.3f %.3f %.3f", r, g, b)
            }
        }
        for imam in QiraatRoster.imams {
            XCTAssertEqual(drawn(QiraatRoster.color(ofReader: imam.id)), drawn(DataPalette.categorical(imam.city)), imam.id)
            XCTAssertEqual(drawn(QiraatRoster.color(ofReader: imam.id)), drawn(imam.voices[0].color), imam.id)
        }
        XCTAssertEqual(Set(QiraatRoster.imams.map { drawn($0.color) }).count, QiraatCity.all.count)
        // The words on a chosen name, light and dark: 4.5 to 1, and 4 where they are white on Madinah's blue.
        for imam in QiraatRoster.imams { for style in [UIUserInterfaceStyle.light, .dark] {
            let traits = UITraitCollection(userInterfaceStyle: style)
            let ground = luminance(UIColor(imam.color), traits), ink = luminance(UIColor(QiraatRoster.ink(onReader: imam.id)), traits)
            let ratio = (max(ground, ink) + 0.05) / (min(ground, ink) + 0.05)
            XCTAssertGreaterThan(ratio, 4, "\(imam.id), \(style == .light ? "light" : "dark"): \(ratio)")
        } }
    }

    private func luminance(_ color: UIColor, _ traits: UITraitCollection) -> Double {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.resolvedColor(with: traits).getRed(&r, green: &g, blue: &b, alpha: &a)
        func linear(_ v: CGFloat) -> Double { v <= 0.03928 ? Double(v) / 12.92 : pow((Double(v) + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }

    // MARK: The years they lived

    /// One date where there is little room, the year he died (Abu, 2027-01-01: "having two dates is lowkey
    /// overwhelming so we should choose one"), and both of them on his own page, a loose birth as "about".
    func testOneDateInSmallPlacesAndBothOnHisOwnPage() throws {
        let narrator = { (tag: String) in try XCTUnwrap(QiraatProfiles.narrator(tag: tag)) }
        XCTAssertEqual(try narrator("").years, "d. 180 AH")
        XCTAssertEqual(try narrator("").lifespan, "90–180 AH (d. 796–97 CE)")
        XCTAssertEqual(try narrator(Settings.Riwayah.duri).years, "d. 246 AH")
        XCTAssertTrue(try narrator(Settings.Riwayah.duri).lifespan.hasPrefix("about 150–246 AH"))
        // "119 or 130" in the later handbooks, and in neither Ibn al-Jazari nor adh-Dhahabi: a loose one.
        XCTAssertTrue(try narrator(Settings.Riwayah.khallad).lifespan.hasPrefix("about 130–220 AH"))
        XCTAssertTrue(try narrator(Settings.Riwayah.ruways).lifespan.hasPrefix("d. 238 AH"))
        // Ibn al-Jazari and adh-Dhahabi both have him die in 292 at ninety-three. The page said 189.
        XCTAssertTrue(try narrator(Settings.Riwayah.idris).lifespan.hasPrefix("199–292 AH"))
        let hamzah = try XCTUnwrap(QiraatProfiles.master(id: Settings.Riwayah.hamzahTeacher))
        XCTAssertEqual(hamzah.years, "d. 156 AH")
        XCTAssertEqual(hamzah.lifespan, "80–156 AH (d. 773 CE)")
        XCTAssertEqual(hamzah.englishYears, "died 156 AH")
        let kisai = try XCTUnwrap(QiraatProfiles.master(id: Settings.Riwayah.kisaiTeacher))
        XCTAssertEqual(kisai.lifespan, "about 119–189 AH (d. 805 CE)")
        XCTAssertEqual(QiraatProfiles.age(born: kisai.bornAH, about: kisai.bornAbout, died: kisai.diedAH), 70)
        let asim = try XCTUnwrap(QiraatProfiles.master(id: Settings.Riwayah.asimTeacher))
        // He lived "ninety and some" and died in 130.
        let abuJafar = try XCTUnwrap(QiraatProfiles.master(id: Settings.Riwayah.abiJafarTeacher))
        XCTAssertEqual(abuJafar.lifespan, "about 35–130 AH (d. 748 CE)")
        XCTAssertEqual(QiraatProfiles.age(born: abuJafar.bornAH, about: abuJafar.bornAbout, died: abuJafar.diedAH), 95)
        XCTAssertEqual(asim.years, "d. 127 AH")
        XCTAssertEqual(asim.lifespan, "d. 127 AH (745 CE)")
        for tag in voices.map(\.tag) {
            let years = try narrator(tag).years
            XCTAssertFalse(years.contains("CE") || years.contains("–") || years.contains("c."), years)
        }
    }

    /// The picker sorts by the years it does not hold itself, so the two lists must agree; and nobody lived backwards.
    func testTheYearsAgreeWithThePickersOrder() {
        for master in Settings.Riwayah.teacherOrder.compactMap(QiraatProfiles.master(id:)) {
            XCTAssertEqual(Settings.Riwayah.teacherDiedAH[master.id], master.diedAH, master.id)
            if let born = master.bornAH { XCTAssertTrue((40...110).contains(master.diedAH - born), master.id) }
        }
        for option in Settings.Riwayah.allOptions {
            let narrator = QiraatProfiles.narrator(tag: option.tag)
            XCTAssertEqual(option.narratorDiedAH, narrator?.diedAH, option.tag)
            if let narrator, let born = narrator.bornAH { XCTAssertTrue((40...110).contains(narrator.diedAH - born), option.tag) }
        }
    }

    func testAHadithBookShowsItsCompilersYears() throws {
        let book = { (slug: String) in try XCTUnwrap(HadithCatalogBook.all.first { $0.slug == slug }) }
        XCTAssertEqual(try book("bukhari").eraDisplay, "194–256 AH / 810–870 CE")
        XCTAssertEqual(try book("muslim").eraDisplay, "about 204–261 AH / 820–875 CE")
        XCTAssertEqual(try book("bukhari").diedShort, "256 AH")
        // In a row or a tile: the year he died, and nothing of the other calendar.
        XCTAssertEqual(try book("bukhari").eraShort, "d. 256 AH")
        XCTAssertEqual(try book("mishkat_almasabih").eraShort, "d. about 741 AH")
        // No source gives al-Khatib at-Tabrizi's birth.
        XCTAssertEqual(try book("mishkat_almasabih").eraDisplay, "d. about 741 AH / 1340 CE")
        for book in HadithCatalogBook.all where book.era.hasPrefix("d. ") {
            guard let born = book.born, let died = HadithNumbers.died(book.era) else {
                XCTAssertEqual(book.slug, "mishkat_almasabih")
                continue
            }
            XCTAssertTrue((40...90).contains(died - born.hijri), book.slug)
            // A hijri year begins at about 621.6 + 0.9702 x the year, and ends a year later.
            let start = 621.577 + 0.970229 * Double(born.hijri)
            XCTAssertTrue(Double(born.ce) >= start.rounded(.down) && Double(born.ce) <= start + 0.98, "\(book.slug): \(born.ce), not in \(start)")
        }
    }

    func testIbnAlJazarisRoutes() {
        XCTAssertEqual(Set(QiraatNashr.routes.keys), Set(voices.map(\.tag)))
        // His totals under the narrators add up to two more than the sum he writes at the end; the page says both.
        XCTAssertEqual(QiraatNashr.routes.values.reduce(0, +), 982)
        XCTAssertEqual(QiraatNashr.total, 980)
        XCTAssertEqual(QiraatRoadsFan.bundles.reduce(0) { $0 + $1.count }, 982)
        // The fan runs from one edge to the other without two narrators overlapping.
        for (one, next) in zip(QiraatRoadsFan.bundles, QiraatRoadsFan.bundles.dropFirst()) { XCTAssertLessThan(one.to, next.from) }
    }

    func testTheCompanionsComeFromTheChains() {
        XCTAssertEqual(QiraatCompanionRibbons.companions.count, 13)
        for imam in QiraatRoster.imams {
            let drawn = Set(QiraatCompanionRibbons.flows.filter { $0.imam == imam.index }.map { QiraatCompanionRibbons.companions[$0.companion] })
            XCTAssertEqual(drawn, Set(QiraatIsnad.imamChains[imam.id]?.companions ?? []), imam.id)
            XCTAssertFalse(drawn.isEmpty, imam.id)
        }
    }

    // MARK: The words

    func testThePlacesAndWhatChangesThere() {
        let words = QiraatWordNumbers.make()
        // The reference's 1,634 and the two it leaves out (26:137, 41:44: `OWN_PLACES` in build_qiraat_variants.py).
        XCTAssertEqual(words.places.count, 1_636)
        XCTAssertEqual(words.ayahs, 1_411)
        XCTAssertEqual(words.ways, [2: 1_442, 3: 155, 4: 37, 5: 2])
        XCTAssertEqual(words.places.filter { Set($0.masks.filter { $0 != 0 }).count >= 5 || $0.readings.count == 5 }.map { "\($0.surah):\($0.ayah)" }, ["2:165", "6:139"])
        let kinds = Dictionary(grouping: words.places, by: \.kind).mapValues(\.count)
        XCTAssertEqual(kinds, [.vowel: 711, .dots: 272, .doubling: 237, .alef: 218, .letter: 103, .hamzah: 95])
        XCTAssertEqual(words.splits, [146, 420, 49, 159, 45, 223, 78, 171, 89, 62])
    }

    /// The words are written as the mushaf writes them, and its signs are not letters.
    func testTheMushafsSignsAreNotLetters() {
        let kinds: [([String], QiraatChangeKind)] = [
            (["مُوَلِّيهَا", "مُوَلَّىٰهَا"], .vowel), (["بِٱلۡغَدَوٰةِ", "بِٱلۡغُدۡوَةِ"], .vowel), (["وَثَمُودَاْ", "وَثَمُودٗا"], .vowel),
            (["مُتِمُّ نُورِهِۦ", "مُتِمّٞ نُّورَهُۥ"], .vowel), (["رَءُوفٞ", "رَؤُفٞ"], .vowel), (["هَيۡتَ لَكَ", "هَيۡتُ لَكَ"], .vowel),
            (["غَيَٰبَتِ", "غَيَٰبَٰتِ"], .alef), (["صَلَوٰتَكَ", "صَلَوَٰتِكَ"], .alef), (["فَأۡذَنُواْ", "فَـَٔاذِنُواْ"], .alef),
            (["وَطۡـٔٗا", "وِطَآءٗ"], .alef), (["إِلۡ يَاسِينَ", "ءَالِ يَاسِينَ"], .alef), (["مَٰلِكِ", "مَلِكِ"], .alef),
            (["وَنَـَٔا", "وَنَآءَ"], .hamzah), (["هُزُوٗا", "هُزُؤٗا"], .hamzah), (["ٱلۡبَرِيَّةِ", "ٱلۡبَرِيٓـَٔةِ"], .hamzah),
            (["لَا تَكَلَّمُ", "لَآ تَّكَلَّمُ"], .doubling), (["نُنشِزُهَا", "نُنشِرُهَا"], .dots), (["وَسَارِعُوٓاْ", "سَارِعُوٓاْ"], .letter),
        ]
        for (texts, kind) in kinds { XCTAssertEqual(QiraatChangeKind.between(texts), kind, texts.joined(separator: " / ")) }
    }

    /// A count on the page opens the places it counts (`QiraatPlaceSet`), so each list is as long as its
    /// figure (Abu, 2026-12-22: "let me actually see it").
    func testEveryListIsAsLongAsItsCount() {
        let words = QiraatWordNumbers.make()
        XCTAssertEqual(QiraatPlaceSet.all.places(in: words).count, words.places.count)
        for (ways, count) in words.ways {
            XCTAssertEqual(QiraatPlaceSet.browse(ways: ways, kind: nil).places(in: words).count, count, "\(ways) ways")
        }
        for kind in Set(words.places.map(\.kind)) {
            XCTAssertEqual(QiraatPlaceSet.browse(ways: nil, kind: kind).places(in: words).count,
                           words.places.filter { $0.kind == kind }.count)
        }
        for (index, count) in words.splits.enumerated() {
            XCTAssertEqual(QiraatPlaceSet.split(index + 1).places(in: words).count, count, "\(index + 1) against \(19 - index)")
        }
        // The alone figures count readings; a list holds each of their places once, those readings in colour.
        for voice in voices {
            let listed = QiraatPlaceSet.aloneVoice(voice.index).places(in: words)
            XCTAssertEqual(listed.reduce(0) { $0 + $1.aloneReadings(voice: voice.index).count }, words.aloneVoice[voice.index], voice.tag)
            XCTAssertTrue(listed.allSatisfy { QiraatPlaceSet.aloneVoice(voice.index).marked(in: $0)?.isEmpty == false }, voice.tag)
        }
        for imam in QiraatRoster.imams {
            let listed = QiraatPlaceSet.aloneImam(imam.index).places(in: words)
            XCTAssertEqual(listed.reduce(0) { $0 + $1.aloneReadings(imam: imam.index).count }, words.aloneImam[imam.index], imam.id)
        }
        // Two narrators part wherever both are named and they do not read alike.
        for a in voices.indices {
            for b in voices.indices where a < b {
                XCTAssertEqual(QiraatPlaceSet.part(a, b).places(in: words).count, words.named[a][b] - words.alike[a][b], "\(a) and \(b)")
            }
        }
    }

    func testEveryPlaceIsInTheMushafsOrder() {
        let places = QiraatWordNumbers.make().places
        for (one, next) in zip(places, places.dropFirst()) {
            XCTAssertTrue((one.surah, one.ayah) <= (next.surah, next.ayah), "\(one.surah):\(one.ayah)")
        }
    }

    func testWhatEachReadsAlone() {
        let words = QiraatWordNumbers.make()
        let imams: [String: Int] = [
            Settings.Riwayah.abiJafarTeacher: 104, Settings.Riwayah.yaqubTeacher: 79, Settings.Riwayah.ibnAmirTeacher: 67,
            Settings.Riwayah.abiAmrTeacher: 66, Settings.Riwayah.ibnKathirTeacher: 57, Settings.Riwayah.hamzahTeacher: 42,
            Settings.Riwayah.kisaiTeacher: 36, Settings.Riwayah.nafiTeacher: 29, Settings.Riwayah.asimTeacher: 23,
        ]
        for (id, count) in imams { XCTAssertEqual(words.aloneImam[imam(id)], count, id) }
        let narrators: [String: Int] = [
            Settings.Riwayah.shubah: 55, Settings.Riwayah.hafsTag: 51, Settings.Riwayah.hisham: 35, Settings.Riwayah.ruways: 27,
            Settings.Riwayah.qunbul: 14, Settings.Riwayah.buzzi: 14, Settings.Riwayah.rawh: 8, Settings.Riwayah.ibnDhakwan: 10,
            Settings.Riwayah.ibnWardan: 3,
        ]
        for (tag, count) in narrators { XCTAssertEqual(words.aloneVoice[voice(tag)], count, tag) }
        // Khalaf al-Ashir chose within the readings of Kufah: with both his narrators he stands alone nowhere.
        let khalaf = QiraatRoster.imams[9]
        XCTAssertEqual(words.aloneImam[khalaf.index], 0)
        let one = words.places.filter { place in
            khalaf.voices.contains { voice in
                place.masks[voice.index] != 0 && place.masks.indices.allSatisfy { $0 == voice.index || place.masks[$0] & place.masks[voice.index] == 0 }
            }
        }
        // His narrator Idris has one, with the ya and the kasrah.
        XCTAssertEqual(one.map { "\($0.surah):\($0.ayah)" }, ["8:59"])
    }

    func testWhoReadsClosest() {
        let words = QiraatWordNumbers.make()
        func percent(_ a: String, _ b: String) -> Int { Int((words.imamShare(imam(a), imam(b)) * 100).rounded()) }
        XCTAssertEqual(percent(Settings.Riwayah.hamzahTeacher, Settings.Riwayah.kisaiTeacher), 85)
        XCTAssertEqual(percent(Settings.Riwayah.nafiTeacher, Settings.Riwayah.abiJafarTeacher), 78)
        XCTAssertEqual(percent(Settings.Riwayah.ibnKathirTeacher, Settings.Riwayah.abiAmrTeacher), 77)
        XCTAssertEqual(percent(Settings.Riwayah.abiAmrTeacher, Settings.Riwayah.yaqubTeacher), 72)
        XCTAssertEqual(Int((words.share(voice(Settings.Riwayah.hafsTag), voice(Settings.Riwayah.shubah)) * 100).rounded()), 76)
        for a in voices.indices { for b in voices.indices { XCTAssertEqual(words.share(a, b), words.share(b, a), accuracy: 1e-9) } }
        // The sky is laid out round its middle, and no two of the twenty stand on one another.
        XCTAssertEqual(words.sky.count, 20)
        for (index, point) in words.sky.enumerated() {
            XCTAssertLessThanOrEqual(hypot(point.x, point.y), 0.6)
            for other in words.sky.dropFirst(index + 1) { XCTAssertGreaterThan(hypot(point.x - other.x, point.y - other.y), 0.02) }
        }
    }

    /// What changes, told from two spellings.
    func testTheKindsOfChange() {
        XCTAssertEqual(QiraatChangeKind.between(["تَعۡمَلُونَ", "يَعۡمَلُونَ"]), .dots)
        XCTAssertEqual(QiraatChangeKind.between(["يَكۡذِبُونَ", "يُكَذِّبُونَ"]), .doubling)
        XCTAssertEqual(QiraatChangeKind.between(["مَٰلِكِ", "مَلِكِ"]), .alef)
        XCTAssertEqual(QiraatChangeKind.between(["وَقَالُوا", "قَالُوا"]), .letter)
        XCTAssertEqual(QiraatChangeKind.between(["يَحۡسَبُ", "يَحۡسِبُ"]), .vowel)
    }

    // MARK: The sounds

    func testTheLongVowelCoversAllTwentyOnce() {
        let tags = QiraatMaddLengths.holds(.munfasil, voices.map(\.tag)).flatMap(\.tags)
        XCTAssertEqual(tags.count, 20)
        XCTAssertEqual(Set(tags), Set(voices.map(\.tag)))
    }

    func testTheStepBetweenSurahsCoversAllTwentyOnce() {
        let tags = QiraatSurahBridges.always + QiraatSurahBridges.straight + QiraatSurahBridges.free
        XCTAssertEqual(tags.count, 20)
        XCTAssertEqual(Set(tags), Set(voices.map(\.tag)))
    }

    func testEveryPrintButHafssHasAWindow() {
        let sounds = QiraatSoundNumbers.make()
        XCTAssertEqual(sounds.windows.count, 19)
        for window in sounds.windows { XCTAssertFalse(window.panes.isEmpty, window.id) }
        XCTAssertEqual(Set(QiraatSoundNumbers.leanMarks.keys), Set(voices.map(\.tag)))
    }

    /// Every place gives each of the twenty a reading, and only one. Eight places once left a narrator out
    /// (nobody was named for Hafs himself at 25:38, 25:75, 27:93 and 104:9), and the pages went quiet there.
    func testEveryPlaceNamesAllTwenty() {
        for place in QiraatWordNumbers.make().places {
            for voice in voices { XCTAssertEqual(place.masks[voice.index].nonzeroBitCount, 1, "\(place.surah):\(place.ayah) \(voice.tag)") }
        }
    }

    /// Who reads what, where the source had it wrong and the printed mushafs settled it (2026-12-23).
    func testTheCorrectedReaders() {
        func text(_ surah: Int, _ ayah: Int, _ tag: String, place: Int = 0) -> String? {
            let store = QiraatVariantsStore.shared
            return store.reading(in: store.junctures(surah: surah, ayah: ayah)[place], followedBy: tag)?.text
        }
        typealias R = Settings.Riwayah
        XCTAssertEqual(text(24, 6, R.hafsTag), text(24, 6, R.khalaf))
        XCTAssertEqual(text(24, 6, R.shubah), text(24, 6, R.warsh))
        XCTAssertNotEqual(text(24, 6, R.hafsTag), text(24, 6, R.shubah))
        XCTAssertEqual(text(18, 86, R.hisham), text(18, 86, R.shubah))
        XCTAssertNotEqual(text(18, 86, R.hisham), text(18, 86, R.qunbul))
        XCTAssertNotEqual(text(63, 5, R.ruways), text(63, 5, R.rawh))
        XCTAssertEqual(text(63, 5, R.rawh), text(63, 5, R.warsh))
        XCTAssertNotEqual(text(7, 44, R.buzzi, place: 1), text(7, 44, R.qunbul, place: 1))
        XCTAssertNotNil(text(25, 75, R.hafsTag))
    }

    // MARK: The counts

    func testTheCountsOfTheTexts() {
        let counts = QiraatCountNumbers.make()
        func total(_ tag: String) -> Int? { counts.lines.first { $0.voices.contains(voice(tag)) }?.total }
        XCTAssertEqual(total(Settings.Riwayah.hafsTag), 6_236)
        XCTAssertEqual(total(Settings.Riwayah.hisham), 6_226)
        XCTAssertEqual(total(Settings.Riwayah.buzzi), 6_220)
        XCTAssertEqual(total(Settings.Riwayah.duri), 6_217)
        XCTAssertEqual(total(Settings.Riwayah.warsh), 6_214)
        XCTAssertEqual(total(Settings.Riwayah.ibnWardan), 6_214)
        XCTAssertEqual(total(Settings.Riwayah.rawh), 6_206)
        XCTAssertEqual(total(Settings.Riwayah.ruways), 6_204)
        XCTAssertEqual(counts.surahsAlike, 45)
        for line in counts.lines { XCTAssertEqual(line.drift.last, line.total - 6_236, line.id) }
        XCTAssertEqual(counts.lines.flatMap(\.voices).sorted(), Array(0..<20))
    }

    /// A pillar's words belong to the riwayah it is coloured and named for: its ayahs, from Riwaayah
    /// Statistics, are the ayahs of that riwayah's own page table.
    func testThePillarsStandUnderTheirOwnNames() {
        let counts = QiraatCountNumbers.make()
        XCTAssertEqual(counts.texts.count, 20)
        for text in counts.texts {
            XCTAssertEqual(text.ayahs, counts.lines.first { $0.voices.contains(text.voice.index) }?.total, text.voice.id)
        }
        XCTAssertEqual(counts.texts.map(\.words).min(), 77_430)
        XCTAssertEqual(counts.texts.map(\.words).max(), 77_435)
    }

    // MARK: The explorer's pictures

    private func sites(_ surah: Int, _ ayah: Int, everyDifference: Bool = false) async -> [QiraatSite] {
        let quranData = QuranData.shared
        await quranData.waitUntilLoaded()
        _ = await quranData.qiraatTexts()
        return await QiraatPlaceBuilder.build(surah: surah, hafsAyah: ayah, tags: voices.map(\.tag).filter { !$0.isEmpty },
                                              everyDifference: everyDifference, quranData: quranData, annotate: false).sites
    }

    private func table(_ words: String...) -> QiraatLetterTable? {
        QiraatLetterTable(words.enumerated().map { QiraatSiteReading(id: $0.offset, text: $0.element, fontTag: "", tags: ["\($0.offset)"], letters: [], notes: []) },
                          names: { $0.tags.joined() }, face: { _ in "" })
    }

    private func notes(_ table: QiraatLetterTable?) -> [[[String]?]] {
        guard let table else { return [] }
        return table.changed.sorted().map { column in table.rows.map { $0.cells[column]?.notes } }
    }

    /// A word whose letters all stand, with other vowels on them, is a real difference: these places once
    /// said nobody differed, though the readings table lists the word.
    @MainActor
    func testRealDifferencesIncludeWordsThatChangeInTheirVowels() async {
        for (surah, ayah) in [(2, 10), (2, 37), (11, 40)] {
            let found = await sites(surah, ayah)
            XCTAssertFalse(found.isEmpty, "\(surah):\(ayah)")
        }
        let tags = voices.map(\.tag).filter { !$0.isEmpty }
        let table = QiraatWordNumbers.make()
        var outside: [String] = []
        for place in Set(table.places.map { $0.surah * 1_000 + $0.ayah }).sorted() {
            let (surah, ayah) = (place / 1_000, place % 1_000)
            if QiraatPlacesStore.shared.differing(surah: surah, ayah: ayah, tags: tags, tier: .real).isEmpty { outside.append("\(surah):\(ayah)") }
        }
        // What the printed texts write one way though the table lists two. 106:1 left this list on 2026-12-24:
        // Abu Jafar's two texts had لِإِيلَٰفِ as Hafs has it, and now read لِاْيلَٰفِ as his page and the table do. 10:78 left
        // it on 2026-12-29: a hamzah eased inside a word counts (as-Susi's and Abu Jafar's أَجِيتَنَا).
        XCTAssertEqual(outside, ["55:74"])
    }

    /// Whoever leans a vowel is never listed as reading the word exactly as Hafs does, and nobody is left out.
    @MainActor
    func testALeanedVowelHasALineOfItsOwn() async {
        let found = await sites(2, 51)
        guard let word = found.first(where: { $0.readings.contains { $0.text.contains("وَعَدۡنَا") } }) else { return XCTFail("2:51") }
        let hafs = word.readings.first { $0.tags.contains("") }
        XCTAssertNotNil(hafs)
        for tag in [Settings.Riwayah.khalaf, Settings.Riwayah.khallad, Settings.Riwayah.warsh] { XCTAssertFalse(hafs?.tags.contains(tag) ?? true, tag) }
        for site in found { XCTAssertEqual(Set(site.readings.flatMap(\.tags)), Set(voices.map(\.tag))) }
    }

    func testTheThreadsShareASkeletonOnlyWhereTheLettersAreTheSame() {
        XCTAssertNotNil(QiraatThreadsModel.skeleton(["تَعۡمَلُونَ", "يَعۡمَلُونَ"]))
        XCTAssertNotNil(QiraatThreadsModel.skeleton(["يَكۡذِبُونَ", "يُكَذِّبُونَ"]))
        XCTAssertNil(QiraatThreadsModel.skeleton(["وَقَالُوا", "قَالُوا"]))
    }

    func testTheLetterTableNamesWhatChanges() {
        XCTAssertEqual(notes(table("مَٰلِكِ", "مَلِكِ")), [[["Alif"], nil]])
        XCTAssertEqual(notes(table("يَكۡذِبُونَ", "يُكَذِّبُونَ")), [[["Fatḥah"], ["Ḍammah"]], [["Sukūn"], ["Fatḥah"]], [["Kasrah"], ["Shaddah", "Kasrah"]]])
        XCTAssertEqual(notes(table("تَعۡمَلُونَ", "يَعۡمَلُونَ")), [[["Tāʾ"], ["Yāʾ"]]])
        // The same word written two ways by two prints has nothing to set out.
        XCTAssertNil(table("ٱلنَّاسِ", "اَ۬لنَّاسِ"))
    }

    /// One dot, several jobs: a leaned vowel, a softened hamzah, a clipped vowel, the start of a joined word.
    func testWhatEachDotSays() {
        func dots(_ word: String) -> [UInt32] { QiraatLetters.letters(of: word).compactMap(\.dot) }
        XCTAssertEqual(dots("مُوسٜىٰ"), [QiraatLetters.Sign.lean])
        XCTAssertEqual(dots("مُوس۪ىٰ"), [QiraatLetters.Sign.slightLean])
        XCTAssertEqual(dots("طُغۡيٰٜنِهِمۡ"), [QiraatLetters.Sign.lean])
        XCTAssertEqual(dots("وَأَرٜنَا"), [QiraatLetters.Sign.clipped])
        XCTAssertEqual(dots("ا۪ن"), [QiraatLetters.Sign.softened])
        XCTAssertEqual(dots("ا۪ىٰتِنَا"), [])
        XCTAssertEqual(dots("اَ۪لۡحَمۡدُ"), [])
        XCTAssertEqual(dots("س۬يٓءَ"), [QiraatLetters.Sign.rounded])
        XCTAssertEqual(dots("تَأۡمَ۬نَّا"), [QiraatLetters.Sign.rounded])
        XCTAssertEqual(dots("يَه۬دِّيٓ"), [QiraatLetters.Sign.clipped])
        XCTAssertEqual(dots("عِوَجَاۜ"), [QiraatLetters.Sign.held])
        XCTAssertEqual(dots("صِۜرَٰطَ"), [QiraatLetters.Sign.asSeen])
    }

    /// Two prints that spell a word two ways read it one way, and then it is no difference at all.
    func testAWordSpelledTwoWaysHasOneSound() {
        for (one, other) in [("أَوَ لَا", "أَوَلَا"), ("ضُحَىٰهَا", "ضُحَيٰهَا"), ("ٱلنَّاسِ", "اَ۬لنَّاسِ"), ("لَآ", "لَا"), ("عَلِيمٌ", "عَلِيمٞ"),
                             ("مَّوَدَّةَۢ", "مَّوَدَّةٗ")] {
            XCTAssertEqual(QiraatLetters.sound(one), QiraatLetters.sound(other), "\(one) \(other)")
        }
        for (one, other) in [("أَنَا۠", "أَنَآ"), ("يَسۡتَٰٔذِنُكَ", "يَسۡتَٰذِنُكَ"), ("مَٰلِكِ", "مَلِكِ"), ("مُوسَىٰ", "مُوسٜىٰ"), ("مَّوَدَّةَ", "مَّوَدَّةَۢ")] {
            XCTAssertNotEqual(QiraatLetters.sound(one), QiraatLetters.sound(other), "\(one) \(other)")
        }
    }

    /// What a print colours and does not write is said in words, and only where the rules settle what it is.
    func testWhatAPrintOnlyColours() {
        XCTAssertEqual(QiraatLetters.Unwritten(word: "قِيلَ", next: "لَهُمۡ"), .ishmam)
        XCTAssertEqual(QiraatLetters.Unwritten(word: "وَسِيقَ", next: "ٱلَّذِينَ"), .ishmam)
        XCTAssertEqual(QiraatLetters.Unwritten(word: "وَجِاْيٓءَ", next: "بِٱلنَّبِيِّـۧنَ"), .ishmam)
        XCTAssertEqual(QiraatLetters.Unwritten(word: "أَئِمَّةَ", next: "ٱلۡكُفۡرِ"), .softened)
        XCTAssertEqual(QiraatLetters.Unwritten(word: "مَّحۡظُورًا", next: "ٱنظُرۡ"), .joined)
        XCTAssertEqual(QiraatLetters.Unwritten(word: "عَلِيمٌۖ", next: "إِذۡ", opensAyah: true), .carried)
        XCTAssertNil(QiraatLetters.Unwritten(word: "عَلِيمٌۖ", next: "إِذۡ"), "inside an ayah the next word says it")
        XCTAssertNil(QiraatLetters.Unwritten(word: "مَّحۡظُورًا", next: "قُلۡ"))
        XCTAssertNil(QiraatLetters.Unwritten(word: "رَبِّ", next: "ٱلۡعَٰلَمِينَ"))
        for sound in [QiraatLetters.Unwritten.ishmam, .joined] {
            let word = sound == .ishmam ? "قِيلَ" : "مَّحۡظُورًا"
            XCTAssertNotEqual(sound.sound(word), QiraatLetters.sound(word))
        }
    }

    /// The long alef of 91:1 is written with a dotted ya by four riwayat: that is their spelling, and they
    /// belong with Hafs. The riwayat that lean it have lines of their own.
    @MainActor
    func testSpellingAloneIsNotALineOfItsOwn() async {
        for site in await sites(91, 1) {
            let sounds = site.readings.map(\.sound)
            XCTAssertEqual(Set(sounds).count, sounds.count)
            XCTAssertTrue(site.readings.first { $0.tags.contains("") }?.tags.contains(Settings.Riwayah.qaloon) ?? false)
        }
    }

    func testByWhatChangesWalksForwardAndAround() {
        let places = QiraatKindPlaces.make(tags: voices.map(\.tag), pair: false, everyDifference: false)
        for kind in QiraatChangeKind.allCases {
            let ayahs = places.ayahs[kind] ?? []
            XCTAssertFalse(ayahs.isEmpty, "\(kind)")
            XCTAssertEqual(ayahs, ayahs.sorted(), "\(kind)")
            XCTAssertEqual(places.next(kind, after: -1), ayahs.first, "\(kind)")
            XCTAssertEqual(places.next(kind, after: ayahs[0]), ayahs.dropFirst().first ?? ayahs.first, "\(kind)")
            XCTAssertEqual(places.next(kind, after: 6_235), ayahs.first, "\(kind)")
        }
    }

    /// A pause sign is one character with the letter under it, and a changed word that carries one was asked
    /// to be coloured up to the sign and stayed plain. The sign itself is never coloured.
    func testAChangedWordAtAPauseKeepsItsColour() {
        let text = "دَآئِرَةُ ٱلسَّوۡءِۖ وَغَضِبَ"
        let tokens = QiraatWordDiff.tokens(of: text)
        func coloured(_ string: AttributedString) -> String {
            string.runs.filter { $0.foregroundColor == .red }.map { String(string.unicodeScalars[$0.range].reduce(into: String.UnicodeScalarView()) { $0.append($1) }) }.joined(separator: "|")
        }
        XCTAssertEqual(coloured(QiraatTint.attributed(text, tokens: tokens, spec: .init(words: [1]), base: .black, tint: .red)), "ٱلسَّوۡءِ")
        let letters = (text as NSString).range(of: "سَّوۡءِ", options: .literal)
        XCTAssertEqual(coloured(QiraatTint.attributed(text, tokens: tokens, spec: .init(letters: [letters]), base: .black, tint: .red)), "سَّوۡءِ")
    }

    /// A lean runs through a whole reading and earns a word no card, whatever letter the print writes under it
    /// (Abu Amr's ٱلۡمَوۡت۪يٰ has a dotted ya); only where the readings table lists the lean itself does it count.
    @MainActor
    func testALeanAloneIsNoPlace() async {
        XCTAssertTrue(QiraatLetters.sameButForALean("ٱلۡمَوۡتَىٰ", "اُ۬لۡمَوۡت۪يٰ"))
        XCTAssertTrue(QiraatLetters.sameButForALean("مُوسَىٰ", "مُوسٜىٰ"))
        XCTAssertFalse(QiraatLetters.sameButForALean("مَجۡر۪ىٰهَا", "مُجۡر۪ىٰهَا"))
        XCTAssertFalse(QiraatLetters.sameButForALean("سِحۡرَانِ", "سَٰحِرَانِ"))

        let tags = voices.map(\.tag).filter { !$0.isEmpty }
        // 2:53 has only Musa's name in it and what Warsh joins; 2:55 his name and a hamzah as-Susi eases (نُّومِنَ),
        // which is a place; 7:57 the winds, and the dead whom Abu Amr leans.
        let baqarah = QiraatPlacesStore.shared.variantAyahs(surah: 2, tags: tags, tier: .real)
        XCTAssertFalse(baqarah.contains(53))
        let musa = await sites(2, 55)
        XCTAssertFalse(musa.contains { site in site.readings.contains { $0.text.contains("مُوس") } })
        let winds = await sites(7, 57)
        XCTAssertFalse(winds.contains { site in site.readings.contains { $0.text.contains("مَوۡت") } }, "the dead, whom Abu Amr leans, are no place")
        // Abu Amr's first أَعۡمَىٰ, which the table gives a meaning of its own.
        // Beside it فَهۡوَ, and Warsh's ٱلَاخِرَةِ, whose hamzah is inside the written word.
        let blind = await sites(17, 72)
        XCTAssertEqual(blind.count, 3)
        XCTAssertTrue(blind.first?.readings.contains { $0.tags.contains(Settings.Riwayah.duri) && !$0.tags.contains("") } ?? false)
    }

    /// A place the index counts shows a card: 57 of them, nearly all Warsh's, once said a riwayah differed and
    /// had nothing to show for it (a direction mark in his text, a tanween coloured at the end of an ayah).
    @MainActor
    func testEveryPlaceHasACard() async {
        let tags = voices.map(\.tag).filter { !$0.isEmpty }
        for surah in [33, 66, 78, 88, 100, 106] {
            for every in [false, true] {
                for ayah in QiraatPlacesStore.shared.variantAyahs(surah: surah, tags: tags, tier: every ? .sounds : .real) {
                    let found = await sites(surah, ayah, everyDifference: every)
                    XCTAssertFalse(found.isEmpty, "\(surah):\(ayah) \(every)")
                }
            }
        }
        let joined = await sites(88, 16, everyDifference: true)
        // Its first word, its waw doubled from the ayah before, is Khalaf's: a merging with no hum.
        XCTAssertEqual(joined.last?.readings.last?.notes.first?.key, QiraatLetters.Unwritten.carried.rawValue)
    }

    func testEveryPairOfRiwayatHasADot() {
        let (dots, least) = QiraatPairDots.dots(QiraatWordNumbers.make())
        XCTAssertEqual(dots.count, 190)
        XCTAssertTrue((0...1).contains(least))
        // Two imams with no Companion in common would leave the picture of their chains empty.
        for first in QiraatRoster.imams { for second in QiraatRoster.imams where first.index < second.index {
            XCTAssertFalse(QiraatPairChains.links(first, second).isEmpty, "\(first.id) \(second.id)")
        } }
    }
}
#endif
