//
//  SettingsPictures.swift
//  Al-Islam
//
//  What a setting does to the LOOK of a screen, shown as a small picture (Abu, 2026-12-14: "make sure
//  we have previews for all relevant settings throughout the whole app"). The words of a setting have
//  had their previews since 2026-12-13 (`SettingsPreviewToggle`, `SettingsPreviewTiles`): the same
//  text as each choice draws it. These are for the settings that move, add or colour things instead:
//  the glass, the lists, the sky, the layouts. Design Grammar section 8b.
//
//  Three rules keep them honest:
//  - A setting whose effect is ONE ROW shows that row itself, live, never a picture of it
//    (`QuranReadingPreview`, `HadithReadingPreview`, `SurahDetailsPreview`): a drawing of a row drifts
//    from the row.
//  - A picture uses the app's real parts where they scale (the sky is the real gradient, sun and
//    skyline in the reader's own colours), the reader's accent everywhere, and no words that would
//    need translating.
//  - All of them sit in the tile `SettingsChoiceTiles` draws, so a picture, a word and a letter read
//    as one family.
//

import SwiftUI

/// A setting drawn as an Off picture and an On picture.
enum SettingsPicture {
    // Appearance
    case liquidGlass, glassEverywhere, roundedLists, sideNumbers, juzNumbers, accentGlow, alIslamGlow
    // Prayer
    case sky, skyFills, weather, traveling, fullPrayers, hijriAtMaghrib
    // The sections of a tab, and the card of the day at the top of one
    case travelCard, flightCard, prayerTracker, glance, summary, dailyCard, grades, shelf
    // Quran
    case pageDividers, similarCounts, wordHighlight, wordByWord, fitPage, twoPages, qiraahComparison
    // Hadith
    case arabicGrading
    // Islam
    case grid, tasbihStats, letterReadings
}

/// A switch over its Off and On pictures: `SettingsPreviewToggle` for a setting that changes how
/// something looks rather than how a word is written. One row, so the switch and its picture move
/// together. The watch, which has no room for the picture, draws the switch alone.
struct SettingsPictureToggle: View {
    let title: String
    let caption: String?
    @Binding var isOn: Bool
    let picture: SettingsPicture

    init(_ title: String, caption: String? = nil, isOn: Binding<Bool>, picture: SettingsPicture) {
        self.title = title
        self.caption = caption
        self._isOn = isOn
        self.picture = picture
    }

    var body: some View {
        #if os(iOS)
        VStack(alignment: .leading, spacing: 8) {
            SettingsToggle(title, caption: caption, isOn: $isOn)
            SettingsChoiceTiles([.init(false, String(localized: "Off")), .init(true, String(localized: "On"))]) { on in
                SettingsPictureView(picture: picture, on: on)
            }
        }
        #else
        SettingsToggle(title, caption: caption, isOn: $isOn)
        #endif
    }
}

#if os(iOS)

// MARK: - The pictures

/// One state of one setting. Everything is drawn at one size, so two tiles side by side line up and
/// the whole page keeps one rhythm.
private struct SettingsPictureView: View {
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    let picture: SettingsPicture
    let on: Bool

    @Environment(\.appearance) private var appearance
    private var accent: Color { appearance.accent }

    var body: some View {
        switch picture {
        case .liquidGlass: liquidGlass
        case .glassEverywhere: glassEverywhere
        case .roundedLists: roundedLists
        case .sideNumbers: railed(on ? ["1", "40", "80", "120", "160"] : [])
        case .juzNumbers: railed(on ? ["1", "6", "11", "16", "21", "26", "30"] : [])
        case .accentGlow:
            if !on { glow([]) } else if appearance.alIslamGlow { glow(Self.brand) } else { ownGlow }
        case .alIslamGlow:
            if on { glow(Self.brand) } else { ownGlow }
        #if HAS_ADHAN
        case .sky: skyCard(shown: on, fills: false)
        case .skyFills: skyCard(shown: true, fills: on)
        case .weather: weather
        // The same day read from the other end: Traveling Mode combines it, Show Full Prayers takes it apart.
        case .traveling: travelDay(combined: on)
        case .fullPrayers: travelDay(combined: !on)
        case .hijriAtMaghrib: hijriAtMaghrib
        case .travelCard: journeyCard("suitcase.fill")
        case .flightCard: journeyCard("airplane.departure")
        case .prayerTracker: prayerTracker
        case .glance: glance
        #else
        case .sky, .skyFills, .weather, .traveling, .fullPrayers, .hijriAtMaghrib, .travelCard, .flightCard, .prayerTracker, .glance: EmptyView()
        #endif
        case .summary: summary
        case .dailyCard: dailyCard
        case .grades: grades
        case .shelf: shelf
        case .pageDividers: pageDividers
        case .similarCounts: similarCounts
        #if HAS_QURAN
        case .wordHighlight: words(highlight: on ? 1 : nil)
        case .wordByWord: wordByWord
        case .qiraahComparison: qiraahComparison
        #else
        case .wordHighlight, .wordByWord, .qiraahComparison: EmptyView()
        #endif
        case .fitPage: fitPage
        case .twoPages: twoPages
        case .arabicGrading: arabicGrading
        case .grid: grid
        case .tasbihStats: tasbihStats
        case .letterReadings: letterReadings
        }
    }

    // MARK: Appearance

    /// The tab bar is where the glass shows most: floating over the page, or a solid strip under it.
    private var liquidGlass: some View {
        MiniScreen {
            MiniText(lines: [90, 74, 96, 60, 84, 70]).frame(maxHeight: .infinity, alignment: .top).padding(9)
            VStack {
                Spacer(minLength: 0)
                if on {
                    tabDots.frame(width: 100, height: 19)
                        .background(Capsule().fill(.ultraThinMaterial))
                        .background(Capsule().fill(Color.primary.opacity(0.06)))
                        .overlay(Capsule().strokeBorder(MiniGlass.rim, lineWidth: 1))
                        .padding(.bottom, 6)
                } else {
                    tabDots.frame(maxWidth: .infinity).frame(height: 19)
                        .background(Color(UIColor.secondarySystemGroupedBackground))
                        .overlay(alignment: .top) { Rectangle().fill(Color.primary.opacity(0.22)).frame(height: 0.75) }
                }
            }
        }
    }

    private var tabDots: some View {
        HStack(spacing: 13) {
            ForEach(0..<4, id: \.self) { index in
                Circle().fill(index == 0 ? accent : Color.primary.opacity(0.45)).frame(width: 6, height: 6)
            }
        }
    }

    private var glassEverywhere: some View {
        MiniScreen {
            VStack(spacing: 6) {
                ForEach(0..<2, id: \.self) { _ in
                    HStack(spacing: 6) {
                        ForEach(0..<2, id: \.self) { _ in
                            let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
                            MiniRow(width: 24, tint: accent)
                                .padding(.horizontal, 6)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(shape.fill(on ? AnyShapeStyle(MiniGlass.fill) : AnyShapeStyle(Color.primary.opacity(0.09))))
                                .overlay(shape.strokeBorder(on ? MiniGlass.rim : LinearGradient(colors: [.clear], startPoint: .top, endPoint: .bottom), lineWidth: 1))
                        }
                    }
                }
            }
            .padding(8)
        }
    }

    private var roundedLists: some View {
        MiniScreen {
            let rows = VStack(spacing: 0) {
                ForEach(0..<3, id: \.self) { index in
                    MiniRow(width: [58, 44, 52][index], tint: accent)
                        .padding(.horizontal, 8)
                        .frame(maxHeight: .infinity)
                    if index < 2 { Rectangle().fill(Color.primary.opacity(0.14)).frame(height: 0.75).padding(.leading, on ? 20 : 0) }
                }
            }
            if on {
                rows.background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.primary.opacity(0.09)))
                    .padding(9)
            } else {
                rows
            }
        }
    }

    /// A long list, with or without the numbers down its edge.
    private func railed(_ numbers: [String]) -> some View {
        MiniScreen {
            HStack(spacing: 4) {
                VStack(spacing: 0) {
                    ForEach(0..<5, id: \.self) { index in
                        MiniRow(width: [62, 50, 66, 46, 58][index], tint: accent.opacity(0.55)).frame(maxHeight: .infinity)
                    }
                }
                if !numbers.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(numbers, id: \.self) { number in
                            Text(number.localizedDigits)
                                .font(.system(size: 7, weight: .bold))
                                .foregroundColor(accent)
                                .frame(maxHeight: .infinity)
                        }
                    }
                }
            }
            .padding(.vertical, 6)
            .padding(.leading, 9)
            .padding(.trailing, 6)
        }
    }

    private static let brand: [Color] = [.yellow, .green]

    /// The glow in the reader's own color. Under Multicolor that is a color a tab, so the four tabs stand side
    /// by side.
    @ViewBuilder
    private var ownGlow: some View {
        if appearance.multicolor {
            MiniScreen {
                HStack(spacing: 4) {
                    ForEach(AccentColor.placeSwatches.indices, id: \.self) { index in
                        ZStack(alignment: .top) {
                            Color.primary.opacity(0.07)
                            AccentColor.placeSwatches[index].opacity(0.75)
                                .mask(LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom))
                                .frame(height: 38)
                            Capsule().fill(Color.primary.opacity(0.55)).frame(width: 12, height: 3).padding(.top, 8)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                }
                .environment(\.layoutDirection, .leftToRight)
                .padding(7)
            }
        } else {
            glow([accent])
        }
    }

    /// The wash at the top of every page: one colour from the middle, or the brand's two from the
    /// corners (absolute ones, as on the page itself).
    private func glow(_ colors: [Color]) -> some View {
        MiniScreen {
            if colors.count == 1 {
                RadialGradient(colors: [colors[0].opacity(0.55), .clear], center: .top, startRadius: 2, endRadius: 78)
            } else if colors.count == 2 {
                RadialGradient(colors: [colors[0].opacity(0.50), .clear], center: UnitPoint(x: 0, y: 0), startRadius: 2, endRadius: 84)
                RadialGradient(colors: [colors[1].opacity(0.55), .clear], center: UnitPoint(x: 1, y: 0), startRadius: 2, endRadius: 84)
            }
            VStack(spacing: 8) {
                Capsule().fill(Color.primary.opacity(0.55)).frame(width: 34, height: 4)
                MiniCard { MiniText(lines: [80, 62, 72]) }
            }
            .padding(9)
        }
    }

    // MARK: Prayer

    #if HAS_ADHAN
    /// The top of the Adhan tab: the countdown card over one row of prayer times. With the sky the
    /// countdown is drawn over it; without, the same countdown stands on a plain card (Abu, 2026-12-20:
    /// "there's still a countdown, it's just not a sky countdown"), so the only thing the Show Sky
    /// tiles differ by is the sky.
    private func skyCard(shown: Bool, fills: Bool) -> some View {
        MiniScreen {
            if fills { SettingsSkyPicture(prayer: "Maghrib", style: nil, ground: 1) }
            VStack(spacing: 5) {
                ZStack {
                    if shown {
                        SettingsSkyPicture(prayer: "Maghrib", style: .pyramidsMosque, ground: 0.74, bare: fills)
                    } else {
                        RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.primary.opacity(0.08))
                    }
                    MiniCountdown(onSky: shown)
                }
                .frame(height: 40)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                MiniPrayerTimes(layout: .tiles, rows: 1, light: fills)
            }
            .padding(7)
        }
    }

    private var weather: some View {
        ZStack(alignment: .top) {
            SettingsSkyPicture(prayer: "Dhuhr", style: .pyramidsMosque,
                               weather: on ? SkyWeatherLook(condition: "rain", cloudCover: 0.9) : nil)
                .frame(width: MiniScreen<EmptyView>.size.width, height: MiniScreen<EmptyView>.size.height)
            if on {
                Image(systemName: "cloud.rain.fill")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.black.opacity(0.28)))
                    .padding(.top, 5)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    /// The traveler's day: two pairs sharing a time, or each prayer at its own.
    private func travelDay(combined: Bool) -> some View {
        MiniScreen {
            let names = combined ? ["Fajr", "Dhuhr/Asr", "Maghrib/Isha"] : ["Fajr", "Dhuhr", "Asr", "Maghrib", "Isha"]
            VStack(spacing: 0) {
                ForEach(names, id: \.self) { name in
                    HStack(spacing: 4) {
                        Text(name.prayerDisplay)
                            .font(.system(size: 9, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Spacer(minLength: 2)
                        Capsule().fill(accent.opacity(0.8)).frame(width: 20, height: 3.5)
                    }
                    .frame(maxHeight: .infinity)
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
        }
    }

    /// The same evening, after Maghrib: today's Hijri date still, or tomorrow's already.
    private var hijriAtMaghrib: some View {
        ZStack {
            SettingsSkyPicture(prayer: "Maghrib", style: nil, ground: 0.80)
                .frame(width: MiniScreen<EmptyView>.size.width, height: MiniScreen<EmptyView>.size.height)
            Text(Self.hijriDay(after: on ? 1 : 0))
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .shadow(color: .black.opacity(0.5), radius: 2)
                .padding(.horizontal, 6)
        }
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    /// The Adhan tab under its countdown: the card of a journey, over the prayer times.
    private func journeyCard(_ symbol: String) -> some View {
        MiniScreen {
            VStack(spacing: 7) {
                HStack(spacing: 5) {
                    Image(systemName: symbol)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(accent)
                        .frame(width: 14)
                    VStack(alignment: .leading, spacing: 3) {
                        Capsule().fill(Color.primary.opacity(0.55)).frame(width: 34, height: 3)
                        Capsule().fill(Color.primary.opacity(0.28)).frame(width: 50, height: 3)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 5)
                .frame(height: 22)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.primary.opacity(0.09)))
                .opacity(on ? 1 : 0)
                MiniPrayerTimes(layout: .tiles, rows: 1, light: false).frame(height: 27)
            }
            .padding(.horizontal, 8)
        }
    }

    /// The Adhan tab under its countdown: the prayer times, and the tracker's five marks below them.
    private var prayerTracker: some View {
        MiniScreen {
            VStack(spacing: 7) {
                MiniPrayerTimes(layout: .tiles, rows: 1, light: false).frame(height: 27)
                HStack(spacing: 0) {
                    ForEach(0..<5, id: \.self) { index in
                        Image(systemName: index < 3 ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(index < 3 ? accent : Color.primary.opacity(0.3))
                            .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 22)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.primary.opacity(0.09)))
                .opacity(on ? 1 : 0)
            }
            .padding(.horizontal, 8)
        }
    }

    /// The foot of the Adhan tab: the times, and the small tiles under them, each with its own mark.
    private var glance: some View {
        MiniScreen {
            VStack(spacing: 7) {
                MiniPrayerTimes(layout: .tiles, rows: 1, light: false).frame(height: 22)
                VStack(spacing: 4) {
                    ForEach([["location.fill", "safari.fill"], ["sun.max.fill", "moon.fill"]], id: \.self) { symbols in
                        HStack(spacing: 4) {
                            ForEach(symbols, id: \.self) { symbol in
                                HStack(spacing: 4) {
                                    Image(systemName: symbol).font(.system(size: 7, weight: .bold)).foregroundColor(accent)
                                    Capsule().fill(Color.primary.opacity(0.4)).frame(width: 22, height: 3)
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 13)
                                .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Color.primary.opacity(0.09)))
                            }
                        }
                    }
                }
                .opacity(on ? 1 : 0)
            }
            .padding(.horizontal, 8)
        }
    }

    /// "Rajab 5", the day and month alone, with the reader's own adjustment.
    private static func hijriDay(after days: Int) -> String {
        let calendar = Settings.shared.hijriCalendar
        let date = calendar.date(byAdding: .day, value: Settings.shared.hijriOffset + days, to: Date()) ?? Date()
        return hijriFormatter.string(from: date)
    }

    private static let hijriFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .islamicUmmAlQura)
        formatter.locale = AppLanguage.isEnglish ? Locale(identifier: "en") : .current
        formatter.setLocalizedDateFormatFromTemplate("MMMMd")
        formatter.useMarkedHijriMonths()
        return formatter
    }()
    #endif

    // MARK: Sections of a tab

    /// The top of the Quran and Hadith tabs: your two tiles, then the list; or the list alone.
    private var summary: some View {
        MiniScreen {
            VStack(spacing: 6) {
                if on {
                    HStack(spacing: 5) {
                        ForEach(["sparkles", "book.fill"], id: \.self) { symbol in
                            VStack(alignment: .leading, spacing: 4) {
                                Image(systemName: symbol).font(.system(size: 7, weight: .bold)).foregroundColor(accent)
                                Capsule().fill(Color.primary.opacity(0.4)).frame(width: 34, height: 3)
                            }
                            .padding(.horizontal, 6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .frame(height: 24)
                            .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(accent.opacity(0.16)))
                        }
                    }
                }
                listRows(on ? 2 : 4)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 8)
        }
    }

    /// The card of the day over its list: a line of Arabic and what it says.
    private var dailyCard: some View {
        MiniScreen {
            VStack(spacing: 6) {
                if on {
                    VStack(alignment: .leading, spacing: 4) {
                        MiniAyah(width: 78, tint: nil)
                        Capsule().fill(accent.opacity(0.75)).frame(width: 64, height: 3)
                    }
                    .padding(.horizontal, 7)
                    .frame(height: 24)
                    .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(accent.opacity(0.16)))
                }
                listRows(on ? 2 : 4)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 8)
        }
    }

    /// The hadith books, and under them how each one's hadiths are graded.
    private var grades: some View {
        MiniScreen {
            VStack(spacing: 6) {
                listRows(on ? 2 : 4)
                if on {
                    VStack(spacing: 4) {
                        ForEach([[0.90, 0.07], [0.62, 0.22], [0.48, 0.30]], id: \.self) { shares in
                            GeometryReader { geo in
                                HStack(spacing: 0) {
                                    Color.green.frame(width: geo.size.width * shares[0])
                                    Color.yellow.frame(width: geo.size.width * shares[1])
                                    Color.red
                                }
                            }
                            .frame(height: 4.5)
                            .clipShape(Capsule())
                        }
                    }
                    .padding(6)
                    .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color.primary.opacity(0.09)))
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 8)
        }
    }

    /// The hadith books, and under them the same books standing on a shelf.
    private var shelf: some View {
        MiniScreen {
            VStack(spacing: 6) {
                listRows(on ? 2 : 4)
                if on {
                    VStack(spacing: 0) {
                        HStack(alignment: .bottom, spacing: 2) {
                            ForEach([[13, 24], [15, 24], [9, 24], [12, 24], [6, 20], [16, 20], [8, 16], [3, 13]], id: \.self) { size in
                                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                                    .fill(accent.opacity(size[0].isMultiple(of: 2) ? 0.65 : 0.95))
                                    .frame(width: CGFloat(size[0]) * 0.8, height: CGFloat(size[1]))
                            }
                        }
                        Capsule().fill(Color.primary.opacity(0.3)).frame(height: 2.5)
                    }
                    .padding(6)
                    .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color.primary.opacity(0.09)))
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 8)
        }
    }

    private func listRows(_ count: Int) -> some View {
        VStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { index in
                MiniRow(width: [62, 50, 66, 46][index], tint: accent.opacity(0.55)).frame(maxHeight: .infinity)
            }
        }
    }

    // MARK: Quran

    /// The list reader as the switch changes it: the surah's name, and a divider where a page begins, in the
    /// reader's own words ("Page 2 • Juz 1", page in the accent, juz quieter in the list). It drew a
    /// book icon and a bare number, which the reader never shows (Abu, 2026-12-20: "not very accurate").
    private var pageDividers: some View {
        MiniScreen {
            VStack(spacing: 6) {
                Capsule().fill(Color.primary.opacity(0.55)).frame(width: 38, height: 4.5)
                MiniAyah(width: 92, tint: accent)
                if on { pageJuzLine }
                MiniAyah(width: 76, tint: accent)
                if !on { MiniAyah(width: 88, tint: accent) }
            }
            .padding(.horizontal, 9)
        }
    }

    /// One page-and-juz line between two rules, as `SurahView.boundaryDivider` draws it.
    private var pageJuzLine: some View {
        HStack(spacing: 4) {
            Rectangle().fill(accent.opacity(0.45)).frame(height: 0.75)
            (Text(String(localized: "Page \(2)")).foregroundColor(accent)
                + Text(verbatim: " \u{2022} ").foregroundColor(accent)
                + Text(String(localized: "Juz \(1)")).foregroundColor(.secondary))
                .font(.system(size: 7, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .layoutPriority(1)
            Rectangle().fill(accent.opacity(0.45)).frame(height: 0.75)
        }
    }

    private var similarCounts: some View {
        MiniScreen {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 5) {
                    Text(verbatim: "1:2".localizedDigits)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(Color.primary.opacity(0.10)))
                    if on {
                        HStack(spacing: 2.5) {
                            Image(systemName: "doc.on.doc")
                            Text(verbatim: "18".localizedDigits)
                        }
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(accent.opacity(0.18)))
                    }
                    Spacer(minLength: 0)
                }
                .font(.system(size: 8, weight: .bold))
                .foregroundColor(accent)
                MiniAyah(width: 94, tint: accent)
                MiniText(lines: [80, 50], opacity: 0.22)
            }
            .padding(.horizontal, 9)
        }
    }

    #if HAS_QURAN
    /// The first words of Al-Fatihah's second ayah, from the app's own text and in the reader's own
    /// face: the ayah every other Quran preview shows.
    private var ayahWords: [String] {
        let ayah = QuranData.shared.ayah(surah: 1, ayah: 2)?.textArabic ?? ""
        return Array(ayah.split(separator: " ").prefix(3).map(String.init))
    }

    /// The word being recited, under the same wash the reader lays on it (`WordByWord`'s 0.34).
    private func words(highlight: Int?) -> some View {
        MiniScreen {
            HStack(spacing: 3) {
                ForEach(Array(ayahWords.enumerated()), id: \.offset) { index, word in
                    Text(word)
                        .font(Font.arabic(Settings.shared.quranDisplayFontName, size: 17))
                        .padding(.horizontal, 2)
                        .background(RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(index == highlight ? accent.opacity(0.34) : Color.clear))
                }
            }
            .arabicFontDesign(custom: true)
            .environment(\.layoutDirection, .rightToLeft)
            .minimumScaleFactor(0.7)
        }
    }

    private var wordByWord: some View {
        MiniScreen {
            HStack(alignment: .top, spacing: on ? 8 : 4) {
                ForEach(Array(ayahWords.enumerated()), id: \.offset) { index, word in
                    VStack(spacing: 3) {
                        Text(word)
                            .font(Font.arabic(Settings.shared.quranDisplayFontName, size: 16))
                            .arabicFontDesign(custom: true)
                        if on {
                            Capsule().fill(Color.primary.opacity(0.45)).frame(width: [26, 18, 16][index], height: 3)
                            Capsule().fill(accent.opacity(0.7)).frame(width: [20, 14, 12][index], height: 3)
                        }
                    }
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
        }
    }

    /// The bar at the foot of both readers: the page and the juz, and the qiraah beside them once it is on.
    private var qiraahComparison: some View {
        MiniScreen {
            VStack(spacing: 7) {
                MiniAyah(width: 98, tint: accent)
                MiniAyah(width: 82, tint: accent)
                HStack(spacing: 0) {
                    placePart(String(localized: "Page \(2)"))
                    placeRule
                    placePart(String(localized: "Juz \(1)"))
                    if on {
                        placeRule
                        placePart(QiraatProfiles.shortName(of: Settings.Riwayah.hafsTag).localizedDisplay, lit: true)
                    }
                }
                .frame(height: 19)
                .background(Capsule().fill(Color.primary.opacity(0.10)))
                .clipShape(Capsule())
            }
            // The lines end where the bar does, clear of the screen's edge.
            .frame(width: 106)
        }
    }

    private var placeRule: some View {
        Rectangle().fill(Color.primary.opacity(0.18)).frame(width: 0.75, height: 10)
    }

    private func placePart(_ name: String, lit: Bool = false) -> some View {
        Text(verbatim: name.localizedDigits)
            .font(.system(size: 7.5, weight: .bold))
            .foregroundColor(accent)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, 3)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(lit ? accent.opacity(0.22) : .clear)
    }

    #endif

    /// The whole printed page inside the screen, or the page at full width, running off the bottom.
    private var fitPage: some View {
        MiniPhone(width: 42, height: 66) {
            MiniPage(lines: 11, accent: accent)
                .frame(width: on ? 30 : 38, height: on ? 50 : 86)
                .frame(width: 42, height: 66, alignment: on ? .center : .top)
                .padding(.top, on ? 0 : 5)
        }
    }

    private var twoPages: some View {
        MiniPhone(width: 112, height: 62) {
            HStack(spacing: 2) {
                ForEach(0..<(on ? 2 : 1), id: \.self) { _ in
                    MiniPage(lines: 8, accent: accent).frame(width: 40, height: 52)
                }
            }
        }
    }

    // MARK: Hadith

    private var arabicGrading: some View {
        MiniScreen {
            VStack(spacing: 8) {
                MiniAyah(width: 94, tint: nil)
                MiniText(lines: [92, 70], opacity: 0.22).frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 5) {
                    Text("Sahih")
                    if on { Text(verbatim: "\u{0635}\u{064E}\u{062D}\u{0650}\u{064A}\u{062D}") }
                    Spacer(minLength: 0)
                }
                .font(.system(size: 9, weight: .bold))
                .foregroundColor(.green)
            }
            .padding(.horizontal, 9)
        }
    }

    // MARK: Islam

    private var grid: some View {
        MiniScreen {
            if on {
                VStack(spacing: 5) {
                    ForEach(0..<2, id: \.self) { _ in
                        HStack(spacing: 5) {
                            ForEach(0..<3, id: \.self) { _ in
                                VStack(spacing: 4) {
                                    RoundedRectangle(cornerRadius: 2.5, style: .continuous).fill(accent).frame(width: 9, height: 9)
                                    Capsule().fill(Color.primary.opacity(0.35)).frame(width: 18, height: 3)
                                }
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color.primary.opacity(0.09)))
                            }
                        }
                    }
                }
                .padding(7)
            } else {
                VStack(spacing: 0) {
                    ForEach(0..<4, id: \.self) { index in
                        MiniRow(width: [62, 50, 66, 46][index], tint: accent).frame(maxHeight: .infinity)
                    }
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
            }
        }
    }

    private var tasbihStats: some View {
        MiniScreen {
            VStack(spacing: 7) {
                if on {
                    HStack(spacing: 5) {
                        ForEach(["flame.fill", "sum"], id: \.self) { symbol in
                            HStack(spacing: 3) {
                                Image(systemName: symbol).font(.system(size: 7, weight: .bold)).foregroundColor(accent)
                                Capsule().fill(Color.primary.opacity(0.4)).frame(width: 18, height: 3)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 16)
                            .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color.primary.opacity(0.09)))
                        }
                    }
                }
                Text(verbatim: "33".localizedDigits)
                    .font(.system(size: 13, weight: .bold).monospacedDigit())
                    .foregroundColor(accent)
                    .frame(width: 34, height: 34)
                    .overlay(Circle().stroke(Color.primary.opacity(0.14), lineWidth: 3))
                    .overlay(Circle().trim(from: 0, to: 0.33).stroke(accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .ringFromTop())
            }
            .padding(.horizontal, 9)
        }
    }

    /// بَ بِ بُ, with the readings under them or without. Off shows them: the switch HIDES them.
    private var letterReadings: some View {
        MiniScreen {
            HStack(spacing: 12) {
                ForEach([("\u{0628}\u{064E}", "ba"), ("\u{0628}\u{0650}", "bi"), ("\u{0628}\u{064F}", "bu")], id: \.1) { letter, reading in
                    VStack(spacing: 2) {
                        Text(letter)
                            .font(Font.arabic(Settings.shared.nonQuranArabicFontName, size: 20))
                            .arabicFontDesign(custom: Settings.shared.nonQuranArabicFontName != Settings.systemArabicFontName)
                        if !on {
                            Text(verbatim: reading).font(.system(size: 9)).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
        }
    }
}

// MARK: - Pictures with their own choices

/// A color theme as a page of the app in its own two colors: the page, and the rows on it. System is both
/// halves of the device's own, light and dark.
struct ThemePicture: View {
    /// `AppearanceSettings.colorSchemeString`'s name for it.
    let theme: String

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        ZStack {
            if theme == "system" {
                page("light")
                page("dark").clipShape(LowerHalf())
            } else {
                page(theme)
            }
        }
        .frame(width: 46, height: 58)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Color.primary.opacity(0.18), lineWidth: 1))
    }

    private func page(_ theme: String) -> some View {
        let dark = theme == "dark" || theme == "gray"
        let traits = UITraitCollection(userInterfaceStyle: dark ? .dark : .light)
        let colors = Settings.readingThemeColors(theme)
            ?? (ground: Color(UIColor.systemGroupedBackground.resolvedColor(with: traits)),
                row: Color(UIColor.secondarySystemGroupedBackground.resolvedColor(with: traits)))
        let ink: Color = dark ? .white : .black
        return VStack(spacing: 5) {
            Capsule().fill(ink.opacity(0.65)).frame(width: 18, height: 3.5)
            ForEach(0..<2, id: \.self) { index in
                RoundedRectangle(cornerRadius: 4, style: .continuous).fill(colors.row)
                    .overlay(alignment: .leading) {
                        Capsule().fill(ink.opacity(0.42)).frame(width: index == 0 ? 24 : 17, height: 3).padding(.leading, 5)
                    }
            }
        }
        .padding(6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(colors.ground)
    }

    /// Below the line from the bottom left corner to the top right.
    private struct LowerHalf: Shape {
        func path(in rect: CGRect) -> Path {
            Path { path in
                path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
                path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
                path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
                path.closeSubpath()
            }
        }
    }
}

#if HAS_ADHAN
/// The prayer layouts (`PrayerList.PrayerDisplayMode`), each as the six prayers it arranges. The
/// fourth prayer is the current one, in the accent, as the tab marks it.
struct PrayerLayoutPicture: View {
    let layout: PrayerList.PrayerDisplayMode

    var body: some View {
        MiniPrayerTimes(layout: layout, rows: 2, light: false)
            .padding(6)
            .frame(width: 92, height: 62)
    }
}

/// The countdown card in miniature: CURRENT on the left and UPCOMING on the right, the time left
/// between them, and its bar. White over the sky, in the text's own color on the plain card.
struct MiniCountdown: View {
    let onSky: Bool
    /// The skyline stands between the names and the time left, as on the card.
    var overSkyline = false
    @Environment(\.appearance) private var appearance

    var body: some View {
        let ink: Color = onSky ? .white : .primary
        VStack(spacing: 3) {
            MiniCountdownNames(onSky: onSky)
            if overSkyline { Spacer(minLength: 0) }
            Text(verbatim: "2:10".localizedDigits)
                .font(.system(size: 10, weight: .bold).monospacedDigit())
                .foregroundStyle(ink)
                .shadow(color: onSky ? .black.opacity(0.35) : .clear, radius: 1.5)
            ZStack(alignment: .leading) {
                Capsule().fill(ink.opacity(0.22))
                Capsule().fill(onSky ? Color.white : appearance.accent).frame(width: 16)
            }
            .frame(height: 2.5)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 5)
    }
}

/// The two prayers at the card's top corners.
private struct MiniCountdownNames: View {
    let onSky: Bool
    /// The lines under the names, shorter beside the dial.
    var detail: CGFloat = 28
    @Environment(\.appearance) private var appearance

    var body: some View {
        let ink: Color = onSky ? .white : .primary, name = onSky ? Color.white : appearance.accent
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Capsule().fill(name).frame(width: min(20, detail), height: 3.5)
                Capsule().fill(ink.opacity(0.45)).frame(width: detail, height: 2.5)
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 2) {
                Capsule().fill(name).frame(width: min(24, detail), height: 3.5)
                Capsule().fill(ink.opacity(0.45)).frame(width: detail, height: 2.5)
            }
        }
    }
}

/// The countdown's three looks, side by side: the sun over the skyline, the day as a ring round the time
/// left, and the same countdown on a plain card. The first two on the reader's own sunset.
struct SkyCountdownPicture: View {
    let style: SkyCountdownStyle
    @Environment(\.appearance) private var appearance
    /// Three fit a row.
    private static let size = CGSize(width: 90, height: 56)

    var body: some View {
        ZStack {
            switch style {
            case .horizon:
                SettingsSkyPicture(prayer: "Maghrib", style: .pyramidsMosque, ground: 0.6)
                MiniCountdown(onSky: true, overSkyline: true)
            case .dial:
                SettingsSkyPicture(prayer: "Maghrib", style: nil, ground: 1)
                MiniCountdownNames(onSky: true, detail: 14)
                    .padding(7)
                    .frame(maxHeight: .infinity, alignment: .top)
                ring
            case .plain:
                Color.primary.opacity(0.08)
                MiniCountdown(onSky: false)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityHidden(true)
    }

    private var ring: some View {
        let center = CGPoint(x: Self.size.width / 2, y: Self.size.height / 2)
        return ZStack {
            Circle().fill(Color.black.opacity(0.34)).frame(width: 36, height: 36)
            Canvas { context, _ in
                for step in 0..<72 {
                    let from = Double(step) * 5
                    var arc = Path()
                    arc.addArc(center: center, radius: 20, startAngle: .degrees(from - 90), endAngle: .degrees(from - 84), clockwise: false)
                    context.stroke(arc, with: .color(SkyHeightPalette.color(55 * cos((from + 2.5) * .pi / 180) + 2)), lineWidth: 4.5)
                }
                var gone = Path()
                gone.addArc(center: center, radius: 25, startAngle: .degrees(-35), endAngle: .degrees(-10), clockwise: false)
                context.stroke(gone, with: .color(appearance.accent), style: StrokeStyle(lineWidth: 1.75, lineCap: .round))
            }
            Text(verbatim: "2:10".localizedDigits)
                .font(.system(size: 10, weight: .bold).monospacedDigit())
                .foregroundStyle(.white)
            Circle()
                .fill(Color(red: 1, green: 0.93, blue: 0.72))
                .frame(width: 8, height: 8)
                .shadow(color: .orange.opacity(0.8), radius: 3)
                .modifier(DialPlace(angle: 80, center: center, radius: 20))
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// The skyline's choices, on the reader's own sunset.
struct SkylinePicture: View {
    /// Nil is Off.
    let style: SkySceneStyle?

    var body: some View {
        SettingsSkyPicture(prayer: "Maghrib", style: style)
            .frame(width: MiniScreen<EmptyView>.size.width, height: MiniScreen<EmptyView>.size.height)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

#endif

#if HAS_QURAN
/// What Test Mode hides, and what a tap brings back: three ayahs of the list reader, each a line of Arabic
/// over its translation, with a soft bar where a line is hidden.
struct TestModePicture: View {
    enum Look { case hides(QuranTestHiding), reveals(QuranTestReveal) }
    let look: Look
    @Environment(\.appearance) private var appearance

    var body: some View {
        MiniScreen {
            VStack(spacing: 7) {
                switch look {
                case .hides(let hiding):
                    ForEach(0..<2, id: \.self) { index in
                        VStack(spacing: 5) {
                            veil
                            if hiding == .everything {
                                veil
                            } else {
                                MiniText(lines: [index == 0 ? 88 : 70], opacity: 0.45).frame(height: 8)
                            }
                        }
                    }
                case .reveals(let reveal):
                    // The third is the one tapped.
                    ForEach(0..<4, id: \.self) { index in
                        let shown = reveal == .throughSelected ? index < 3 : index == 2
                        ZStack {
                            if shown { MiniAyah(width: [92, 74, 86, 80][index], tint: appearance.accent) } else { veil }
                        }
                        .frame(height: 9)
                        .overlay {
                            if index == 2 {
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .strokeBorder(appearance.accent, lineWidth: 1)
                                    .padding(.horizontal, -4)
                                    .padding(.vertical, -3)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 10)
        }
    }

    private var veil: some View {
        RoundedRectangle(cornerRadius: 3, style: .continuous).fill(Color.primary.opacity(0.10)).frame(height: 8)
    }
}

/// The surah list's own row for Al-Fatihah, as the list draws it now: with its details, or its name
/// alone. The row itself and not a drawing of it, so it cannot fall behind the row.
struct SurahDetailsPreview: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        if let surah = QuranData.shared.surah(1) {
            SurahRow(surah: surah, isFavorite: false, hideInfo: !quranDisplay.showFullSurahRow)
                .equatable()
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.05)))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

#endif

/// Where a hadith's chain of narrators stands.
struct HadithChainPicture: View {
    enum Place { case above, below, hidden }
    let place: Place
    @Environment(\.appearance) private var appearance

    var body: some View {
        VStack(spacing: 7) {
            if place == .above { chain }
            VStack(alignment: .trailing, spacing: 4) {
                ForEach([68, 54, 62], id: \.self) { width in
                    Capsule().fill(Color.primary.opacity(0.55)).frame(width: width, height: 4)
                }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            if place == .below { chain }
        }
        .environment(\.layoutDirection, .leftToRight)
        .padding(.horizontal, 4)
        // Three stand side by side inside a settings card, down to a 375-point phone.
        .frame(width: 78, height: 62)
    }

    private var chain: some View {
        HStack(spacing: 4) {
            Image(systemName: "link").font(.system(size: 7, weight: .bold)).foregroundColor(appearance.accent)
            VStack(alignment: .trailing, spacing: 3) {
                Capsule().fill(Color.primary.opacity(0.26)).frame(height: 2.5)
                Capsule().fill(Color.primary.opacity(0.26)).frame(width: 40, height: 2.5)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(5)
        .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color.primary.opacity(0.07)))
    }
}

/// How much of an article opens: its core, all of it, or its diagrams alone.
struct ArticleLengthPicture: View {
    let length: ArticleLength
    @Environment(\.appearance) private var appearance

    var body: some View {
        Group {
            switch length {
            case .short:
                VStack(alignment: .leading, spacing: 5) { heading; MiniText(lines: [70, 62]); Spacer(minLength: 0) }
            case .long:
                VStack(alignment: .leading, spacing: 5) { heading; MiniText(lines: [70, 62, 68, 54, 66, 40]); Spacer(minLength: 0) }
            case .diagrams:
                VStack(spacing: 0) {
                    node(26)
                    Rectangle().fill(Color.primary.opacity(0.3)).frame(width: 1, height: 7)
                    Rectangle().fill(Color.primary.opacity(0.3)).frame(width: 51, height: 1)
                    HStack(spacing: 5) {
                        ForEach(0..<3, id: \.self) { _ in
                            VStack(spacing: 0) {
                                Rectangle().fill(Color.primary.opacity(0.3)).frame(width: 1, height: 7)
                                node(20)
                            }
                        }
                    }
                }
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 4)
        .frame(width: 78, height: 62)
    }

    private var heading: some View {
        Capsule().fill(appearance.accent).frame(width: 40, height: 4.5)
    }

    private func node(_ width: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(appearance.accent.opacity(0.22))
            .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(appearance.accent.opacity(0.7), lineWidth: 1))
            .frame(width: width, height: 15)
    }
}

#if HAS_ADHAN
/// The sky card in miniature: the real gradient for one prayer in the reader's own colours, the real
/// light, and the real skyline, with the sun standing where it does not hide the buildings.
struct SettingsSkyPicture: View {
    let prayer: String
    /// Nil draws no skyline.
    var style: SkySceneStyle? = .pyramidsMosque
    var weather: SkyWeatherLook? = nil
    /// Where the ground runs, 0 top to 1 bottom; 1 is a sky with none.
    var ground: CGFloat = 0.76
    /// The card on a page that already wears the sky: the sun and the land, no sky of its own.
    var bare: Bool = false
    var sunSize: CGFloat = 9
    /// Where the sun or the moon stands while it is high, across the picture and down to the ground; in the middle
    /// unless something is written there (the welcome's first page).
    var high = UnitPoint(x: 0.5, y: 0.42)
    /// How far it has come up from behind the land to its place, 0 to 1 (the welcome's first page).
    var risen: CGFloat = 1

    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let hexes = settings.skyGradientHexes(for: prayer)
            let colors = weather.map { SkyWeatherTint.colors(hexes: hexes, look: $0) } ?? hexes.map { Color(hex: $0) ?? .black }
            let groundY = size.height * ground
            // Fajr's sun is still under the ground, and Isha's sky is the moon's.
            let night = prayer == "Isha", dawn = prayer == "Fajr"
            let low = prayer == "Maghrib" || prayer == "Shurooq" || dawn
            let sun = CGPoint(x: size.width * (low ? 0.56 : high.x), y: groundY * (low ? 0.78 : prayer == "Asr" ? high.y + 0.12 : high.y))
            let clarity = weather?.starFactor ?? 1
            let light = SkyLight(marker: sun, sunriseX: dawn ? sun.x : 0, sunsetX: size.width,
                                 height: night ? -0.9 : dawn ? -0.06 : low ? 0.12 : 0.9, horizon: 0,
                                 beforeNoon: dawn, day: night || dawn ? 0 : 1, clarity: clarity)
            let sky = SkyScene.skyComponents(of: colors, at: ground)
            ZStack {
                if !bare { SkyGradient.fill(colors, ground: ground) }
                if night || dawn {
                    Canvas { context, size in
                        for star in SkyStars.all {
                            SkyStars.draw(star, in: context, size: size, alpha: star.brightness * (night ? 0.8 : 0.3))
                        }
                    }
                }
                SkyAtmosphere(light: light, groundY: groundY, fadesAtSides: bare, haloDiameter: size.height * 1.1)
                if ground < 1, night {
                    let moon = size.height * 0.16
                    SkyMoonPicture(date: Date(), diameter: moon)
                        .position(x: sun.x, y: sun.y + (1 - risen) * (groundY - sun.y + moon))
                } else if ground < 1, !dawn {
                    Circle().fill(light.color).frame(width: sunSize, height: sunSize)
                        .position(x: sun.x, y: sun.y + (1 - risen) * (groundY - sun.y + sunSize)).opacity(clarity)
                }
                if let weather {
                    SkyWeatherOverlay(look: weather, night: false)
                }
                if ground < 1 {
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: groundY))
                        path.addLine(to: CGPoint(x: size.width, y: groundY))
                    }
                    .stroke(Color.white.opacity(0.4), lineWidth: 0.75)
                }
                if let style {
                    SkySceneView(horizonY: groundY, tint: SkyScene.tint(overSky: sky), style: style)
                }
            }
        }
        .environment(\.colorScheme, .dark)
        .allowsHitTesting(false)
    }
}

#endif

// MARK: - The kit

/// The small screen every picture is drawn on.
private struct MiniScreen<Content: View>: View {
    static var size: CGSize { CGSize(width: 124, height: 70) }
    @ViewBuilder let content: () -> Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        ZStack { content() }
            .frame(width: Self.size.width, height: Self.size.height)
            .background(Color(UIColor.systemBackground))
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.primary.opacity(0.14), lineWidth: 1))
    }
}

/// A phone's outline, for the two settings about how a page sits on the screen.
private struct MiniPhone<Content: View>: View {
    let width: CGFloat
    let height: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        content()
            .frame(width: width, height: height)
            .background(Color(UIColor.systemBackground))
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.primary.opacity(0.35), lineWidth: 1.5))
            .frame(height: 70)
    }
}

/// A printed mushaf page: its frame and its lines.
private struct MiniPage: View {
    let lines: Int
    let accent: Color

    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<lines, id: \.self) { _ in
                Capsule().fill(Color.primary.opacity(0.45)).frame(height: 2).frame(maxHeight: .infinity)
            }
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 3)
        .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(accent.opacity(0.75), lineWidth: 1))
    }
}

private struct MiniText: View {
    let lines: [CGFloat]
    var opacity: Double = 0.30

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(lines.indices, id: \.self) { index in
                Capsule().fill(Color.primary.opacity(opacity)).frame(width: lines[index], height: 3.5)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct MiniCard<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        content().padding(7)
            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.primary.opacity(0.09)))
    }
}

private struct MiniRow: View {
    let width: CGFloat
    let tint: Color
    var body: some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2, style: .continuous).fill(tint).frame(width: 7, height: 7)
            Capsule().fill(Color.primary.opacity(0.32)).frame(width: width, height: 3.5)
            Spacer(minLength: 0)
        }
    }
}

/// A line of Arabic: against the right edge, with its ayah mark where the Quran has one.
private struct MiniAyah: View {
    let width: CGFloat
    let tint: Color?
    var body: some View {
        HStack(spacing: 4) {
            if let tint { Circle().strokeBorder(tint, lineWidth: 1.5).frame(width: 8, height: 8) }
            Capsule().fill(Color.primary.opacity(0.55)).frame(width: width - (tint == nil ? 0 : 12), height: 4.5)
        }
        .environment(\.layoutDirection, .leftToRight)
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
}

private enum MiniGlass {
    static var rim: LinearGradient {
        LinearGradient(colors: [Color.primary.opacity(0.55), Color.primary.opacity(0.12), Color.primary.opacity(0.35)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    static var fill: LinearGradient {
        LinearGradient(colors: [Color.primary.opacity(0.20), Color.primary.opacity(0.06)], startPoint: .top, endPoint: .bottom)
    }
}

#if HAS_ADHAN
/// The prayers as one of the layouts arranges them, drawn small.
struct MiniPrayerTimes: View {
    let layout: PrayerList.PrayerDisplayMode
    let rows: Int
    /// Over a sky: white on glass, whatever the phone's appearance.
    let light: Bool
    @Environment(\.appearance) private var appearance

    private let current = 4
    private var ink: Color { light ? .white : .primary }

    var body: some View {
        switch layout {
        case .tiles, .centeredTiles:
            VStack(spacing: 4) {
                ForEach(0..<rows, id: \.self) { row in
                    HStack(spacing: 4) { ForEach(0..<3, id: \.self) { tile(row * 3 + $0) } }
                }
            }
        case .grid:
            VStack(spacing: 0) {
                ForEach(0..<rows, id: \.self) { row in
                    HStack(spacing: 0) {
                        ForEach(0..<3, id: \.self) { column in
                            let index = row * 3 + column
                            VStack(spacing: 3.5) {
                                bar(index, 11, quiet: true)
                                bar(index, 18).scaleEffect(y: 1.5)
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(highlight(index, radius: 4))
                            .padding(2)
                            .overlay(alignment: .leading) {
                                if column > 0 { Rectangle().fill(ink.opacity(0.16)).frame(width: 0.75).padding(.vertical, 4) }
                            }
                        }
                    }
                    .overlay(alignment: .top) {
                        if row > 0 { Rectangle().fill(ink.opacity(0.16)).frame(height: 0.75) }
                    }
                }
            }
        case .list:
            VStack(spacing: 0) {
                ForEach([1, 3, 4, 5], id: \.self) { index in
                    HStack(spacing: 4) { dot(index); bar(index, 24); Spacer(minLength: 0); bar(index, 16, quiet: true); ring }
                        .frame(maxHeight: .infinity)
                    if index != 5 { Rectangle().fill(ink.opacity(0.14)).frame(height: 0.75) }
                }
            }
        case .split:
            HStack(spacing: 8) {
                ForEach(0..<2, id: \.self) { column in
                    VStack(spacing: 2) {
                        ForEach(0..<3, id: \.self) { row in
                            let index = column == 0 ? row : row + 3
                            HStack(spacing: 2) { dot(index); bar(index, 10); Spacer(minLength: 0); bar(index, 10, quiet: true) }
                                .padding(.horizontal, 3)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(highlight(index, radius: 4))
                        }
                    }
                }
            }
        case .row:
            HStack(spacing: 2) {
                ForEach(0..<6, id: \.self) { index in
                    VStack(spacing: 4) { bar(index, 8); dot(index, size: 6); bar(index, 9, quiet: true) }
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .background(highlight(index, radius: 4))
                }
            }
        }
    }

    /// Glass Cards lead with the prayer's mark and wear the bell; Filled Cards centre it on a flat fill.
    private func tile(_ index: Int) -> some View {
        let glass = layout == .tiles
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        return VStack(alignment: glass ? .leading : .center, spacing: 3) {
            dot(index)
            bar(index, 13)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: glass ? .leading : .center)
        .padding(.horizontal, 4)
        .overlay(alignment: .topTrailing) { if glass { ring.padding(3) } }
        .background(shape.fill(index == current ? AnyShapeStyle(appearance.accent.opacity(0.45))
                                                : glass ? AnyShapeStyle(LinearGradient(colors: [ink.opacity(0.18), ink.opacity(0.06)], startPoint: .top, endPoint: .bottom))
                                                        : AnyShapeStyle(ink.opacity(0.11))))
        .overlay(shape.strokeBorder(glass ? ink.opacity(0.30) : .clear, lineWidth: 0.75))
    }

    private var ring: some View { Circle().strokeBorder(appearance.accent, lineWidth: 1).frame(width: 5, height: 5) }

    private func dot(_ index: Int, size: CGFloat = 4.5) -> some View {
        Circle().fill(index == current ? (light ? Color.white : appearance.accent) : ink.opacity(0.55)).frame(width: size, height: size)
    }

    private func bar(_ index: Int, _ width: CGFloat, quiet: Bool = false) -> some View {
        Capsule()
            .fill(index == current && !light ? appearance.accent.opacity(quiet ? 0.7 : 1) : ink.opacity(quiet ? 0.28 : 0.5))
            .frame(width: width, height: 2.75)
    }

    private func highlight(_ index: Int, radius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(appearance.accent.opacity(index == current ? 0.26 : 0))
    }
}
#endif
#endif
