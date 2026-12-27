import SwiftUI

// [Al-Adhan] Nagging mode: who is asked "Did you pray?", when, and the options behind it.
//
// It is part of Prayer Notifications, not a place of its own (Abu, 2026-12-22: "too confusing and too
// separate from normal prayer time notifications"). From 2026-09-20 until then it had a screen beside
// Prayer Notifications: a second list of prayers, six rows of "Did you pray ...?" with Isha twice, a
// switch that showed more switches, and turning it on quietly turned every prayer's own notification on.
// Now one prayer is one story, told in one place:
//
// - Prayer Notifications (`MoreNotificationView`): All Prayers, Remind Before, and Nagging Mode with its
//   start, set for the five at once; under them, a page per prayer with the same three for that prayer.
//   Setting a start for all resets the ones set apart, exactly as Remind Before does.
// - Nagging Options (`NaggingOptionsView`, below): the rarely touched rest, behind one door under the switch.
//
// The scheduler reads the same keys it always did (`Settings.naggingCascade(forCascadeBefore:)` and its
// neighbours in SettingsAdhan.swift); only where they are set has moved. Every summary line is built by the
// SAME static function the scheduler calls, so no page can describe a schedule the app will not build.
//
// Compiles for the watch too, hence no iOS-only picker styles.

/// One nagging row: the time whose arrival closes a prayer's window, and the prayer it therefore
/// asks about. This is the SAME mapping `Settings.prayerQuestion(for:)` computes at
/// delivery, kept here as a table so the label can never disagree with the question that
/// actually gets asked (Abu, 2026-09-19).
///
/// "Before Dhuhr" is deliberately absent: it used to ask "did you pray Fajr?" a second time,
/// hours after Fajr's window had already closed at sunrise. Sunrise is the real Fajr deadline,
/// so that row was nagging about something the person could no longer put right. Anyone who had
/// it on is migrated onto the Shurooq row (`Settings.migrateNaggingDhuhrIfNeeded`).
///
/// Islamic Midnight IS here even though it is an optional TIME rather than a prayer: the
/// preferred window for Isha ends at the middle of the night ("When you pray 'Isha, its time is
/// until half of the night has passed", Sahih Muslim 612), so it is a real deadline. Duhaa and
/// Last Third are not: they are nafl, nothing is owed, and the tracker records only the five.
struct NaggingDeadline: Identifiable {
    /// Also the key of this deadline's own lead time (`Settings.nagDeadlineID(forCascadeBefore:)`).
    let id: String
    /// The obligatory prayer the notification asks about.
    let asks: String
    let key: ReferenceWritableKeyPath<Settings, Bool>

    /// The time itself, by the name the prayer list gives it.
    var endName: String {
        switch id {
        case "shurooq": return "Shurooq"
        case "asr": return "Asr"
        case "maghrib": return "Maghrib"
        case "isha": return "Isha"
        case "midnight": return "Islamic Midnight"
        default: return "Fajr"
        }
    }

    static let all: [NaggingDeadline] = [
        .init(id: "shurooq", asks: "Fajr", key: \Settings.naggingSunrise),
        .init(id: "asr", asks: "Dhuhr", key: \Settings.naggingAsr),
        .init(id: "maghrib", asks: "Asr", key: \Settings.naggingMaghrib),
        .init(id: "isha", asks: "Maghrib", key: \Settings.naggingIsha),
        .init(id: "midnight", asks: "Isha", key: \Settings.naggingIslamicMidnight),
        .init(id: "fajr", asks: "Isha", key: \Settings.naggingFajr),
    ]
}

// MARK: - The choices, prayer by prayer

extension NaggingDeadline {
    /// The times that end `prayer`: one for four of the five, two for Isha.
    static func asking(_ prayer: String) -> [NaggingDeadline] { all.filter { $0.asks == prayer } }
}

/// Which end of Isha its reminders run up to. The app does not rule on it: see `NaggingDeadline`.
enum NagIshaEnd: String, CaseIterable, Identifiable {
    case midnight, fajr, both

    var id: String { rawValue }

    var title: String {
        switch self {
        case .midnight: return String(localized: "Islamic Midnight")
        case .fajr: return "Fajr".prayerDisplay
        case .both: return String(localized: "Both")
        }
    }
}

extension Settings {
    /// The five prayers nagging can ask about, in the day's order.
    static let naggablePrayers = ["Fajr", "Dhuhr", "Asr", "Maghrib", "Isha"]

    /// Whether `prayer` is being asked about: the mode is on, and so is one of the times that end it.
    func isNagged(_ prayer: String) -> Bool {
        naggingMode && NaggingDeadline.asking(prayer).contains { self[keyPath: $0.key] }
    }

    var naggedPrayers: [String] { Self.naggablePrayers.filter(isNagged) }

    /// Nagging Mode for the five prayers at once. Off keeps which prayers were chosen, so turning it back on
    /// brings the same ones back; with none chosen, on means all of them.
    func setNaggingMode(_ on: Bool) {
        if on {
            if NaggingDeadline.all.allSatisfy({ !self[keyPath: $0.key] }) {
                for deadline in NaggingDeadline.all { self[keyPath: deadline.key] = true }
            }
            naggingMode = true
            fitNaggingInterval()
        } else {
            naggingMode = false
            // The retired "before Dhuhr" cascade, in case an old install still has it set.
            naggingDhuhr = false
            resumeNagging()
        }
    }

    /// Nagging for one prayer. The first one turned on turns the mode on, for that prayer alone; the last one
    /// turned off turns the mode off.
    func setNagging(_ on: Bool, for prayer: String) {
        let own = NaggingDeadline.asking(prayer)
        guard !own.isEmpty, on != isNagged(prayer) else { return }
        if on, !naggingMode {
            for deadline in NaggingDeadline.all { self[keyPath: deadline.key] = false }
        }
        for deadline in own { self[keyPath: deadline.key] = on }
        if on {
            naggingMode = true
        } else if naggedPrayers.isEmpty {
            setNaggingMode(false)
        }
        fitNaggingInterval()
    }

    /// The start `prayer`'s reminders use, in minutes before its time ends.
    func naggingStart(forPrayer prayer: String) -> Int {
        let own = NaggingDeadline.asking(prayer)
        return naggingStart(forDeadline: (own.first { self[keyPath: $0.key] } ?? own.first)?.id)
    }

    /// The start every prayer shares, or nil while one has its own.
    var sharedNaggingStart: Int? {
        let starts = Set(NaggingDeadline.all.map { naggingStart(forDeadline: $0.id) })
        return starts.count == 1 ? starts.first : nil
    }

    /// One start for the five prayers. Starts set apart are let go, as Remind Before does for its own.
    func setNaggingStartForAll(_ minutes: Int) {
        naggingStartOffset = minutes
        naggingPerDeadlineStart = false
        fitNaggingInterval()
    }

    /// `prayer`'s own start. The others keep the start they had, and once all agree again they share it.
    func setNaggingStart(_ minutes: Int, forPrayer prayer: String) {
        if !naggingPerDeadlineStart {
            for deadline in NaggingDeadline.all { setNaggingStart(naggingStartOffset, forDeadline: deadline.id) }
            naggingPerDeadlineStart = true
        }
        for deadline in NaggingDeadline.asking(prayer) { setNaggingStart(minutes, forDeadline: deadline.id) }
        if let shared = sharedNaggingStart {
            setNaggingStartForAll(shared)
        } else {
            fitNaggingInterval()
        }
    }

    /// Which end of Isha is asked about. Setting it keeps Isha nagged.
    var nagIshaEnd: NagIshaEnd {
        get {
            if naggingIslamicMidnight, naggingFajr { return .both }
            return naggingFajr ? .fajr : .midnight
        }
        set {
            naggingIslamicMidnight = newValue != .fajr
            naggingFajr = newValue != .midnight
            fitNaggingInterval()
        }
    }

    /// The spacings the chosen starts allow (`naggingIntervalChoices(forStart:)`), for the longest one in use.
    var naggingIntervalChoices: [Int] {
        let used = NaggingDeadline.all.filter { self[keyPath: $0.key] }.map { naggingStart(forDeadline: $0.id) }
        return Self.naggingIntervalChoices(forStart: used.max() ?? naggingStartOffset)
    }

    /// Keeps the spacing inside what the chosen starts allow, whenever one changes, so its picker never
    /// shows a value the scheduler would quietly widen.
    private func fitNaggingInterval() {
        let choices = naggingIntervalChoices
        guard !choices.contains(naggingInterval) else { return }
        naggingInterval = choices.first { $0 >= naggingInterval } ?? choices.last ?? 15
    }

    /// "30, 15, 10 and 5 minutes before", from the scheduler's own arithmetic.
    func naggingScheduleLine(forStart start: Int) -> String {
        let minutes = Self.naggingCascade(start: start, interval: naggingInterval, lastCalls: naggingLastCalls)
            .sorted(by: >).map { $0.formatted() }
        guard let last = minutes.last else { return String(localized: "No reminders") }
        if minutes.count == 1 { return String(localized: "\(last) minutes before") }
        // The list, then the one "minutes before" phrase: English reads as it always did, Arabic joins
        // the numbers in its own list format.
        let list = minutes.sentenceList { String(localized: "\($0.dropLast().joined(separator: ", ")) and \($0.last!)") }
        return String(localized: "\(list) minutes before")
    }

    /// Reminders in a day on which nothing gets marked: the most the chosen schedule can ever send.
    var naggingRemindersPerDay: Int {
        guard naggingMode else { return 0 }
        let cascades = NaggingDeadline.all.filter { self[keyPath: $0.key] }.reduce(0) {
            $0 + Self.naggingCascade(start: naggingStart(forDeadline: $1.id), interval: naggingInterval, lastCalls: naggingLastCalls).count
        }
        // One check-in per prayer that is asked about.
        return cascades + (naggingFollowUpMinutes > 0 ? naggedPrayers.count : 0)
    }

    static func naggingStartTitle(_ minutes: Int) -> String {
        switch minutes {
        case 60: return String(localized: "1 hour")
        case 90: return String(localized: "1.5 hours")
        case 120: return String(localized: "2 hours")
        default: return String(localized: "\(minutes) min")
        }
    }
}

// MARK: - The rows Prayer Notifications shows

/// Nagging Mode's switch and, while it is on, when it starts and the door to its options: the rows under All
/// Prayers and Remind Before on Prayer Notifications.
struct NaggingModeRows: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared

    /// The switch's caption: what it does, or which prayers when it is not all of them.
    private var caption: String {
        let nagged = settings.naggedPrayers
        guard settings.naggingMode, nagged.count < Settings.naggablePrayers.count, !nagged.isEmpty else {
            return String(localized: "Asks \u{201C}Did you pray?\u{201D} before a prayer\u{2019}s time ends, until you answer")
        }
        let names = nagged.map(\.prayerDisplay)
        return String(localized: "On for \(names.sentenceList { list in list.formatted(.list(type: .and)) })")
    }

    var body: some View {
        SettingsToggle(String(localized: "Nagging Mode"), caption: caption, isOn: Binding(
            get: { settings.naggingMode },
            set: { on in withAnimation { settings.setNaggingMode(on) } }
        ))

        if settings.naggingMode {
            NaggingStartPicker(title: String(localized: "Start Nagging"), shared: settings.sharedNaggingStart) { minutes in
                settings.setNaggingStartForAll(minutes)
            }
            .settingsDependent()

            if let end = settings.naggingPauseEnd {
                NaggingPausedRow(end: end)
                    .settingsDependent()
            }

            NavigationLink(destination: LazyDestination { NaggingOptionsView() }) {
                SettingsRowLabel(title: String(localized: "Nagging Options"), systemImage: "slider.horizontal.3",
                                 subtitle: String(localized: "How often, the tone, a pause"), tint: SettingsTint.notifications)
            }
            .tint(settings.accentColor.color)
        }
    }
}

/// When the reminders start: "30 min before". `shared` nil means the prayers differ, which the menu says
/// until one start is chosen for them all.
struct NaggingStartPicker: View {
    let title: String
    let shared: Int?
    let choose: (Int) -> Void

    var body: some View {
        Picker(title, selection: Binding(get: { shared ?? 0 }, set: { minutes in
            guard minutes > 0 else { return }
            Settings.shared.hapticFeedback()
            withAnimation { choose(minutes) }
        })) {
            if shared == nil { Text("Differs by Prayer").tag(0) }
            ForEach(Settings.naggingStartOptions, id: \.self) { minutes in
                Text("\(Settings.naggingStartTitle(minutes)) before").tag(minutes)
            }
        }
    }
}

/// "Paused until ...", with the way back, wherever nagging is set: "why is it quiet?" is answered beside the switch.
struct NaggingPausedRow: View {
    let end: Date

    /// When a pause ends, day and time.
    static func words(for end: Date) -> String {
        ClockFormat.dayAndTime(end)
    }

    var body: some View {
        PausedRow(text: String(localized: "Paused until \(Self.words(for: end))")) { Settings.shared.resumeNagging() }
    }
}

/// What is paused and until when, with Resume beside it.
struct PausedRow: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    let text: String
    let resume: () -> Void
    private let settings = Settings.shared

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(text.localizedDigits)
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            Button("Resume") {
                settings.hapticFeedback()
                withAnimation { resume() }
            }
            .buttonStyle(.borderless)
            .tint(settings.accentColor.color)
        }
    }
}

/// One prayer's own nagging, on its page under its notification and its reminder: the switch, when it starts
/// and, for Isha, which end it runs up to.
struct PrayerNaggingRows: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    let prayer: String

    private var caption: String {
        let name = prayer.prayerDisplay
        guard prayer != "Isha", let end = NaggingDeadline.asking(prayer).first?.endName.prayerDisplay else {
            return String(localized: "Asks \u{201C}Did you pray \(name)?\u{201D} until you answer")
        }
        return String(localized: "Asks \u{201C}Did you pray \(name)?\u{201D} before \(end), until you answer")
    }

    /// What the card's footer adds for Isha, the one prayer with a choice of end.
    static func note(for prayer: String, _ settings: Settings) -> String? {
        guard prayer == "Isha", settings.isNagged(prayer) else { return nil }
        return String(localized: "Scholars differ on when Isha\u{2019}s time ends, the middle of the night or Fajr, so you choose.")
    }

    var body: some View {
        SettingsToggle(String(localized: "Nagging Mode"), caption: caption, isOn: Binding(
            get: { settings.isNagged(prayer) },
            set: { on in withAnimation { settings.setNagging(on, for: prayer) } }
        ))

        if settings.isNagged(prayer) {
            NaggingStartPicker(title: String(localized: "Start Nagging"), shared: settings.naggingStart(forPrayer: prayer)) { minutes in
                settings.setNaggingStart(minutes, forPrayer: prayer)
            }
            .settingsDependent()

            if prayer == "Isha" {
                Picker("Ask Before", selection: Binding(
                    get: { settings.nagIshaEnd },
                    set: { end in
                        settings.hapticFeedback()
                        withAnimation { settings.nagIshaEnd = end }
                    }
                )) {
                    ForEach(NagIshaEnd.allCases) { Text($0.title).tag($0) }
                }
                .settingsDependent()
            }

            if let end = settings.naggingPauseEnd {
                NaggingPausedRow(end: end)
                    .settingsDependent()
            }
        }
    }
}

// MARK: - Nagging Options

/// The part of nagging mode most people never need, one door under its switch: how often it asks, how it
/// sounds, a pause, and how it works. Everything it has is on the page: it is itself the "advanced" half, so it
/// has no Show Advanced Settings of its own.
struct NaggingOptionsView: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    #if os(watchOS)
    @State private var choosingPause = false
    #endif

    /// The read-out wherever nagging mode is linked from: "Off", "On", or "Paused".
    static func statusValue(_ settings: Settings) -> String {
        guard settings.naggingMode else { return String(localized: "Off") }
        return settings.naggingPauseEnd == nil ? String(localized: "On") : String(localized: "Paused")
    }

    // MARK: Body

    var body: some View {
        List {
            Group {
                if settings.naggingMode {
                    scheduleSection
                    soundSection
                    // A paired Watch schedules nothing and a pause is never synced: there it only said "Paused"
                    // while the phone went on reminding (2026-12-26).
                    if settings.shouldScheduleNotificationsLocally { pauseSection }
                } else {
                    // Reached from search with the mode off: the switch, and nothing it would govern.
                    Section(header: Text("NAGGING MODE").phoneHeader()) {
                        SettingsToggle(String(localized: "Nagging Mode"),
                                       caption: String(localized: "Asks \u{201C}Did you pray?\u{201D} before a prayer\u{2019}s time ends, until you answer"),
                                       isOn: Binding(get: { settings.naggingMode },
                                                     set: { on in withAnimation { settings.setNaggingMode(on) } }))
                    }
                }

                howItWorksSection
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Nagging Options")
        .onDisappear {
            settings.fetchPrayerTimes(notification: true)
        }
    }

    // MARK: Pause

    private static let pauseChoices: [(hours: Int, title: String)] = [
        (24, String(localized: "For a Day")), (72, String(localized: "For 3 Days")), (168, String(localized: "For a Week")),
    ]

    private var pauseSection: some View {
        Section(header: Text("PAUSE").phoneHeader(),
                footer: Text("Only the \u{201C}Did you pray?\u{201D} reminders are held. For menstruation or postpartum, pause tracking in the Prayer Tracker instead.")) {
            if let end = settings.naggingPauseEnd {
                NaggingPausedRow(end: end)
            } else {
                pauseControl
            }
        }
    }

    /// The watch has no `Menu`, so its row asks in a dialog.
    @ViewBuilder
    private var pauseControl: some View {
        #if os(iOS)
        VStack(alignment: .leading, spacing: 4) {
            Menu {
                ForEach(Self.pauseChoices, id: \.hours) { choice in
                    Button(choice.title.localizedDigits) {
                        settings.hapticFeedback()
                        withAnimation { settings.pauseNagging(forHours: choice.hours) }
                    }
                }
            } label: {
                HStack {
                    Text("Pause the Reminders")
                        .foregroundColor(.primary)

                    Spacer()

                    Image(systemName: "pause.circle")
                        .foregroundColor(settings.accentColor.color)
                }
                .contentShape(Rectangle())
            }

            SettingsCaption(String(localized: "For a sick day or a flight; adhans still come"))
                .padding(.vertical, 2)
        }
        #else
        Button {
            settings.hapticFeedback()
            choosingPause = true
        } label: {
            HStack {
                Text("Pause the Reminders")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "pause.circle")
                    .foregroundColor(settings.accentColor.color)
            }
        }
        .confirmationDialog("Pause the Reminders", isPresented: $choosingPause, titleVisibility: .visible) {
            ForEach(Self.pauseChoices, id: \.hours) { choice in
                Button(choice.title.localizedDigits) {
                    settings.hapticFeedback()
                    withAnimation { settings.pauseNagging(forHours: choice.hours) }
                }
            }
        }
        #endif
    }

    // MARK: How often

    private var scheduleSection: some View {
        Section(header: Text("HOW OFTEN").phoneHeader(), footer: Text(budgetLine.localizedDigits)) {
            #if os(iOS)
            if !settings.notificationPreviewHidden {
                NotificationMomentRow(moment: scheduleExample, showsTime: false)
                    .padding(.vertical, 2)
            }
            #endif

            Picker("Repeat Every", selection: $adhanSettings.naggingInterval) {
                ForEach(settings.naggingIntervalChoices, id: \.self) { minutes in
                    Text("\(minutes) min").tag(minutes)
                }
            }
            .onChange(of: settings.naggingInterval) { _ in settings.hapticFeedback() }

            VStack(alignment: .leading, spacing: 4) {
                Picker("Last Calls", selection: $adhanSettings.naggingLastCallsRaw) {
                    ForEach(NaggingLastCalls.allCases) { option in
                        Text(option.title.localizedDigits).tag(option.rawValue)
                    }
                }
                .onChange(of: settings.naggingLastCallsRaw) { _ in settings.hapticFeedback() }

                SettingsCaption(String(localized: "Extra reminders just before the time ends"))
                    .padding(.vertical, 2)
            }

            VStack(alignment: .leading, spacing: 4) {
                Picker("Check In After the Adhan", selection: $adhanSettings.naggingFollowUpMinutes) {
                    ForEach(Settings.naggingFollowUpOptions, id: \.self) { minutes in
                        Text(minutes == 0 ? String(localized: "Off") : String(localized: "\(minutes) min after")).tag(minutes)
                    }
                }
                .onChange(of: settings.naggingFollowUpMinutes) { _ in settings.hapticFeedback() }

                SettingsCaption(String(localized: "An early \u{201C}Have you prayed yet?\u{201D} after the adhan"))
                    .padding(.vertical, 2)
            }
        }
    }

    #if os(iOS)
    /// The reminders the pickers under it add up to, as a prayer's page draws them: the shared start's, or the
    /// first nagged prayer's while the starts differ.
    private var scheduleExample: PrayerNotificationDay.Moment {
        let prayer = settings.naggedPrayers.first ?? "Fajr"
        let shared = settings.sharedNaggingStart
        return .init(id: "nag", systemImage: "exclamationmark.bubble.fill",
                     title: shared == nil ? String(localized: "Did you pray \(prayer.prayerDisplay)?") : String(localized: "Did you pray?"),
                     detail: settings.naggingScheduleLine(forStart: shared ?? settings.naggingStart(forPrayer: prayer)),
                     time: Date(), sends: true)
    }
    #endif

    /// The honest cost of the schedule. iOS keeps 64 pending notifications per app, soonest first, so
    /// a heavy cascade does not break anything: it shortens how many DAYS ahead the adhans are queued,
    /// which only matters to someone who does not open the app.
    private var budgetLine: String {
        let count = settings.naggingRemindersPerDay
        let base = count == 1 ? String(localized: "Up to 1 reminder a day, none for a prayer once you mark it.") : String(localized: "Up to \(count) reminders a day, none for a prayer once you mark it.")
        guard count > 24 else { return base }
        return String(localized: "\(base) With this many, open the app every day or two so they keep coming.")
    }

    // MARK: Sound and wording

    private var soundSection: some View {
        Section(header: Text("SOUND AND WORDING")) {
            Picker("Nag Tone", selection: $adhanSettings.naggingSound) {
                Text("Same as Alert Tone").tag("")
                ForEach(Settings.supportedAlertTones) { option in
                    Text(option.title).tag(option.id)
                }
            }
            .onChange(of: settings.naggingSound) { _ in settings.hapticFeedback() }

            SettingsToggle(String(localized: "Louder Last Call"), caption: String(localized: "The final reminder plays the Alarm tone"), isOn: $adhanSettings.naggingLoudLastCall)

            SettingsToggle(String(localized: "Add a Verse to the Last Call"), caption: String(localized: "A verse about prayer, such as \(nagAyahCitation)"), isOn: $adhanSettings.naggingAyahInLastCall)
        }
    }

    /// The caption's example verse: the stored "Quran 4:103" is data, written here the way the interface
    /// writes a Quran citation, in its own digits.
    private var nagAyahCitation: String {
        let verse = Settings.nagAyat[0].reference.replacingOccurrences(of: "Quran ", with: "").localizedDigits
        return String(localized: "Quran \(verse)")
    }

    // MARK: How it works

    /// The parts of nagging mode that are not switches, behind one door so the page stays short.
    private var howItWorksSection: some View {
        Section(header: Text("ABOUT").phoneHeader()) {
            NavigationLink(destination: LazyDestination { NaggingHowItWorksView() }) {
                SettingsRowLabel(title: String(localized: "How Nagging Works"), systemImage: "questionmark.circle.fill",
                                 subtitle: String(localized: "Lock Screen answers, the tracker, a Focus"),
                                 tint: SettingsTint.notifications)
            }
            .tint(settings.accentColor.color)
        }
    }
}

/// The four things about nagging mode that are not switches, and that nobody finds on their own.
/// They sat under the controls until 2026-10-19, a screen-height of cards; a door keeps them one tap away
/// without the length.
struct NaggingHowItWorksView: View {
    var body: some View {
        List {
            Group {
                Section(header: Text("GOOD TO KNOW").phoneHeader()) {
                    knowRow("hand.tap.fill", String(localized: "Answer without opening the app"),
                            String(localized: "Touch and hold a reminder on the Lock Screen to say you prayed. Your answer marks the prayer tracker and cancels the rest of that prayer's reminders."))
                    // The Watch's Adhan tab has no tracker to mark.
                    #if os(iOS)
                    knowRow("checklist", String(localized: "Marking the tracker counts as your answer"),
                            String(localized: "Mark a prayer on the Adhan tab, on time, late, or missed, and its reminders stop for the day. Clear the mark and they come back."))
                    #endif
                    knowRow("questionmark.bubble.fill", String(localized: "Tapping any prayer notification asks too"),
                            String(localized: "Open the app from an adhan, a prenotification, or a nag, and it asks \u{201C}Did you pray it?\u{201D} about the prayer that notification was for, even days later, unless you have already answered."))
                    knowRow("moon.zzz.fill", String(localized: "They reach you in a Focus if you let them"),
                            String(localized: "Prayer notifications are marked Time Sensitive. Allow Time Sensitive notifications for \(AppIdentifiers.displayName) in your Focus and they come through Sleep and Do Not Disturb."))
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("How Nagging Works")
    }

    private func knowRow(_ systemImage: String, _ title: String, _ detail: String) -> some View {
        #if os(watchOS)
        // The sentence under the chip and its title, at the row's full width.
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: WatchScreen.chipGap) {
                AccentIconChip(systemImage: systemImage, tint: SettingsTint.notifications)
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            SettingsCaption(detail)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
        #else
        HStack(alignment: .top, spacing: 12) {
            AccentIconChip(systemImage: systemImage, tint: SettingsTint.notifications)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(detail)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 3)
        #endif
    }
}

#Preview {
    AlIslamPreviewContainer(embedInNavigation: true) {
        NaggingOptionsView()
    }
}
