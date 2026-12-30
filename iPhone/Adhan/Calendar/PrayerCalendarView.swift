#if os(iOS)
import SwiftUI
import UIKit

/// Thirteen months of prayer times - this month plus a year ahead - browsable, and exportable as PDF or CSV.
///
/// Months are built incrementally, one per run-loop pass (see `buildMonthsIfNeeded`). A full year is
/// ~400 days × 6 prayers, and computing that in one eager pass stalled the push animation.
struct PrayerCalendarView: View {
    private let settings = Settings.shared
    @Environment(\.pageOpening) private var pageOpening
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Prayer times and the location publish from `LiveState`, not `Settings` (see its comment).
    @ObservedObject private var live = LiveState.shared

    @State private var months: [MonthModel] = []
    /// What `months` was worked out from (`Settings.prayerDaysStamp`), and how many of them are.
    @State private var builtFrom: [String]?
    @State private var builtCount = 0
    @State private var shareItem: ShareItem?
    @State private var isExporting = false
    /// The calendar opens on today, not on the 1st of the month (Abu, 2026-11-27: "should scroll down
    /// to today"). Once per visit: rebuilding the later months must not pull the list back.
    @State private var didLandOnToday = false
    /// The year as lines (`PrayerYearView`), from the chart button beside Share: the list opens on
    /// today, so a chart at its top would sit out of sight above the first row.
    @State private var showsYear = false

    /// The `.caf`-style ordering the app uses everywhere else. Shurooq is included because a prayer
    /// calendar without sunrise is far less useful, even though it isn't a prayer.
    private static let columns = ["Fajr", "Shurooq", "Dhuhr", "Asr", "Maghrib", "Isha"]

    private struct ShareItem: Identifiable {
        let id = UUID()
        let url: URL
    }

    var body: some View {
        ScrollViewReader { proxy in
            calendarList
                // The first month is built in the `.task`'s first pass, before the push has finished,
                // so the list is already standing on today when the screen settles.
                .onChange(of: months.isEmpty) { isEmpty in
                    guard !isEmpty else { return }
                    landOnToday(proxy)
                }
        }
    }

    private var calendarList: some View {
        List {
            if live.currentLocation == nil {
                EmptyStateView("Prayer times need a location before a calendar can be built.", symbol: "location.slash", size: .page)
            } else {
                ForEach(months) { month in
                    Section(header: monthHeader(month)) {
                        columnHeader
                            .listRowInsets(EdgeInsets(top: 4, leading: 10, bottom: 4, trailing: 10))
                        ForEach(month.days) { day in
                            dayRow(day)
                        }
                    }
                }
            }
        }
        .themedListRowBackground()
        .applyConditionalListStyle()
        .navigationTitle("Prayer Calendar")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    settings.hapticFeedback()
                    showsYear = true
                } label: {
                    Image(systemName: "chart.xyaxis.line")
                }
                .accessibilityLabel(Text("The Year in Prayer Times"))
                .disabled(live.currentLocation == nil)
            }
            exportMenu
        }
        .pushDestination(isPresented: $showsYear) { PrayerYearView() }
        .task(id: settings.prayerDaysStamp(at: live.currentLocation)) { await buildMonthsIfNeeded() }
        #if DEBUG
        // "-openPrayerYear": the year's chart, pushed as the calendar appears (screenshot runs).
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("-openPrayerYear") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { showsYear = true }
            }
        }
        #endif
        // The share sheet closing is a natural break for the review prompt (AppReview.swift); a share
        // that went through is already counted as a small win by `ActivityView` itself.
        .sheet(item: $shareItem, onDismiss: { AppReviewManager.shared.notePause() }) { item in
            ActivityView(activityItems: [item.url])
        }
    }

    /// Puts today second from the top, under yesterday, so the row the wash marks is never the first
    /// thing hidden under the bar. On the 1st the month's own top already shows it: no move.
    private func landOnToday(_ proxy: ScrollViewProxy) {
        guard !didLandOnToday, let days = months.first?.days,
              let todayIndex = days.firstIndex(where: \.isToday) else { return }
        didLandOnToday = true
        guard todayIndex > 0 else { return }
        let target = days[todayIndex - 1].id
        // A pass later, once the List holds the month's rows it was just handed.
        pageOpening.whenBuilt {
            proxy.scrollTo(target, anchor: .top)
        }
    }

    // MARK: Rows

    private func monthHeader(_ month: MonthModel) -> some View {
        Text(month.title.localizedUppercase)
    }

    private var columnHeader: some View {
        HStack(spacing: 2) {
            Text("")
                .frame(width: dayColumnWidth, alignment: .leading)
            ForEach(Self.columns, id: \.self) { column in
                // Full names, scaled to fit. `Al-Asr` truncates to a meaningless "Al-" if you clip to three
                // characters, and a user's own spelling can be any length at all.
                Text(settings.shownPrayerName(for: column))
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
        }
        .font(.caption2.weight(.semibold))
        .foregroundColor(.secondary)
        .dynamicTypeSize(Self.tableTypeSizes)
    }

    private let dayColumnWidth: CGFloat = 38

    /// The table's one text size, shared by every name and time in it. Seven columns across a phone
    /// cannot reflow, and past this size each label shrank on its own: "Maghrib" smaller than "Asr"
    /// beside it, then cut (Abu, 2026-12-10: "it's chopped"). Capped, the cells stay equals; their
    /// own scale factors are left only as the guard for the narrowest phones and longest translations.
    private static let tableTypeSizes = ...DynamicTypeSize.xLarge

    private func dayRow(_ day: DayModel) -> some View {
        HStack(spacing: 2) {
            HStack(spacing: 3) {
                Text("\(day.dayOfMonth)")
                    .font(.caption2.weight(day.isToday ? .bold : .regular).monospacedDigit())
                MoonPhaseGlyph(illumination: day.moon.illumination, isWaxing: day.moon.isWaxing)
                    .frame(width: 8, height: 8)
                    .foregroundColor(.secondary)
            }
            .frame(width: dayColumnWidth, alignment: .leading)

            ForEach(Self.columns, id: \.self) { column in
                Text(day.time(column) ?? "-")
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    // Six times across a phone is tight; let them shrink rather than wrap onto a second line.
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
            }
        }
        .font(.caption2.monospacedDigit())
        .dynamicTypeSize(Self.tableTypeSizes)
        .foregroundColor(day.isToday ? settings.accentColor.color : .primary)
        .listRowInsets(EdgeInsets(top: 5, leading: 10, bottom: 5, trailing: 10))
        // Today's wash over the whole row, laid on the row's own ground (`rowWash` paints the reading
        // theme's row color too: a bare nil here once overrode `themedListRowBackground()`, so every
        // row but today was white on Sepia). It used to REPLACE the ground, so today read darker than
        // its neighbours on a dark card.
        .rowWash(day.isToday ? settings.accentColor.color.opacity(0.12) : nil)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(day.accessibilityLabel)
    }

    // MARK: Export

    private var exportMenu: some ToolbarContent {
        ToolbarItem(placement: .navigationBarTrailing) {
            Menu {
                MenuRow {
                    MenuRowButton(String(localized: "Export PDF"), systemImage: "doc.richtext", columns: 2) { export(.pdf) }
                    MenuRowButton(String(localized: "Export CSV"), systemImage: "tablecells", columns: 2) { export(.csv) }
                }
            } label: {
                if isExporting {
                    ProgressView()
                } else {
                    Image(systemName: "square.and.arrow.up")
                }
            }
            .disabled(months.isEmpty || isExporting)
        }
    }

    private enum ExportFormat { case pdf, csv }

    private func export(_ format: ExportFormat) {
        isExporting = true
        let months = self.months
        let city = live.currentLocation?.city ?? ""
        let columns = Self.columns
        let titles = columns.map { $0.prayerDisplay }

        // Rendering a year of tables is slow enough to drop frames on the main thread.
        DispatchQueue.global(qos: .userInitiated).async {
            let url: URL?
            switch format {
            case .csv: url = PrayerCalendarExport.writeCSV(months: months, columns: columns, titles: titles, city: city)
            case .pdf: url = PrayerCalendarExport.writePDF(months: months, columns: columns, titles: titles, city: city)
            }
            DispatchQueue.main.async {
                isExporting = false
                guard let url else {
                    logger.error("Prayer calendar export failed")
                    // An export that came to nothing: no review prompt on its heels (AppReview.swift).
                    AppReviewManager.shared.noteSetback(.major)
                    return
                }
                shareItem = ShareItem(url: url)
            }
        }
    }

    // MARK: Model

    /// Builds the 13 months one at a time, yielding to the run loop between each. `getPrayerTimes` is
    /// main-thread-only (its cache is main-confined), so the work can't leave the main actor - but one
    /// month is ~30 solar solves (a few ms), and yielding between months lets the push animation and
    /// scrolling render in the gaps instead of stalling behind ~400 days built in one blocking pass.
    /// Resumes from wherever it left off if the `.task` was cancelled mid-build (view popped and re-pushed).
    ///
    /// Runs again when what the times come from changes: the first location to arrive, another city or method,
    /// the next day. Each month is replaced where it stands, so the list stays where the reader left it.
    private func buildMonthsIfNeeded() async {
        guard live.currentLocation != nil else { return }
        let stamp = settings.prayerDaysStamp(at: live.currentLocation)
        if builtFrom != stamp {
            builtFrom = stamp
            builtCount = 0
        }
        while builtCount < 13 {
            guard !Task.isCancelled else { return }
            guard let month = PrayerCalendarBuilder.month(
                offset: builtCount, settings: settings, columns: Self.columns
            ) else { return }
            if months.indices.contains(builtCount) { months[builtCount] = month } else { months.append(month) }
            builtCount += 1
            await Task.yield()
        }
    }
}

// MARK: - Models

extension Settings {
    /// Everything a page of many days' prayer times is worked out from: the place (to about a kilometer, so a
    /// phone that is only drifting rebuilds nothing), the clock, the method and its adjustments, and today. A
    /// page that keeps its own copy of the days builds it again when this changes.
    func prayerDaysStamp(at place: Location?) -> [String] {
        let point = place.map { String(format: "%.2f,%.2f", $0.latitude, $0.longitude) } ?? ""
        let offsets = [offsetFajr, offsetSunrise, offsetDhuhr, offsetAsr, offsetMaghrib, offsetIsha, hijriOffset]
        return [point, TimeZone.current.identifier, prayerCalculation, "\(hanafiMadhab)", highLatitudeRule,
                "\(customFajrAngle),\(customIshaAngle)", offsets.map(String.init).joined(separator: ","),
                "\(Calendar.current.startOfDay(for: Date()).timeIntervalSince1970)"]
    }
}

struct DayModel: Identifiable {
    let id: Date
    let date: Date
    let dayOfMonth: Int
    let isToday: Bool
    let moon: MoonPhase
    /// Formatted times keyed by canonical transliteration. Missing keys (polar day) render as an em dash.
    let times: [String: Date]

    /// A column's time, written as it is drawn, so the rows follow a change of Time Format.
    func time(_ column: String) -> String? { times[column].map { ClockFormat.string($0) } }

    var accessibilityLabel: String {
        let list = times.map { "\($0.key.prayerDisplay) \(ClockFormat.spoken($0.value))" }.sorted().joined(separator: ", ")
        return String(localized: "Day \(dayOfMonth). \(list)")
    }
}

struct MonthModel: Identifiable {
    let id: Date
    let title: String
    let days: [DayModel]
}

enum PrayerCalendarBuilder {
    private static let monthTitleFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "LLLL yyyy"
        return f
    }()

    static func months(count: Int, settings: Settings, columns: [String]) -> [MonthModel] {
        (0..<count).compactMap { month(offset: $0, settings: settings, columns: columns) }
    }

    /// One month's model, anchored to the current month plus `offset`. Split out from `months(count:)` so
    /// the view can build incrementally, yielding to the run loop between months.
    static func month(offset: Int, settings: Settings, columns: [String]) -> MonthModel? {
        let calendar = Calendar.current
        let today = Date()
        let thisMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: today)) ?? today

        guard let monthStart = calendar.date(byAdding: .month, value: offset, to: thisMonth),
              let range = calendar.range(of: .day, in: .month, for: monthStart) else { return nil }

        let days: [DayModel] = range.compactMap { dayOfMonth in
            guard let date = calendar.date(byAdding: .day, value: dayOfMonth - 1, to: monthStart) else { return nil }
            let prayers = settings.getPrayerTimes(for: date, fullPrayers: true) ?? []

            var times: [String: Date] = [:]
            for prayer in prayers where columns.contains(prayer.nameTransliteration) {
                times[prayer.nameTransliteration] = prayer.time
            }
            // Friday replaces Dhuhr with Jumuah, but a calendar column is a time slot, not a name.
            if let jumuah = prayers.first(where: { $0.nameTransliteration == "Jumuah" }) {
                times["Dhuhr"] = jumuah.time
            }

            return DayModel(
                id: date,
                date: date,
                dayOfMonth: dayOfMonth,
                isToday: calendar.isDate(date, inSameDayAs: today),
                moon: .on(calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date),
                times: times
            )
        }

        return MonthModel(id: monthStart, title: monthTitleFormatter.string(from: monthStart), days: days)
    }
}
#endif
