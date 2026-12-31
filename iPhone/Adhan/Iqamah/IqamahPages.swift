#if os(iOS)
import SwiftUI

// Iqamah in Notifications: the mosque's times, the reminder before each, and what the Adhan tab counts.

extension Settings {
    /// "Off", "10 min before", or "On": the read-out on the page's door.
    var iqamahSummary: String {
        guard iqamahEnabled else { return String(localized: "Off") }
        guard iqamahNotification, iqamahNotificationLead > 0 else { return String(localized: "On") }
        return MoreNotificationView.leadText(iqamahNotificationLead).localizedDigits
    }

    /// "20 min after", "1:30 PM" or "None": one prayer's iqamah on its row.
    func iqamahRuleText(_ rule: IqamahTimes.Rule) -> String {
        switch rule {
        case let .after(minutes): return String(localized: "\(minutes) min after").localizedDigits
        case let .clock(minutes): return formatDate(IqamahSettingsView.date(atMinute: minutes))
        case .off: return String(localized: "None")
        }
    }
}

struct IqamahSettingsView: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    private static let leads = [0, 5, 10, 15, 20, 30]

    static func date(atMinute minute: Int) -> Date {
        Calendar.current.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: Date()) ?? Date()
    }

    static func leadTitle(_ lead: Int) -> String {
        (lead == 0 ? String(localized: "At the Iqamah") : String(localized: "\(lead) Minutes Before")).localizedDigits
    }

    /// Off, the count to the iqamah has nothing to count to: the picker offers the other two, and reads Off.
    private var counter: Binding<AdhanCounterStyle> {
        Binding(get: {
            let style = settings.adhanCounterStyle
            return style == .iqamah && !settings.iqamahEnabled ? .off : style
        }, set: { adhanSettings.adhanCounter = $0.rawValue })
    }

    private var counterStyles: [AdhanCounterStyle] {
        AdhanCounterStyle.allCases.filter { $0 != .iqamah || settings.iqamahEnabled }
    }

    var body: some View {
        let times = IqamahTimes(stored: settings.iqamahTimes)
        List {
            Group {
                Section(footer: Text(settings.iqamahEnabled && settings.travelingMode
                    ? "Traveling Mode is on, so there are no iqamah times until you are home."
                    : "The iqamah is when the prayer itself begins. Each mosque sets its own, so copy the times from yours.")) {
                    SettingsToggle(String(localized: "Iqamah Times"), isOn: $adhanSettings.iqamahEnabled)
                }

                if settings.iqamahEnabled {
                    Section(header: Text("MY MOSQUE"),
                            footer: Text("On Friday, Jumuah has no iqamah here: the prayer follows the khutbah.")) {
                        ForEach(IqamahTimes.prayers, id: \.self) { prayer in
                            NavigationLink(destination: LazyDestination { IqamahPrayerView(prayer: prayer) }) {
                                SettingsRowLabel(title: prayer.prayerDisplay, systemImage: MoreNotificationView.symbol(for: prayer),
                                                 tint: SettingsTint.notifications, value: settings.iqamahRuleText(times[prayer]))
                            }
                            .tint(settings.accentColor.color)
                        }
                    }

                    Section(header: Text("REMINDER"),
                            footer: Text("It never comes before the adhan. When the two calls are closer than that, it comes halfway between them.")) {
                        SettingsToggle(String(localized: "Iqamah Notification"), isOn: $adhanSettings.iqamahNotification)
                        if settings.iqamahNotification {
                            Picker(String(localized: "Remind Me"), selection: $adhanSettings.iqamahNotificationLead) {
                                ForEach(Self.leads, id: \.self) { Text(Self.leadTitle($0)).tag($0) }
                            }
                        }
                    }
                }

                Section(header: Text("ON THE ADHAN TAB"),
                        footer: Text(counter.wrappedValue == .adhan
                            ? "Counts up under the sky for the first hour after each adhan."
                            : "Counts under the sky once an adhan has been called.")) {
                    Picker(String(localized: "Counter After the Adhan"), selection: counter) {
                        ForEach(counterStyles) { Text($0.title).tag($0) }
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Iqamah")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: settings.iqamahEnabled) { on in
            if on { settings.requestNotificationAuthorization() }
        }
    }
}

/// One prayer's iqamah: how it is set, the time, and what that makes of today.
struct IqamahPrayerView: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var live = LiveState.shared

    let prayer: String

    private enum Kind: Hashable { case after, clock, off }

    private var rule: IqamahTimes.Rule { IqamahTimes(stored: settings.iqamahTimes)[prayer] }

    private func set(_ rule: IqamahTimes.Rule) {
        var times = IqamahTimes(stored: settings.iqamahTimes)
        times[prayer] = rule
        withSettingsPageAnimation { adhanSettings.iqamahTimes = times.stored }
    }

    private var kind: Binding<Kind> {
        Binding(get: {
            switch rule {
            case .after: return .after
            case .clock: return .clock
            case .off: return .off
            }
        }, set: { kind in
            settings.hapticFeedback()
            switch kind {
            case .after:
                if case .after = IqamahTimes.starting(prayer) { set(IqamahTimes.starting(prayer)) }
            case .clock:
                // Opens on the time it has been until now, to the next five minutes.
                let from = today.map { $0.iqamah ?? $0.adhan.addingTimeInterval(20 * 60) } ?? Date()
                let parts = Calendar.current.dateComponents([.hour, .minute], from: from)
                let minute = ((parts.hour ?? 12) * 60 + (parts.minute ?? 0) + 4) / 5 * 5
                set(.clock(minute % (24 * 60)))
            case .off:
                set(.off)
            }
        })
    }

    private var minutes: Binding<Int> {
        Binding(get: { if case let .after(minutes) = rule { return minutes } else { return 15 } },
                set: { set(.after($0)) })
    }

    private var clock: Binding<Date> {
        Binding(get: {
            if case let .clock(minute) = rule { return IqamahSettingsView.date(atMinute: minute) } else { return Date() }
        }, set: { date in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
            set(.clock((parts.hour ?? 0) * 60 + (parts.minute ?? 0)))
        })
    }

    /// Today's adhan of this prayer and the iqamah it makes; nil with no times yet, and for Dhuhr on a Friday.
    private var today: (adhan: Date, iqamah: Date?)? {
        guard let list = live.prayers?.fullPrayers ?? live.prayers?.prayers,
              let index = list.firstIndex(where: { $0.nameTransliteration == prayer }) else { return nil }
        let next = list.indices.contains(index + 1) ? list[index + 1].time : nil
        return (list[index].time, IqamahTimes(stored: settings.iqamahTimes).iqamah(of: prayer, adhan: list[index].time, next: next))
    }

    private var note: String? {
        if rule == .off { return String(localized: "No iqamah reminder or counter for this prayer.") }
        guard let today else { return nil }
        let adhan = settings.formatDate(today.adhan)
        // The line at the top of the page says it.
        if today.iqamah != nil { return nil }
        return String(localized: "Today the adhan is at \(adhan), so this time does not fit it. Nothing is sent until you change it.")
    }

    /// Where the reminder falls between the two calls today, as the notification has it.
    private func reminder(_ adhan: Date, _ iqamah: Date) -> Date? {
        guard settings.iqamahNotification else { return nil }
        return IqamahTimes.reminder(for: iqamah, adhan: adhan, lead: settings.iqamahNotificationLead)
    }

    var body: some View {
        List {
            Group {
                if let today, let iqamah = today.iqamah {
                    Section(header: Text("TODAY")) {
                        DataStretchBar(start: .init(title: String(localized: "Adhan"), systemImage: "speaker.wave.2.fill", date: today.adhan),
                                       end: .init(title: String(localized: "Iqamah"), systemImage: "person.3.fill", date: iqamah),
                                       marks: reminder(today.adhan, iqamah).map { [("bell.fill", $0)] } ?? [])
                            .padding(.vertical, 6)
                    }
                }

                Section {
                    Picker(String(localized: "Iqamah"), selection: kind) {
                        Text("Minutes After the Adhan").tag(Kind.after)
                        Text("The Same Time Every Day").tag(Kind.clock)
                        Text("None").tag(Kind.off)
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }

                Section {
                    switch rule {
                    case .after:
                        Stepper(value: minutes, in: IqamahTimes.minutesRange) {
                            SettingsStepperLabel(title: String(localized: "After the Adhan"),
                                                 value: String(localized: "\(minutes.wrappedValue) min").localizedDigits)
                        }
                    case .clock:
                        DatePicker(String(localized: "Iqamah"), selection: clock, displayedComponents: .hourAndMinute)
                    case .off:
                        EmptyView()
                    }
                } footer: {
                    if let note { Text(note) }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle(prayer.prayerDisplay)
        .navigationBarTitleDisplayMode(.inline)
    }
}
#endif
