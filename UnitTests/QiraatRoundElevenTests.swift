import XCTest
@testable import iPhone

/// The third tab of the differences, the meaning beside every reading, another print's word in Hafs's signs, and the
/// question asked before a surah plays in another riwayah (2027-01-01).
@MainActor
final class QiraatRoundElevenTests: XCTestCase {
    private var data: QuranData { .shared }
    private let tags = Settings.Riwayah.allOptions.map(\.tag).filter { !$0.isEmpty }

    override func setUp() async throws { await QuranData.shared.waitUntilCoreLoaded() }

    private func words(_ surah: Int, _ ayah: Int, _ tag: String) -> [String] {
        WordTokens.tokens(in: data.ayah(surah: surah, ayah: ayah)?.rawArabicText(surahId: surah, qiraahOverride: tag) ?? "")
    }

    // MARK: Real, Every Sound, Every Mark

    func testEachTabHoldsTheOneBeforeIt() {
        let store = QiraatPlacesStore.shared
        var grows = false
        for surah in [1, 2, 18, 36, 93, 112] {
            let real = Set(store.variantAyahs(surah: surah, tags: tags, tier: .real))
            let sounds = Set(store.variantAyahs(surah: surah, tags: tags, tier: .sounds))
            let marks = Set(store.variantAyahs(surah: surah, tags: tags, tier: .marks))
            XCTAssertTrue(real.isSubset(of: sounds), "\(surah)")
            XCTAssertTrue(sounds.isSubset(of: marks), "\(surah)")
            if marks.count > sounds.count { grows = true }
        }
        XCTAssertTrue(grows, "the third tab adds nothing")
    }

    /// At 20:88 Abu Amr's ayah ends inside the Hafs one. Two stretches of it overlapped, one without its last two words,
    /// and the index took either, by chance: once it said that two words were missing from his text.
    func testAnAyahEndedInsideAnotherHasOneAnswer() {
        for tag in [Settings.Riwayah.duri, Settings.Riwayah.susi] {
            let words = QiraatPlacesStore.compute(surah: 20, tag: tag, quranData: data)[88]
            XCTAssertEqual(words?.filter { $0 != QiraatChange.spelledOnly }, [-11], "\(tag): Musa's leaned vowel alone")
            let whole = QiraahAyahResolver.resolve(surahNumber: 20, ayahNumber: 88, anchorHafsAyah: 88, optionTag: tag, clean: false)?.text ?? ""
            // Letter for letter: his print has a pause mark on it, which to Swift makes its last letter another.
            XCTAssertNotNil(whole.range(of: "فَنَسِيَ", options: .literal), "\(tag): \(whole)")
        }
    }

    func testASignedListCountsByItsTab() {
        XCTAssertTrue(QiraatPlacesStore.counts([3], tier: .real))
        XCTAssertFalse(QiraatPlacesStore.counts([-4], tier: .real))
        XCTAssertTrue(QiraatPlacesStore.counts([-4], tier: .sounds))
        XCTAssertFalse(QiraatPlacesStore.counts([QiraatChange.spelledOnly], tier: .sounds))
        XCTAssertTrue(QiraatPlacesStore.counts([QiraatChange.spelledOnly], tier: .marks))
        XCTAssertEqual(QiraatPlacesStore.wordIndices([2, -4, QiraatChange.spelledOnly], everyDifference: true), [2, 3])
    }

    /// The middle tab is about sound: a joining alif with a small saad in one print and a dot in another is no
    /// difference there, and a vowel that leans or a joined meem still is.
    func testTheWritingOfAJoiningAlifIsNoSound() async {
        let warsh = Settings.Riwayah.warsh
        let fatihah = await QiraatPlaceBuilder.build(surah: 1, hafsAyah: 2, tags: [warsh], everyDifference: true, quranData: data)
        XCTAssertTrue(fatihah.sites.isEmpty, "\(fatihah.sites.map(\.range))")
        XCTAssertFalse(fatihah.spellings.isEmpty, "the last tab lists what the prints write another way")
        let joined = await QiraatPlaceBuilder.build(surah: 1, hafsAyah: 7, tags: [Settings.Riwayah.buzzi], everyDifference: true, quranData: data)
        XCTAssertFalse(joined.sites.isEmpty, "the joined meem of عليهم")
    }

    // MARK: What it means

    /// Every place the app lists says what its words mean, without a tap.
    func testEveryListedPlaceSaysWhatItMeans() {
        let places = QiraatWordNumbers.make().places
        XCTAssertGreaterThan(places.count, 1_000)
        for place in places {
            XCTAssertTrue(place.oneMeaning != nil || (place.english.count == place.readings.count && !place.english.contains("")),
                          "\(place.surah):\(place.ayah) \(place.english)")
        }
    }

    // MARK: Another print's word in Hafs's signs

    func testAnotherPrintsWordInHafsSigns() {
        // ٱلۡحَمۡدُ: Warsh's print opens it with a dotted alif. It is his first ayah: he does not count the basmalah.
        let hamd = (own: words(1, 1, Settings.Riwayah.warsh)[0], hafs: words(1, 2, "")[0])
        XCTAssertNotEqual(hamd.own, hamd.hafs)
        XCTAssertEqual(QiraatLetters.hafsWriting(hamd.own, hafs: hamd.hafs).text.unicodeScalars.first, "\u{0671}")
        XCTAssertTrue(QiraatLetters.soundsAs(hamd.own, hamd.hafs))
        // عَلَيۡهِمُۥ with its meem joined is not Hafs's word, and says so.
        let bazzi = words(1, 7, Settings.Riwayah.buzzi)
        if let meem = bazzi.firstIndex(where: { $0.contains("\u{06E5}") }) {
            XCTAssertFalse(QiraatLetters.soundsAs(bazzi[meem], "عَلَيۡهِمۡ"))
        } else {
            XCTFail("no joined meem in \(bazzi)")
        }
    }

    /// Wherever a word is Hafs's own to the ear, its simple writing and its English letters are Hafs's too.
    func testAWordHeardAsHafsIsSimplifiedAsHafs() {
        var compared = 0, apart: [String] = []
        for tag in [Settings.Riwayah.warsh, Settings.Riwayah.qaloon, Settings.Riwayah.buzzi, Settings.Riwayah.duri] {
            for surah in [1, 2, 36, 78] {
                // Each of his ayahs beside the Hafs one it stands for, whatever number it has.
                for (number, span) in QiraahComparison.alignment(surahID: surah, tag: tag, quranData: data)?.hafsRangeForRiwayah ?? [:] where span.count == 1 && number < 60 {
                    let ayah = span.lowerBound
                    let own = words(surah, number, tag), hafs = words(surah, ayah, "")
                    guard own.count == hafs.count else { continue }
                    for (mine, his) in zip(own, hafs) where QiraatLetters.sound(mine) == QiraatLetters.sound(his) {
                        compared += 1
                        let written = QiraatLetters.hafsWriting(mine, hafs: his).text
                        if WordSimplifier.latin(written, context: .keepGoing(nil)) != WordSimplifier.latin(his, context: .keepGoing(nil)) {
                            apart.append("\(tag) \(surah):\(ayah) \(mine) \(written) \(his)")
                        }
                    }
                }
            }
        }
        XCTAssertGreaterThan(compared, 1_000)
        // Hamzah seats: a handful in the whole Quran.
        XCTAssertLessThan(Double(apart.count), Double(compared) * 0.005, apart.prefix(12).joined(separator: "\n"))
    }

    func testAWordsOwnOpeningVowel() {
        XCTAssertEqual(QiraatLetters.startVowel(of: "ا\u{06EC}لۡحَمۡدُ"), nil, "a dot with no vowel on the alif is a joined one")
        XCTAssertNil(QiraatLetters.startVowel(of: "بِسۡمِ"))
    }

    // MARK: The comparison's kept contents

    func testKeptContentsAskForWhatIsNotKeptYet() {
        let contents = ComparisonContents()
        contents.open("a")
        var made = 0
        let make: () -> String? = { made += 1; return made == 1 ? nil : "x" }
        // A name not kept yet was read as a kept nil, and every riwayah said "Unavailable" (2027-01-01).
        XCTAssertNil(contents.kept("row", make))
        XCTAssertEqual(made, 1)
        XCTAssertEqual(contents.kept("other", make), "x")
        XCTAssertEqual(contents.kept("other", make), "x")
        XCTAssertEqual(made, 2)
        contents.open("b")
        XCTAssertEqual(contents.kept("other", { "y" }), "y")
    }

    // MARK: The voice and the text

    func testTheQuestionComesOnlyWhereVoiceAndTextPart() {
        let warsh = Settings.Riwayah.warsh, offered = ["", warsh]
        XCTAssertNil(RiwayahQuestion.mismatch(reciterQiraah: nil, text: Settings.Riwayah.hafsTag, offered: offered))
        XCTAssertNil(RiwayahQuestion.mismatch(reciterQiraah: "", text: "", offered: offered))
        XCTAssertNil(RiwayahQuestion.mismatch(reciterQiraah: warsh, text: warsh, offered: offered))
        XCTAssertEqual(RiwayahQuestion.mismatch(reciterQiraah: warsh, text: "", offered: offered),
                       .init(text: Settings.Riwayah.canonicalTag(""), recited: Settings.Riwayah.canonicalTag(warsh), canSwitch: true))
        // Beta text off: it says so, and offers no switch.
        XCTAssertEqual(RiwayahQuestion.mismatch(reciterQiraah: Settings.Riwayah.khalaf, text: "", offered: offered)?.canSwitch, false)
        // Every reciter's riwayah is one the app knows by that tag.
        for reciter in reciters where reciter.qiraah?.isEmpty == false {
            XCTAssertNotNil(Settings.Riwayah.optionByTag[Settings.Riwayah.canonicalTag(reciter.qiraah ?? "")], reciter.name)
        }
    }
}
