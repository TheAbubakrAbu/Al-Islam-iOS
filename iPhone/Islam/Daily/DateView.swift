import SwiftUI

struct DateView: View {
    private let settings = Settings.shared
    @Environment(\.appearance) private var appearance
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @State private var sourceDate = Date()
    /// Which way it converts, kept between visits.
    @AppStorage("dateConverterDirection") private var selectedTab: ConversionTab = .hijriToGregorian

    private let hijriCalendar: Calendar = {
        var cal = Calendar(identifier: .islamicUmmAlQura)
        cal.locale = Locale(identifier: "ar")
        return cal
    }()
    private let gregorianCalendar = Calendar(identifier: .gregorian)

    enum ConversionTab: String {
        case hijriToGregorian
        case gregorianToHijri
    }

    /// The English screen keeps its "5 Ramadan 1447" order; another interface language takes the
    /// template, which writes the parts (and the month's name) its own way. The calendar is set first.
    private static let hijriFormatterEn: DateFormatter = {
        let fmt = DateFormatter()
        var hijriCal = Calendar(identifier: .islamicUmmAlQura)
        hijriCal.locale = Locale(identifier: "ar")
        fmt.calendar = hijriCal
        if AppLanguage.code.hasPrefix("en") {
            fmt.locale = Locale(identifier: "en")
            fmt.dateFormat = "d MMMM yyyy"
        } else {
            fmt.setLocalizedDateFormatFromTemplate("dMMMMyyyy")
        }
        fmt.useMarkedHijriMonths()
        return fmt
    }()
    private static let gregFormatter: DateFormatter = {
        let fmt = DateFormatter()
        fmt.calendar = Calendar(identifier: .gregorian)
        if AppLanguage.code.hasPrefix("en") {
            fmt.dateFormat = "d MMMM yyyy"
        } else {
            fmt.setLocalizedDateFormatFromTemplate("dMMMMyyyy")
        }
        return fmt
    }()

    private var convertedDate: Date { sourceDate }

    var body: some View {
        VStack {
            #if os(iOS)
            ScrollViewReader { proxy in
                List {
                    Group {
                    ResourceHeroSection(ResourceHero(
                        eyebrow: String(localized: "THE ISLAMIC CALENDAR"),
                        systemImage: "calendar",
                        headline: String(localized: "Indeed, the number of months with Allah is twelve [lunar] months."),
                        source: String(localized: "Quran 9:36"),
                        message: String(localized: "Each month begins with the new crescent, so the Hijri year runs about eleven days shorter than the solar one and Ramadan moves through the seasons. Convert any date between the Hijri and Gregorian calendars."),
                        stats: [
                            ResourceHeroStat("12".localizedDigits, String(localized: "lunar months")),
                            ResourceHeroStat("354".localizedDigits, String(localized: "days, about")),
                            ResourceHeroStat("622".localizedDigits, String(localized: "CE, year 1 AH")),
                        ]
                    ) {
                        HijriMonthsGridArt(month: hijriCalendar.component(.month, from: convertedDate))
                    }.folding(.message).learnMore(proxy))
                    selectionSection
                    convertedDateSection
                    // After the answer, as on a calculator.
                    InPicturesSection {
                        NavigationLink(destination: LazyDestination { HijriPicturesView(date: convertedDate) }) {
                            PictureDoorLabel(title: String(localized: "The Calendar in Pictures"),
                                             caption: String(localized: "This month's moons, the year as a wheel, Ramadan through the seasons, and your age by the moon")) {
                                MoonRingPlate()
                            }
                        }
                    }
                    aboutHijriSection
                        #if DEBUG
                        .id("aboutHijri")
                        #endif
                    }
                    .themedListRowBackground()
                }
                #if DEBUG
                // The card sits past the graphical date picker, well below the fold, and a simulator
                // screenshot cannot scroll. `-hijriChainProbe` brings it into view.
                .onAppear {
                    guard Self.chainProbe else { return }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        withAnimation { proxy.scrollTo("aboutHijri", anchor: .center) }
                    }
                }
                #endif
            }
            #endif
        }
        // The tile's name, so the screen a tile opens is titled as the tile is (Design Grammar section 9).
        .islamPageBar(resource: "hijriCalendarConverter")
        .navigationTitle("Hijri Date Converter")
        .applyConditionalListStyle()
        #if os(iOS)
        .openScreen(.hijriConverter)
        #endif
        #if DEBUG && os(iOS)
        .modifier(HijriChainProbe(active: Self.chainProbe))
        #endif
    }

    #if DEBUG && os(iOS)
    /// "-hijriChainProbe": pretend this Converter was reached FROM the Hijri Calendar, so the
    /// "already here" rows can be screenshotted without a tap (the real route needs one).
    private static let chainProbe = ProcessInfo.processInfo.arguments.contains("-hijriChainProbe")
    #endif

    #if os(iOS)
    /// The orientation card this screen never had (Abu, 2026-09-19). Converting a date is a mechanical
    /// act; a reader who does not already know what the Hijri calendar IS met two date pickers and no
    /// explanation. The prose is the Hijri Calendar screen's own opening paragraph, kept word for word
    /// so the two screens cannot drift, and the doors go to the places that say more: the full events
    /// list and the article. The definition is the article kit's lead card and the method note a
    /// callout, the way the Pillars & Beliefs pages open (Abu, 2026-10-03).
    private var aboutHijriSection: some View {
        Section(header: ResourceSectionHeader(String(localized: "WHAT IS HIJRI?"), icon: "moon")) {
            ArticleLead(String(localized: "The Hijri calendar is the Islamic lunar calendar. It tracks months by moon cycles, so dates shift through the solar year and are primarily used for Islamic worship and sacred days."),
                        eyebrow: String(localized: "IN SHORT"))
                .heroInfo()
            #if os(iOS)
            ArticleFigureCard("yearRing").articleCardRow()
            #endif

            ArticleCallout(paragraphs: [String(localized: "Conversions use the Umm al-Qura calendar, which is worked out ahead of time. Where a month began by sighting the moon, its dates can be a day away from these.")],
                           title: String(localized: "Umm al-Qura"), systemImage: "moon.stars.fill")

            #if HAS_ADHAN
            // Forced to `.events`: this row promises the dates, so it must not land on the month grid
            // just because that is the half the reader last had open.
            //
            // All three are `OpenScreenLink`s: the Calendar offers the Converter and the Converter
            // offers the Calendar, which is a corridor you could walk forever. Arriving here FROM the
            // Calendar greys these out rather than hiding them, so the screen keeps its shape.
            OpenScreenLink(screen: .hijriCalendar) {
                CalendarView(mode: .events)
            } label: {
                hijriDoorLabel(String(localized: "See All Hijri Events"), systemImage: "star.circle")
            }
            #endif

            OpenScreenLink(screen: .hijriArticle) {
                HijriCalendarView()
            } label: {
                hijriDoorLabel(String(localized: "Learn About the Hijri Calendar"), systemImage: NewerSymbol.named("book.pages"))
            }

            #if HAS_ADHAN
            OpenScreenLink(screen: .hijriCalendar) {
                CalendarView(mode: .calendar)
            } label: {
                hijriDoorLabel(String(localized: "Open Hijri Calendar"), systemImage: "calendar")
            }
            #endif
        }
    }

    /// The shared look of this card's three doors, so a disabled one differs from a live one only in
    /// colour and the missing chevron.
    private func hijriDoorLabel(_ title: String, systemImage: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
            Text(title)
        }
        .font(.caption.weight(.semibold))
        .foregroundColor(settings.accentColor.color)
    }
    #endif

    private var selectionSection: some View {
        Section(header: ResourceSectionHeader(String(localized: "SELECT DATE"), icon: "calendar")) {
            datePickerSection
            conversionPicker
        }
    }

    /// The same Hijri date written in Arabic: Arabic-Indic day, the month's Arabic name from the shared table, and
    /// the year followed by هـ (for hijriyyah).
    private var hijriArabicText: String {
        let components = hijriCalendar.dateComponents([.day, .month, .year], from: convertedDate)
        guard let day = components.day, let month = components.month, let year = components.year,
              let name = hijriMonths.first(where: { $0.number == month })?.arabic
        else { return "" }
        return "\(arabicNumberString(from: day)) \(name) \(arabicNumberString(from: year)) هـ"
    }

    #if os(iOS)
    /// Both dates of the day as one text, from either date's menu: the Hijri date (with its Arabic
    /// line where the screen shows one) and the Gregorian.
    private func shareDatesButton(hijri: String, gregorian: String) -> some View {
        Button {
            AppLinkShare.share(PageShare(link: .resource("hijriCalendarConverter"), title: hijri, sheetTitle: String(localized: "Share Dates"),
                                         arabic: AppLanguage.isArabicScript ? "" : hijriArabicText, words: { gregorian }))
        } label: {
            Label("Share Dates", systemImage: "square.and.arrow.up")
        }
    }
    #endif

    private var convertedDateSection: some View {
        Section(header: ResourceSectionHeader(String(localized: "CONVERTED DATES"), icon: "arrow.left.arrow.right")) {
            let hijriDateText = formatted(convertedDate, using: hijriCalendar)
            let gregorianDateText = formatted(convertedDate, using: gregorianCalendar)

            #if os(iOS)
            TwoCalendars(date: $sourceDate)
            #endif

            VStack(alignment: .leading, spacing: 6) {
                Text("Hijri")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                Text(hijriDateText)
                    .bold()
                    .foregroundColor(settings.accentColor.color)

                // The Hijri month has an Arabic name, and this screen only ever showed the English
                // transliteration of it. Dates always render in the basic system face - the classical
                // Quranic faces are for scripture, and their ornamental digits make dates hard to read.
                // An Arabic interface already writes the line above this way, so it is not said twice.
                if !AppLanguage.isArabicScript {
                    Text(appearance.tashkeel(hijriArabicText))
                        .font(.body)
                        .arabicFontDesign(custom: false)
                        .foregroundColor(.secondary)
                }
            }
            #if os(iOS)
            .contextMenu {
                MenuRow(String(localized: "Date Actions")) {
                    MenuRowButton(String(localized: "Copy Hijri Date"), systemImage: "doc.on.doc", columns: 2) {
                        AppClipboard.copy(hijriDateText)
                    }

                    if !AppLanguage.isArabicScript {
                        MenuRowButton(String(localized: "Copy Arabic Date"), systemImage: "doc.on.doc", columns: 2) {
                            AppClipboard.copy(hijriArabicText.sentTashkeel)
                        }
                    }
                }

                shareDatesButton(hijri: hijriDateText, gregorian: gregorianDateText)
            }
            #endif

            VStack(alignment: .leading, spacing: 6) {
                Text("Gregorian")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                Text(gregorianDateText)
                    .bold()
                    .foregroundColor(settings.accentColor.color)
            }
            #if os(iOS)
            .contextMenu {
                MenuRow(String(localized: "Date Actions")) {
                    MenuRowButton(String(localized: "Copy Gregorian Date"), systemImage: "doc.on.doc", columns: 2) {
                        AppClipboard.copy(gregorianDateText)
                    }

                    shareDatesButton(hijri: hijriDateText, gregorian: gregorianDateText)
                }
            }
            #endif
        }
    }

    @ViewBuilder
    private var datePickerSection: some View {
        let calendar = selectedTab == .hijriToGregorian ? hijriCalendar : gregorianCalendar
        let title = selectedTab == .hijriToGregorian ? String(localized: "Select Hijri Date") : String(localized: "Select Gregorian Date")

        VStack(alignment: .leading) {
            #if os(iOS)
            DatePicker(title, selection: $sourceDate.animation(.easeInOut), displayedComponents: .date)
                .environment(\.calendar, calendar)
                .datePickerStyle(.graphical)
                .frame(maxHeight: 400)
            #endif
        }
    }

    @ViewBuilder
    private var conversionPicker: some View {
        Picker("Conversion Type", selection: $selectedTab) {
            Text("Hijri to Gregorian").tag(ConversionTab.hijriToGregorian)
            Text("Gregorian to Hijri").tag(ConversionTab.gregorianToHijri)
        }
        #if os(iOS)
        .pickerStyle(.segmented)
        #endif
        .onChange(of: selectedTab) { _ in settings.hapticFeedback() }
    }

    private func formatted(_ date: Date, using calendar: Calendar) -> String {
        if calendar.identifier == .islamicUmmAlQura {
            return Self.hijriFormatterEn.string(from: date)
        } else {
            return Self.gregFormatter.string(from: date)
        }
    }
}

#Preview {
    AlIslamPreviewContainer {
        DateView()
    }
}

#if DEBUG && os(iOS)
/// Declares the Hijri Calendar "open" above this screen, for the headless screenshot of the disabled
/// rows. DEBUG only, and inert unless `-hijriChainProbe` was passed.
private struct HijriChainProbe: ViewModifier {
    let active: Bool

    func body(content: Content) -> some View {
        if active {
            content.openScreen(.hijriCalendar).openScreen(.hijriArticle)
        } else {
            content
        }
    }
}
#endif
