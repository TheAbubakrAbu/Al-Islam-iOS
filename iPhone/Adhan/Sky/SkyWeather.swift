// The sky's weather (Abu, 2026-10-11: "include weather conditions and temp and uv and humidity and
// all that stuff... so that it follows that, for both full page and tiny solar and widgets").
//
// This file is the part every sky shares: the reading itself, how it greys and veils a prayer's
// gradient, and the still frame of clouds, rain, snow or fog drawn over it. The app's card, the
// whole-tab sky (`SkyPageBackground`) and the sky widgets all paint from here, so the three skies
// agree. Fetching lives in SkyWeatherStore.swift (the app only; a widget reads the app's cache).
//
// Compiled for every target like SkyPalette.swift (the complication builds the widget provider,
// whose entry carries a reading), so nothing here is iOS-only; only the fetch is.
import SwiftUI

/// One Apple Weather reading, flattened to plain numbers and strings so the widget extension and the
/// unit tests never need WeatherKit. Stored as JSON in the app group under `storageKey`.
struct SkyWeather: Codable, Equatable {
    static let storageKey = "skyWeather"

    /// A reading older than this is not shown and no longer tints the sky: the hour it described is
    /// over, and a stale "Rain" on a clear afternoon is worse than no weather.
    static let freshFor: TimeInterval = 3 * 60 * 60
    /// The app asks Apple again once the reading is this old (while the Adhan tab is in front, or a
    /// location fix lands). Half an hour keeps a day's use to a handful of calls against the
    /// 500,000-a-month allowance that comes with the developer membership.
    static let refreshAfter: TimeInterval = 30 * 60
    /// A reading for a place this far from the current fix describes somewhere else.
    static let describesWithinMetres: Double = 25_000

    var fetchedAt: Date
    var latitude: Double
    var longitude: Double

    var temperatureC: Double
    var apparentC: Double
    var highC: Double?
    var lowC: Double?
    /// 0...1
    var humidity: Double
    var dewPointC: Double
    var uvIndex: Int
    /// "Low", "Moderate", "High", "Very High", "Extreme".
    var uvCategory: String
    /// 0...1
    var cloudCover: Double
    /// WeatherKit's `WeatherCondition` raw value ("partlyCloudy"); the look below is keyed on it.
    var condition: String
    /// Its sentence ("Partly Cloudy").
    var conditionText: String
    /// The SF Symbol WeatherKit names for the condition ("cloud.sun.fill").
    var symbolName: String
    var windKph: Double
    /// "NW"
    var windDirection: String
    var visibilityKm: Double
    var pressureHPa: Double
    /// "Rising", "Falling", "Steady".
    var pressureTrend: String
    /// This hour's chance of precipitation, 0...1, when the hourly forecast was available.
    var precipitationChance: Double?
    /// This hour's expected precipitation in millimetres.
    var precipitationMm: Double
    var isDaylight: Bool

    func isFresh(at now: Date = Date()) -> Bool {
        let age = now.timeIntervalSince(fetchedAt)
        return age >= -60 && age < Self.freshFor
    }

    func needsRefresh(at now: Date = Date()) -> Bool {
        now.timeIntervalSince(fetchedAt) >= Self.refreshAfter
    }

    /// Whether this reading was taken close enough to `latitude`/`longitude` to describe it.
    func describes(latitude: Double, longitude: Double) -> Bool {
        Self.metres(fromLatitude: self.latitude, longitude: self.longitude, toLatitude: latitude, longitude: longitude)
            <= Self.describesWithinMetres
    }

    /// Haversine, so this file needs no CoreLocation.
    static func metres(fromLatitude lat1: Double, longitude lon1: Double,
                       toLatitude lat2: Double, longitude lon2: Double) -> Double {
        let radius = 6_371_000.0
        let dLat = (lat2 - lat1) * .pi / 180
        let dLon = (lon2 - lon1) * .pi / 180
        let a = sin(dLat / 2) * sin(dLat / 2)
            + cos(lat1 * .pi / 180) * cos(lat2 * .pi / 180) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * radius * atan2(sqrt(a), sqrt(1 - a))
    }

    // MARK: Reading the cache

    /// The reading a process can see: the app group's copy (the app writes it there for the widgets).
    static func cached(in store: UserDefaults?) -> SkyWeather? {
        guard let data = store?.data(forKey: storageKey), !data.isEmpty else { return nil }
        return try? JSONDecoder().decode(SkyWeather.self, from: data)
    }

    /// The cached reading, if it is still fresh.
    static func freshCached(in store: UserDefaults?, at now: Date = Date()) -> SkyWeather? {
        guard let weather = cached(in: store), weather.isFresh(at: now) else { return nil }
        return weather
    }

    // MARK: Text

    /// "72°" in the device's locale (Fahrenheit where the region uses it).
    static func temperatureText(celsius: Double) -> String {
        let measurement = Measurement(value: celsius, unit: UnitTemperature.celsius)
        return measurement.formatted(.measurement(width: .narrow, usage: .weather,
                                                  numberFormatStyle: .number.precision(.fractionLength(0))))
    }

    var temperatureText: String { Self.temperatureText(celsius: temperatureC) }

    #if os(iOS)
    /// A reading worth a glance beside the temperature.
    struct Extra: Identifiable, Equatable {
        enum Kind: String { case rain, uv, humidity, wind, visibility }
        let kind: Kind
        /// Nil where the words say what it is.
        let symbol: String?
        let text: String
        let spoken: String
        var id: Kind { kind }
    }

    /// What else the countdown card can say where it has the room, the most useful first (Abu, 2026-12-22: "if
    /// there's extra space like uv and humidity or some other stuff"): rain when it is likely, the UV index
    /// while there is any, then humidity and the wind, and how far one sees where a card is wide.
    var extras: [Extra] {
        var extras: [Extra] = []
        if let precipitationChance, precipitationChance >= 0.3, let text = precipitationChanceText {
            extras.append(.init(kind: .rain, symbol: "umbrella.fill", text: text, spoken: String(localized: "Precipitation") + " " + text))
        }
        if isDaylight, uvIndex > 0 {
            extras.append(.init(kind: .uv, symbol: nil, text: String(localized: "UV \(uvIndex)"), spoken: String(localized: "UV Index") + " \(uvIndex.formatted()), \(uvCategory)"))
        }
        extras.append(.init(kind: .humidity, symbol: "humidity.fill", text: humidityText, spoken: String(localized: "Humidity") + " " + humidityText))
        extras.append(.init(kind: .wind, symbol: nil, text: windSpeedText, spoken: String(localized: "Wind") + " " + windText))
        extras.append(.init(kind: .visibility, symbol: "eye.fill", text: visibilityText, spoken: String(localized: "Visibility") + " " + visibilityText))
        return extras
    }

    /// The rows worth trying round the temperature, the fullest first and none last: always an even number, half
    /// of it before the temperature and half after, the most useful next to it. The UV index is a whole phrase in
    /// some languages, so each size is tried without it before a smaller one is; and each row the other way round,
    /// since one eyebrow can be much longer than the other.
    static func rows(of extras: [Extra]) -> [[Extra]] {
        let others = extras.filter { $0.kind != .uv }
        var rows: [[Extra]] = []
        for size in stride(from: extras.count - extras.count % 2, to: 0, by: -2) {
            for list in others.count < extras.count ? [extras, others] : [extras] where list.count >= size {
                let near = list.prefix(size).enumerated()
                let before = near.filter { $0.offset % 2 == 0 }.map(\.element), after = near.filter { $0.offset % 2 == 1 }.map(\.element)
                rows.append(before.reversed() + after)
                rows.append(after.reversed() + before)
            }
        }
        return rows + [[]]
    }
    #endif
    var apparentText: String { Self.temperatureText(celsius: apparentC) }
    var dewPointText: String { Self.temperatureText(celsius: dewPointC) }
    var highText: String? { highC.map(Self.temperatureText(celsius:)) }
    var lowText: String? { lowC.map(Self.temperatureText(celsius:)) }

    /// "45%". Through the catalog's "%lld%%" so the number takes the locale's digits (Arabic) like the
    /// app's other percentages; English reads exactly as before.
    var humidityText: String { String(localized: "\(Int((humidity * 100).rounded()))%") }
    /// "40%"
    var cloudCoverText: String { String(localized: "\(Int((cloudCover * 100).rounded()))%") }
    /// "8 mph NW" (km/h where the region uses it).
    var windText: String { windDirection.isEmpty ? windSpeedText : "\(windSpeedText) \(windDirection)" }
    /// "8 mph"
    var windSpeedText: String {
        Measurement(value: windKph, unit: UnitSpeed.kilometersPerHour)
            .formatted(.measurement(width: .abbreviated, usage: .general,
                                    numberFormatStyle: .number.precision(.fractionLength(0))))
    }
    /// "10 mi"
    var visibilityText: String {
        Measurement(value: visibilityKm, unit: UnitLength.kilometers)
            .formatted(.measurement(width: .abbreviated, usage: .road,
                                    numberFormatStyle: .number.precision(.fractionLength(0))))
    }
    /// "1,013 hPa"
    var pressureText: String {
        let pressure = Measurement(value: pressureHPa, unit: UnitPressure.hectopascals)
        // `.barometric` is iOS 16; the companions' floor is iOS 15, where the reading shows as given.
        if #available(iOS 16.0, *) {
            return pressure.formatted(.measurement(width: .abbreviated, usage: .barometric,
                                                   numberFormatStyle: .number.precision(.fractionLength(0))))
        }
        return pressure.formatted(.measurement(width: .abbreviated, usage: .asProvided,
                                               numberFormatStyle: .number.precision(.fractionLength(0))))
    }
    /// "30%" or nil when the hourly forecast was not available.
    var precipitationChanceText: String? {
        precipitationChance.map { String(localized: "\(Int(($0 * 100).rounded()))%") }
    }
    /// "0.2 mm" (inches where the region uses them).
    var precipitationText: String {
        let amount = Measurement(value: precipitationMm, unit: UnitLength.millimeters)
        // `.rainfall` is iOS 16, like `.barometric` above; on iOS 15 the reading shows as given.
        if #available(iOS 16.0, *) {
            return amount.formatted(.measurement(width: .abbreviated, usage: .rainfall,
                                                 numberFormatStyle: .number.precision(.fractionLength(0...1))))
        }
        return amount.formatted(.measurement(width: .abbreviated, usage: .asProvided,
                                             numberFormatStyle: .number.precision(.fractionLength(0...1))))
    }
    /// "UV 3"
    var uvShortText: String { String(localized: "UV \(uvIndex)") }

    /// What a widget redraws for: the chip's text and the sky's look. Two readings with the same
    /// signature paint the same widget, so the app skips the reload.
    var widgetSignature: String {
        "\(temperatureText)|\(symbolName)|\(look.signature)"
    }

    // MARK: The look

    var look: SkyWeatherLook { SkyWeatherLook(condition: condition, cloudCover: cloudCover) }
}

/// How a reading changes the sky: how far the gradient greys toward overcast, how much of a white
/// veil fog lays over it, and what the overlay draws. Derived from the condition and the cloud cover
/// alone, so it is pure and testable.
struct SkyWeatherLook: Equatable {
    enum Precipitation: Equatable {
        case none
        /// 0...1 how hard.
        case rain(Double)
        case snow(Double)
    }

    /// 0...1: how far the gradient mixes toward an overcast grey.
    var overcast: Double
    /// 0...1: the fog, haze or smoke veil.
    var fog: Double
    /// 0...1: the cloud puffs drawn over the sky.
    var cloudCover: Double
    var precipitation: Precipitation
    /// Lightning weather: the gradient darkens a step further.
    var storm: Bool

    static let clear = SkyWeatherLook(overcast: 0, fog: 0, cloudCover: 0, precipitation: .none, storm: false)

    init(overcast: Double, fog: Double, cloudCover: Double, precipitation: Precipitation, storm: Bool) {
        self.overcast = overcast
        self.fog = fog
        self.cloudCover = cloudCover
        self.precipitation = precipitation
        self.storm = storm
    }

    /// WeatherKit's `WeatherCondition` raw values, each to the three dials above.
    init(condition: String, cloudCover: Double) {
        let cover = min(max(cloudCover, 0), 1)
        var precipitation: Precipitation = .none
        var fog = 0.0
        var storm = false
        switch condition {
        case "drizzle", "freezingDrizzle":                       precipitation = .rain(0.3)
        case "rain", "freezingRain", "sunShowers":               precipitation = .rain(0.6)
        case "heavyRain", "hurricane", "tropicalStorm":          precipitation = .rain(1.0)
        case "isolatedThunderstorms":                            precipitation = .rain(0.4); storm = true
        case "scatteredThunderstorms":                           precipitation = .rain(0.6); storm = true
        case "thunderstorms":                                    precipitation = .rain(0.8); storm = true
        case "strongStorms":                                     precipitation = .rain(1.0); storm = true
        case "flurries", "sunFlurries":                          precipitation = .snow(0.3)
        case "snow", "wintryMix", "sleet", "hail":               precipitation = .snow(0.6)
        case "heavySnow", "blizzard", "blowingSnow":             precipitation = .snow(1.0)
        case "foggy":                                            fog = 1.0
        case "haze", "smoky", "blowingDust":                     fog = 0.5
        default: break
        }
        var overcast = cover * 0.9
        switch precipitation {
        case .rain(let amount), .snow(let amount): overcast = max(overcast, 0.6 + 0.3 * amount)
        case .none: break
        }
        if storm { overcast = max(overcast, 0.95) }
        if fog > 0 { overcast = max(overcast, 0.5 * fog) }
        self.init(overcast: min(overcast, 1), fog: fog, cloudCover: cover, precipitation: precipitation, storm: storm)
    }

    /// Nothing worth painting: a few percent of cloud is a clear sky to the eye (and to the tint).
    var isClear: Bool {
        overcast < 0.03 && fog == 0 && precipitation == .none && !storm
    }

    /// How much of the stars still show: clouds hide them.
    var starFactor: Double { max(0, 1 - cloudCover) * (1 - 0.6 * fog) }

    /// The buckets a widget's picture changes on (a cloud cover of 41% and 44% draw the same).
    var signature: String {
        let precip: String
        switch precipitation {
        case .none: precip = "-"
        case .rain(let amount): precip = "r\(Int(amount * 10))"
        case .snow(let amount): precip = "s\(Int(amount * 10))"
        }
        return "o\(Int(overcast * 10))f\(Int(fog * 10))c\(Int(cloudCover * 10))\(precip)\(storm ? "!" : "")"
    }
}

/// A colour as three 0...1 components, so the tint maths needs no UIKit and runs in a test.
struct SkyRGB: Equatable {
    var red: Double
    var green: Double
    var blue: Double

    init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// "RRGGBB", a leading "#" allowed.
    init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let rgb = UInt64(s, radix: 16) else { return nil }
        red = Double((rgb >> 16) & 0xFF) / 255
        green = Double((rgb >> 8) & 0xFF) / 255
        blue = Double(rgb & 0xFF) / 255
    }

    var luminance: Double { 0.2126 * red + 0.7152 * green + 0.0722 * blue }

    func mixed(toward other: SkyRGB, by amount: Double) -> SkyRGB {
        let t = min(max(amount, 0), 1)
        return SkyRGB(red: red + (other.red - red) * t,
                      green: green + (other.green - green) * t,
                      blue: blue + (other.blue - blue) * t)
    }

    func scaled(_ factor: Double) -> SkyRGB {
        SkyRGB(red: red * factor, green: green * factor, blue: blue * factor)
    }

    var color: Color { Color(red: red, green: green, blue: blue) }
}

/// The gradient under the weather: a prayer's two stops, greyed by the overcast and veiled by the fog.
enum SkyWeatherTint {
    /// A cool overcast grey for a day sky...
    static let dayOvercast = SkyRGB(red: 0.60, green: 0.64, blue: 0.70)
    /// ...and a near-black one for the night, so Isha's navy goes charcoal rather than silver.
    static let nightOvercast = SkyRGB(red: 0.14, green: 0.15, blue: 0.19)
    static let fogVeil = SkyRGB(red: 0.80, green: 0.82, blue: 0.85)
    static let nightFogVeil = SkyRGB(red: 0.30, green: 0.31, blue: 0.35)

    /// The overcast never flattens a sky completely: the period must stay recognizable through it.
    static let maxOvercastMix = 0.62
    static let maxFogMix = 0.40

    /// A stop under `look`. Night is judged per stop by its luminance, so Maghrib's dark top and
    /// warm horizon each grey toward the grey that suits them.
    static func tint(_ stop: SkyRGB, look: SkyWeatherLook) -> SkyRGB {
        guard !look.isClear else { return stop }
        let night = stop.luminance < 0.18
        var out = stop.mixed(toward: night ? nightOvercast : dayOvercast, by: look.overcast * maxOvercastMix)
        if look.fog > 0 {
            out = out.mixed(toward: night ? nightFogVeil : fogVeil, by: look.fog * maxFogMix)
        }
        if look.storm {
            out = out.scaled(0.88)
        }
        return out
    }

    /// The two (or more) stops of a gradient, as hex strings, under `look`.
    static func colors(hexes: [String], look: SkyWeatherLook) -> [Color] {
        hexes.map { hex in
            guard let rgb = SkyRGB(hex: hex) else { return Color.black }
            return tint(rgb, look: look).color
        }
    }
}

extension Settings {
    /// The sky gradient for `transliteration`, under `weather` (a nil or clear reading is the plain
    /// gradient, exactly `skyGradientColors(forPrayer:)`). Every surface that paints a weather sky
    /// asks this, so the card, the page and the widgets grey together.
    func skyGradientColors(forPrayer transliteration: String?, weather: SkyWeather?) -> [Color] {
        guard let weather, !weather.look.isClear else { return skyGradientColors(forPrayer: transliteration) }
        return SkyWeatherTint.colors(hexes: skyGradientHexes(for: SkyPalette.editableKey(for: transliteration)),
                                     look: weather.look)
    }
}

// MARK: - The field

/// Where every cloud puff, fog bank, raindrop and snowflake sits at a moment: pure maths over a fixed seed and `time`, like `SkyStars`, so the card, the page and a
/// widget agree on the frame, nothing reshuffles between frames (each particle keeps its own lane and
/// pace), and a test can watch it move. The overlay only paints what this places. Sizes are in points;
/// the speeds scale with the box, as the streaks and the puffs do.
enum SkyWeatherField {
    struct Streak: Equatable { var x: Double; var y: Double; var length: Double }
    struct Flake: Equatable { var x: Double; var y: Double; var radius: Double }
    /// A cloud puff or a fog bank; `x`, `y` is its centre.
    struct Puff: Equatable { var x: Double; var y: Double; var width: Double; var height: Double }

    /// A puff or a bank, where it starts and how fast it goes: everything that says where it is at any time.
    struct Lane: Equatable {
        let x0, y, width, height: Double
        /// To the left, in points a second.
        let speed: Double

        /// How far it goes before it is back where it was: out of the box on the left and in at the right.
        func lap(across boxWidth: Double) -> Double { boxWidth + 2 * width }

        func puff(at time: TimeInterval, across boxWidth: Double) -> Puff {
            Puff(x: wrapped(x0 + width - speed * time, span: lap(across: boxWidth)) - width, y: y, width: width, height: height)
        }
    }

    /// `value` folded into `0..<span`.
    static func wrapped(_ value: Double, span: Double) -> Double {
        let remainder = value.truncatingRemainder(dividingBy: span)
        return remainder < 0 ? min(remainder + span, span.nextDown) : remainder
    }

    /// The stars' generator: the same seed gives the same field everywhere.
    private struct Generator {
        var seed: UInt64
        mutating func next() -> Double {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double((seed >> 33) & 0xFFFF) / Double(0xFFFF)
        }
    }

    /// Streaks leaning with the wind, denser as it pours. Each falls at its own pace along its own
    /// lean, so the sheet never moves as one.
    static func rain(amount: Double, size: CGSize, time: TimeInterval) -> [Streak] {
        var rng = Generator(seed: 0x51CE_C10D)
        let count = Int(30 + 70 * amount)
        let length = max(9, size.height * 0.06)
        return (0..<count).map { _ in
            let x0 = rng.next() * size.width
            let y0 = rng.next() * size.height
            let speed = (1.0 + 0.5 * rng.next()) * size.height
            let travelled = speed * time
            return Streak(x: wrapped(x0 - 0.25 * travelled, span: size.width),
                          y: wrapped(y0 + travelled, span: size.height),
                          length: length)
        }
    }

    /// Flakes drifting down and swaying as they go; the big ones are the near ones, falling faster and
    /// swinging wider.
    static func snow(amount: Double, size: CGSize, time: TimeInterval) -> [Flake] {
        var rng = Generator(seed: 0x5A0F_1A4E)
        let count = Int(24 + 56 * amount)
        return (0..<count).map { _ in
            let x0 = rng.next() * size.width
            let y0 = rng.next() * size.height
            let radius = 0.9 + rng.next() * 1.4
            let near = (radius - 0.9) / 1.4
            let speed = (0.08 + 0.10 * near) * size.height
            let period = 2.4 + 1.6 * rng.next()
            let phase = rng.next()
            let sway = (5 + 7 * near) * sin(2 * .pi * (time / period + phase))
            return Flake(x: wrapped(x0 + sway, span: size.width),
                         y: wrapped(y0 + speed * time, span: size.height),
                         radius: radius)
        }
    }

    /// Puffs across the upper sky, more with the cover, drifting left with the wind (the way the rain
    /// leans), the wider, nearer ones a little faster. A puff leaves at the left edge and comes back in
    /// at the right, so the wrap is the box plus a puff's width each side.
    static func clouds(cover: Double, size: CGSize, time: TimeInterval) -> [Puff] {
        cloudLanes(cover: cover, size: size).map { $0.puff(at: time, across: size.width) }
    }

    static func cloudLanes(cover: Double, size: CGSize) -> [Lane] {
        guard cover > 0.12 else { return [] }
        var rng = Generator(seed: 0xC10D_D81F)
        let count = Int((cover * 9).rounded())
        return (0..<count).map { _ in
            let x0 = rng.next() * size.width
            let y = (0.06 + rng.next() * 0.48) * size.height
            let w = (0.16 + rng.next() * 0.20) * size.width
            let h = w * (0.28 + rng.next() * 0.14)
            // A puff crosses the box in half a minute to a minute: slow enough to be cloud, quick
            // enough that a glance at the card sees it move.
            let speed = (0.015 + 0.02 * (w / size.width - 0.16) / 0.20) * size.width
            return Lane(x0: x0, y: y, width: w, height: h, speed: speed)
        }
    }

    /// Three low, wide banks drifting through the fog veil, so fog is weather and not only a tint.
    static func fogBanks(size: CGSize, time: TimeInterval) -> [Puff] {
        fogLanes(size: size).map { $0.puff(at: time, across: size.width) }
    }

    static func fogLanes(size: CGSize) -> [Lane] {
        var rng = Generator(seed: 0xF06B_A4C5)
        return (0..<3).map { index in
            let w = (0.55 + rng.next() * 0.35) * size.width
            let h = (0.08 + rng.next() * 0.06) * size.height
            let y = (0.58 + 0.14 * Double(index) + rng.next() * 0.08) * size.height
            let x0 = rng.next() * size.width
            let speed = (0.015 + 0.01 * rng.next()) * size.width
            return Lane(x0: x0, y: y, width: w, height: h, speed: speed)
        }
    }
}

// MARK: - The overlay

/// The weather over a sky, as one still frame: cloud puffs across the upper sky, rain or snow down all of
/// it, fog banks low down. What a widget and the settings' pictures show; in the app it moves
/// (`SkyWeatherLayers`), with the same clouds and as much falling.
struct SkyWeatherOverlay: View {
    let look: SkyWeatherLook
    /// True over a night gradient: the clouds go grey instead of white.
    let night: Bool

    var body: some View {
        Canvas { context, size in
            Self.draw(in: &context, size: size, look: look, night: night, time: 0)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    static func draw(in context: inout GraphicsContext, size: CGSize, look: SkyWeatherLook, night: Bool, time: TimeInterval) {
        drawSky(in: &context, size: size, look: look, night: night, time: time)
        drawPrecipitation(in: &context, size: size, look: look, night: night, time: time)
    }

    /// How strongly a puff shows. Kept faint (Abu, 2026-10-11: "clouds are too strong"; they were
    /// bright white blobs on every cloudy sky), and fading as the sky greys over: an overcast sky is
    /// one grey, its tint already says so, and separate puffs on it read as decoration rather than
    /// weather.
    static func cloudOpacity(_ look: SkyWeatherLook, night: Bool) -> Double {
        (night ? 0.03 + 0.06 * look.cloudCover : 0.06 + 0.10 * look.cloudCover) * (1 - 0.55 * look.overcast)
    }

    /// A puff is three overlapping ellipses blurred together, so it reads as cloud rather than as a disc:
    /// how far each is from the middle and how large, in widths of the puff.
    static let puffLobes: [(dx: Double, scale: Double)] = [(-0.28, 0.72), (0.0, 1.0), (0.3, 0.8)]
    static func cloudBlur(width: Double) -> Double { max(8, width * 0.03) }
    static func fogBlur(width: Double) -> Double { max(10, width * 0.05) }

    /// The clouds and the fog.
    static func drawSky(in context: inout GraphicsContext, size: CGSize, look: SkyWeatherLook, night: Bool, time: TimeInterval) {
        guard !look.isClear, size.width > 1, size.height > 1 else { return }

        let puffs = SkyWeatherField.clouds(cover: look.cloudCover, size: size, time: time)
        if !puffs.isEmpty {
            let alpha = cloudOpacity(look, night: night)
            let fill = night ? Color(white: 0.78) : Color.white
            var clouds = context
            clouds.addFilter(.blur(radius: cloudBlur(width: size.width)))
            for puff in puffs {
                for (dx, scale) in puffLobes {
                    let rect = CGRect(x: puff.x + dx * puff.width - puff.width * scale / 2,
                                      y: puff.y - puff.height * scale / 2,
                                      width: puff.width * scale, height: puff.height * scale)
                    clouds.fill(Path(ellipseIn: rect), with: .color(fill.opacity(alpha)))
                }
            }
        }

        // Fog: a veil that thickens toward the ground, where fog sits, with banks drifting through it.
        if look.fog > 0 {
            let veil = night ? Color(white: 0.6) : Color.white
            context.fill(Path(CGRect(origin: .zero, size: size)),
                         with: .color(veil.opacity(0.10 * look.fog)))
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: [veil.opacity(0), veil.opacity(0.32 * look.fog)]),
                startPoint: CGPoint(x: size.width / 2, y: size.height * 0.35),
                endPoint: CGPoint(x: size.width / 2, y: size.height)
            ))
            var banks = context
            banks.addFilter(.blur(radius: fogBlur(width: size.width)))
            for bank in SkyWeatherField.fogBanks(size: size, time: time) {
                let rect = CGRect(x: bank.x - bank.width / 2, y: bank.y - bank.height / 2,
                                  width: bank.width, height: bank.height)
                banks.fill(Path(ellipseIn: rect), with: .color(veil.opacity((night ? 0.07 : 0.11) * look.fog)))
            }
        }
    }

    /// The rain or the snow.
    static func drawPrecipitation(in context: inout GraphicsContext, size: CGSize, look: SkyWeatherLook, night: Bool,
                                  time: TimeInterval) {
        guard !look.isClear, size.width > 1, size.height > 1 else { return }

        switch look.precipitation {
        case .none:
            break
        case .rain(let amount):
            let ink = Color.white.opacity(night ? 0.16 : 0.24)
            for streak in SkyWeatherField.rain(amount: amount, size: size, time: time) {
                var path = Path()
                path.move(to: CGPoint(x: streak.x, y: streak.y))
                path.addLine(to: CGPoint(x: streak.x - streak.length * 0.25, y: streak.y + streak.length))
                context.stroke(path, with: .color(ink), lineWidth: 1)
            }
        case .snow(let amount):
            let ink = Color.white.opacity(night ? 0.45 : 0.6)
            for flake in SkyWeatherField.snow(amount: amount, size: size, time: time) {
                let r = flake.radius
                context.fill(Path(ellipseIn: CGRect(x: flake.x - r, y: flake.y - r, width: 2 * r, height: 2 * r)),
                             with: .color(ink))
            }
        }
    }
}

// MARK: - Trying a condition on

/// A condition the weather sheet can try on the sky (Abu, 2026-10-19: "allow me to preview somehow all
/// the other conditions"): WeatherKit's raw value, the sentence and symbol Apple Weather gives it, and
/// the cloud cover that goes with it. The sky paints from `SkyWeatherLook(condition:cloudCover:)`, so
/// this list names every look that initializer can produce, once each; conditions that paint the same
/// sky (windy, hot and frigid are all a clear one) are left out.
struct SkyWeatherCondition: Identifiable, Equatable {
    let condition: String
    let text: String
    let symbolName: String
    let cloudCover: Double

    var id: String { condition }

    static let all: [SkyWeatherCondition] = [
        // Its own key: "Clear" alone is also a menu action ("مسح"), and the sky's "Clear" is "صافٍ".
        .init(condition: "clear", text: String(localized: "weather.clear", defaultValue: "Clear"), symbolName: "sun.max.fill", cloudCover: 0.03),
        .init(condition: "mostlyClear", text: String(localized: "Mostly Clear"), symbolName: "sun.min.fill", cloudCover: 0.2),
        .init(condition: "partlyCloudy", text: String(localized: "Partly Cloudy"), symbolName: "cloud.sun.fill", cloudCover: 0.45),
        .init(condition: "mostlyCloudy", text: String(localized: "Mostly Cloudy"), symbolName: "cloud.fill", cloudCover: 0.75),
        .init(condition: "cloudy", text: String(localized: "Cloudy"), symbolName: "cloud.fill", cloudCover: 0.98),
        .init(condition: "drizzle", text: String(localized: "Drizzle"), symbolName: "cloud.drizzle.fill", cloudCover: 0.85),
        .init(condition: "rain", text: String(localized: "Rain"), symbolName: "cloud.rain.fill", cloudCover: 0.95),
        .init(condition: "heavyRain", text: String(localized: "Heavy Rain"), symbolName: "cloud.heavyrain.fill", cloudCover: 1.0),
        .init(condition: "isolatedThunderstorms", text: String(localized: "Isolated Thunderstorms"), symbolName: "cloud.bolt.fill", cloudCover: 0.7),
        .init(condition: "thunderstorms", text: String(localized: "Thunderstorms"), symbolName: "cloud.bolt.rain.fill", cloudCover: 1.0),
        .init(condition: "flurries", text: String(localized: "Flurries"), symbolName: "cloud.snow.fill", cloudCover: 0.8),
        .init(condition: "snow", text: String(localized: "Snow"), symbolName: "cloud.snow.fill", cloudCover: 0.95),
        .init(condition: "heavySnow", text: String(localized: "Heavy Snow"), symbolName: "snowflake", cloudCover: 1.0),
        .init(condition: "sleet", text: String(localized: "Sleet"), symbolName: "cloud.sleet.fill", cloudCover: 0.95),
        .init(condition: "hail", text: String(localized: "Hail"), symbolName: "cloud.hail.fill", cloudCover: 0.95),
        .init(condition: "foggy", text: String(localized: "Fog"), symbolName: "cloud.fog.fill", cloudCover: 0.6),
        .init(condition: "haze", text: String(localized: "Haze"), symbolName: "sun.haze.fill", cloudCover: 0.3),
        .init(condition: "smoky", text: String(localized: "Smoky"), symbolName: "smoke.fill", cloudCover: 0.4),
        .init(condition: "blowingDust", text: String(localized: "Blowing Dust"), symbolName: "sun.dust.fill", cloudCover: 0.3),
    ]

    static func named(_ condition: String) -> SkyWeatherCondition? {
        all.first { $0.condition == condition }
    }

    /// Whether `precipitation` falls in this condition, for the sample numbers.
    var isWet: Bool {
        let look = SkyWeatherLook(condition: condition, cloudCover: cloudCover)
        return look.precipitation != .none
    }
}

extension SkyWeather {
    /// This reading wearing `condition`: the numbers stay (the temperature is still today's), only the
    /// sky changes. What the sheet's preview paints, so the chip and the card say "Rain" over the real
    /// degrees rather than inventing a day.
    func wearing(_ condition: SkyWeatherCondition) -> SkyWeather {
        var out = self
        out.condition = condition.condition
        out.conditionText = condition.text
        out.symbolName = condition.symbolName
        out.cloudCover = condition.cloudCover
        if condition.isWet {
            out.precipitationChance = max(out.precipitationChance ?? 0, 0.8)
            if out.precipitationMm < 0.5 { out.precipitationMm = condition.condition.contains("heavy") ? 5 : 2.4 }
        } else {
            out.precipitationChance = out.precipitationChance.map { min($0, 0.05) }
            out.precipitationMm = 0
        }
        return out
    }

    /// A made-up reading in `condition` for a place, when there is no real one to dress: the sheet's
    /// preview before the first fetch, the DEBUG `-fakeWeather` seed and the `-weatherGallery` sheet.
    static func sample(_ condition: SkyWeatherCondition, celsius: Double? = nil, latitude: Double, longitude: Double,
                       now: Date = Date()) -> SkyWeather {
        let wet = condition.isWet
        let foggy = condition.condition == "foggy"
        let temp = celsius ?? (condition.condition.contains("snow") || condition.condition == "flurries" || condition.condition == "sleet" ? -2
                               : wet ? 13 : condition.cloudCover > 0.7 ? 16 : 23)
        let humidity = foggy ? 0.97 : wet ? 0.88 : 0.35 + 0.35 * condition.cloudCover
        let uv = wet || foggy ? 1 : max(1, Int((7 * (1 - condition.cloudCover)).rounded()))
        return SkyWeather(
            fetchedAt: now, latitude: latitude, longitude: longitude,
            temperatureC: temp, apparentC: temp + (humidity > 0.7 ? 1.5 : -1), highC: temp + 4, lowC: temp - 7,
            humidity: humidity, dewPointC: temp - 8, uvIndex: uv,
            uvCategory: uv >= 8 ? String(localized: "Very High") : uv >= 6 ? String(localized: "High") : uv >= 3 ? String(localized: "Moderate") : String(localized: "Low"),
            cloudCover: condition.cloudCover, condition: condition.condition, conditionText: condition.text,
            symbolName: condition.symbolName,
            windKph: 14, windDirection: String(localized: "NW"), visibilityKm: foggy ? 0.8 : 16,
            pressureHPa: 1013, pressureTrend: String(localized: "Steady"),
            precipitationChance: wet ? 0.8 : 0.05,
            precipitationMm: wet ? (condition.condition.contains("heavy") || condition.condition == "thunderstorms" ? 5 : 2.4) : 0,
            isDaylight: true
        )
    }
}

#if DEBUG
extension SkyWeather {
    /// `-fakeWeather <preset>[,<celsius>]`: a reading for screenshots, since the simulator's Apple
    /// Weather needs the App ID's capability to answer. Presets: clear, partly, cloudy, overcast,
    /// rain, storm, snow, fog, hot (and any `SkyWeatherCondition` raw value). `night-` before one is after dark.
    static func fake(preset: String, celsius: Double?, latitude: Double, longitude: Double, now: Date = Date()) -> SkyWeather? {
        let condition: SkyWeatherCondition?
        var temperature = celsius
        let isNight = preset.hasPrefix("night-")
        let preset = isNight ? String(preset.dropFirst(6)) : preset
        switch preset {
        case "partly":   condition = .named("partlyCloudy")
        case "cloudy":   condition = .named("mostlyCloudy")
        case "overcast": condition = .named("cloudy")
        case "storm":    condition = .named("thunderstorms")
        case "fog":      condition = .named("foggy")
        case "hot":
            condition = SkyWeatherCondition(condition: "hot", text: "Hot", symbolName: "thermometer.sun.fill", cloudCover: 0.02)
            temperature = temperature ?? 41
        default:         condition = .named(preset)
        }
        guard let condition else { return nil }
        var weather = sample(condition, celsius: temperature, latitude: latitude, longitude: longitude, now: now)
        weather.isDaylight = !isNight
        return weather
    }
}
#endif
