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

    /// The plan's line runs from its first morning to the end of its last day, and the reading ends at now.
    func testTheRoadBeginsAndEndsWhereThePlanDoes() throws {
        let now = Date()
        let history = Dictionary(uniqueKeysWithValues: (1...9).map { (QuranPlan.dayKey(for: day(-$0, from: now)), 100) })
        let lines = KhatmRoad.lines(plan: plan(started: 10, lasting: 60, history: history, now: now), totalAyahs: 6236, completed: 1050, doneToday: 50, now: now)
        XCTAssertEqual(lines.planned.first?.ayahs, 0)
        XCTAssertEqual(lines.planned.last?.ayahs, 6236)
        XCTAssertEqual(lines.planned.last?.date, day(50, from: now))
        XCTAssertEqual(lines.perDay, 6236.0 / 60, accuracy: 0.01)
        XCTAssertEqual(lines.walked.last?.ayahs, 1050)
        XCTAssertEqual(lines.walked.first?.ayahs, 0)
        XCTAssertEqual(lines.walked, lines.walked.sorted { $0.date < $1.date })
        for (before, after) in zip(lines.walked, lines.walked.dropFirst()) { XCTAssertLessThanOrEqual(before.ayahs, after.ayahs) }
        XCTAssertEqual(lines.walked.first { $0.date == day(0, from: now) }?.ayahs, 1000, "this morning is what stands less today's")
        XCTAssertNotNil(lines.arrives)
    }

    func testTheRoadSaysAheadAndBehind() {
        let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: Date())!
        let plan = plan(started: 10, lasting: 100, now: noon)
        func ahead(_ completed: Int) -> Double { KhatmRoad.lines(plan: plan, totalAyahs: 1000, completed: completed, doneToday: 0, now: noon).daysAhead }
        // Ten days gone at ten a day: a hundred are owed, and today's ten are not late until tonight.
        XCTAssertEqual(ahead(100), 0, accuracy: 0.01)
        XCTAssertEqual(ahead(110), 0, accuracy: 0.01)
        XCTAssertEqual(ahead(140), 3, accuracy: 0.01)
        XCTAssertEqual(ahead(70), -3, accuracy: 0.01)
    }

    /// One good morning does not promise the end of the week.
    func testANewPlanPromisesNoFinish() {
        let now = Date()
        let lines = KhatmRoad.lines(plan: plan(started: 1, lasting: 30, now: now), totalAyahs: 6236, completed: 900, doneToday: 900, now: now)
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

    // MARK: Weather

    func testTheForecastComesBackAsItWasKept() throws {
        let hour = SkyWeatherHour(date: Date(timeIntervalSinceReferenceDate: 800_000_000), temperatureC: 21.5, rainChance: 0.4, windKph: 12, uvIndex: 5, symbolName: "sun.max.fill")
        XCTAssertEqual(try JSONDecoder().decode([SkyWeatherHour].self, from: JSONEncoder().encode([hour])), [hour])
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
            ("road", AnyView(KhatmRoad(plan: self.plan(started: 18, lasting: 60, history: history, now: now), totalAyahs: 6236, completed: read, doneToday: 64))),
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
