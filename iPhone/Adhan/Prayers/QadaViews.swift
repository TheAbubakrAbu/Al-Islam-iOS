#if os(iOS)
import SwiftUI

// Qada Prayers (Docs/Product/Qada Tracker Plan.md): the page, its setup sheet, and its door on the
// Prayer Tracker page. The ledger and every rule about it live in QadaLedger.swift; these views only
// read it and call its actions.
//
// Every write here is plain, never animated: rows come and go with the data (a prayer finished, the
// first day of history), and an animated structural diff of List rows is the crash the Prayer Tracker
// page's body describes.

/// The tracker's civil days, Gregorian whatever calendar the phone is set to (as MissedPrayersView).
enum QadaCalendar {
    static let gregorian: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale.current
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }()

    static let dayTitle: DateFormatter = formatter("EEEEMMMd")
    static let monthYear: DateFormatter = formatter("MMMMyyyy")
    static let longDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = gregorian
        formatter.dateStyle = .medium
        return formatter
    }()

    private static func formatter(_ template: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = gregorian
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter
    }

    /// "Today", "Yesterday", or "Friday, Dec 4".
    static func dayName(_ day: Date, now: Date = Date()) -> String {
        if gregorian.isDate(day, inSameDayAs: now) { return String(localized: "Today") }
        if let yesterday = gregorian.date(byAdding: .day, value: -1, to: now), gregorian.isDate(day, inSameDayAs: yesterday) {
            return String(localized: "Yesterday")
        }
        return dayTitle.string(from: day).localizedDigits
    }
}

/// A prayer's name as the reader spells it; Witr is not one of the five, so it has no custom name.
private func qadaPrayerLabel(_ name: String) -> String {
    name == QadaLedger.witr ? String(localized: "Witr") : trackerPrayerLabel(name)
}

private func qadaPrayerSymbol(_ name: String) -> String {
    name == QadaLedger.witr ? "moon.stars" : trackerPrayerSymbol(name)
}

private func qadaCount(_ value: Int) -> String {
    value.formatted(.number).localizedDigits
}

// MARK: - The page

struct QadaView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var prayerTracker = PrayerTracker.shared

    private enum SheetKind: String, Identifiable {
        case setUp, recalculate, editAmounts
        var id: String { rawValue }
        var purpose: QadaSetupSheet.Purpose {
            switch self {
            case .setUp: return .setUp
            case .recalculate: return .recalculate
            case .editAmounts: return .editAmounts
            }
        }
    }

    @State private var sheet: SheetKind?
    @State private var customFor: CustomAmount?
    @State private var confirmingReset = false
    @State private var showsAllHistory = false

    /// Rows of history shown before "Show All".
    private static let historyPreview = 14

    var body: some View {
        let ledger = settings.qadaLedger

        ScrollViewReader { proxy in
            List {
                if ledger.isSetUp {
                    heroSection(ledger)
                    prayersSection(ledger)
                    // Both read the log day by day: grouped once a pass, not twice (2026-12-26).
                    let history = ledger.history(calendar: QadaCalendar.gregorian)
                    paceSection(history)
                    historySection(ledger, days: history)
                } else {
                    introSection
                }
                rulingSection
            }
            .environment(\.defaultMinListRowHeight, 1)
            .applyConditionalListStyle()
            .navigationTitle("Qada Prayers")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if ledger.isSetUp {
                    ToolbarItem(placement: .primaryAction) { moreMenu(ledger) }
                }
            }
            .sheet(item: $sheet) { kind in
                QadaSetupSheet(purpose: kind.purpose)
            }
            .sheet(item: $customFor) { custom in
                QadaCustomAmountSheet(prayer: custom.prayer)
                    .presentationDetents([.medium])
            }
            #if DEBUG
            // `-openQadaSetup`: the setup sheet over the page, for a headless screenshot. `-seedQadaDemo`:
            // a count and two weeks of history on a simulator that has none (never touches a real one).
            .onAppear {
                if ProcessInfo.processInfo.arguments.contains("-seedQadaDemo"), !settings.hasQadaLedger {
                    Self.seedDemo(settings)
                }
                if ProcessInfo.processInfo.arguments.contains("-openQadaSetup") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { sheet = ledger.isSetUp ? .recalculate : .setUp }
                }
                // `-qadaScrollTo purpose|which`: brings a WHAT THE SCHOLARS SAY row to the top, as
                // `-trackerScrollTo` does on the full tracker (there is no scroll tooling).
                let arguments = ProcessInfo.processInfo.arguments
                if let index = arguments.firstIndex(of: "-qadaScrollTo"), arguments.indices.contains(index + 1) {
                    let target = "ruling-" + arguments[index + 1]
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { proxy.scrollTo(target, anchor: .top) }
                }
            }
            #endif
        }
    }

    #if DEBUG
    @MainActor
    private static func seedDemo(_ settings: Settings) {
        let calendar = QadaCalendar.gregorian
        let now = Date()
        let start = calendar.date(byAdding: .day, value: -20, to: now) ?? now
        settings.saveQadaBaseline(owed: QadaLedger.owedFromDays(300, includeWitr: true), importing: [], now: start)
        for back in stride(from: 13, through: 0, by: -1) {
            guard let day = calendar.date(byAdding: .day, value: -back, to: now) else { continue }
            for (index, prayer) in QadaLedger.obligatory.enumerated() where (back + index) % 3 != 0 {
                settings.logQadaMadeUp(prayer, count: 1 + (back + index) % 2, now: day)
            }
        }
    }
    #endif

    // MARK: Not set up

    private var introSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    AccentIconChip(systemImage: "arrow.counterclockwise", tint: settings.accentColor.accent2, size: 34)
                    Text("Keep count of the prayers you are making up")
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Text("Enter how many of each prayer you owe, or count them from a date. Then log each one as you make it up, and see what is left and when you will finish.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    settings.hapticFeedback()
                    sheet = .setUp
                } label: {
                    Text("Set Up")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.accentChip(filled: true, tint: settings.accentColor.accent2))
            }
            .padding(.vertical, 8)
        }
        .themedListRowBackground()
    }

    // MARK: Hero

    private func heroSection(_ ledger: QadaLedger) -> some View {
        let now = Date()
        let calendar = QadaCalendar.gregorian
        let left = ledger.totalRemaining
        let today = ledger.madeUp(on: now, calendar: calendar)
        let accent = settings.accentColor.accent2

        return Section {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 16) {
                    QadaProgressRing(progress: ledger.progress, tint: accent, size: 86)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("QADA")
                            .font(.caption2.weight(.bold))
                            .tracking(AppLanguage.letterSpacing(0.6))
                            .foregroundColor(.secondary)

                        // Both wrap beside the ring rather than shrinking (Abu, 2026-12-10: "it's chopped").
                        Text(ledger.isFinished ? String(localized: "All made up")
                                               : String(localized: "\(qadaCount(left)) left"))
                            .font(.title2.weight(.bold))
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(String(localized: "of \(qadaCount(ledger.totalOwed))") + JoinSeparator.dot
                             + String(localized: "\(qadaCount(today)) today"))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 0)
                }

                if let line = paceLine(ledger, now: now) {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: ledger.isFinished ? "checkmark.seal.fill" : "calendar.badge.clock")
                            .font(.footnote)
                            .foregroundColor(ledger.isFinished ? PrayerMark.onTime.tint : accent)
                            .frame(width: 20)
                        Text(line)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.vertical, 6)
            .listRowSeparator(.hidden)
        }
        .themedListRowBackground()
    }

    /// The daily goal's pace when there is one, otherwise the last two weeks' pace.
    private func paceLine(_ ledger: QadaLedger, now: Date) -> String? {
        if ledger.isFinished { return String(localized: "Every prayer is made up. Alhamdulillah.") }
        let calendar = QadaCalendar.gregorian
        let goal = settings.qadaGoalPerDay
        let perDay = goal > 0 ? Double(goal) : ledger.pace(now: now, calendar: calendar)
        guard perDay > 0, let finish = ledger.estimatedFinish(perDay: perDay, now: now, calendar: calendar) else {
            return String(localized: "Make up a few each day, and the pace you keep shows when you will finish. A daily goal is in the ⋯ menu.")
        }
        let month = QadaCalendar.monthYear.string(from: finish).localizedDigits
        if goal > 0 {
            return String(localized: "At your goal of \(qadaCount(goal)) a day, you will finish around \(month).")
        }
        let rate = perDay >= 10 ? qadaCount(Int(perDay.rounded())) : perDay.formatted(.number.precision(.fractionLength(0...1))).localizedDigits
        return String(localized: "At \(rate) a day, your pace over the last two weeks, you will finish around \(month).")
    }

    // MARK: The prayers

    private func prayersSection(_ ledger: QadaLedger) -> some View {
        Section(
            header: Text("TO MAKE UP"),
            footer: Text("Tap +1 after each prayer you make up. Press and hold a prayer to log more than one at a time, or to undo.")
        ) {
            ForEach(ledger.prayers, id: \.self) { prayer in
                prayerRow(prayer, ledger: ledger)
            }
        }
        .themedListRowBackground()
    }

    private func prayerRow(_ prayer: String, ledger: QadaLedger) -> some View {
        let left = ledger.remaining(prayer)
        let owed = ledger.owed(prayer)
        let done = left == 0
        let accent = settings.accentColor.accent2

        return HStack(spacing: 12) {
            Image(systemName: qadaPrayerSymbol(prayer))
                .font(.subheadline)
                .foregroundColor(done ? PrayerMark.onTime.tint : accent)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 4) {
                Text(qadaPrayerLabel(prayer))
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(.primary)

                Text(done ? String(localized: "All made up") : String(localized: "\(qadaCount(left)) left"))
                    .font(.caption.monospacedDigit())
                    .foregroundColor(.secondary)

                if owed > 0 {
                    TrackerStackedBar(parts: [(color: done ? PrayerMark.onTime.tint : accent, count: owed - left)],
                                      total: owed, height: 4)
                }
            }
            // "Fajr, 120 left" as one element; the +1 beside it stays its own button.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(done ? String(localized: "\(qadaPrayerLabel(prayer)), all made up")
                                          : String(localized: "\(qadaPrayerLabel(prayer)), \(left) left")))

            Spacer(minLength: 8)

            if done {
                Image(systemName: "checkmark.seal.fill")
                    .foregroundColor(PrayerMark.onTime.tint)
                    .accessibilityHidden(true)
            } else {
                Button("+1") {
                    settings.hapticFeedback()
                    settings.logQadaMadeUp(prayer)
                }
                .buttonStyle(.accentChip(tint: accent))
                .accessibilityLabel(Text("Made up one \(qadaPrayerLabel(prayer))"))
            }
        }
        .frame(minHeight: 54)
        .contextMenu { rowMenu(prayer, ledger: ledger) }
    }

    @ViewBuilder
    private func rowMenu(_ prayer: String, ledger: QadaLedger) -> some View {
        ForEach([2, 5], id: \.self) { count in
            Button {
                settings.hapticFeedback()
                settings.logQadaMadeUp(prayer, count: count)
            } label: {
                Label(String(localized: "Made Up \(count)"), systemImage: "plus.circle")
            }
        }
        Button {
            customFor = CustomAmount(prayer: prayer)
        } label: {
            Label(String(localized: "Other Amount…"), systemImage: "number")
        }
        if let last = ledger.lastUndoable {
            Divider()
            Button {
                settings.hapticFeedback()
                settings.undoLastQada()
            } label: {
                Label(String(localized: "Undo \(qadaPrayerLabel(last.event.prayer)) +\(last.event.delta)"),
                      systemImage: "arrow.uturn.backward")
            }
        }
    }

    // MARK: The last thirty days

    /// The days of the history as a picture (Abu, 2026-12-07: "theres gotta be even more places"): a
    /// column for each of the last thirty days, a day with nothing made up drawn as nothing, and the
    /// daily goal across them as a dashed line when there is one. Shown from the first day anything is
    /// made up; the list under it keeps every figure.
    @ViewBuilder
    private func paceSection(_ history: [QadaLedger.Day]) -> some View {
        let calendar = QadaCalendar.gregorian
        let today = calendar.startOfDay(for: Date())
        if !history.isEmpty {
            let byDay = Dictionary(history.map { ($0.start, $0.total) }, uniquingKeysWith: +)
            let days: [DataDayColumn] = (0..<30).reversed().compactMap { back in
                guard let day = calendar.date(byAdding: .day, value: -back, to: today) else { return nil }
                return DataDayColumn(day: day, value: Double(byDay[calendar.startOfDay(for: day)] ?? 0))
            }
            let total = Int(days.reduce(0) { $0 + $1.value })
            let active = days.filter { $0.value > 0 }.count
            let goal = settings.qadaGoalPerDay
            Section(header: Text("THE LAST 30 DAYS")) {
                DataChartBlock(
                    title: String(localized: "Prayers made up each day"),
                    note: (total == 1 ? String(localized: "1 prayer made up") : String(localized: "\(qadaCount(total)) prayers made up"))
                        + JoinSeparator.dot
                        + (active == 1 ? String(localized: "on 1 day") : String(localized: "on \(qadaCount(active)) days"))
                ) {
                    DataDayColumnChart(
                        days: days,
                        goal: goal > 0 ? Double(goal) : nil,
                        goalLabel: goal > 0 ? String(localized: "Goal \(qadaCount(goal))") : nil,
                        height: 130,
                        spoken: { day in
                            let count = Int(day.value)
                            return count == 1 ? String(localized: "1 made up") : String(localized: "\(count) made up")
                        }
                    )
                }
            }
            .themedListRowBackground()
        }
    }

    // MARK: History

    @ViewBuilder
    private func historySection(_ ledger: QadaLedger, days: [QadaLedger.Day]) -> some View {
        if !days.isEmpty {
            let shown = showsAllHistory ? days : Array(days.prefix(Self.historyPreview))
            Section(header: Text("HISTORY")) {
                ForEach(shown) { day in
                    historyRow(day, prayers: ledger.prayers)
                }
                if days.count > shown.count {
                    Button(String(localized: "Show All \(days.count) Days")) {
                        settings.hapticFeedback()
                        showsAllHistory = true
                    }
                    .font(.subheadline)
                    .tint(settings.accentColor.color)
                }
            }
            .themedListRowBackground()
        }
    }

    private func historyRow(_ day: QadaLedger.Day, prayers: [String]) -> some View {
        let order = prayers + day.counts.keys.filter { !prayers.contains($0) }.sorted()
        let detail = order.compactMap { name -> String? in
            guard let count = day.counts[name], count > 0 else { return nil }
            return "\(qadaPrayerLabel(name)) \(qadaCount(count))"
        }
        .joined(separator: JoinSeparator.dot)

        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(QadaCalendar.dayName(day.start))
                    .font(.subheadline)
                    .foregroundColor(.primary)
                Text(detail)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Text(qadaCount(day.total))
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundColor(settings.accentColor.accent2)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    // MARK: What the scholars say

    /// The ruling, on the page itself and before any count is entered (Abu, 2026-12-06: "say that the
    /// scholars differed on qada and what constitutes whether laziness or genuinely forgetting, put
    /// salafi sunni opinion as #1"). Sleep and forgetting are agreed on; a prayer left on purpose is
    /// not, and the view of Ibn Taymiyyah, Ibn Baz, Ibn al-Uthaymin and al-Albani comes first. Checked
    /// against Ibn Baz's own site (fatwas 3911 and 24773: no make-up for the one who left it on purpose,
    /// only repentance; 10010: sleep that overcame him excuses him, sleep he caused does not, even with
    /// an alarm set; open them by their full links, as the bare numbers land on other fatwas) and IslamQA
    /// 13664 and 111783 (Ibn Taymiyyah, ash-Shawkani, al-Albani, Ibn Baz, Ibn al-Uthaymin; "most of the
    /// scholars" for the other view; sleeping on purpose and then calling it sleep is no excuse). The article (`MissedPrayerView`) carries the proofs, in the same order.
    private var rulingSection: some View {
        Section(
            header: Text("WHAT THE SCHOLARS SAY"),
            footer: Text("This page keeps count. It does not decide what you owe: on the first view, count only what you missed through sleep or forgetting; on the second, count every prayer you owe. Ask a scholar you trust about your own case.")
        ) {
            // The two cases side by side before a word of the proofs: they are what the whole count turns on.
            QadaFork()

            QadaRulingRow(
                systemImage: "moon.zzz.fill",
                title: String(localized: "Missed through sleep or forgetting"),
                tag: String(localized: "Agreed"),
                tagTint: PrayerMark.onTime.tint,
                summary: String(localized: "Pray it as soon as you wake or remember. The Prophet (peace and blessings be upon him) said there is no expiation for it but that (Sahih al-Bukhari 597).").localizedDigits
            )

            QadaRulingRow(
                systemImage: "exclamationmark.triangle.fill",
                title: String(localized: "Left on purpose"),
                tag: String(localized: "Differed over"),
                tagTint: .orange,
                summary: String(localized: "Leaving a prayer until its time ends, with no excuse, is among the gravest sins, and repentance comes first on every view. The scholars differ on making it up:"),
                views: [
                    .init(verdict: String(localized: "Not made up"),
                          detail: String(localized: "Ibn Taymiyyah and ash-Shawkani, and in our time Ibn Baz, Ibn al-Uthaymin and al-Albani: a prayer left on purpose has no valid make-up, since it was tied to its time. The way back is sincere repentance, every prayer on time from now on, and many voluntary prayers.")),
                    .init(verdict: String(localized: "Made up"),
                          detail: String(localized: "Most of the scholars, the four schools among them: make up every one you can count, alongside repentance.")),
                ]
            )
            .id("ruling-purpose")

            QadaRulingRow(
                systemImage: "questionmark.circle.fill",
                title: String(localized: "Which one was it?"),
                summary: String(localized: "Sleep or forgetting is what overcame you without your causing it: you took the means to wake, such as an alarm or someone to wake you, or the prayer truly slipped your mind. Sleep you brought on yourself is no excuse, alarm or not (Ibn Baz), and nor is sleeping through a prayer on purpose. On purpose is knowing the time had come, being able to pray, and letting it pass, for work, tiredness or putting it off.")
            )
            .id("ruling-which")

            QadaRulingRow(
                systemImage: "checkmark.shield.fill",
                title: String(localized: "Never owed"),
                summary: String(localized: "Prayers from before puberty, from before you became Muslim, and from days of menses or postpartum bleeding. Leave those days out of the count.")
            )

            NavigationLink {
                LazyDestination { MissedPrayerView() }
            } label: {
                HStack(spacing: 12) {
                    AccentIconChip(systemImage: NewerSymbol.named("book.pages"), tint: settings.accentColor.accent2, size: 26)
                    Text("How to Make Up Missed Prayers")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                }
                .padding(.vertical, 2)
            }
        }
        .themedListRowBackground()
    }

    // MARK: ⋯ menu

    private func moreMenu(_ ledger: QadaLedger) -> some View {
        Menu {
            MenuRow {
                MenuRowButton(String(localized: "Edit Amounts"), systemImage: "pencil", columns: 2) { sheet = .editAmounts }
                MenuRowButton(String(localized: "Recalculate"), systemImage: "arrow.triangle.2.circlepath", columns: 2) {
                    sheet = .recalculate
                }
            }

            Menu {
                Picker(String(localized: "Daily Goal"), selection: goalSelection) {
                    Text("No Goal").tag(0)
                    ForEach([1, 2, 3, 5, 10, 15, 20, 25], id: \.self) { goal in
                        Text(String(localized: "\(goal) a Day").localizedDigits).tag(goal)
                    }
                }
                .pickerStyle(.inline)
            } label: {
                Label(String(localized: "Daily Goal"), systemImage: "target")
                Text(settings.qadaGoalPerDay > 0 ? String(localized: "\(settings.qadaGoalPerDay) a Day").localizedDigits
                                                 : String(localized: "No Goal"))
            }

            if let last = ledger.lastUndoable {
                Button {
                    settings.hapticFeedback()
                    settings.undoLastQada()
                } label: {
                    Label(String(localized: "Undo \(qadaPrayerLabel(last.event.prayer)) +\(last.event.delta)"),
                          systemImage: "arrow.uturn.backward")
                }
            }

            Divider()

            Button(role: .destructive) {
                confirmingReset = true
            } label: {
                Label(String(localized: "Reset"), systemImage: "trash")
            }
        } label: {
            Image(systemName: "ellipsis")
                .accessibilityLabel(Text("More"))
        }
        // On the menu that asks, so the dialog comes out of the ⋯ (Abu, 2026-12-12).
        .holdToConfirm(String(localized: "Reset Qada Prayers?"), isPresented: $confirmingReset,
                       action: String(localized: "Reset"),
                       message: String(localized: "The count and the history of what you made up are both deleted. Your Prayer Tracker is not changed.")) {
            settings.resetQada()
        }
    }

    /// The picker writes through the setter, with the haptic: a modifier inside a menu is not
    /// reliably alive (the Adhan tab's layout picker does the same).
    private var goalSelection: Binding<Int> {
        Binding(
            get: { settings.qadaGoalPerDay },
            set: { value in
                guard value != settings.qadaGoalPerDay else { return }
                settings.hapticFeedback()
                settings.qadaGoalPerDay = value
            }
        )
    }
}

private struct CustomAmount: Identifiable {
    let prayer: String
    var id: String { prayer }
}

/// A ring for how much of the count is done, the percent inside it.
struct QadaProgressRing: View {
    let progress: Double
    let tint: Color
    var size: CGFloat = 86

    var body: some View {
        let clamped = min(max(progress, 0), 1)
        ZStack {
            Circle()
                .stroke(Color.secondary.opacity(0.15), lineWidth: 8)
            Circle()
                .trim(from: 0, to: clamped)
                .stroke(clamped >= 1 ? PrayerMark.onTime.tint : tint, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .ringFromTop()
            Text(trackerPercentText(Int((clamped * 100).rounded(.down))))
                .font(.subheadline.weight(.bold).monospacedDigit())
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .padding(10)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(Int((clamped * 100).rounded(.down))) percent made up"))
    }
}

// MARK: - Other amount

/// "Other Amount…" from a prayer's hold menu: a number, then the checkmark logs it.
struct QadaCustomAmountSheet: View {
    private let settings = Settings.shared
    let prayer: String
    @State private var count = 1
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section(footer: Text("Logged as made up today.")) {
                    QadaNumberRow(title: qadaPrayerLabel(prayer), value: $count, range: 1...500)
                }
                .themedListRowBackground()
            }
            .applyConditionalListStyle()
            .navigationTitle("Made Up")
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar(onConfirm: {
                guard count > 0 else { return false }
                settings.hapticFeedback()
                settings.logQadaMadeUp(prayer, count: count)
                return true
            })
        }
    }
}

/// A count: the number typed or stepped. Plain (no animated binding), like every write on these pages.
struct QadaNumberRow: View {
    let title: String
    @Binding var value: Int
    var range: ClosedRange<Int> = 0...100_000

    /// The field and stepper beside the name while the line holds all three at full size, under it when
    /// it doesn't, rather than the name shrinking (Abu, 2026-12-10: "it's chopped"). 18: the old line's
    /// least gap (10, an 8 pt spacer).
    var body: some View {
        BesideOrBelow(spacing: 18, lineSpacing: 6) {
            Text(title)
                .font(.subheadline)
        } value: {
            HStack(spacing: 10) {
                TextField("0", text: field)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .font(.subheadline.monospacedDigit())
                    // A set width, not a most: the row measures the controls at their own width.
                    .frame(width: 90)
                    .focused($editing)
                    // Left: the field shows the count as it was kept (a number past the range, pulled in).
                    .onChange(of: editing) { if !$0 { typed = nil } }
                    // The stepper moved the count under a field still holding other digits.
                    .onChange(of: value) { new in
                        if let typed, Int(typed).map(limited) != new { self.typed = nil }
                    }

                Stepper(title, value: clamped, in: range)
                    .labelsHidden()
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// The digits being typed, nil while the field only shows the count.
    @State private var typed: String?
    @FocusState private var editing: Bool

    private func limited(_ number: Int) -> Int { min(max(number, range.lowerBound), range.upperBound) }

    private var clamped: Binding<Int> {
        Binding(get: { value }, set: { value = limited($0) })
    }

    /// The field as text, read here: digits only, seven at most. It was a number field (`value:format:`), which
    /// hands whatever is typed to Foundation, and on iOS 16 and 17 its parser traps on a number too long for
    /// an Int: a key held down or twenty digits pasted closed the app, as the Zakah fields once did
    /// (2026-12-25). An emptied field keeps the count it had until a digit is typed.
    private var field: Binding<String> {
        Binding(get: { typed ?? value.formatted(.number) }, set: { new in
            let digits = String(new.normalizingArabicIndicDigitsToWestern.filter { $0.isASCII && $0.isNumber }.prefix(7))
            typed = digits
            if let number = Int(digits) { value = limited(number) }
        })
    }
}

// MARK: - Setup

/// Set up, recalculate, or edit the amounts. Enter Amounts types a count per prayer; From a Date
/// counts the days between two dates. Edit Amounts starts from what is left now.
struct QadaSetupSheet: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var prayerTracker = PrayerTracker.shared

    enum Purpose { case setUp, recalculate, editAmounts }
    enum Mode: String, CaseIterable, Identifiable {
        case amounts, date
        var id: String { rawValue }
        var title: String {
            switch self {
            case .amounts: return String(localized: "Enter Amounts")
            case .date: return String(localized: "From a Date")
            }
        }
    }

    private let settings = Settings.shared
    let purpose: Purpose

    @State private var mode: Mode = .amounts
    @State private var sameForAll = false
    @State private var allCount = 0
    @State private var counts: [String: Int] = [:]
    @State private var includeWitr = false
    @State private var start = QadaCalendar.gregorian.date(byAdding: .year, value: -1, to: Date()) ?? Date()
    @State private var end = Date()
    @State private var subtract = 0
    @State private var importMisses = false
    @State private var loaded = false

    private var missedCount: Int { settings.missedPrayersNow.count }

    private var prayers: [String] { QadaLedger.obligatory + (includeWitr ? [QadaLedger.witr] : []) }

    private var days: Int {
        QadaLedger.days(from: start, to: end, subtracting: subtract, calendar: QadaCalendar.gregorian)
    }

    /// What would be saved, imports included.
    private var owed: [String: Int] {
        var owed: [String: Int]
        switch mode {
        case .amounts:
            owed = Dictionary(uniqueKeysWithValues: prayers.map { ($0, sameForAll ? allCount : (counts[$0] ?? 0)) })
        case .date:
            owed = QadaLedger.owedFromDays(days, includeWitr: includeWitr)
        }
        if purpose != .editAmounts, importMisses {
            var misses = settings.missedPrayersNow.map(\.id)
            // Counted from a date: the days in the range are owed whole already, so only the misses
            // outside it are added. All of them are still imported (`save`), so making one up settles it.
            if mode == .date, days > 0 {
                misses = QadaLedger.misses(misses, outsideDaysFrom: settings.trackerDayKey(for: start),
                                           to: settings.trackerDayKey(for: end))
            }
            owed = QadaLedger.adding(misses: misses, to: owed)
        }
        return owed
    }

    private var title: String {
        switch purpose {
        case .setUp: return String(localized: "Set Up Qada")
        case .recalculate: return String(localized: "Recalculate")
        case .editAmounts: return String(localized: "Edit Amounts")
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if purpose == .recalculate {
                    Section {
                        Text("This replaces the current count. What you have made up stays in the history.")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                    .themedListRowBackground()
                }

                if purpose != .editAmounts {
                    Section {
                        Picker(String(localized: "How to Count"), selection: $mode) {
                            ForEach(Mode.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                    }
                }

                switch mode {
                case .amounts: amountsSection
                case .date: datesSection
                }

                Section(footer: Text("Witr is wajib in the Hanafi school and sunnah in the others.")) {
                    Toggle(String(localized: "Include Witr"), isOn: $includeWitr)
                        .tint(settings.accentColor.accent2)
                }
                .themedListRowBackground()

                if purpose != .editAmounts, missedCount > 0 {
                    Section(footer: Text("Making one of them up, here or on the Missed Prayers list, counts in both places.")) {
                        Toggle(isOn: $importMisses) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Add My Missed Prayers")
                                    .font(.subheadline)
                                Text(missedCount == 1 ? String(localized: "The 1 prayer marked missed in the Prayer Tracker.")
                                                      : String(localized: "The \(missedCount) prayers marked missed in the Prayer Tracker."))
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .tint(settings.accentColor.accent2)
                    }
                    .themedListRowBackground()
                }

                totalSection
            }
            .applyConditionalListStyle()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar(onConfirm: save)
            .onAppear(perform: load)
        }
    }

    private var amountsSection: some View {
        Section(
            header: Text(purpose == .editAmounts ? "LEFT TO MAKE UP" : "AMOUNTS OWED"),
            footer: Text(purpose == .editAmounts ? "Change what is left of each prayer. What you have made up stays in the history."
                                                 : "If you are not sure, estimate on the side of caution.")
        ) {
            Toggle(String(localized: "Same for Every Prayer"), isOn: $sameForAll)
                .tint(settings.accentColor.accent2)
            if sameForAll {
                QadaNumberRow(title: String(localized: "Each Prayer"), value: $allCount)
            } else {
                ForEach(prayers, id: \.self) { prayer in
                    QadaNumberRow(title: qadaPrayerLabel(prayer), value: Binding(
                        get: { counts[prayer] ?? 0 },
                        set: { counts[prayer] = $0 }
                    ))
                }
            }
        }
        .themedListRowBackground()
    }

    private var datesSection: some View {
        Section(
            header: Text("DATES"),
            footer: Text("From the day prayer became obligatory for you until the day you began praying regularly: one of each prayer for every day between. Subtract any days on which no prayer was owed.")
        ) {
            DatePicker(String(localized: "From"), selection: $start, in: ...end, displayedComponents: .date)
            DatePicker(String(localized: "Until"), selection: $end, in: start...Date(), displayedComponents: .date)
            QadaNumberRow(title: String(localized: "Days to Subtract"), value: $subtract)
            HStack {
                Text("Days Owed")
                    .font(.subheadline)
                Spacer()
                Text(qadaCount(days))
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundColor(.secondary)
            }
        }
        .environment(\.calendar, QadaCalendar.gregorian)
        .themedListRowBackground()
    }

    private var totalSection: some View {
        let owed = owed
        let total = prayers.reduce(0) { $0 + (owed[$1] ?? 0) }
        return Section(header: Text("TOTAL")) {
            ForEach(prayers, id: \.self) { prayer in
                HStack {
                    Text(qadaPrayerLabel(prayer))
                        .font(.subheadline)
                    Spacer()
                    Text(qadaCount(owed[prayer] ?? 0))
                        .font(.subheadline.monospacedDigit())
                        .foregroundColor(.secondary)
                }
            }
            HStack {
                Text("All Prayers")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(qadaCount(total))
                    .font(.subheadline.weight(.semibold).monospacedDigit())
            }
        }
        .themedListRowBackground()
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        let ledger = settings.qadaLedger
        includeWitr = ledger.includesWitr
        if purpose == .editAmounts {
            counts = Dictionary(uniqueKeysWithValues: ledger.prayers.map { ($0, ledger.remaining($0)) })
        }
    }

    /// False keeps the sheet open: a new count of nothing is not a count.
    private func save() -> Bool {
        let owed = owed.filter { prayers.contains($0.key) }
        let total = owed.values.reduce(0, +)
        if purpose != .editAmounts, total == 0 { return false }
        settings.hapticFeedback()
        let importing: [String]
        switch purpose {
        case .editAmounts: importing = settings.qadaLedger.openImportedMisses
        case .setUp, .recalculate: importing = importMisses ? settings.missedPrayersNow.map(\.id) : []
        }
        settings.saveQadaBaseline(owed: owed, importing: importing)
        return true
    }
}

// MARK: - What the scholars say: one row

/// The two ways a prayer comes to be missed and what each asks, as a fork: the ruling at a glance, with the
/// proofs in the rows under it and the views in the order the page gives them.
private struct QadaFork: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: 0) {
            Text("A prayer was missed")
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(ChipShape(.subheadline).fill(Color.primary.opacity(0.08)))
            if dynamicTypeSize.isAccessibilitySize {
                Color.clear.frame(height: 10)
            } else {
                QadaForkLines()
                    .stroke(Color.primary.opacity(0.3), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .frame(height: 22)
                    .accessibilityHidden(true)
            }
            SummaryTileGrid(columns: dynamicTypeSize.isAccessibilitySize ? 1 : 2, alignment: .top) {
                way(String(localized: "Overslept or forgot"), systemImage: "moon.zzz.fill", tag: String(localized: "Agreed"), tint: PrayerMark.onTime.tint) {
                    Text("Pray it as soon as you wake or remember.")
                }
                way(String(localized: "Left on purpose"), systemImage: "exclamationmark.triangle.fill", tag: String(localized: "Differed over"), tint: .orange) {
                    Text("Repent first. Then two views:")
                    view(1, String(localized: "Not made up"))
                    view(2, String(localized: "Made up"))
                }
            }
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }

    private func way<Words: View>(_ title: String, systemImage: String, tag: String, tint: Color, @ViewBuilder words: () -> Words) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: systemImage).foregroundStyle(tint).accessibilityHidden(true)
                Text(tag)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(tint)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(ChipShape(.caption2).fill(tint.opacity(0.15)))
            }
            Text(title).font(.subheadline.weight(.semibold))
            words()
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(12)
        .contentSurface(rectangle: true)
    }

    private func view(_ number: Int, _ words: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(qadaCount(number)).font(.caption.weight(.bold)).foregroundStyle(.primary)
            Text(words)
        }
    }
}

/// From the middle of the top to the middle of each half below.
private struct QadaForkLines: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for x in [rect.width * 0.25, rect.width * 0.75] {
            path.move(to: CGPoint(x: rect.midX, y: 0))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.midY))
            path.addLine(to: CGPoint(x: x, y: rect.midY))
            path.addLine(to: CGPoint(x: x, y: rect.maxY))
        }
        return path
    }
}

/// One row of WHAT THE SCHOLARS SAY: a chip, a title with its tag (Agreed, Differed over), the
/// summary, and, where the scholars differ, each view numbered in the order the page gives them.
/// One accessibility element, read top to bottom.
struct QadaRulingRow: View {
    struct Position: Identifiable {
        let verdict: String
        let detail: String
        var id: String { verdict }
    }

    let systemImage: String
    let title: String
    var tag: String? = nil
    var tagTint: Color = .secondary
    let summary: String
    var views: [Position] = []

    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @Environment(\.dynamicTypeSize) private var textSize

    @ViewBuilder private var tagLabel: some View {
        if let tag {
            Text(tag)
                .font(.caption2.weight(.semibold))
                .foregroundColor(tagTint)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(ChipShape(.caption2).fill(tagTint.opacity(0.15)))
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                AccentIconChip(systemImage: systemImage, tint: settings.accentColor.accent2, size: 26)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                if !textSize.isAccessibilitySize { tagLabel }
            }
            // Beside the title the largest letters would break both of them inside a word.
            if textSize.isAccessibilitySize { tagLabel }

            Text(summary)
                .font(.footnote)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            ForEach(Array(views.enumerated()), id: \.element.id) { index, position in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(qadaCount(index + 1))
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundColor(settings.accentColor.accent2)
                        .frame(width: 18, height: 18)
                        .background(Circle().fill(settings.accentColor.accent2.opacity(0.15)))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(position.verdict)
                            .font(.footnote.weight(.semibold))
                            .foregroundColor(.primary)
                        Text(position.detail)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - The door

/// The Qada Prayers door's label, in both places it stands: the Adhan tab's PRAYER TRACKER, under
/// View Full Prayer Tracker (title only, as that row is), and that page's QADA PRAYERS (with the
/// line under it). The count is on the right once one is set up.
struct QadaDoorLabel: View {
    var showsSubtitle: Bool
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var prayerTracker = PrayerTracker.shared

    var body: some View {
        let ledger = settings.qadaLedger

        HStack(spacing: 12) {
            AccentIconChip(systemImage: "arrow.counterclockwise", tint: settings.accentColor.accent2, size: 26)

            VStack(alignment: .leading, spacing: 2) {
                Text("Qada Prayers")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                if showsSubtitle {
                    Text(subtitle(ledger))
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 4)

            if ledger.isSetUp {
                Text(ledger.isFinished ? "✓" : qadaCount(ledger.totalRemaining))
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(ledger.isFinished ? PrayerMark.onTime.tint : settings.accentColor.accent2))
            }
        }
        .padding(.vertical, 2)
    }

    private func subtitle(_ ledger: QadaLedger) -> String {
        guard ledger.isSetUp else {
            return String(localized: "Keep count of prayers to make up from before you started tracking.")
        }
        if ledger.isFinished { return String(localized: "All made up. Alhamdulillah.") }
        let today = ledger.madeUp(on: Date(), calendar: QadaCalendar.gregorian)
        return String(localized: "\(qadaCount(ledger.totalRemaining)) left") + JoinSeparator.dot
            + String(localized: "\(qadaCount(today)) today")
    }
}

/// QADA PRAYERS on the full prayer tracker, under the missed prayers: the door with its line.
struct TrackerQadaSection: View {
    var body: some View {
        Section(header: Text("QADA PRAYERS")) {
            NavigationLink {
                LazyDestination { QadaView() }
            } label: {
                QadaDoorLabel(showsSubtitle: true)
            }
            .id("qada")
        }
        .themedListRowBackground()
    }
}
#endif
