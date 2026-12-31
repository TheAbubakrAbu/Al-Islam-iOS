#if os(iOS)
import SwiftUI

// The Fasting Tracker: the page and its door. The rules and the record are FastingLog.swift; its two sub-pages,
// the reminders and which days to fast, are FastingPages.swift.
//
// Simple on top: today, with one thing to tap. The month, what is coming and what is owed follow; reminders and
// the rulings are each behind their own door.
//
// Every write here is plain, never animated, as on the Prayer Tracker and Qada pages: rows come and go with the
// data, and an animated structural diff of List rows is the crash the Prayer Tracker page's body describes.

private func fastCount(_ value: Int) -> String { value.formatted(.number).localizedDigits }

private func fastDays(_ value: Int) -> String {
    (value == 1 ? String(localized: "\(value) day") : String(localized: "\(value) days")).localizedDigits
}

extension FastingDay {
    /// "13 Rajab", the date the fasts go by.
    var hijriText: String { "\(hijriDay) \(FastingNames.month(hijriMonth))".localizedDigits }
    var civilText: String { QadaCalendar.dayTitle.string(from: date).localizedDigits }

    /// Why the day is one to fast, or one not to, in a few words: its reasons without Shawwal, which any day of
    /// the month can count towards.
    var reasonText: String {
        occasions.filter { $0 != .shawwal || occasions.count == 1 }
            .map(FastingNames.occasion).joined(separator: JoinSeparator.dot)
    }
}

extension FastingDay.Occasion {
    var symbol: String {
        switch self {
        case .ramadan: return "moon.stars.fill"
        case .eidFitr, .eidAdha: return "gift.fill"
        case .tashreeq: return "fork.knife"
        case .arafah: return NewerSymbol.named("mountain.2.fill")
        case .ashura, .tasua: return "water.waves"
        case .dhulHijjah: return "sparkles"
        case .whiteDay: return "moonphase.full.moon"
        case .shawwal: return "6.circle.fill"
        case .monday, .thursday: return "calendar"
        }
    }
}

extension FastMark {
    /// Said of a day of Ramadan or of any other: the same mark is Ramadan's own fast there, a voluntary one here.
    func title(ramadan: Bool) -> String {
        switch self {
        case .fasted: return ramadan ? String(localized: "Fasted") : String(localized: "Voluntary Fast")
        case .makeUp: return String(localized: "Make-Up Fast")
        case .missed: return String(localized: "Not Fasted")
        case .none: return String(localized: "Clear")
        }
    }

    var symbol: String {
        switch self {
        case .fasted: return "checkmark.circle"
        case .makeUp: return "arrow.counterclockwise"
        case .missed: return "xmark.circle"
        case .none: return "eraser"
        }
    }
}

// MARK: - The page

struct FastingView: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var prayerTracker = PrayerTracker.shared
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Months from the one being lived.
    @State private var monthOffset = 0
    /// Redraws the page when the date turns with it open.
    @State private var dayTurns = 0
    @State private var confirmingReset = false

    var body: some View {
        let _ = dayTurns
        let calendar = settings.fastingCalendar
        let record = settings.fastingRecord
        let today = calendar.day(for: Date())

        ScrollViewReader { proxy in
            List {
                todaySection(today, record: record)
                calendarSection(today, record: record, calendar: calendar)
                comingUpSection(today, record: record, calendar: calendar)
                makeUpSection(today, record: record, calendar: calendar)
                yearSection(today, record: record, calendar: calendar)
                moreSection
            }
            .environment(\.defaultMinListRowHeight, 1)
            .applyConditionalListStyle()
            .navigationTitle("Fasting Tracker")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !record.isEmpty {
                    ToolbarItem(placement: .primaryAction) { moreMenu }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
                dayTurns += 1
            }
            #if DEBUG
            // `-seedFastingDemo`: a few weeks of fasts on a simulator that has none (never over a real log).
            // `-fastingScrollTo calendar|coming|owed|year|more`: a section to the top, for a headless screenshot.
            // `-fastingMonth -5`: the month shown.
            .onAppear {
                let arguments = ProcessInfo.processInfo.arguments
                func value(_ flag: String) -> String? {
                    guard let index = arguments.firstIndex(of: flag), arguments.indices.contains(index + 1) else { return nil }
                    return arguments[index + 1]
                }
                if arguments.contains("-seedFastingDemo"), !settings.hasFastingRecord { settings.seedFastingDemo() }
                if let month = value("-fastingMonth").flatMap(Int.init) { monthOffset = month }
                if let target = value("-fastingScrollTo") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { proxy.scrollTo(target, anchor: .top) }
                }
            }
            #endif
        }
    }

    private var accent: Color { settings.accentColor.accent2 }

    // MARK: Today

    private func todaySection(_ today: FastingDay, record: FastingRecord) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    AccentIconChip(systemImage: today.occasions.first { $0 != .shawwal }?.symbol ?? "sun.max.fill",
                                   tint: accent, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(today.civilText)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.secondary)
                        Text(today.hijriText)
                            .font(.title3.weight(.bold))
                            .foregroundColor(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(todayLine(today, record: record))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)

                if !today.isForbidden {
                    FastingTimesRow()
                    markButtons(today, record: record)
                    if let caution = caution(today, record: record) {
                        FastingNote(systemImage: "info.circle", text: caution)
                    }
                }
            }
            .padding(.vertical, 6)
        }
        .themedListRowBackground()
    }

    private func todayLine(_ today: FastingDay, record: FastingRecord) -> String {
        if today.isForbidden {
            return String(localized: "\(today.reasonText): no fasting today, not even to make up a day.")
        }
        if today.isRamadan { return String(localized: "Day \(today.hijriDay) of Ramadan").localizedDigits }
        if today.isRecommended { return today.reasonText }
        if today.hijriMonth == 10 {
            return String(localized: "\(record.sixOfShawwal(today.hijriYear, in: settings.fastingCalendar)) of the six days of Shawwal fasted")
                .localizedDigits
        }
        return String(localized: "No special fast today")
    }

    /// The day's one choice, or two where there are two: in Ramadan fasting or not, and on other days a make-up
    /// fast beside a voluntary one while days are owed. A second tap takes the answer back.
    private func markButtons(_ today: FastingDay, record: FastingRecord) -> some View {
        let mark = record.mark(today.key)
        let marks: [FastMark]
        if today.isRamadan {
            marks = [.fasted, .missed]
        } else if record.toMakeUp > 0 || mark == .makeUp {
            // The days owed come first.
            marks = [.makeUp, .fasted]
        } else {
            marks = [.fasted]
        }
        let stacks = dynamicTypeSize.isAccessibilitySize
        let layout = stacks ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))

        return layout {
            ForEach(marks, id: \.self) { choice in
                let chosen = mark == choice
                Button {
                    settings.hapticFeedback()
                    settings.setFast(chosen ? .none : choice, on: today)
                } label: {
                    // Not a Label: in a List its icon takes a column of its own, and the words lose the room for one line.
                    HStack(spacing: 6) {
                        Image(systemName: chosen ? "checkmark.circle.fill" : "circle")
                            .accessibilityHidden(true)
                        // A line may break between the words, never inside "Make-Up".
                        Text(buttonTitle(choice, today: today, alone: marks.count == 1, chosen: chosen)
                            .replacingOccurrences(of: "-", with: "\u{2011}"))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.vertical, 6)
                    .frame(maxHeight: .infinity)
                }
                .buttonStyle(.glassAction(tinted: chosen || choice == marks.first))
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
        // One height for both, however their words wrap.
        .fixedSize(horizontal: false, vertical: true)
    }

    private func buttonTitle(_ choice: FastMark, today: FastingDay, alone: Bool, chosen: Bool) -> String {
        if today.isRamadan { return choice == .fasted ? String(localized: "Fasting") : String(localized: "Not Fasting") }
        guard alone else { return choice.title(ramadan: false) }
        return chosen ? String(localized: "Fasting Today") : String(localized: "I'm Fasting Today")
    }

    private func caution(_ today: FastingDay, record: FastingRecord) -> String? {
        let mark = record.mark(today.key)
        guard mark != .makeUp else { return nil }
        if today.isLateShaban {
            return String(localized: "From the 16th of Sha'ban until Ramadan, fast only if you usually fast on this day, or to make up a day you owe.")
        }
        let calendar = settings.fastingCalendar
        if today.isFridayAlone, !record.mark(calendar.day(-1, after: today.date).key).isFast {
            return String(localized: "Friday is not singled out for fasting. Fast Saturday with it, unless you usually fast on this day.")
        }
        return nil
    }

    // MARK: The month

    private func calendarSection(_ today: FastingDay, record: FastingRecord, calendar: FastingCalendar) -> some View {
        let month = FastingCalendar.month(monthOffset, from: today.hijriYear, today.hijriMonth)
        let days = calendar.days(ofHijriYear: month.year, month: month.month)
        let unanswered = month.month == 9 ? record.unanswered(days, until: today) : []

        return Section(
            header: Text("CALENDAR"),
            footer: Text("Tap a day to mark a fast, and tap it again to clear it. Press and hold for the other choices.")
        ) {
            HStack {
                monthButton("chevron.backward", label: String(localized: "Previous Month"), enabled: monthOffset > -36) { monthOffset -= 1 }
                Spacer()
                VStack(spacing: 2) {
                    Text("\(FastingNames.month(month.month)) \(CalendarView.yearText(month.year))".localizedDigits)
                        .font(.subheadline.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    if monthOffset != 0 {
                        Button {
                            settings.hapticFeedback()
                            monthOffset = 0
                        } label: {
                            Text("Back to today")
                                .font(.caption2)
                                .foregroundColor(accent)
                        }
                        .buttonStyle(.plain)
                    } else if let span = civilSpan(days) {
                        Text(span)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
                Spacer()
                monthButton("chevron.forward", label: String(localized: "Next Month"), enabled: monthOffset < 12) { monthOffset += 1 }
            }
            .padding(.vertical, 2)
            .listRowSeparator(.hidden)
            .id("calendar")

            FastingMonthGrid(days: days, today: today, record: record, calendar: calendar)
                .listRowSeparator(.hidden)

            if unanswered.count > 1 {
                Button {
                    settings.hapticFeedback()
                    settings.setFast(.fasted, onKeys: unanswered.map(\.key))
                } label: {
                    SettingsActionLabel(title: String(localized: "Mark the Other \(unanswered.count) Days Fasted").localizedDigits,
                                        systemImage: "checkmark.circle")
                }
            }
        }
        .themedListRowBackground()
    }

    /// "Dec 10 – Jan 8": the civil dates the Hijri month covers.
    private func civilSpan(_ days: [FastingDay]) -> String? {
        guard let first = days.first?.date, let last = days.last?.date else { return nil }
        return Self.spanFormatter.string(from: first, to: last).localizedDigits
    }

    private static let spanFormatter: DateIntervalFormatter = {
        let formatter = DateIntervalFormatter()
        formatter.calendar = FastingCalendar.gregorian
        formatter.dateTemplate = "MMMd"
        return formatter
    }()

    private func monthButton(_ symbol: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            settings.hapticFeedback()
            action()
        } label: {
            Image(systemName: symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(enabled ? accent : .secondary.opacity(0.4))
                .frame(width: 34, height: 34)
                .conditionalGlassEffect()
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(Text(label))
    }

    // MARK: Coming up

    private func comingUpSection(_ today: FastingDay, record: FastingRecord, calendar: FastingCalendar) -> some View {
        let rows = Array(calendar.comingUp(after: today.date).prefix(5))
        let six = today.hijriMonth == 10 ? record.sixOfShawwal(today.hijriYear, in: calendar) : 6

        return Section(header: Text("COMING UP")) {
            if six < 6 {
                FastingAheadRow(systemImage: FastingDay.Occasion.shawwal.symbol,
                                title: FastingNames.occasion(.shawwal),
                                caption: record.toMakeUp > 0
                                    ? String(localized: "After the days you owe from Ramadan are made up")
                                    : String(localized: "Any six days before the month ends, together or apart"),
                                value: String(localized: "\(six) of 6").localizedDigits)
            }
            ForEach(rows) { row in
                FastingAheadRow(systemImage: row.occasion.symbol, title: title(of: row), caption: caption(of: row),
                                value: inDays(calendar.daysBetween(today.date, row.first.date)))
            }
        }
        .themedListRowBackground()
        .id("coming")
    }

    private func title(of row: FastingAhead) -> String { FastingNames.occasion(row.occasion) }

    private func caption(of row: FastingAhead) -> String {
        guard row.days.count > 1, let last = row.days.last else {
            return row.first.civilText + JoinSeparator.dot + row.first.hijriText
        }
        let span = Self.spanFormatter.string(from: row.first.date, to: last.date).localizedDigits
        return span + JoinSeparator.dot
            + "\(row.first.hijriDay)–\(last.hijriDay) \(FastingNames.month(row.first.hijriMonth))".localizedDigits
    }

    private func inDays(_ days: Int) -> String {
        days == 1 ? String(localized: "Tomorrow") : String(localized: "in \(days) days").localizedDigits
    }

    // MARK: To make up

    private func makeUpSection(_ today: FastingDay, record: FastingRecord, calendar: FastingCalendar) -> some View {
        let left = record.toMakeUp
        let exempt = record.unansweredExempt(settings.fastingExemptKeys(), in: calendar)

        return Section(
            header: Text("TO MAKE UP"),
            footer: Text("Enter the days of Ramadan you owed before you began here. Days you mark as not fasted are added on their own.")
        ) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(left == 0 ? (record.owed > 0 ? String(localized: "All made up") : String(localized: "Nothing owed"))
                                   : String(localized: "\(fastDays(left)) left"))
                        .font(.title3.weight(.bold))
                        .foregroundColor(.primary)
                    Spacer(minLength: 8)
                    if record.owed > 0 {
                        Text(String(localized: "\(fastCount(min(record.madeUp, record.owed))) of \(fastCount(record.owed)) made up"))
                            .font(.subheadline.monospacedDigit())
                            .foregroundColor(.secondary)
                    }
                }
                if record.owed > 0 {
                    TrackerStackedBar(parts: [(color: left == 0 ? PrayerMark.onTime.tint : accent,
                                               count: min(record.madeUp, record.owed))],
                                      total: record.owed, height: 6)
                        .accessibilityHidden(true)
                }
                if left > 0, let next = calendar.nextRamadan(after: today.date) {
                    Text(String(localized: "Make them up before the next Ramadan, about \(calendar.daysBetween(today.date, next)) days away.")
                        .localizedDigits)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)
            .id("owed")

            if !exempt.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text(exempt.count == 1
                         ? String(localized: "One day of Ramadan is exempt in your Prayer Tracker. A fast missed for menses or postpartum bleeding is made up.")
                         : String(localized: "\(exempt.count) days of Ramadan are exempt in your Prayer Tracker. Fasts missed for menses or postpartum bleeding are made up.").localizedDigits)
                        .font(.subheadline)
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Button(String(localized: "Add \(fastDays(exempt.count))")) {
                        settings.hapticFeedback()
                        settings.setFast(.missed, onKeys: exempt)
                    }
                    .buttonStyle(.accentChip(tint: accent))
                }
                .padding(.vertical, 4)
            }

            QadaNumberRow(title: String(localized: "Owed From Before"), value: owedBefore, range: 0...10_000)
        }
        .themedListRowBackground()
    }

    private var owedBefore: Binding<Int> {
        Binding(get: { settings.fastingRecord.owedBefore }, set: { value in
            guard value != settings.fastingRecord.owedBefore else { return }
            settings.setFastsOwedBefore(value)
        })
    }

    // MARK: The year

    @ViewBuilder
    private func yearSection(_ today: FastingDay, record: FastingRecord, calendar: FastingCalendar) -> some View {
        let year = record.year(today.hijriYear, in: calendar)
        if year.total > 0 {
            Section(header: Text(String(localized: "THIS YEAR, \(CalendarView.yearText(today.hijriYear)) AH").localizedDigits)) {
                SummaryTileGrid(columns: dynamicTypeSize.isAccessibilitySize ? 1 : 3, alignment: .top) {
                    yearTile(year.ramadan, String(localized: "Ramadan"))
                    yearTile(year.voluntary, String(localized: "Voluntary"))
                    yearTile(year.madeUp, String(localized: "Made Up"))
                }
                .padding(.vertical, 6)
                .listRowSeparator(.hidden)
                .id("year")
                DataChartBlock(title: String(localized: "The year's fasts"), note: String(localized: "A dot is a day you fasted.")) {
                    FastingYearMap(calendar: calendar, today: today, record: record)
                }
            }
            .themedListRowBackground()
        }
    }

    private func yearTile(_ count: Int, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(fastCount(count))
                .font(.title2.weight(.bold).monospacedDigit())
                .foregroundColor(.primary)
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(12)
        .contentSurface(rectangle: true)
        .accessibilityElement(children: .combine)
    }

    // MARK: Doors

    private var moreSection: some View {
        Section(header: Text("MORE")) {
            NavigationLink {
                LazyDestination { FastingRemindersView() }
            } label: {
                SettingsRowLabel(title: String(localized: "Fasting Reminders"), systemImage: "bell.badge",
                                 subtitle: String(localized: "The evening before, or before Fajr"),
                                 tint: SettingsTint.notifications, value: settings.fastingRemindersSummary)
            }
            .id("more")

            NavigationLink {
                LazyDestination { FastingRulingsView() }
            } label: {
                SettingsRowLabel(title: String(localized: "Which Days to Fast"), systemImage: NewerSymbol.named("book.pages"),
                                 subtitle: String(localized: "And which not to, with the hadiths"), tint: accent)
            }

            NavigationLink {
                LazyDestination { HowToFastView() }
            } label: {
                SettingsRowLabel(title: String(localized: "How to Fast"), systemImage: "list.number",
                                 subtitle: String(localized: "From the intention to breaking the fast"), tint: accent)
            }
        }
        .themedListRowBackground()
    }

    private var moreMenu: some View {
        Menu {
            Button(role: .destructive) {
                confirmingReset = true
            } label: {
                Label(String(localized: "Reset"), systemImage: "trash")
            }
        } label: {
            Image(systemName: "ellipsis")
                .accessibilityLabel(Text("More"))
        }
        .holdToConfirm(String(localized: "Reset Fasting Tracker?"), isPresented: $confirmingReset,
                       action: String(localized: "Reset"),
                       message: String(localized: "Every fast you marked and the days you owe are deleted. Your Prayer Tracker is not changed.")) {
            settings.resetFasting()
        }
    }
}

// MARK: - Its parts

/// Suhoor's end and iftar, today's Fajr and Maghrib, in two tiles of one height. Nothing without prayer times.
private struct FastingTimesRow: View {
    @ObservedObject private var live = LiveState.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared

    var body: some View {
        if let times = live.prayers?.prayers,
           let fajr = times.first(where: { $0.nameTransliteration == "Fajr" })?.time,
           let maghrib = times.first(where: { $0.nameTransliteration.hasPrefix("Maghrib") })?.time {
            DataStretchBar(start: .init(title: String(localized: "Suhoor Ends"), systemImage: "sunrise.fill", date: fajr),
                           end: .init(title: String(localized: "Iftar"), systemImage: "sunset.fill", date: maghrib))
        }
    }
}

/// A line that explains, under what it explains.
struct FastingNote: View {
    let systemImage: String
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: systemImage)
                .accessibilityHidden(true)
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.footnote)
        .foregroundColor(.secondary)
    }
}

private struct FastingAheadRow: View {
    let systemImage: String
    let title: String
    let caption: String
    let value: String

    var body: some View {
        SettingsRowLabel(title: title, systemImage: systemImage, subtitle: caption,
                         tint: Settings.shared.accentColor.accent2, value: value)
            .accessibilityElement(children: .combine)
    }
}

/// The whole Hijri year at once, a month to a line and a day to a square: Ramadan, the days it is good to fast,
/// the days no fast is allowed, and with a record the days that were fasted. The page of rulings opens on it, so
/// which day is which is seen before the first hadith is read. A finger names the day under it.
struct FastingYearMap: View {
    let calendar: FastingCalendar
    let today: FastingDay
    var record: FastingRecord? = nil

    private let months: [[FastingDay]]
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.layoutDirection) private var direction

    init(calendar: FastingCalendar, today: FastingDay, record: FastingRecord? = nil) {
        self.calendar = calendar
        self.today = today
        self.record = record
        months = (1 ... 12).map { calendar.days(ofHijriYear: today.hijriYear, month: $0) }
    }

    /// What a day is, in the order its color is chosen.
    enum Kind: CaseIterable {
        case ramadan, best, weekly, forbidden, late, plain

        init(_ day: FastingDay) {
            if day.isRamadan { self = .ramadan }
            else if day.isForbidden { self = .forbidden }
            else if day.isLateShaban { self = .late }
            else if day.occasions.contains(where: { [.arafah, .ashura, .tasua, .dhulHijjah, .whiteDay].contains($0) }) { self = .best }
            // All of Muharram is the best month after Ramadan (Muslim 1163), and he fasted most in Sha'ban (al-Bukhari 1969).
            else if !day.occasions.isEmpty || day.hijriMonth == 1 || day.hijriMonth == 8 { self = .weekly }
            else { self = .plain }
        }

        var color: Color {
            switch self {
            case .ramadan: return DataPalette.categorical(5)
            case .best: return DataPalette.categorical(3)
            case .weekly: return DataPalette.categorical(3).opacity(0.38)
            case .forbidden: return PrayerMark.missed.tint
            case .late: return Color.secondary.opacity(0.45)
            case .plain: return Color.primary.opacity(0.08)
            }
        }

        var name: String {
            switch self {
            case .ramadan: return String(localized: "Ramadan")
            case .best: return String(localized: "The best days to fast")
            case .weekly: return String(localized: "Other good days to fast")
            case .forbidden: return String(localized: "No fast is allowed")
            case .late: return String(localized: "Only a day you usually fast, or a make-up fast")
            case .plain: return String(localized: "Any other day")
            }
        }
    }

    private static let gap: CGFloat = 1.5
    /// At the largest text sizes a month's name stands over its days, where it has room to be as big as the page.
    private var isTall: Bool { textSize.isAccessibilitySize }
    /// Drawn by hand, so a right-to-left interface turns it by hand: the names at the right, the 1st beside them.
    private var isMirrored: Bool { direction == .rightToLeft }
    private var line: CGFloat { isTall ? 52 : 17 }
    private var above: CGFloat { isTall ? 28 : 0 }
    private static let nameSize: CGFloat = 11
    /// The names' own width at that size, all twelve set in one size whatever the longest needs.
    private var names: CGFloat { DataTextWidth.widest((1 ... 12).map(FastingNames.month), size: Self.nameSize) + 2 }

    /// The names give way before the squares do.
    private func lead(_ width: CGFloat) -> CGFloat { isTall ? 0 : min(names + 7, width * 0.31) }
    private func cell(_ width: CGFloat) -> CGFloat { max(3, (width - lead(width)) / 30 - Self.gap) }

    private func frame(_ month: Int, _ day: Int, _ width: CGFloat) -> CGRect {
        let cell = cell(width), x = lead(width) + CGFloat(day) * (cell + Self.gap)
        return CGRect(x: isMirrored ? width - x - cell : x, y: CGFloat(month) * line + above + 1.5, width: cell, height: isTall ? 17 : line - 4)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            GeometryReader { geometry in
                let width = geometry.size.width, size = isTall ? 22 : Self.nameSize * min(1, (lead(width) - 7) / names)
                ZStack(alignment: .topLeading) {
                    ForEach(months.indices, id: \.self) { month in
                        Text(FastingNames.month(month + 1))
                            .font(.system(size: size))
                            .foregroundStyle(month + 1 == today.hijriMonth ? .primary : .secondary)
                            .fixedSize()
                            .frame(width: isTall ? width : lead(width) - 6, height: isTall ? above : line, alignment: isMirrored ? .trailing : .leading)
                            .offset(x: isMirrored && !isTall ? width - lead(width) + 6 : 0, y: CGFloat(month) * line)
                    }
                    Canvas { context, _ in
                        for (month, days) in months.enumerated() {
                            for (index, day) in days.enumerated() { draw(day, in: frame(month, index, width), context) }
                        }
                    }
                }
                .environment(\.layoutDirection, .leftToRight)
                .overlay {
                    PictureScrub(find: { point in
                        let along = (isMirrored ? width - point.x : point.x) - lead(width)
                        let month = Int(point.y / line), index = Int(along / (cell(width) + Self.gap))
                        guard months.indices.contains(month), months[month].indices.contains(index) else { return nil }
                        return PictureSpot(id: months[month][index].key, frame: frame(month, index, width), corner: 2)
                    }, callout: { key in
                        months.joined().first { $0.key == key }.map(said)
                    })
                }
            }
            .frame(height: line * 12)
            FlowLegend(names: [Kind.ramadan, .best, .weekly, .forbidden, .late].map { ($0.name, $0.color) })
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("The year's fasts"))
        .accessibilityValue(Text(verbatim: spoken))
    }

    private func draw(_ day: FastingDay, in box: CGRect, _ context: GraphicsContext) {
        let kind = Kind(day), square = Path(roundedRect: box, cornerRadius: 2)
        context.fill(square, with: .color(kind.color))
        // A shape as well as a color: a day that may not be fasted is struck through.
        if kind == .forbidden {
            var strike = Path()
            strike.move(to: CGPoint(x: box.minX + 1.5, y: box.maxY - 1.5))
            strike.addLine(to: CGPoint(x: box.maxX - 1.5, y: box.minY + 1.5))
            context.stroke(strike, with: .color(.white), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
        }
        if let record, record.mark(day.key).isFast {
            let r = min(box.width, box.height) * 0.27
            context.fill(Path(ellipseIn: CGRect(x: box.midX - r, y: box.midY - r, width: r * 2, height: r * 2)), with: .color(kind == .plain || kind == .late ? .primary : .white))
        }
        if day.key == today.key {
            context.stroke(Path(roundedRect: box.insetBy(dx: -1.5, dy: -1.5), cornerRadius: 3), with: .color(.primary), lineWidth: 1.5)
        }
    }

    private func said(_ day: FastingDay) -> DataCallout {
        let kind = Kind(day)
        let reason = day.isForbidden || kind == .late ? [day.reasonText, kind.name].filter { !$0.isEmpty }.joined(separator: JoinSeparator.dot)
            : day.reasonText.isEmpty ? kind.name : day.reasonText
        return DataCallout("\(day.hijriText)\(JoinSeparator.dot)\(day.civilText)", value: reason, color: kind == .plain ? nil : kind.color)
    }

    /// The days that fall once a year, with their dates.
    private var spoken: String {
        var seen = Set<FastingDay.Occasion>()
        return months.joined().compactMap { day -> String? in
            guard let occasion = day.occasions.first, ![.monday, .thursday, .whiteDay, .shawwal].contains(occasion), seen.insert(occasion).inserted else { return nil }
            return "\(FastingNames.occasion(occasion)), \(day.hijriText), \(day.civilText)"
        }.joined(separator: "; ")
    }
}

/// The Hijri month as a grid. What a day is shows in its shape as well as its colour: filled is fasted, filled
/// with an arrow is a day made up, a red ring with a cross is owed, a dashed ring is a day to fast.
private struct FastingMonthGrid: View {
    let days: [FastingDay]
    let today: FastingDay
    let record: FastingRecord
    let calendar: FastingCalendar

    private let settings = Settings.shared
    private static let cell: CGFloat = 38

    private struct Slot: Identifiable {
        let id: Int
        let day: FastingDay?
    }

    private var accent: Color { settings.accentColor.accent2 }

    private var weeks: [[Slot]] {
        let lead = days.first.map { ($0.weekday - calendar.civil.firstWeekday + 7) % 7 } ?? 0
        var cells: [FastingDay?] = Array(repeating: nil, count: lead) + days.map { Optional($0) }
        while cells.count % 7 != 0 { cells.append(nil) }
        let slots = cells.enumerated().map { Slot(id: $0.offset, day: $0.element) }
        return stride(from: 0, to: slots.count, by: 7).map { Array(slots[$0..<$0 + 7]) }
    }

    var body: some View {
        let symbols = calendar.civil.veryShortStandaloneWeekdaySymbols
        VStack(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(0..<7, id: \.self) { index in
                    Text(symbols[(calendar.civil.firstWeekday - 1 + index) % 7])
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)

            ForEach(Array(weeks.enumerated()), id: \.offset) { _, week in
                HStack(spacing: 4) {
                    ForEach(week) { slot in
                        Group {
                            if let day = slot.day { cell(day) } else { Color.clear.frame(height: Self.cell) }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }

            legend
        }
        .padding(.vertical, 6)
    }

    private func cell(_ day: FastingDay) -> some View {
        let mark = record.mark(day.key)
        let isFuture = day.key > today.key
        let isToday = day.key == today.key

        return GridTileMenu {
            guard !isFuture, !day.isForbidden else { return }
            settings.hapticFeedback()
            settings.setFast(mark == .none ? .fasted : .none, on: day)
        } menu: {
            menu(day, mark: mark)
        } label: {
            ZStack {
                ground(day, mark: mark)
                VStack(spacing: 0) {
                    Text("\(day.hijriDay)".localizedDigits)
                        .font(.system(size: 13, weight: isToday ? .bold : .regular).monospacedDigit())
                    if let badge = badge(day, mark: mark) {
                        Image(systemName: badge)
                            .font(.system(size: 7, weight: .bold))
                    }
                }
                .foregroundColor(ink(day, mark: mark, isFuture: isFuture, isToday: isToday))
            }
            .frame(width: Self.cell, height: Self.cell)
            .overlay(alignment: .bottom) {
                if isToday {
                    Capsule().fill(accent).frame(width: 14, height: 3).offset(y: 5)
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .disabled(isFuture)
        .accessibilityLabel(Text(spoken(day, mark: mark)))
    }

    @ViewBuilder
    private func ground(_ day: FastingDay, mark: FastMark) -> some View {
        switch mark {
        case .fasted: Circle().fill(PrayerMark.onTime.tint)
        case .makeUp: Circle().fill(Color.blue)
        case .missed: Circle().strokeBorder(PrayerMark.missed.tint, lineWidth: 2)
        case .none:
            if day.isForbidden {
                Circle().fill(Color.secondary.opacity(0.16))
            } else if day.isRecommended {
                Circle().strokeBorder(accent.opacity(0.8), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
            } else {
                Circle().fill(Color.clear)
            }
        }
    }

    private func badge(_ day: FastingDay, mark: FastMark) -> String? {
        switch mark {
        case .makeUp: return "arrow.counterclockwise"
        case .missed: return "xmark"
        case .fasted: return "checkmark"
        case .none: return day.isForbidden ? "nosign" : nil
        }
    }

    private func ink(_ day: FastingDay, mark: FastMark, isFuture: Bool, isToday: Bool) -> Color {
        if mark.isFast { return .white }
        if isToday { return accent }
        return isFuture || day.isForbidden ? .secondary : .primary
    }

    @ViewBuilder
    private func menu(_ day: FastingDay, mark: FastMark) -> some View {
        Section(day.reasonText.isEmpty ? day.civilText : day.civilText + JoinSeparator.dot + day.reasonText) {
            if day.isForbidden {
                Text("No fast is valid on this day")
            } else {
                ForEach(day.isRamadan ? [FastMark.fasted, .missed] : [.fasted, .makeUp], id: \.self) { choice in
                    Button {
                        settings.hapticFeedback()
                        settings.setFast(choice, on: day)
                    } label: {
                        Label(choice.title(ramadan: day.isRamadan), systemImage: mark == choice ? "checkmark" : choice.symbol)
                    }
                }
                if mark != .none {
                    Button {
                        settings.hapticFeedback()
                        settings.setFast(.none, on: day)
                    } label: {
                        Label(FastMark.none.title(ramadan: day.isRamadan), systemImage: FastMark.none.symbol)
                    }
                }
            }
        }
    }

    private func spoken(_ day: FastingDay, mark: FastMark) -> String {
        var parts = [day.hijriText, day.civilText]
        if !day.reasonText.isEmpty { parts.append(day.reasonText) }
        if mark != .none { parts.append(mark.title(ramadan: day.isRamadan)) }
        return parts.joined(separator: ", ")
    }

    private var legend: some View {
        ShrinkTogether {
            HStack(spacing: 12) { legendItems }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
        } fallback: {
            SummaryTileGrid(columns: 2, spacing: 4, columnSpacing: 12) {
                Group { legendItems }
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .font(.caption2)
        .foregroundColor(.secondary)
        .padding(.top, 4)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var legendItems: some View {
        legendItem(String(localized: "Fasted")) { Circle().fill(PrayerMark.onTime.tint) }
        legendItem(String(localized: "Made Up")) { Circle().fill(Color.blue) }
        legendItem(String(localized: "Owed")) { Circle().strokeBorder(PrayerMark.missed.tint, lineWidth: 2) }
        legendItem(String(localized: "Sunnah")) {
            Circle().strokeBorder(accent, style: StrokeStyle(lineWidth: 1.2, dash: [2, 2]))
        }
    }

    private func legendItem<Mark: View>(_ text: String, @ViewBuilder mark: () -> Mark) -> some View {
        HStack(spacing: 4) {
            mark().frame(width: 9, height: 9)
            Text(text)
        }
    }
}

// MARK: - The door

/// The Fasting Tracker's door on the Adhan tab, under the Prayer Tracker's other two and drawn as they are.
struct FastingDoorLabel: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var prayerTracker = PrayerTracker.shared

    var body: some View {
        let left = settings.fastingRecord.toMakeUp

        HStack(spacing: 12) {
            AccentIconChip(systemImage: "moon.stars.fill", tint: settings.accentColor.accent2, size: 26)
            Text("Fasting Tracker")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.primary)
            Spacer(minLength: 4)
            // The days to make up, as the Qada row counts its prayers.
            if left > 0 {
                Text(fastCount(left))
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(settings.accentColor.accent2))
                    .accessibilityLabel(Text(String(localized: "\(fastDays(left)) left")))
            }
        }
        .padding(.vertical, 2)
    }
}

#if DEBUG
extension Settings {
    /// A few months of fasts for a screenshot. Only ever over an empty log.
    func seedFastingDemo(now: Date = Date()) {
        guard !hasFastingRecord else { return }
        let calendar = fastingCalendar
        let today = calendar.day(for: now)
        setFastsOwedBefore(6)
        for back in stride(from: 330, through: 1, by: -1) {
            let day = calendar.day(-back, after: now)
            guard !day.isForbidden, day.key < today.key else { continue }
            if day.isRamadan {
                setFast(day.hijriDay % 11 == 0 ? .missed : .fasted, on: day)
            } else if day.occasions.contains(.whiteDay) || day.weekday == 2 && back % 3 != 0 {
                setFast(.fasted, on: day)
            } else if day.weekday == 5, back % 5 == 0 {
                setFast(.makeUp, on: day)
            }
        }
    }
}
#endif
#endif
