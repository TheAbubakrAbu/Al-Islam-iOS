#if os(iOS)
import SwiftUI

// The Fasting Tracker's two sub-pages: its reminders, and which days are fasted and which are not.

extension Settings {
    /// "Off", or "2 on": the reminders' read-out on their doors.
    var fastingRemindersSummary: String {
        let on = [fastingRemindWeekly, fastingRemindWhiteDays, fastingRemindShawwal, fastingRemindMakeUp].filter { $0 }.count
        return on == 0 ? String(localized: "Off") : String(localized: "\(on) on")
    }
}

/// Fasting Reminders: the fast each one is for, then when it is sent. All off until asked for.
struct FastingRemindersView: View {
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var prayerTracker = PrayerTracker.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    private var isOff: Bool { Settings.shared.fastingReminderOptions.isOff }

    var body: some View {
        List {
            Section(
                header: Text("REMIND ME OF"),
                footer: Text("Ramadan, Ashura and the Day of Arafah are part of Islamic Calendar Notifications.")
            ) {
                SettingsToggle(String(localized: "Mondays and Thursdays"), isOn: $prayerTracker.fastingRemindWeekly)
                SettingsToggle(String(localized: "White Days"), caption: String(localized: "The 13th, 14th and 15th of each Hijri month"),
                               isOn: $prayerTracker.fastingRemindWhiteDays)
                SettingsToggle(String(localized: "Six Days of Shawwal"), caption: String(localized: "Once a week in Shawwal, until you have fasted six"),
                               isOn: $prayerTracker.fastingRemindShawwal)
                SettingsToggle(String(localized: "Days to Make Up"), caption: String(localized: "Twice in Sha'ban, while you still owe any"),
                               isOn: $prayerTracker.fastingRemindMakeUp)
            }
            .themedListRowBackground()

            Section(
                header: Text("WHEN"),
                footer: Text(adhanSettings.dateNotifications || isOff
                    ? "The evening before leaves time to plan suhoor and to intend the fast."
                    : "The evening before leaves time to plan suhoor and to intend the fast. Islamic Calendar Notifications are off, so Ashura and Arafah are not announced.")
            ) {
                Picker(String(localized: "Remind Me"), selection: $prayerTracker.fastingRemindBeforeFajr) {
                    Text("The Evening Before, at 6 PM").tag(false)
                    Text("30 Minutes Before Fajr").tag(true)
                }
                .pickerStyle(.inline)
                .labelsHidden()
                .disabled(isOff)
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Fasting Reminders")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: isOff) { off in
            // The first one switched on is when permission is worth asking for.
            if !off { Settings.shared.requestNotificationAuthorization() }
        }
    }
}

/// Which days to fast, each with the hadith it rests on. The pages read for every line are listed at the top of
/// FastingLog.swift, and each hadith number was opened in the app's own collections.
struct FastingRulingsView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    var body: some View {
        let calendar = settings.fastingCalendar, today = calendar.day(for: Date())
        List {
            Section(header: Text(String(localized: "THIS YEAR, \(CalendarView.yearText(today.hijriYear)) AH").localizedDigits)) {
                DataChartBlock(title: String(localized: "The days to fast, and the days not to")) {
                    FastingYearMap(calendar: calendar, today: today)
                }
            }
            .themedListRowBackground()

            Section(header: Text("DAYS TO FAST")) {
                QadaRulingRow(systemImage: "calendar", title: String(localized: "Mondays and Thursdays"),
                              summary: String(localized: "The Prophet ﷺ was keen to fast them (Jami at-Tirmidhi 745). Deeds are presented on these two days, and he loved his to be presented while he was fasting (Jami at-Tirmidhi 747).").localizedDigits)
                QadaRulingRow(systemImage: "moonphase.full.moon", title: String(localized: "Three days of each month"),
                              summary: String(localized: "Like fasting for a lifetime (Sahih Muslim 1162). Any three days will do, and the best are the white days, the 13th, 14th and 15th (Jami at-Tirmidhi 761).").localizedDigits)
                QadaRulingRow(systemImage: NewerSymbol.named("mountain.2.fill"), title: String(localized: "The Day of Arafah"),
                              summary: String(localized: "The 9th of Dhul-Hijjah, for whoever is not on Hajj. It expiates the sins of the year before it and the year after it (Sahih Muslim 1162). The scholars recommend the eight days before it too.").localizedDigits)
                QadaRulingRow(systemImage: "water.waves", title: String(localized: "The Day of Ashura"),
                              summary: String(localized: "The 10th of Muharram. It expiates the sins of the year before it (Sahih Muslim 1162). Fast the 9th with it, as the Prophet ﷺ intended to (Sahih Muslim 1134).").localizedDigits)
                QadaRulingRow(systemImage: "6.circle.fill", title: String(localized: "Six days of Shawwal"),
                              summary: String(localized: "After Ramadan, together or apart: as if one fasted for a lifetime (Sahih Muslim 1164). Make up the days you owe from Ramadan first, since the reward is for whoever has completed it.").localizedDigits)
                QadaRulingRow(systemImage: "sparkles", title: String(localized: "Muharram and Sha'ban"),
                              summary: String(localized: "The best month to fast after Ramadan is Muharram (Sahih Muslim 1163), and outside Ramadan the Prophet ﷺ fasted most in Sha'ban (Sahih al-Bukhari 1969).").localizedDigits)
            }
            .themedListRowBackground()

            Section(header: Text("MAKING UP RAMADAN")) {
                QadaRulingRow(systemImage: "calendar.badge.clock", title: String(localized: "Before the next Ramadan"),
                              summary: String(localized: "Aishah made hers up as late as Sha'ban (Sahih al-Bukhari 1950). Leaving them past the next Ramadan with no excuse is a sin, and they are still owed. The last days of Sha'ban are fine for a make-up fast.").localizedDigits)
                QadaRulingRow(systemImage: "arrow.counterclockwise", title: String(localized: "Before voluntary fasts"),
                              summary: String(localized: "It is best to make up what you owe first. Other voluntary fasts are valid while you still owe days, as long as there is time left to make them up."))
                QadaRulingRow(systemImage: "moon.zzz.fill", title: String(localized: "Menses and postpartum bleeding"),
                              summary: String(localized: "There is no fasting in these days. The fasts are made up later, and the prayers are not (Sahih Muslim 335).").localizedDigits)
            }
            .themedListRowBackground()

            Section(
                header: Text("DAYS NOT TO FAST"),
                footer: Text("The rulings here follow IslamQA. Ask a scholar you trust about your own case.")
            ) {
                QadaRulingRow(systemImage: "gift.fill", title: String(localized: "The two Eids"),
                              tag: String(localized: "Forbidden"), tagTint: PrayerMark.missed.tint,
                              summary: String(localized: "No fast is valid on them, a make-up fast included (Sahih al-Bukhari 1990).").localizedDigits)
                QadaRulingRow(systemImage: "fork.knife", title: String(localized: "The days of Tashreeq"),
                              tag: String(localized: "Forbidden"), tagTint: PrayerMark.missed.tint,
                              summary: String(localized: "The 11th, 12th and 13th of Dhul-Hijjah are days of eating and drinking (Sahih Muslim 1141). Only a pilgrim who could not find a sacrifice fasts them (Sahih al-Bukhari 1997).").localizedDigits)
                QadaRulingRow(systemImage: "moon.haze.fill", title: String(localized: "The second half of Sha'ban"),
                              summary: String(localized: "Do not begin voluntary fasts after the 15th, least of all in the last day or two before Ramadan. Someone who usually fasts that day, like a Monday, keeps to it (Sahih al-Bukhari 1914).").localizedDigits)
                QadaRulingRow(systemImage: "building.columns.fill", title: String(localized: "Friday on its own"),
                              summary: String(localized: "Fast the day before or after with it (Sahih al-Bukhari 1985), unless it is a day you usually fast, Arafah, Ashura, or a day you are making up.").localizedDigits)
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Which Days to Fast")
        .navigationBarTitleDisplayMode(.inline)
    }
}
#endif
