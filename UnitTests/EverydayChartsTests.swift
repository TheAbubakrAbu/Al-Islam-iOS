import XCTest
import SwiftUI
@testable import iPhone

/// The charts on the everyday screens (2026-12-22): the calculation methods, the planner's road and pages, a
/// root's spread, the traveling and flight pictures, the medals, the small phones on the tips, and Storage.
final class EverydayChartsTests: XCTestCase {
    private var calendar: Calendar { .current }
    private func day(_ days: Int, from date: Date) -> Date { calendar.date(byAdding: .day, value: days, to: calendar.startOfDay(for: date))! }

    // MARK: The planner

    private func plan(started ago: Int, lasting days: Int, history: [String: Int] = [:], now: Date) -> QuranPlan {
        QuranPlan(startDate: day(-ago, from: now), endDate: day(days - ago - 1, from: now), ayahsPerDay: nil, dayKey: QuranPlan.dayKey(for: now),
                  dayStartCompleted: 0, startCompleted: 0, completedDate: nil, history: history)
    }

    /// Pages counted one for one with ayahs, so the numbers here can be read.
    private func length(_ total: Int, read: Int) -> KhatmLength {
        KhatmLength(total: Double(total), begun: 0, completed: Double(read), at: { Double($0) })
    }

    /// The plan's line runs from its first morning to the end of its last day, and the reading ends at now.
    func testTheRoadBeginsAndEndsWhereThePlanDoes() throws {
        let now = Date()
        let history = Dictionary(uniqueKeysWithValues: (1...9).map { (QuranPlan.dayKey(for: day(-$0, from: now)), 100) })
        let lines = KhatmRoad.lines(plan: plan(started: 10, lasting: 60, history: history, now: now), length: length(6236, read: 1050), completed: 1050, doneToday: 50, now: now)
        XCTAssertEqual(lines.planned.first?.pages, 0)
        XCTAssertEqual(lines.planned.last?.pages, 6236)
        XCTAssertEqual(lines.planned.last?.date, day(50, from: now))
        XCTAssertEqual(lines.perDay, 6236.0 / 60, accuracy: 0.01)
        XCTAssertEqual(lines.walked.last?.pages, 1050)
        XCTAssertEqual(lines.walked.first?.pages, 0)
        XCTAssertEqual(lines.walked, lines.walked.sorted { $0.date < $1.date })
        for (before, after) in zip(lines.walked, lines.walked.dropFirst()) { XCTAssertLessThanOrEqual(before.pages, after.pages) }
        XCTAssertEqual(lines.walked.first { $0.date == day(0, from: now) }?.pages, 1000, "this morning is what stands less today's")
        XCTAssertNotNil(lines.arrives)
    }

    func testTheRoadSaysAheadAndBehind() {
        let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: Date())!
        let plan = plan(started: 10, lasting: 100, now: noon)
        func ahead(_ completed: Int) -> Double { KhatmRoad.lines(plan: plan, length: length(1000, read: completed), completed: completed, doneToday: 0, now: noon).daysAhead }
        // Ten days gone at ten a day: a hundred are owed, and today's ten are not late until tonight.
        XCTAssertEqual(ahead(100), 0, accuracy: 0.01)
        XCTAssertEqual(ahead(110), 0, accuracy: 0.01)
        XCTAssertEqual(ahead(105), 0, accuracy: 0.01, "half of today's part is on the plan, not ahead of it")
        XCTAssertEqual(ahead(140), 3, accuracy: 0.01)
        XCTAssertEqual(ahead(70), -3, accuracy: 0.01)
    }

    /// One good morning does not promise the end of the week.
    func testANewPlanPromisesNoFinish() {
        let now = Date()
        let lines = KhatmRoad.lines(plan: plan(started: 1, lasting: 30, now: now), length: length(6236, read: 900), completed: 900, doneToday: 900, now: now)
        XCTAssertNil(lines.arrives)
        XCTAssertTrue(lines.ahead.isEmpty)
    }

    func testThePagesAreTheMushafs() async throws {
        await QuranData.shared.ensureLoading()
        await QuranData.shared.waitUntilCoreLoaded()
        let quran = await QuranData.shared.quran
        let all = PlannerPages.atlas(quran, key: "test-all") { _, _ in true }
        XCTAssertEqual(all.sheets.count, 604)
        XCTAssertEqual(all.sheets.map(\.id), Array(1...604))
        let last = QuranRevisionPlan.Scope.juzRange(from: 29, to: 30)
        XCTAssertEqual(PlannerPages.atlas(quran, key: "test-last", holds: last.holds).sheets.map(\.id), Array(562...604))
        let share = PlannerPages.share(quran, holds: { _, _ in true }, done: { surah, ayah in surah == 1 || (surah == 2 && ayah <= 5) })
        XCTAssertEqual(share[1], 1)
        XCTAssertEqual(share[2], 1)
        XCTAssertNil(share[3])
    }

    // MARK: The methods

    @MainActor
    func testEveryMethodHasItsDawnAndDusk() async throws {
        let settings = Settings.shared, kept = settings.currentLocation
        settings.currentLocation = Location(city: "Makkah", latitude: 21.4225, longitude: 39.8262)
        defer { settings.currentLocation = kept }
        let custom = PrayerCalculationCatalog.custom(fajrAngle: settings.customFajrAngle, ishaAngle: settings.customIshaAngle)
        let made = await MethodDay.make(settings: settings, custom: custom)
        let day = try XCTUnwrap(made)
        for method in PrayerCalculationCatalog.methods {
            let times = try XCTUnwrap(day.times[method.id], method.id)
            XCTAssertLessThan(times.fajr, day.sunrise, method.id)
            XCTAssertGreaterThan(times.isha, day.sunset, method.id)
            guard method.adhanMethod == nil, settings.offsetFajr == 0 else { continue }
            // In Makkah no night is too short for the angle, so the sun is where the method says, within the minute.
            XCTAssertEqual(-day.dawnHeight(day.sunrise.timeIntervalSince(times.fajr) / 60), method.fajrAngle, accuracy: 0.6, method.id)
        }
    }

    // MARK: Traveling and flying

    /// 45° north at 830 km/h is ten and a half degrees of longitude an hour, against the sun's fifteen.
    func testAnHourInTheAir() {
        XCTAssertEqual(FlightDayPace.minutes(east: true), 102, accuracy: 1)
        XCTAssertEqual(FlightDayPace.minutes(east: false), 18, accuracy: 1)
    }

    // MARK: Medals and small phones

    func testEveryMedalIsAShapeInsideItsBox() {
        let box = CGRect(x: 0, y: 0, width: 100, height: 100)
        for family in AlIslamBadge.Family.allCases {
            let bounds = BadgeMedal.shape(family, in: box).boundingRect
            XCTAssertGreaterThan(bounds.width, 80, family.rawValue)
            XCTAssertTrue(box.insetBy(dx: -0.5, dy: -0.5).contains(bounds), family.rawValue)
        }
    }

    /// Every tutorial card shows where its feature is, and no spot is kept for a card that is gone.
    func testEveryTutorialCardHasItsPicture() {
        for step in TutorialCatalog.all {
            XCTAssertNotNil(PlacePicture(place: step.place, spot: TutorialCatalog.spots[step.id], symbol: step.systemImage, tint: .green), step.id)
        }
        XCTAssertTrue(Set(TutorialCatalog.spots.keys).isSubset(of: TutorialCatalog.all.map(\.id)))
    }

    // MARK: Storage

    func testStorageAddsUp() async {
        let use = await StorageUse.measure()
        XCTAssertGreaterThan(use.bytes[.app] ?? 0, 50_000_000, "the books alone are more")
        XCTAssertEqual(use.total, StorageUse.Part.allCases.reduce(0) { $0 + (use.bytes[$1] ?? 0) })
        XCTAssertTrue(use.bytes.values.allSatisfy { $0 >= 0 })
    }

    #if HAS_QURAN
    /// A reciter no list holds, with one surah saved the way a finished download is: the system hands it over as
    /// a .tmp file, and it is stored once and linked into the reciter's own folder.
    @MainActor
    private func downloadedReciter(_ name: String, bytes: Int) throws -> Reciter {
        let reciter = Reciter(name: "Test \(name)", ayahIdentifier: "", ayahBitrate: "", surahLink: "https://example.invalid/\(name)/")
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("CFNetworkDownload_\(name).tmp")
        try Data((0..<bytes).map { _ in UInt8.random(in: 0...255) }).write(to: file)
        let manager = ReciterDownloadManager.shared
        let folder = manager.timingsFileURL(reciter: reciter, surahNumber: 1).deletingLastPathComponent()
        try manager.installDownloadedFile(from: file, to: folder.appendingPathComponent("001.mp3"), reciter: reciter)
        return reciter
    }

    /// One download is one file on the disk, whatever number of folders it is linked into.
    @MainActor
    func testADownloadIsCountedOnceAndRemovedWhole() async throws {
        let before = await StorageUse.measure().bytes[.recitations] ?? 0
        let reciter = try downloadedReciter("Once", bytes: 3_000_000)
        let manager = ReciterDownloadManager.shared
        let with = await StorageUse.measure().bytes[.recitations] ?? 0
        XCTAssertEqual(Double(with - before), 3_000_000, accuracy: 100_000, "the surah and its shared copy are the same file")
        manager.ensureStateLoaded(for: reciter)
        XCTAssertEqual(manager.state(for: reciter).totalBytes, 3_000_000)
        manager.deleteDownloads(for: reciter)
        let after = await StorageUse.measure().bytes[.recitations] ?? 0
        XCTAssertEqual(after, before, "removing a reciter gives all of its room back")
        XCTAssertEqual(manager.state(for: reciter).completedSurahs, 0)
        XCTAssertNil(manager.state(for: reciter).errorMessage)
    }

    /// The word timings of a streamed surah sit in the reciter's folder, and nobody downloaded those.
    @MainActor
    func testTimingsAloneAreNoDownload() async throws {
        let before = await StorageUse.measure()
        let reciter = Reciter(name: "Test Streamed", ayahIdentifier: "", ayahBitrate: "", surahLink: "https://example.invalid/streamed/")
        let file = ReciterDownloadManager.shared.wordTimingsFileURL(reciter: reciter, surahNumber: 1)
        defer { ReciterDownloadManager.shared.deleteDownloads(for: reciter) }
        try Data(count: 200_000).write(to: file)
        let after = await StorageUse.measure()
        XCTAssertEqual(after.bytes[.recitations] ?? 0, before.bytes[.recitations] ?? 0)
        XCTAssertGreaterThanOrEqual(after.total - before.total, 200_000, "but it is counted somewhere")
    }

    /// A reciter whose files could not be removed stays on the list, with the reason.
    @MainActor
    func testAFailedRemovalSaysSo() throws {
        let reciter = try downloadedReciter("Stuck", bytes: 50_000)
        let manager = ReciterDownloadManager.shared, files = FileManager.default
        let folder = manager.timingsFileURL(reciter: reciter, surahNumber: 1).deletingLastPathComponent()
        try files.setAttributes([.posixPermissions: 0o500], ofItemAtPath: folder.path)
        manager.deleteDownloads(for: reciter)
        XCTAssertEqual(manager.state(for: reciter).completedSurahs, 1)
        XCTAssertNotNil(manager.state(for: reciter).errorMessage)
        try files.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
        manager.deleteDownloads(for: reciter)
        XCTAssertEqual(manager.state(for: reciter).completedSurahs, 0)
    }
    #endif

    // MARK: One surah at a time

    #if HAS_QURAN
    /// A surah picked on its own is the only one asked for, and stopping it leaves the others alone.
    @MainActor
    func testAPickedSurahIsTheOnlyOneAskedFor() {
        let reciter = Reciter(name: "Test Picked", ayahIdentifier: "", ayahBitrate: "", surahLink: "https://example.invalid/picked/")
        let manager = ReciterDownloadManager.shared
        let kept = { (UserDefaults.standard.dictionary(forKey: "reciterDownloadSurahs") as? [String: [Int]])?[reciter.id] }
        defer { manager.deleteDownloads(for: reciter) }
        manager.beginDownload(surah: 36, for: reciter)
        manager.beginDownload(surah: 2, for: reciter)
        manager.beginDownload(surah: 2, for: reciter)
        XCTAssertEqual(manager.state(for: reciter).singleSurahs, [2, 36])
        XCTAssertTrue(manager.state(for: reciter).isDownloading)
        XCTAssertFalse(manager.isDownloadingAll(reciter))
        XCTAssertEqual(kept(), [2, 36], "carried on after a relaunch")

        manager.cancelDownload(surah: 2, for: reciter)
        XCTAssertEqual(manager.state(for: reciter).singleSurahs, [36])
        XCTAssertTrue(manager.state(for: reciter).isDownloading)
        manager.cancelDownload(surah: 36, for: reciter)
        XCTAssertEqual(manager.state(for: reciter).singleSurahs, [])
        XCTAssertFalse(manager.state(for: reciter).isDownloading)
        XCTAssertNil(kept())
    }

    /// Download All with a few picked surahs under way takes them in, and stopping it stops everything.
    @MainActor
    func testDownloadAllTakesThePickedSurahsIn() {
        let reciter = Reciter(name: "Test Taken In", ayahIdentifier: "", ayahBitrate: "", surahLink: "https://example.invalid/taken/")
        let manager = ReciterDownloadManager.shared
        defer { manager.deleteDownloads(for: reciter) }
        manager.beginDownload(surah: 112, for: reciter)
        manager.beginDownloadAll(for: reciter)
        XCTAssertTrue(manager.isDownloadingAll(reciter))
        XCTAssertEqual(manager.state(for: reciter).singleSurahs, [])
        manager.beginDownload(surah: 113, for: reciter)
        XCTAssertEqual(manager.state(for: reciter).singleSurahs, [], "it is coming with the rest already")
        manager.cancelDownload(for: reciter)
        XCTAssertFalse(manager.isDownloadingAll(reciter))
        XCTAssertFalse(manager.state(for: reciter).isDownloading)
    }

    /// One surah removed gives back its own room and leaves the others; one that is here is not asked for again.
    @MainActor
    func testRemovingOneSurahKeepsTheOthers() async throws {
        let reciter = try downloadedReciter("Pair", bytes: 400_000)
        let manager = ReciterDownloadManager.shared
        defer { manager.deleteDownloads(for: reciter) }
        let second = FileManager.default.temporaryDirectory.appendingPathComponent("CFNetworkDownload_PairTwo.tmp")
        try Data((0..<700_000).map { _ in UInt8.random(in: 0...255) }).write(to: second)
        let folder = manager.timingsFileURL(reciter: reciter, surahNumber: 1).deletingLastPathComponent()
        try manager.installDownloadedFile(from: second, to: folder.appendingPathComponent("002.mp3"), reciter: reciter)
        XCTAssertEqual(manager.downloadedSurahs(for: reciter), [1: 400_000, 2: 700_000])
        manager.beginDownload(surah: 2, for: reciter)
        XCTAssertFalse(manager.state(for: reciter).isDownloading)

        let before = await StorageUse.measure().bytes[.recitations] ?? 0
        manager.deleteDownload(surah: 1, for: reciter)
        let after = await StorageUse.measure().bytes[.recitations] ?? 0
        XCTAssertEqual(manager.downloadedSurahs(for: reciter), [2: 700_000])
        XCTAssertEqual(manager.state(for: reciter).completedSurahs, 1)
        XCTAssertEqual(manager.state(for: reciter).totalBytes, 700_000)
        XCTAssertEqual(Double(before - after), 400_000, accuracy: 20_000)
    }
    #endif

    // MARK: Stats

    /// Reading moves the mark on the wheel and nothing else: the count is kept, so Quran Stats still opens whole.
    @MainActor
    func testReadingKeepsTheQuranCount() async throws {
        let reading = ReadingState.shared, kept = (reading.lastReadSurah, reading.lastReadAyah)
        defer { (reading.lastReadSurah, reading.lastReadAyah) = kept }
        (reading.lastReadSurah, reading.lastReadAyah) = (18, 10)
        let counted = await QuranNumbers.counted()
        XCTAssertEqual(counted.atlas.lastRead?.id, "18:10")
        (reading.lastReadSurah, reading.lastReadAyah) = (36, 5)
        XCTAssertEqual(try XCTUnwrap(QuranNumbers.ifMade, "the count is made again after an ayah is read").atlas.lastRead?.id, "36:5")
        (reading.lastReadSurah, reading.lastReadAyah) = (0, 0)
        XCTAssertNil(try XCTUnwrap(QuranNumbers.ifMade).atlas.lastRead)
    }

    // MARK: Weather

    func testTheForecastComesBackAsItWasKept() throws {
        let hour = SkyWeatherHour(date: Date(timeIntervalSinceReferenceDate: 800_000_000), temperatureC: 21.5, rainChance: 0.4, windKph: 12, uvIndex: 5, symbolName: "sun.max.fill")
        XCTAssertEqual(try JSONDecoder().decode([SkyWeatherHour].self, from: JSONEncoder().encode([hour])), [hour])
    }

    // MARK: A surah's themes

    /// The ribbon of a surah's info sheet holds every ayah once, in order, in all 114 surahs, and its topics
    /// are counted from the pack: al-Mulk's are pinned.
    func testASurahsThemesHoldEveryAyahOnce() async throws {
        await QuranData.shared.ensureLoading()
        await QuranData.shared.waitUntilCoreLoaded()
        let quran = await QuranData.shared.quran
        XCTAssertEqual(quran.count, 114)
        for surah in quran {
            let atlas = SurahThemeAtlas(surah: surah.id, ayahCount: surah.numberOfAyahs)
            XCTAssertEqual(atlas.segments.first?.first, 1, "surah \(surah.id)")
            XCTAssertEqual(atlas.segments.last?.last, surah.numberOfAyahs, "surah \(surah.id)")
            for (one, next) in zip(atlas.segments, atlas.segments.dropFirst()) {
                XCTAssertEqual(next.first, one.last + 1, "surah \(surah.id)")
                XCTAssertNotEqual(next.section.id, one.section.id, "surah \(surah.id): two stretches of one passage side by side")
            }
            XCTAssertEqual(atlas.segments.reduce(0) { $0 + $1.ayahCount }, surah.numberOfAyahs, "surah \(surah.id)")
            XCTAssertEqual(Set(atlas.segments.map(\.id)).count, atlas.segments.count, "surah \(surah.id)")
            XCTAssertFalse(atlas.topics.isEmpty, "surah \(surah.id)")
            for row in atlas.topics {
                XCTAssertEqual(row.ayahs, Array(Set(row.ayahs)).sorted(), "surah \(surah.id), \(row.topic.name)")
                XCTAssertTrue(row.ayahs.allSatisfy { (1...surah.numberOfAyahs).contains($0) }, "surah \(surah.id), \(row.topic.name)")
            }
            for (one, next) in zip(atlas.topics, atlas.topics.dropFirst()) {
                XCTAssertGreaterThanOrEqual(one.ayahs.count, next.ayahs.count, "surah \(surah.id)")
            }
        }
        let mulk = SurahThemeAtlas(surah: 67, ayahCount: 30)
        XCTAssertEqual(mulk.segments.map(\.first), [1, 6, 12, 16, 20, 25])
        XCTAssertEqual(mulk.segments.map(\.ayahCount), [5, 6, 4, 4, 5, 6])
        XCTAssertEqual(mulk.topics.count, 40)
        XCTAssertEqual(mulk.topics.prefix(2).map(\.ayahs.count), [8, 8])
        XCTAssertEqual(Set(mulk.topics.prefix(2).map(\.topic.name)), ["Divine Power", "Disbelief (Kufr)"])
        XCTAssertEqual(SurahThemeAtlas(surah: 1, ayahCount: 7).segments.count, 1, "al-Fatihah is one passage")
        // The English carries its marks ("Āyah 5"); the numbers and the order are what is pinned.
        XCTAssertEqual(SurahThemesPictures.spoken([3, 4, 9, 30]).foldingLatinDiacritics, "4 ayahs, from ayah 3 to ayah 30")
        XCTAssertEqual(SurahThemesPictures.spoken([5]).foldingLatinDiacritics, "Ayah 5")
    }

    /// The pin of the held ayah's sheet stands in the passage that names the ayah, in every surah, and the
    /// passages kept for a ribbon are the info sheet's own.
    func testAnAyahsPinStandsInItsPassage() async throws {
        let parts = [5.0, 6.0, 4.0].enumerated().map { DataSplitBar.Part(id: "\($0.offset)", value: $0.element, color: .red, spoken: "") }
        // al-Mulk's first three passages: ayah 12 opens the third, so its middle is an eighth of the way in.
        XCTAssertEqual(DataSplitBar.holder(of: 11.5, in: parts)?.part, 2)
        XCTAssertEqual(try XCTUnwrap(DataSplitBar.holder(of: 11.5, in: parts)).through, 0.125, accuracy: 0.0001)
        XCTAssertEqual(DataSplitBar.holder(of: 0.5, in: parts)?.part, 0)
        XCTAssertEqual(DataSplitBar.holder(of: 5, in: parts)?.part, 0, "a seam belongs to the part before it")
        XCTAssertEqual(DataSplitBar.holder(of: 99, in: parts)?.part, 2, "past the end is the last part")
        XCTAssertEqual(DataSplitBar.holder(of: 99, in: parts)?.through, 1)
        XCTAssertNil(DataSplitBar.holder(of: nil, in: parts))
        XCTAssertNil(DataSplitBar.holder(of: 1, in: []))

        await QuranData.shared.ensureLoading()
        await QuranData.shared.waitUntilCoreLoaded()
        for surah in await QuranData.shared.quran {
            let segments = SurahThemeAtlas.passages(surah: surah.id, ayahCount: surah.numberOfAyahs)
            XCTAssertEqual(segments, SurahThemeAtlas(surah: surah.id, ayahCount: surah.numberOfAyahs).segments, "surah \(surah.id)")
            let bar = segments.map { DataSplitBar.Part(id: $0.id, value: Double($0.ayahCount), color: .red, spoken: "") }
            for ayah in 1...surah.numberOfAyahs {
                let named = try XCTUnwrap(SurahThemeRibbon.segment(holding: ayah, in: segments), "\(surah.id):\(ayah)")
                XCTAssertTrue(named.section.contains(ayah: ayah), "\(surah.id):\(ayah)")
                let held = try XCTUnwrap(DataSplitBar.holder(of: Double(ayah) - 0.5, in: bar), "\(surah.id):\(ayah)")
                XCTAssertEqual(segments[held.part].id, named.id, "\(surah.id):\(ayah)")
            }
        }
    }

    /// A topic's marks: ayahs that follow one another are one block, and a block keeps inside the track from
    /// either side.
    func testATopicsMarksJoinNeighbours() {
        XCTAssertEqual(DataTickRowChart.runs(of: [3, 4, 5, 9]), [3...5, 9...9])
        XCTAssertEqual(DataTickRowChart.runs(of: [9, 3, 4]), [3...4, 9...9])
        XCTAssertTrue(DataTickRowChart.runs(of: []).isEmpty)
        let whole = DataTickRowChart.span(of: 1...10, in: 1...10, width: 100, mirrored: false)
        XCTAssertEqual(whole.lowerBound, 0, accuracy: 0.01)
        XCTAssertEqual(whole.upperBound, 99, accuracy: 0.01)
        let first = DataTickRowChart.span(of: 1...1, in: 1...10, width: 100, mirrored: false)
        let flipped = DataTickRowChart.span(of: 1...1, in: 1...10, width: 100, mirrored: true)
        XCTAssertEqual(first.lowerBound, 0, accuracy: 0.01)
        XCTAssertEqual(flipped.upperBound, 100, accuracy: 0.01)
        // One ayah of al-Baqarah's 286 on a narrow track is still two points wide, and inside it.
        let thin = DataTickRowChart.span(of: 286...286, in: 1...286, width: 120, mirrored: false)
        XCTAssertEqual(thin.upperBound - thin.lowerBound, 2, accuracy: 0.01)
        XCTAssertLessThanOrEqual(thin.upperBound, 120)
    }

    // MARK: Every picture draws

    /// Each new picture laid out at a phone's width in both appearances, and none of them blank. With CHARTS_OUT set
    /// (`TEST_RUNNER_CHARTS_OUT=<folder>` on xcodebuild) the pictures are kept there to look at.
    @MainActor
    func testEveryPictureDraws() async throws {
        await QuranData.shared.ensureLoading()
        await QuranData.shared.waitUntilCoreLoaded()
        let quran = QuranData.shared.quran, settings = Settings.shared, kept = settings.currentLocation
        settings.currentLocation = Location(city: "Chicago, IL", latitude: 41.8781, longitude: -87.6298)
        defer { settings.currentLocation = kept }
        let custom = PrayerCalculationCatalog.custom(fajrAngle: 18, ishaAngle: 17)
        let made = await MethodDay.make(settings: settings, custom: custom)
        let day = try XCTUnwrap(made), now = Date()
        let history = Dictionary(uniqueKeysWithValues: (1...18).map { (QuranPlan.dayKey(for: self.day(-$0, from: now)), [96, 0, 130, 110, 88, 140, 75][$0 % 7]) })
        let read = history.values.reduce(0, +) + 64
        let reading = SkyWeather.sample(try XCTUnwrap(SkyWeatherCondition.all.first { $0.condition == "partlyCloudy" }), latitude: 41.88, longitude: -87.63)
        let prayers = [now, self.day(1, from: now)].flatMap { settings.getPrayerTimes(for: $0, fullPrayers: true) ?? [] }.filter { $0.nameTransliteration != "Shurooq" }
        let last = QuranRevisionPlan.Scope.juzRange(from: 26, to: 30)
        let league = try XCTUnwrap(PrayerCalculationCatalog.method(id: "Muslim World League"))
        let makkah = try XCTUnwrap(PrayerCalculationCatalog.method(id: "Saudi Arabia (Umm Al-Qura)"))

        var pictures: [(String, AnyView)] = [
            ("methods-mwl", AnyView(VStack { CalculationPictures(day: day, method: league) })),
            ("methods-makkah", AnyView(VStack { CalculationPictures(day: day, method: makkah) })),
            ("weather", AnyView(WeatherDayChart(hours: SkyWeatherHour.fake(for: reading), prayers: prayers))),
            ("spread", AnyView(SurahSpread(counts: [2: 36, 3: 21, 4: 18, 7: 22, 9: 14, 20: 8, 26: 17, 28: 12, 55: 4, 112: 1], unit: { "\($0) times" }, go: { _ in }))),
            ("road", AnyView(KhatmRoad(plan: self.plan(started: 18, lasting: 60, history: history, now: now), length: length(6236, read: read), completed: read, doneToday: 64))),
            ("pages", AnyView(PlannerPages(kind: .revised, atlas: PlannerPages.atlas(quran, key: "test-26", holds: last.holds),
                                           share: PlannerPages.share(quran, holds: last.holds, done: { surah, ayah in surah < 60 || (surah == 60 && ayah < 5) }), open: { _ in }))),
            ("home-far", AnyView(DataChartBlock(title: "How Far From Home") { HomeDistancePicture(home: "Chicago", away: 663_000) })),
            ("home-near", AnyView(DataChartBlock(title: "How Far From Home") { HomeDistancePicture(home: "Chicago", away: 30_000) })),
            ("home-here", AnyView(DataChartBlock(title: "How Far From Home") { HomeDistancePicture(home: "Chicago", away: nil) })),
            ("journey", AnyView(DataChartBlock(title: "Your Prayers on a Journey") { TravelPrayersPicture() })),
            ("pace", AnyView(DataChartBlock(title: "How Much of the Day Passes in an Hour") { FlightDayPace() })),
            ("horizon", AnyView(DataChartBlock(title: "Why the Sun Sets Later Up There") { FlightHorizonPicture() })),
            ("where", AnyView(DataChartBlock(title: "Three Places to Pray") { FlightWherePicture() })),
            ("medals", AnyView(LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 10) {
                ForEach(Array(AlIslamBadge.allCases.prefix(90))) { badge in BadgeMedal(badge, earned: badge.hashValue % 4 != 0, size: 48) }
            })),
        ]
        // A surah's themes on its info sheet: a middling outline, the longest surah, and a surah of one passage.
        for (name, number) in [("surah-themes-mulk", 67), ("surah-themes-baqarah", 2), ("surah-themes-fatihah", 1)] {
            let surah = try XCTUnwrap(quran.first { $0.id == number })
            pictures.append((name, AnyView(SurahThemesPictures(atlas: SurahThemeAtlas.atlas(surah: number, ayahCount: surah.numberOfAyahs),
                                                              accent: .green, openAyah: { _ in }, openTopic: { _ in }))))
        }
        // The same ribbon with a pin on one ayah, as the held ayah's sheet draws it: mid-surah, and the two ends.
        for (name, number, ayah) in [("surah-ribbon-pin-mulk-12", 67, 12), ("surah-ribbon-pin-baqarah-1", 2, 1), ("surah-ribbon-pin-baqarah-286", 2, 286)] {
            let surah = try XCTUnwrap(quran.first { $0.id == number })
            pictures.append((name, AnyView(SurahThemeRibbon(segments: SurahThemeAtlas.passages(surah: number, ayahCount: surah.numberOfAyahs),
                                                           ayahCount: surah.numberOfAyahs, height: 14, marked: ayah))))
        }
        let places = ["Adhan tab", "Quran tab", "Quran reader", "Hadith tab", "Hadith reader", "Islam tab", "Settings › Hadith Settings", "Settings › Prayer Settings › Traveling Mode", "Lock Screen", "Control Center", "Apple Watch"]
        let spots: [PlacePicture.Spot?] = [.compass, .card, .words, .tiles, .grade, .card, nil, nil, nil, nil, nil]
        pictures.append(("places", AnyView(LazyVGrid(columns: [GridItem(.fixed(240)), GridItem(.fixed(240)), GridItem(.fixed(240))], spacing: 14) {
            ForEach(places.indices, id: \.self) { index in
                PlacePicture(place: InterfaceText(display: places[index], english: places[index]), spot: spots[index], symbol: "airplane", tint: .green)
            }
        }.frame(width: 760))))

        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let out = ProcessInfo.processInfo.environment["CHARTS_OUT"].map { URL(fileURLWithPath: $0) }
        for (name, view) in pictures {
            for dark in [false, true] {
                // A long run can lock the simulator's screen, and then every picture is blank (2026-12-28).
                guard scene.activationState != .background else {
                    throw XCTSkip("the simulator's screen is locked, so nothing can be drawn: run this class alone (stopped at \(name))")
                }
                let host = UIHostingController(rootView: view.padding(16).frame(width: name == "places" ? 790 : 370).background(Color(.secondarySystemGroupedBackground))
                    .environment(\.colorScheme, dark ? .dark : .light).appearanceEnvironment())
                if #available(iOS 16.4, *) { host.safeAreaRegions = [] }
                let size = host.sizeThatFits(in: CGSize(width: name == "places" ? 790 : 370, height: CGFloat.greatestFiniteMagnitude))
                XCTAssertGreaterThan(size.height, 60, name)
                let window = UIWindow(windowScene: scene)
                window.frame = CGRect(origin: .zero, size: size)
                window.overrideUserInterfaceStyle = dark ? .dark : .light
                window.rootViewController = host
                window.isHidden = false
                window.layoutIfNeeded()
                try await Task.sleep(nanoseconds: 500_000_000)
                let format = UIGraphicsImageRendererFormat()
                format.scale = 2
                let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) }
                window.isHidden = true
                XCTAssertGreaterThan(Self.inks(image), 12, "\(name) is all but blank")
                if let out { try image.pngData()?.write(to: out.appendingPathComponent("\(name)-\(dark ? "dark" : "light").png")) }
            }
        }
    }

    /// A dhikr counted between midnight and Fajr is the evening's: the tasbih's Today and its streak turn when the
    /// Dhikr ring does, and at midnight for whoever chose that (2026-12-28: the two disagreed until Fajr).
    @MainActor
    func testTheTasbihsDayTurnsWithTheDhikrRing() throws {
        let settings = Settings.shared
        let saved = (location: settings.currentLocation, atFajr: settings.dailyRolloverAtFajr)
        defer {
            settings.currentLocation = saved.location
            settings.dailyRolloverAtFajr = saved.atFajr
        }
        // Far enough west that the date's Fajr is still to come here: the small hours, whatever the clock says.
        settings.currentLocation = Location(city: "Far West", latitude: 0, longitude: -179)
        settings.dailyRolloverAtFajr = true
        let fajr = try XCTUnwrap(settings.dailyFajr())
        try XCTSkipIf(fajr <= Date(), "too late in this day for its Fajr to be ahead anywhere")

        let counters = TasbihCounters.shared
        let calendarDay = Settings.dayKey(), evening = settings.dailyDayKey()
        XCTAssertNotEqual(evening, calendarDay)
        let before = (evening: counters.countsByDay[evening] ?? 0, calendar: counters.countsByDay[calendarDay] ?? 0)
        counters.binding(for: TasbihCounters.freeIndex).wrappedValue += 1
        XCTAssertEqual(counters.countsByDay[evening], before.evening + 1, "the count belongs to the evening before")
        XCTAssertEqual(counters.countsByDay[calendarDay] ?? 0, before.calendar, "the date's own day has not begun")
        XCTAssertEqual(counters.todayCount, before.evening + 1)
        XCTAssertEqual(TasbihCounters.dayKey(TasbihCounters.today), ActivityLog.shared.todayKey, "one day for the counter and the ring")
        XCTAssertGreaterThanOrEqual(counters.currentStreak, 1)

        settings.dailyRolloverAtFajr = false
        XCTAssertEqual(counters.todayCount, before.calendar, "at midnight, by choice")
        XCTAssertEqual(TasbihCounters.dayKey(TasbihCounters.today), ActivityLog.shared.todayKey)
    }

    /// Dhikr said on the Watch was in "Counted today" and in nothing else on Your Progress until 2027-01-01.
    @MainActor
    func testTheWatchsDhikrIsInTheTotalOnceAndInTheDays() throws {
        let log = ActivityLog.shared, counters = TasbihCounters.shared, kind = ActivityKind.dhikr.rawValue
        // An erase another test made would refuse days this old.
        let defaults = UserDefaults.standard, erased = defaults.object(forKey: "contentErasedAt")
        defaults.clearForTest("contentErasedAt")
        // Two days nobody else's test counts on.
        let keys = ["2019-03-04", "2019-03-05"], kept = log.watchCounts(.dhikr)
        defer {
            log.mergeWatchDays(Dictionary(uniqueKeysWithValues: keys.map { ($0, kept[$0].map { [kind: $0] } ?? [:]) }))
            if let erased { defaults.set(erased, forKey: "contentErasedAt") }
        }
        log.mergeWatchDays(Dictionary(uniqueKeysWithValues: keys.map { ($0, [:]) }))
        let before = (total: counters.everCounted, days: counters.activeDayCount, own: counters.lifetimeCount)

        XCTAssertTrue(log.mergeWatchDays([keys[0]: [kind: 33], keys[1]: [kind: 10]]))
        XCTAssertEqual(counters.everCounted, before.total + 43)
        XCTAssertEqual(counters.activeDayCount, before.days + 2)
        XCTAssertEqual(counters.everyDay[keys[0]], 33)
        XCTAssertEqual(counters.lifetimeCount, before.own, "the phone's own count is left as it is")

        // The Watch sends its days again and again, each time the whole of them.
        XCTAssertFalse(log.mergeWatchDays([keys[0]: [kind: 33], keys[1]: [kind: 10]]))
        XCTAssertEqual(counters.everCounted, before.total + 43)
        log.mergeWatchDays([keys[1]: [kind: 20]])
        XCTAssertEqual(counters.everCounted, before.total + 53, "a later number takes the earlier one's place")
        XCTAssertEqual(ProfileStats.compute(settings: .shared).dhikrTotal, counters.everCounted)
    }

    /// A streak kept partly on the wrist is one streak.
    @MainActor
    func testADayOnTheWatchJoinsTwoStreaks() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        let today = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 3, day: 10, hour: 12)))
        let phone: Set<String> = ["2026-03-06", "2026-03-07", "2026-03-09"], watch: Set<String> = ["2026-03-08"]
        let apart = TasbihCounters.streaks(of: phone, today: today), joined = TasbihCounters.streaks(of: phone.union(watch), today: today)
        XCTAssertEqual([apart.current, apart.best, apart.days], [1, 2, 3])
        XCTAssertEqual([joined.current, joined.best, joined.days], [4, 4, 4])
    }

    /// How many different colors a small copy of the picture holds.
    private static func inks(_ image: UIImage) -> Int {
        let side = 48
        var pixels = [UInt32](repeating: 0, count: side * side)
        guard let picture = image.cgImage, let context = CGContext(data: &pixels, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                                                   space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return 0 }
        context.draw(picture, in: CGRect(x: 0, y: 0, width: side, height: side))
        return Set(pixels).count
    }
}
