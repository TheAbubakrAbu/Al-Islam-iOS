#if os(iOS)
import SwiftUI

/// Where the Hijri Calendar page's pictures start, in both of its modes.
enum HijriPicturesAnchor {
    static let id = "hijriPictures"
}

/// Today as this tab counts it: the day turns at Maghrib where that is chosen, and moves by the reader's
/// own adjustment. The calendar's pictures take all four numbers, so every date they print is the tab's.
struct AdhanHijriToday: Equatable {
    let year: Int, month: Int, day: Int
    /// The reader's adjustment, in days.
    let shift: Int

    /// One number for the day, to hang a picture's identity on.
    var stamp: Int { year * 10_000 + month * 100 + day }

    static func now(_ settings: Settings = .shared) -> AdhanHijriToday {
        let calendar = settings.hijriCalendar, effective = settings.effectiveHijriReferenceDate()
        let adjusted = calendar.date(byAdding: .day, value: settings.hijriOffset, to: effective) ?? effective
        let parts = calendar.dateComponents([.year, .month, .day], from: adjusted)
        return AdhanHijriToday(year: parts.year ?? 1448, month: parts.month ?? 1, day: parts.day ?? 1, shift: settings.hijriOffset)
    }
}

struct CalendarView: View {
    private let settings = Settings.shared
    @Environment(\.pageOpening) private var pageOpening
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    enum DisplayMode: String {
        case events, calendar
    }

    // Persisted so the tab remembers its last mode. Kept in @State (not bound directly to @AppStorage)
    // so toggling stays animated; we just mirror the value into storage on change.
    @AppStorage("hijriCalendarDisplayMode") private var savedModeRaw = DisplayMode.events.rawValue
    @State private var mode: DisplayMode

    /// Pass a mode to force one half of the screen open regardless of what was last used - the Hijri
    /// Converter's "See All Hijri Events" link asks for `.events`, since landing a reader who wants the
    /// dates list on the month grid (because that is what they last looked at) is not what they tapped.
    init(mode forced: DisplayMode? = nil) {
        let raw = UserDefaults.standard.string(forKey: "hijriCalendarDisplayMode") ?? DisplayMode.events.rawValue
        _mode = State(initialValue: forced ?? DisplayMode(rawValue: raw) ?? .events)
    }
    @State private var nearestEventId = ""
    @State private var hijriYear = 1445
    @State private var hijriMonth = 1
    @State private var didAutoScrollToNearest = false
    @State private var eventRows: [HijriEventRowModel] = []
    @State private var nearestEventRow: HijriEventRowModel?

    // Hijri year currently shown in the events list. `resolvedCurrentYear` is the "today" year the
    // list opens on (rolled to next year when every event for the real year has already passed);
    // `displayedYear` is what the stepper points at and can be moved freely within the bounds below.
    @State private var displayedYear = 1445
    @State private var resolvedCurrentYear = 1445
    @State private var didInitializeYear = false

    private static let minHijriYear = 1300
    private static let maxHijriYear = 1600

    private static let monthSymbols = [
        String(localized: "Muharram"), String(localized: "Safar"), String(localized: "Rabi al-Awwal"), String(localized: "Rabi al-Thani"),
        String(localized: "Jumada al-Ula"), String(localized: "Jumada al-Thani"), String(localized: "Rajab"), String(localized: "Sha'ban"),
        String(localized: "Ramadan"), String(localized: "Shawwal"), String(localized: "Dhul Qi'dah"), String(localized: "Dhul Hijjah")
    ]

    /// Each event's Gregorian date. The calendar is set explicitly (a device on the Islamic calendar
    /// printed a second Hijri date here, and "Copy Gregorian Date" copied it), and the template puts the
    /// parts in the language's own order ("Monday, March 1, 2027" in English).
    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.setLocalizedDateFormatFromTemplate("EEEEMMMMdyyyy")
        return formatter
    }()

    /// A year without a thousands separator ("1448", not "1,448"), in the locale's digits.
    static func yearText(_ year: Int) -> String {
        year.formatted(.number.grouping(.never))
    }

    var body: some View {
        applyToolbar(to:
            Group {
                if mode == .calendar {
                    // A ScrollView, not a list: the Now Playing bar in a sheet comes from here.
                    HijriMonthCalendarView()
                        .sheetNowPlayingBar()
                } else {
                    eventsList
                }
            }
            .navigationTitle("Hijri Calendar")
            .openScreen(.hijriCalendar)
            .onChange(of: mode) { newValue in
                savedModeRaw = newValue.rawValue
            }
        )
        .navigationViewStyle(.stack)
    }

    private var calendarModeButton: some View {
        Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut(duration: 0.2)) {
                mode = (mode == .calendar) ? .events : .calendar
            }
        } label: {
            Image(systemName: mode == .calendar ? "list.bullet" : "calendar")
        }
        .accessibilityLabel(mode == .calendar ? "Show Islamic dates list" : "Show Hijri calendar")
    }

    private var hijriInfoButton: some View {
        // A toolbar button has no room for an "already here" caption, so this one simply disables:
        // a greyed info glyph reads correctly as "nothing more to open from here".
        OpenScreenLink(screen: .hijriArticle, captionless: true) {
            HijriCalendarView()
        } label: {
            Image(systemName: "info.circle")
        }
        .accessibilityLabel("Learn about the Hijri Calendar")
    }

    @ViewBuilder
    private func applyToolbar(to base: some View) -> some View {
        base.toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                hijriInfoButton
            }
            
            ToolbarItem(placement: .navigationBarTrailing) {
                calendarModeButton
            }
        }
    }

    private static let ummAlQuraEN: Calendar = {
        var calendar = Calendar(identifier: .islamicUmmAlQura)
        calendar.locale = Locale(identifier: "en")
        calendar.timeZone = .autoupdatingCurrent   // not the launch zone (P1)
        return calendar
    }()

    /// Which Hijri month it is right now, so the list can mark it. Reads the same Umm al-Qura calendar the rest of
    /// the screen does, and honours BOTH the user's Hijri offset and the Maghrib switch - the same derivation as
    /// the month grid's `todayHijriComponents()`, so the two halves of this screen can never disagree on "now".
    private var currentHijriMonthNumber: Int {
        let calendar = Self.ummAlQuraEN
        let effective = settings.effectiveHijriReferenceDate()
        let adjusted = calendar.date(byAdding: .day, value: settings.hijriOffset, to: effective) ?? effective
        return calendar.component(.month, from: adjusted)
    }

    private var eventsList: some View {
        // Once per render, not per row: `currentHijriMonthNumber` was re-deriving the hijri month inside
        // each of the 12 month rows, and `nextEventID` re-filtered every event row from within every event
        // row (O(n²)). Same values either way - just computed once.
        let currentMonthNumber = currentHijriMonthNumber
        let today = AdhanHijriToday.now(settings)
        let todayStart = Calendar.current.startOfDay(for: settings.effectiveHijriReferenceDate())
        // A night is on until Fajr.
        let nightStart = Calendar.current.startOfDay(for: settings.currentTrackerDay())
        let nextID = eventRows
            .filter { $0.begins >= ($0.isNight ? nightStart : todayStart) }
            .min(by: { $0.begins < $1.begins })?
            .id

        return ScrollViewReader { proxy in
            List {
                Group {
                    Section(header: Text("WHAT IS HIJRI?")) {
                        Text("The Hijri calendar is the Islamic lunar calendar. It tracks months by moon cycles, so dates shift through the solar year and are primarily used for Islamic worship and sacred days.")
                            .font(.subheadline)
                            .foregroundColor(.primary)

                        Text("Islamic events are calculated using the Umm al-Qura Hijri method selected in app settings.")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        Button {
                            settings.hapticFeedback()
                            withAnimation(.easeInOut(duration: 0.2)) {
                                mode = .calendar
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "calendar")
                                Text("Open Hijri Calendar")
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundColor(settings.accentColor.color)
                        }

                        // Both are `OpenScreenLink`s: this screen and the Converter each offer the
                        // other, which is a corridor you could walk forever. Reached FROM the
                        // Converter, the second row greys out rather than disappearing.
                        OpenScreenLink(screen: .hijriArticle) {
                            HijriCalendarView()
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: NewerSymbol.named("book.pages"))
                                Text("Learn About the Hijri Calendar")
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundColor(settings.accentColor.color)
                        }

                        OpenScreenLink(screen: .hijriConverter) {
                            DateView()
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "calendar.badge.clock")
                                Text("Open Hijri Date Converter")
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundColor(settings.accentColor.color)
                        }
                    }

                    Section(header: Text("THE TWELVE ISLAMIC AND HIJRI MONTHS")) {
                        ForEach(hijriMonths) { month in
                            HijriMonthRow(month: month, isCurrent: month.number == currentMonthNumber)
                                .equatable()
                        }
                    }

                    // The year being listed, as a wheel over the dates it marks (Abu, 2026-12-22: "include
                    // Hijri calendar diagrams and charts in Hijri calendar in adhan"). It follows the
                    // year stepper below, and carries the hand only on the year being lived.
                    Section(header: Text("IN PICTURES")) {
                        DataChartBlock(title: String(localized: "Twelve months, four of them sacred"), note: nil) {
                            YearWheel(year: displayedYear, month: displayedYear == today.year ? today.month : 1,
                                      today: displayedYear == today.year ? (today.month, today.day) : nil, shift: today.shift)
                                .id(displayedYear * 10_000 + today.stamp % 10_000)
                        }
                        .id(HijriPicturesAnchor.id)
                        NavigationLink(destination: LazyDestination {
                            HijriPicturesView(year: today.year, month: today.month, day: today.day, shift: today.shift)
                        }) {
                            PictureDoorLabel(title: String(localized: "The Calendar in Pictures"),
                                             caption: String(localized: "This month's moons, the year as a wheel, Ramadan through the seasons, and your age by the moon")) {
                                MoonRingPlate()
                            }
                        }
                    }

                    Section(header: Text("IMPORTANT ISLAMIC DATES")) {
                        yearStepperRow
                            .listRowSeparator(.hidden)

                        ForEach(eventRows, id: \.id) { row in
                            HijriEventRow(
                                row: row,
                                isPast: row.begins < (row.isNight ? nightStart : todayStart),
                                isNext: row.id == nextID,
                                today: row.isNight ? nightStart : todayStart
                            )
                            .id(row.id)
                        }

                        yearStepperRow
                            .listRowSeparator(.hidden)
                    }
                }
                .themedListRowBackground()
            }
            .onAppear {
                updateInformation()
                guard !didAutoScrollToNearest else { return }
                nearestEventId = nearestEventRow?.id ?? ""
                didAutoScrollToNearest = true
                #if DEBUG
                // `-scrollToHijriPictures`: the wheel instead of the next date. Headless verification only.
                if ProcessInfo.processInfo.arguments.contains("-scrollToHijriPictures") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { proxy.scrollTo(HijriPicturesAnchor.id, anchor: .top) }
                    return
                }
                #endif

                if !nearestEventId.isEmpty {
                    pageOpening.whenBuilt {
                        withAnimation {
                            proxy.scrollTo(nearestEventId, anchor: .top)
                        }
                    }
                }
            }
            .safeAreaInset(edge: .top) {
                dateOverlayHeader
            }
            .applyConditionalListStyle()
        }
    }

    private func buildEventRows(forHijriYear year: Int) -> [HijriEventRowModel] {
        settings.specialEvents.map { event in
            var components = event.1
            components.year = year
            // Reverse the manual offset, exactly like the month grid's `gregorianDate(forDay:)` - the
            // stored hijri date is the ADJUSTED one the user sees, so its Gregorian day moves the other
            // way. Without this the list's dates, countdowns, and past-graying sat `hijriOffset` days
            // off from the grid on the same screen.
            let unadjusted = settings.hijriCalendar.date(from: components) ?? Date()
            let date = settings.hijriCalendar.date(byAdding: .day, value: -settings.hijriOffset, to: unadjusted) ?? unadjusted
            let monthName = Self.monthSymbols[(components.month ?? 1) - 1]
            let day = components.day ?? 1

            return HijriEventRowModel(
                id: event.0,
                title: event.0.localizedDisplay,
                subtitle: event.2.localizedDisplay,
                description: event.3.localizedDisplay,
                hijriDateText: String(localized: "\(day) \(monthName), \(Self.yearText(year)) AH"),
                hijriDay: day.formatted(),
                hijriMonth: monthName,
                gregorianDateText: Self.formatter.string(from: date),
                date: date
            )
        }
    }

    /// The Islamic year runs Muharram → Dhul Hijjah. Once every event for `currentYear` has already
    /// passed (e.g. late Dhul Hijjah), the list should open on the next Hijri year so it leads with
    /// the upcoming Islamic New Year instead of being entirely grayed out.
    private func resolvedDisplayYear(forCurrentYear currentYear: Int) -> Int {
        let todayStart = Calendar.current.startOfDay(for: Date())
        let allPast = settings.specialEvents.allSatisfy { event in
            var components = event.1
            components.year = currentYear
            guard let unadjusted = settings.hijriCalendar.date(from: components) else { return true }
            // Same offset reversal as `buildEventRows` - the rollover decision must see the dates the list shows.
            let date = settings.hijriCalendar.date(byAdding: .day, value: -settings.hijriOffset, to: unadjusted) ?? unadjusted
            return date < todayStart
        }
        return currentYear + (allPast ? 1 : 0)
    }

    private func reloadEventRows() {
        eventRows = buildEventRows(forHijriYear: displayedYear)
        nearestEventRow = nearestEventRow(in: eventRows)
    }

    private func changeYear(by delta: Int) {
        let target = displayedYear + delta
        guard (Self.minHijriYear...Self.maxHijriYear).contains(target) else { return }
        displayedYear = target
        reloadEventRows()
    }

    private func goToCurrentYear() {
        guard displayedYear != resolvedCurrentYear else { return }
        displayedYear = resolvedCurrentYear
        reloadEventRows()
    }

    /// Approximate Gregorian span the displayed Hijri year covers, derived from the event dates.
    private var gregorianSpanText: String? {
        let dates = eventRows.map(\.date)
        guard let first = dates.min(), let last = dates.max() else { return nil }
        let gregorian = Calendar(identifier: .gregorian)
        let startYear = gregorian.component(.year, from: first)
        let endYear = gregorian.component(.year, from: last)
        return startYear == endYear ? String(localized: "≈ \(Self.yearText(startYear)) CE") : String(localized: "≈ \(Self.yearText(startYear))–\(Self.yearText(endYear)) CE")
    }

    @ViewBuilder
    private var yearStepperRow: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                yearArrow("chevron.backward", enabled: displayedYear > Self.minHijriYear) {
                    changeYear(by: -1)
                }

                VStack(spacing: 2) {
                    Text("\(Self.yearText(displayedYear)) AH")
                        .font(.title3.weight(.semibold))
                        .foregroundColor(.primary)
                        .monospacedDigit()

                    if let gregorianSpanText {
                        Text(gregorianSpanText)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .frame(maxWidth: .infinity)

                yearArrow("chevron.forward", enabled: displayedYear < Self.maxHijriYear) {
                    changeYear(by: 1)
                }
            }

            if displayedYear != resolvedCurrentYear {
                Button {
                    settings.hapticFeedback()
                    withAnimation { goToCurrentYear() }
                } label: {
                    Label("Go to This Year", systemImage: "calendar.badge.clock")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(settings.accentColor.color)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(settings.accentColor.color.opacity(0.12))
                        .clipShape(ChipShape(.caption))
                        .contentShape(Capsule())
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
    }

    private func yearArrow(_ systemName: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            guard enabled else { return }
            settings.hapticFeedback()
            withAnimation { action() }
        } label: {
            Image(systemName: systemName)
                .font(.body.weight(.semibold))
                .foregroundColor(enabled ? settings.accentColor.color : Color(UIColor.tertiaryLabel))
                .frame(width: 44, height: 44)
                .background((enabled ? settings.accentColor.color : Color(UIColor.tertiaryLabel)).opacity(0.12))
                .clipShape(Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private func nearestEventRow(in rows: [HijriEventRowModel]) -> HijriEventRowModel? {
        let now = Date()
        return rows.min { lhs, rhs in
            abs(lhs.date.timeIntervalSince(now)) < abs(rhs.date.timeIntervalSince(now))
        }
    }

    @ViewBuilder
    private var dateOverlayHeader: some View {
        if let hijriDate = settings.hijriDate {
            VStack(spacing: 2) {
                Text(hijriDate.companionLine)
                    .foregroundColor(settings.accentColor.color)
                    .font(.headline)
                    .multilineTextAlignment(.center)

                Text(hijriDate.arabic.localizedDigits.shownTashkeel)
                    .foregroundColor(settings.accentColor.color)
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
            }
            .padding()
            // Two lines, so a card's corners rather than a capsule's.
            .conditionalGlassEffect(rectangle: true, cornerRadius: 18)
            .padding(.horizontal, 22)
            .padding(.top, 2)
        }
    }

    private func updateInformation() {
        // Maghrib switch AND manual offset, like every other "today in hijri" on this screen - the
        // reference date alone put the events list a day (or a year, near Muharram 1) off for offset users.
        let effective = settings.effectiveHijriReferenceDate()
        let currentDate = settings.hijriCalendar.date(byAdding: .day, value: settings.hijriOffset, to: effective) ?? effective
        let components = settings.hijriCalendar.dateComponents([.year, .month], from: currentDate)
        hijriYear = components.year ?? 1445
        hijriMonth = components.month ?? 1
        resolvedCurrentYear = resolvedDisplayYear(forCurrentYear: hijriYear)
        if !didInitializeYear {
            displayedYear = resolvedCurrentYear
            didInitializeYear = true
        }
        reloadEventRows()
        settings.updateDates()
    }
}

private struct HijriEventRowModel {
    let id: String
    let title: String
    let subtitle: String
    let description: String
    let hijriDateText: String
    /// The badge's two halves, kept apart rather than split back out of `hijriDateText` (whose Arabic
    /// form has its own comma and digits).
    let hijriDay: String
    let hijriMonth: String
    let gregorianDateText: String
    let date: Date

    var isNight: Bool { Settings.nightEventTitles.contains(id) }
    /// A night begins the evening before the date it is listed under, as the banner and the tile count it.
    var begins: Date { isNight ? Calendar.current.date(byAdding: .day, value: -1, to: date) ?? date : date }
}

/// An Islamic date as a card rather than a wall of stacked text: the Hijri day in a badge on the left (the
/// thing you actually scan for), the event and its meaning in the middle, and how far away it is on the right.
/// Past events grey out; the next one coming up is called out, since that's the only row anyone is looking for.
private struct HijriEventRow: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let row: HijriEventRowModel
    let isPast: Bool
    /// True for the soonest upcoming event - exactly one row in the list.
    var isNext: Bool = false
    /// The day the countdown counts from.
    let today: Date

    /// "in 12 days" / "today" / "in 3 months". Nil once the event has passed.
    private var countdownText: String? {
        guard !isPast else { return nil }
        let days = Calendar.current.dateComponents([.day], from: today,
                                                   to: Calendar.current.startOfDay(for: row.begins)).day ?? 0
        switch days {
        case ..<0:  return nil
        case 0:     return row.isNight ? String(localized: "Tonight") : String(localized: "Today")
        case 1:     return row.isNight ? String(localized: "Tomorrow night") : String(localized: "Tomorrow")
        case 2...30: return String(localized: "in \(days) days")
        default:
            let months = max(days / 30, 1)
            return months == 1 ? String(localized: "in 1 month") : String(localized: "in \(months) months")
        }
    }

    /// The Hijri day and month of "10 Muharram, 1448 AH", so the badge can stack the number over the month
    /// name. The year is dropped: the whole list is one year, and the section header already says which.
    private var hijriParts: (day: String, month: String) {
        (row.hijriDay, row.hijriMonth)
    }

    private var accent: Color { settings.accentColor.color }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            dateBadge

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(row.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(isPast ? .primary.opacity(0.6) : .primary)

                    if isNext, let countdownText {
                        Text(countdownText.localizedUppercase)
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(accent)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(accent.opacity(0.18)))
                    }
                }

                Text(row.subtitle)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(isPast ? accent.opacity(0.5) : accent)

                Text(row.description)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 6) {
                    Text(row.gregorianDateText)
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                    if !isNext, let countdownText {
                        Text("·")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)

                        Text(countdownText)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
                .padding(.top, 1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 6)
        .opacity(isPast ? 0.5 : 1)
        .contextMenu {
            // Two rows under one caption: they were five lines that each began with "Copy".
            MenuRow(String(localized: "Copy")) {
                copyButton(String(localized: "Name"), systemImage: "textformat", value: row.title)
                copyButton(String(localized: "Description"), systemImage: "text.alignleft",
                           value: [row.subtitle, row.description].filter { !$0.isEmpty }.joined(separator: "\n"))
            }
            MenuRow {
                copyButton(String(localized: "Hijri"), systemImage: "moon", value: row.hijriDateText)
                copyButton(String(localized: "Gregorian"), systemImage: "calendar", value: row.gregorianDateText)
            }
        }
    }

    /// The Hijri day, large, over its month - a calendar tile, so the eye can run down the column.
    private var dateBadge: some View {
        VStack(spacing: 0) {
            Text(hijriParts.day)
                .font(.title3.weight(.bold))
                .monospacedDigit()
                // One line that shrinks to its tile: at the largest text sizes a two-digit day
                // wrapped or was cut (2026-12-25). The same on the three day numbers below.
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(isNext ? Color.white : accent)

            Text(hijriParts.month)
                .font(.system(size: 9, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(isNext ? Color.white.opacity(0.9) : Color.secondary)
                .padding(.horizontal, 2)
        }
        .frame(width: 52, height: 48)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isNext ? accent : accent.opacity(0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(isNext ? Color.clear : accent.opacity(0.2), lineWidth: 1)
        )
    }

    private func copyButton(_ title: String, systemImage: String, value: String) -> some View {
        MenuRowButton(title, systemImage: systemImage, columns: 2) { AppClipboard.copy(value) }
    }
}

// MARK: - Hijri Month Calendar (grid)

struct HijriMonthCalendarView: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @Environment(\.appearance) private var appearance
    @Environment(\.layoutDirection) private var layoutDirection

    @State private var displayedYear = 1445
    @State private var displayedMonth = 1
    @State private var selectedDay: Int?
    @State private var didInitialize = false

    private static let minHijriYear = 1300
    private static let maxHijriYear = 1600

    private static let monthSymbols = [
        String(localized: "Muharram"), String(localized: "Safar"), String(localized: "Rabi al-Awwal"), String(localized: "Rabi al-Thani"),
        String(localized: "Jumada al-Ula"), String(localized: "Jumada al-Thani"), String(localized: "Rajab"), String(localized: "Sha'ban"),
        String(localized: "Ramadan"), String(localized: "Shawwal"), String(localized: "Dhul Qi'dah"), String(localized: "Dhul Hijjah")
    ]

    private static let weekdaySymbols = [String(localized: "Sun"), String(localized: "Mon"), String(localized: "Tue"), String(localized: "Wed"), String(localized: "Thu"), String(localized: "Fri"), String(localized: "Sat")]

    // Templates, not fixed patterns: "EEEE, MMMM d, yyyy" is the English order (Arabic writes the day
    // first). The calendar is set before the template, which reads it.
    private static let gregFullFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.setLocalizedDateFormatFromTemplate("MMMMdyyyy")
        return f
    }()

    private static let weekdayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.setLocalizedDateFormatFromTemplate("EEEE")
        return f
    }()

    private static let gregMonthYearFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.setLocalizedDateFormatFromTemplate("MMMyyyy")
        return f
    }()

    /// The Gregorian month's short name, set over the cell where a new Gregorian month starts.
    private static let gregShortMonthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.setLocalizedDateFormatFromTemplate("MMM")
        return f
    }()

    private var hijriCalendar: Calendar { settings.hijriCalendar }
    private var accent: Color { settings.accentColor.color }
    /// The reading theme's card color when there is one (the system card was white on Sepia).
    private var cardFill: Color { appearance.themeRowBackground ?? Color(UIColor.secondarySystemGroupedBackground) }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(spacing: 14) {
                monthHeader
                calendarCard
                selectedDayCard
                monthEvents
                pictures
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        #if DEBUG
        // `-scrollToHijriPictures`: the pictures sit under the grid, out of a headless shot's reach.
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-scrollToHijriPictures") else { return }
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            proxy.scrollTo(HijriPicturesAnchor.id, anchor: .top)
        }
        #endif
        }
        .onAppear {
            settings.updateDates()
            guard !didInitialize else { return }
            didInitialize = true
            let today = todayHijriComponents()
            displayedYear = today.year ?? displayedYear
            displayedMonth = today.month ?? displayedMonth
        }
        // The events list beside this mode washes itself through `applyConditionalListStyle`; the
        // calendar grid is a plain ScrollView and needs the same light explicitly.
        .accentWashedBackground()
    }

    // MARK: Header

    private var displayedMonthInfo: HijriMonth { hijriMonths[displayedMonth - 1] }

    /// The month as one card (Abu, 2026-12-06: "Make Hijri calendar look better"): its Arabic name over
    /// its English one between the month arrows with its Gregorian span under them, then the year
    /// stepper, a sacred month's mark and the way back to today, and what the month is known for.
    private var monthHeader: some View {
        VStack(spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                stepArrow(systemName: "chevron.backward", label: String(localized: "Previous Month")) { changeMonth(by: -1) }

                VStack(spacing: 2) {
                    // Hijri month names in the calendar always use the basic face: dates and their
                    // labels stay in the system font; the Quranic faces are for scripture.
                    Text(displayedMonthInfo.arabic.shownTashkeel)
                        .font(.title3)
                        .arabicFontDesign(custom: false)
                        .foregroundColor(accent)
                    Text(Self.monthSymbols[displayedMonth - 1])
                        .font(.title2.weight(.bold))
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.center)
                        // Wraps at large text rather than shrinking (Abu, 2026-12-10: "it's chopped").
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    if let gregorianRange = gregorianRangeText {
                        Text(gregorianRange)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)

                stepArrow(systemName: "chevron.forward", label: String(localized: "Next Month")) { changeMonth(by: 1) }
            }

            HStack(spacing: 8) {
                yearStepper
                if displayedMonthInfo.isSacred {
                    Label("Sacred Month", systemImage: "moon.stars.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(accent)
                        .padding(.horizontal, 10)
                        .frame(height: 32)
                        .background(ChipShape(.caption).fill(accent.opacity(0.12)))
                }
                if !isViewingTodayMonth {
                    Button {
                        settings.hapticFeedback()
                        goToToday()
                    } label: {
                        Label("Today", systemImage: "arrow.uturn.backward")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .frame(height: 32)
                            .background(ChipShape(.caption).fill(accent))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Go to Today")
                }
            }

            Text(displayedMonthInfo.note)
                .font(.footnote)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(cardFill))
    }

    /// The year in a capsule with its own small arrows: the month arrows walk across a year's end on
    /// their own, so this one is for a jump of a whole year.
    private var yearStepper: some View {
        HStack(spacing: 0) {
            yearArrow(systemName: "chevron.backward", enabled: displayedYear > Self.minHijriYear,
                      label: String(localized: "Previous Year")) { changeYear(by: -1) }
            Text("\(CalendarView.yearText(displayedYear)) AH")
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundColor(.primary)
                .padding(.horizontal, 2)
            yearArrow(systemName: "chevron.forward", enabled: displayedYear < Self.maxHijriYear,
                      label: String(localized: "Next Year")) { changeYear(by: 1) }
        }
        .frame(height: 32)
        .background(ChipShape(.subheadline).fill(Color.primary.opacity(0.06)))
    }

    private var isViewingTodayMonth: Bool {
        let t = todayHijriComponents()
        return t.year == displayedYear && t.month == displayedMonth
    }

    private func yearArrow(systemName: String, enabled: Bool, label: String, action: @escaping () -> Void) -> some View {
        Button {
            guard enabled else { return }
            settings.hapticFeedback()
            action()
        } label: {
            Image(systemName: systemName)
                .font(.caption.weight(.bold))
                .foregroundColor(enabled ? accent : Color(UIColor.tertiaryLabel))
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    private func stepArrow(systemName: String, label: String, action: @escaping () -> Void) -> some View {
        Button {
            settings.hapticFeedback()
            action()
        } label: {
            Image(systemName: systemName)
                .font(.body.weight(.semibold))
                .foregroundColor(accent)
                .frame(width: 44, height: 44)
                .background(Circle().fill(accent.opacity(0.12)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    // MARK: Grid

    /// The weekdays and the month's days on one card. A day is a plain number, not a tile of its own:
    /// today is filled with the accent, the chosen day is ringed, a day with an event is set in the
    /// accent with a dot under it, and Friday's column is named in the accent. A sideways swipe turns
    /// the month.
    private var calendarCard: some View {
        // Resolved once per grid, not per cell: `isToday`, `gregorianDay` and `event(forDay:)` each
        // cost an Umm al-Qura conversion (or a walk of the events table) PER CELL, four or five
        // conversions times thirty cells on every render of this screen.
        let today = todayHijriComponents()
        let todayDay = (today.year == displayedYear && today.month == displayedMonth) ? today.day : nil
        let gregorianDays = gregorianDaysOfDisplayedMonth()
        let eventDays = Set(settings.specialEvents.compactMap { $0.1.month == displayedMonth ? $0.1.day : nil })

        return VStack(spacing: 6) {
            weekdayHeader
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(Array(monthCells.enumerated()), id: \.offset) { _, day in
                    if let day = day {
                        dayCell(day, isToday: todayDay == day, gregorian: gregorianDays[day], hasEvent: eventDays.contains(day))
                    } else {
                        Color.clear.frame(height: 50)
                    }
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(cardFill))
        .contentShape(Rectangle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 24).onEnded { value in
                let width = value.translation.width
                guard abs(width) > 60, abs(width) > abs(value.translation.height) * 1.5 else { return }
                // A swipe toward the leading edge goes forward, as a page turns: mirrored in Arabic and Urdu.
                let forward = layoutDirection == .rightToLeft ? width > 0 : width < 0
                settings.hapticFeedback()
                changeMonth(by: forward ? 1 : -1)
            }
        )
    }

    private var weekdayHeader: some View {
        HStack(spacing: 4) {
            ForEach(Array(orderedWeekdaySymbols.enumerated()), id: \.offset) { index, symbol in
                let friday = index == fridayColumn
                Text(symbol.localizedUppercase)
                    .font(.caption2.weight(friday ? .bold : .semibold))
                    .foregroundColor(friday ? accent : .secondary)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.bottom, 2)
    }

    /// Gregorian date of every Hijri day of the displayed month: ONE Umm al-Qura conversion (day 1),
    /// then Gregorian day steps, since consecutive Hijri days are consecutive civil days.
    private func gregorianDaysOfDisplayedMonth() -> [Int: (day: Int, month: String?)] {
        guard let first = gregorianDate(forDay: 1),
              let hijriFirst = hijriCalendar.date(from: DateComponents(year: displayedYear, month: displayedMonth, day: 1)),
              let range = hijriCalendar.range(of: .day, in: .month, for: hijriFirst) else { return [:] }
        let gregorian = Calendar(identifier: .gregorian)
        var days: [Int: (day: Int, month: String?)] = [:]
        for day in range {
            guard let date = gregorian.date(byAdding: .day, value: day - 1, to: first) else { continue }
            let number = gregorian.component(.day, from: date)
            // The month's name where it changes, and on the Hijri month's first day, so each run of
            // small numbers says which Gregorian month it counts.
            let named = number == 1 || day == 1
            days[day] = (number, named ? Self.gregShortMonthFormatter.string(from: date) : nil)
        }
        return days
    }

    private func dayCell(_ day: Int, isToday today: Bool, gregorian: (day: Int, month: String?)?, hasEvent: Bool) -> some View {
        let selected = selectedDay == day
        let numberColor: Color = today ? .white : (hasEvent ? accent : .primary)
        let fill: Color = today ? accent : (selected ? accent.opacity(0.16) : (hasEvent ? accent.opacity(0.07) : .clear))

        return Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut(duration: 0.15)) {
                selectedDay = selected ? nil : day
            }
        } label: {
            VStack(spacing: 1) {
                Text("\(day)")
                    .font(.system(.body, design: .rounded).weight(today || hasEvent ? .bold : .medium))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .foregroundColor(numberColor)

                if let gregorian {
                    Text(gregorian.month.map { "\($0) \(gregorian.day)" } ?? "\(gregorian.day)")
                        .font(.system(size: 9, weight: gregorian.month == nil ? .regular : .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .foregroundColor(today ? .white.opacity(0.85) : .secondary)
                }

                Circle()
                    .fill(hasEvent ? (today ? Color.white : accent) : Color.clear)
                    .frame(width: 4, height: 4)
                    .padding(.top, 1)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(fill))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(selected && !today ? accent : Color.clear, lineWidth: 1.5)
            )
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: Selected day detail

    /// The chosen day (today until one is tapped): a tile with the Hijri day over its month, the
    /// weekday and Gregorian date beside it, how far it is from today, and its event in full.
    @ViewBuilder
    private var selectedDayCard: some View {
        let day = selectedDay ?? todayDayIfVisible
        if let day = day, let gregorian = gregorianDate(forDay: day) {
            let today = isToday(day)
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 14) {
                    VStack(spacing: 0) {
                        Text("\(day)")
                            .font(.system(.title, design: .rounded).weight(.bold))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .foregroundColor(today ? .white : accent)
                        Text(Self.monthSymbols[displayedMonth - 1])
                            .font(.system(size: 10, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .foregroundColor(today ? .white.opacity(0.9) : .secondary)
                            .padding(.horizontal, 4)
                    }
                    .frame(width: 66, height: 62)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(today ? accent : accent.opacity(0.12)))

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(Self.weekdayFormatter.string(from: gregorian))
                                .font(.headline)
                                .foregroundColor(.primary)
                            if let relative = relativeText(forDay: day) {
                                Text(relative.localizedUppercase)
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(today ? .white : accent)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(today ? accent : accent.opacity(0.15)))
                            }
                        }
                        Text(Self.gregFullFormatter.string(from: gregorian))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Text("\(day) \(Self.monthSymbols[displayedMonth - 1]) \(CalendarView.yearText(displayedYear)) AH")
                            .font(.footnote.weight(.semibold))
                            .foregroundColor(accent)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                if let event = event(forDay: day) {
                    Divider()
                    VStack(alignment: .leading, spacing: 3) {
                        Text(event.title.localizedDisplay)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.primary)
                        Text(event.note.localizedDisplay)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(accent)
                        Text(event.description.localizedDisplay)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(cardFill))
        }
    }

    /// "Today", "Tomorrow", "Yesterday", "In 5 Days" or "5 Days Ago": counted in Hijri days from
    /// today's Hijri date, so the Maghrib switch and the offset agree with the grid's today.
    private func relativeText(forDay day: Int) -> String? {
        let t = todayHijriComponents()
        guard let from = hijriCalendar.date(from: t),
              let to = hijriCalendar.date(from: DateComponents(year: displayedYear, month: displayedMonth, day: day)),
              let days = hijriCalendar.dateComponents([.day], from: from, to: to).day else { return nil }
        switch days {
        case 0: return String(localized: "Today")
        case 1: return String(localized: "Tomorrow")
        case -1: return String(localized: "Yesterday")
        case 2...: return String(localized: "in \(days) days")
        default: return String(localized: "\(-days) days ago")
        }
    }

    // MARK: The month's events

    /// The displayed month's dates from the events list, each a row that picks its day on the grid.
    @ViewBuilder
    private var monthEvents: some View {
        let events = settings.specialEvents
            .filter { $0.1.month == displayedMonth && $0.1.day != nil }
            .sorted { ($0.1.day ?? 0) < ($1.1.day ?? 0) }
        if !events.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(String(localized: "In \(Self.monthSymbols[displayedMonth - 1])").localizedUppercase)
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 6)
                VStack(spacing: 0) {
                    ForEach(Array(events.enumerated()), id: \.offset) { index, event in
                        if index > 0 { Divider().padding(.leading, 62) }
                        monthEventRow(day: event.1.day ?? 1, title: event.0, note: event.2)
                    }
                }
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(cardFill))
            }
        }
    }

    // MARK: The month and the year in pictures

    /// The converter's pictures, on this page too (Abu, 2026-12-22: "include Hijri calendar diagrams and
    /// charts in Hijri calendar in adhan"): the shown month as its moons, on the day picked on the grid;
    /// the shown year as a wheel; and the door to the rest. All of it counts by this page's own day and
    /// adjustment, so a date printed here is the one the grid shows.
    @ViewBuilder
    private var pictures: some View {
        let today = AdhanHijriToday.now(settings)
        let day = selectedDay ?? todayDayIfVisible ?? 1
        pictureCard(String(localized: "THE MONTH")) {
            DataChartBlock(title: String(localized: "Slide round the month and watch its moon"), note: nil) {
                MonthOfMoons(year: displayedYear, month: displayedMonth, day: day, shift: today.shift)
                    .id(displayedYear * 10_000 + displayedMonth * 100 + day)
            }
        }
        .id(HijriPicturesAnchor.id)
        pictureCard(String(localized: "hijri.year", defaultValue: "THE YEAR")) {
            DataChartBlock(title: String(localized: "Twelve months, four of them sacred"), note: nil) {
                YearWheel(year: displayedYear, month: displayedMonth,
                          today: displayedYear == today.year ? (today.month, today.day) : nil, shift: today.shift)
                    .id(displayedYear * 10_000 + displayedMonth * 100 + (displayedYear == today.year ? today.day : 0))
            }
        }
        pictureCard(String(localized: "IN PICTURES")) {
            NavigationLink(destination: LazyDestination {
                HijriPicturesView(year: displayedYear, month: displayedMonth, day: day, shift: today.shift)
            }) {
                HStack(spacing: 8) {
                    PictureDoorLabel(title: String(localized: "The Calendar in Pictures"),
                                     caption: String(localized: "This month's moons, the year as a wheel, Ramadan through the seasons, and your age by the moon")) {
                        MoonRingPlate()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.forward")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    /// A picture as one more card of the page, under a heading set as the month's events are.
    private func pictureCard<Content: View>(_ heading: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(heading)
                .font(.footnote.weight(.semibold))
                .foregroundColor(.secondary)
                .padding(.horizontal, 6)
            content()
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(cardFill))
        }
    }

    private func monthEventRow(day: Int, title: String, note: String) -> some View {
        let selected = (selectedDay ?? todayDayIfVisible) == day
        return Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut(duration: 0.15)) { selectedDay = day }
        } label: {
            HStack(spacing: 12) {
                Text("\(day)")
                    .font(.system(.headline, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .foregroundColor(selected ? .white : accent)
                    .frame(width: 38, height: 38)
                    .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(selected ? accent : accent.opacity(0.12)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title.localizedDisplay)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                    Text(note.localizedDisplay)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: Data helpers

    /// Cells for the displayed month: leading `nil`s for the first weekday offset, then day numbers.
    /// The offset respects the region's week start (paired with `orderedWeekdaySymbols`): the old
    /// hardcoded Sunday-first math drew every Monday-first/Saturday-first region's month shifted by
    /// up to six columns.
    ///
    /// The weekday is that of the day the 1st falls on for this reader (`gregorianDate(forDay:)`, their Hijri
    /// adjustment reversed). Read off the calendar's own 1st, an adjusted month stood a column off its days.
    private var monthCells: [Int?] {
        guard let first = hijriCalendar.date(from: DateComponents(year: displayedYear, month: displayedMonth, day: 1)),
              let range = hijriCalendar.range(of: .day, in: .month, for: first),
              let shown = gregorianDate(forDay: 1) else { return [] }
        let leading = (hijriCalendar.component(.weekday, from: shown) - weekStart + 7) % 7
        var cells: [Int?] = Array(repeating: nil, count: leading)
        cells.append(contentsOf: range.map { Optional($0) })
        while cells.count % 7 != 0 { cells.append(nil) }
        return cells
    }

    /// The region's first weekday. Not `hijriCalendar`'s own: its locale is Arabic whatever the phone is set
    /// to, and starts every week on Saturday.
    private var weekStart: Int { Calendar.current.firstWeekday }

    /// `weekdaySymbols` rotated so the header starts on the region's first weekday, matching
    /// `monthCells`' leading-blank math.
    private var orderedWeekdaySymbols: [String] {
        let start = weekStart - 1
        return (0..<7).map { Self.weekdaySymbols[(start + $0) % 7] }
    }

    /// Friday's column in `orderedWeekdaySymbols` (Friday is index 5 of the Sunday-first list).
    private var fridayColumn: Int {
        (5 - (weekStart - 1) + 7) % 7
    }

    /// Hijri components for "today", applying the same Maghrib switch and manual offset the rest of the app uses.
    private func todayHijriComponents() -> DateComponents {
        let effective = settings.effectiveHijriReferenceDate()
        let base = hijriCalendar.date(byAdding: .day, value: settings.hijriOffset, to: effective) ?? effective
        return hijriCalendar.dateComponents([.year, .month, .day], from: base)
    }

    private func isToday(_ day: Int) -> Bool {
        let t = todayHijriComponents()
        return t.year == displayedYear && t.month == displayedMonth && t.day == day
    }

    private var todayDayIfVisible: Int? {
        let t = todayHijriComponents()
        guard t.year == displayedYear, t.month == displayedMonth else { return nil }
        return t.day
    }

    /// Gregorian date for a Hijri day in the displayed month, reversing the app's manual offset.
    private func gregorianDate(forDay day: Int) -> Date? {
        guard let d = hijriCalendar.date(from: DateComponents(year: displayedYear, month: displayedMonth, day: day)) else { return nil }
        return hijriCalendar.date(byAdding: .day, value: -settings.hijriOffset, to: d)
    }

    /// Title, note and description of an important Islamic event on the given Hijri day, if any.
    /// Matches on month + day so these recurring annual events appear in every displayed year.
    private func event(forDay day: Int) -> (title: String, note: String, description: String)? {
        for e in settings.specialEvents {
            let c = e.1
            if c.month == displayedMonth, c.day == day {
                return (e.0, e.2, e.3)
            }
        }
        return nil
    }

    private var gregorianRangeText: String? {
        guard let firstDay = gregorianDate(forDay: 1),
              let first = hijriCalendar.date(from: DateComponents(year: displayedYear, month: displayedMonth, day: 1)),
              let range = hijriCalendar.range(of: .day, in: .month, for: first),
              let lastDay = gregorianDate(forDay: range.count) else { return nil }
        let start = Self.gregMonthYearFormatter.string(from: firstDay)
        let end = Self.gregMonthYearFormatter.string(from: lastDay)
        return start == end ? start : "\(start) – \(end)"
    }

    // MARK: Actions

    private func changeMonth(by delta: Int) {
        var month = displayedMonth + delta
        var year = displayedYear
        if month < 1 { month = 12; year -= 1 }
        if month > 12 { month = 1; year += 1 }
        guard (Self.minHijriYear...Self.maxHijriYear).contains(year) else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
            displayedMonth = month
            displayedYear = year
            selectedDay = nil
        }
    }

    private func changeYear(by delta: Int) {
        let year = displayedYear + delta
        guard (Self.minHijriYear...Self.maxHijriYear).contains(year) else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
            displayedYear = year
            selectedDay = nil
        }
    }

    private func goToToday() {
        let today = todayHijriComponents()
        withAnimation(.easeInOut(duration: 0.2)) {
            displayedYear = today.year ?? displayedYear
            displayedMonth = today.month ?? displayedMonth
            selectedDay = today.day
        }
    }
}

#Preview {
    AlIslamPreviewContainer(embedInNavigation: false) {
        CalendarView()
    }
}

#Preview("Hijri Month Grid") {
    AlIslamPreviewContainer(embedInNavigation: true) {
        HijriMonthCalendarView()
    }
}

/// One month of the Hijri year: its number, its name in English and Arabic, whether it is one of the four sacred
/// months, and what it is known for. The month you are currently in is tinted so the list orients you at a glance.
struct HijriMonthRow: View, Equatable {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    let month: HijriMonth
    let isCurrent: Bool
    // Appearance snapshotted as stored inputs so `==` compares everything the row draws with; the parent
    // observes Settings and re-inits rows with fresh values whenever these change.
    var accentColor: AccentColor = Settings.shared.accentColor
    var usesCustomArabicFace: Bool = Settings.shared.islamUsesCustomArabicFace
    var fontArabic: String = Settings.shared.nonQuranArabicFontName
    /// The `.custom` accent resolves `.color` through this hex, so an edit to it must fail `==` -
    /// comparing only the enum case left rows on the old tint (the `ReciterRow` fix, applied here).
    var customAccentHex: String = Settings.shared.customAccentColorHex

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.month.number == rhs.month.number &&
        lhs.isCurrent == rhs.isCurrent &&
        lhs.accentColor == rhs.accentColor &&
        lhs.customAccentHex == rhs.customAccentHex &&
        lhs.usesCustomArabicFace == rhs.usesCustomArabicFace &&
        lhs.fontArabic == rhs.fontArabic
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(month.number)")
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundColor(isCurrent ? .white : accentColor.color)
                .frame(width: 28, height: 28)
                .background(
                    Circle()
                        .fill(isCurrent ? accentColor.color : accentColor.color.opacity(0.15))
                )

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(month.english.localizedDisplay)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)

                    if month.isSacred {
                        Text("SACRED")
                            .font(.caption2.weight(.bold))
                            .foregroundColor(accentColor.color)
                    }

                    Spacer(minLength: 4)

                    // Hijri month names in the calendar always use the basic face - dates and their
                    // labels stay in the system font; the Quranic faces are for scripture.
                    Text(month.arabic.shownTashkeel)
                        .font(.subheadline)
                        .arabicFontDesign(custom: false)
                        .foregroundColor(accentColor.color)
                }

                Text(month.note)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 2)
    }
}
#endif
