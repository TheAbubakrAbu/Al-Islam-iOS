#if os(iOS)
import SwiftUI

// The screens round Your Stats: one day of it, what is recorded and how to stop it, and the card in
// the Settings tab that opens it.

// MARK: - A day

/// One day, hour by hour: where the time went, the prayers, and everything counted on it. The arrows step
/// through the days; the squares, the wheel, the beads and the best days all lead here.
struct YouDayView: View {
    @Environment(\.appearance) private var appearance

    let record: YouRecord
    @State private var day: String

    init(record: YouRecord, day: String) {
        self.record = record
        _day = State(initialValue: day)
    }

    private var date: Date { ActivityLog.date(fromKey: day) ?? Date() }

    private func step(_ by: Int) -> String? {
        guard let next = Calendar.current.date(byAdding: .day, value: by, to: date) else { return nil }
        let key = Settings.dayKey(next)
        return key <= record.today ? key : nil
    }

    var body: some View {
        let shown = record.days[day] ?? YouDay()
        List {
            Group {
                Section {
                    HStack(spacing: 8) {
                        arrow("chevron.backward", String(localized: "Previous Day"), to: step(-1))
                        // The weekday on a line of its own: every day is the same height, and the arrows
                        // stay under the thumb that is stepping.
                        VStack(spacing: 1) {
                            Text(date.formatted(.dateTime.weekday(.wide)))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Text(date.formatted(.dateTime.day().month(.wide).year()).localizedDigits)
                                .font(.headline)
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isHeader)
                        arrow("chevron.forward", String(localized: "Next Day"), to: step(1))
                    }
                    .padding(.vertical, 2)
                    .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }

                    SummaryTileGrid(columns: 2, spacing: 8, columnSpacing: 8) {
                        YouTile(value: YouText.time(shown.total), label: String(localized: "Time in the app"), color: appearance.accent)
                        YouTile(value: shown.opens.formatted(), label: String(localized: "Times opened"), color: appearance.accent)
                    }
                    .padding(.vertical, 4)
                    .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
                }

                hours(shown)
                #if HAS_ADHAN
                prayers(shown)
                #endif
                counts(shown)
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Your Day")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func arrow(_ symbol: String, _ label: String, to key: String?) -> some View {
        Button {
            guard let key else { return }
            Settings.shared.hapticFeedback()
            day = key
        } label: {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .disabled(key == nil)
        .accessibilityLabel(label)
    }

    private func hours(_ shown: YouDay) -> some View {
        let parts = UsageArea.allCases.map { YouPart(name: $0.title, color: $0.color) }
        let columns = (0..<24).map { hour in
            YouColumn(id: "\(hour)", title: YouText.hour(hour), axis: hour.isMultiple(of: 6) ? YouText.clock(hour) : "",
                      values: UsageArea.allCases.indices.map { shown.time.isEmpty ? 0 : shown.time[$0 * 24 + hour] })
        }
        return Section {
            if shown.total > 0 {
                DataChartBlock(title: String(localized: "Where the hours went")) {
                    VStack(alignment: .leading, spacing: 8) {
                        PartsLegend(parts: parts)
                        // An hour holds an hour: the same scale on every day, so two days compare.
                        StackedColumns(columns: columns, parts: parts, scale: .time(max(columns.map(\.total).max() ?? 0, 900)), text: YouText.time, height: 150)
                    }
                }
            } else {
                EmptyStateView(day < (record.recordedSince ?? record.today)
                    ? String(localized: "The clock was not counting yet on this day.")
                    : String(localized: "The app was not opened on this day."), symbol: "clock", size: .row)
            }
        } header: {
            Text("HOUR BY HOUR")
        }
    }

    #if HAS_ADHAN
    private func prayers(_ shown: YouDay) -> some View {
        Section {
            if shown.exempt, shown.marks.isEmpty {
                Label("Prayers paused", systemImage: "pause.circle.fill").font(.subheadline).foregroundStyle(.secondary)
            } else {
                HStack(spacing: 6) {
                    ForEach(Settings.canonicalObligatoryPrayers, id: \.self) { prayer in
                        let mark = shown.marks[prayer]
                        VStack(spacing: 5) {
                            Image(systemName: mark.map(Self.symbol) ?? "circle.dashed")
                                .font(.title3)
                                .foregroundStyle(mark?.tint ?? Color.secondary)
                            Text(trackerPrayerLabel(prayer))
                                .font(.caption2.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Text(mark?.shortTitle ?? String(localized: "Not marked"))
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .minimumScaleFactor(0.8)
                        }
                        .padding(.horizontal, 3)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill((mark?.tint ?? Color.secondary).opacity(0.1)))
                        .accessibilityElement(children: .combine)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 4)
            }
        } header: {
            Text("PRAYERS")
        }
    }

    private static func symbol(_ mark: PrayerMark) -> String {
        switch mark {
        case .onTime: return "checkmark.circle.fill"
        case .late: return "clock.fill"
        case .missed: return "xmark.circle.fill"
        }
    }
    #endif

    private struct Count: Identifiable {
        let id: String
        let title: String
        let symbol: String
        let value: String
        let color: Color
    }

    private func listed(_ shown: YouDay) -> [Count] {
        var list: [Count] = []
        func add(_ id: String, _ title: String, _ symbol: String, _ color: Color, _ amount: Int, _ value: (Int) -> String) {
            if amount > 0 { list.append(Count(id: id, title: title, symbol: symbol, value: value(amount), color: color)) }
        }
        let number: (Int) -> String = { $0.formatted() }
        #if HAS_QURAN
        let quran = UsageArea.quran.color
        // How long and how much, on one line: "17m · 39 ayahs".
        func timed(_ kind: ActivityKind, _ title: String, _ seconds: Int) {
            let parts = [seconds > 0 ? YouText.time(seconds) : nil, (shown.activity[kind]).flatMap { $0 > 0 ? kind.amount($0) : nil }].compactMap { $0 }
            if !parts.isEmpty { list.append(Count(id: kind.rawValue, title: title, symbol: kind.systemImage, value: parts.joined(separator: " · "), color: quran)) }
        }
        timed(.read, YouText.readingName, shown.readingTotal)
        timed(.listen, String(localized: "Listening"), shown.listeningTotal)
        #endif
        #if HAS_HADITH
        add("hadith", String(localized: "Hadith"), ActivityKind.hadith.systemImage, UsageArea.hadith.color, shown.activity[.hadith] ?? 0, ActivityKind.hadith.amount)
        #endif
        add("dhikr", String(localized: "Dhikr"), ActivityKind.dhikr.systemImage, UsageArea.islam.color, shown.activity[.dhikr] ?? 0, ActivityKind.dhikr.amount)
        #if HAS_QURAN
        add("ayahs", String(localized: "Ayahs opened"), "quote.opening", quran, shown.ayahs.values.reduce(0, +), number)
        add("tafsir", String(localized: "Tafsir opened"), "text.magnifyingglass", quran, shown.tafsir, number)
        #endif
        add("articles", String(localized: "Articles"), "doc.text.fill", UsageArea.islam.color, shown.articles.values.reduce(0, +), number)
        add("resources", String(localized: "Resources"), "square.grid.2x2.fill", UsageArea.islam.color, shown.resources.values.reduce(0, +), number)
        add("searches", String(localized: "Searches"), "magnifyingglass", appearance.accent, shown.searches, number)
        add("asked", String(localized: "Questions to Ask AI"), "sparkles", appearance.accent, shown.asked, number)
        add("shared", YouText.sharedName, "square.and.arrow.up", appearance.accent, shown.shared, number)
        #if HAS_ADHAN
        add("qibla", String(localized: "Qiblah checked"), "location.north.fill", UsageArea.adhan.color, shown.qibla, number)
        #endif
        add("longest", String(localized: "Longest sitting"), "hourglass", appearance.accent, shown.longest, YouText.time)
        return list
    }

    @ViewBuilder
    private func counts(_ shown: YouDay) -> some View {
        let counts = listed(shown)
        Section {
            if counts.isEmpty {
                EmptyStateView(String(localized: "Nothing was counted on this day."), symbol: "tray", size: .row)
            }
            ForEach(counts) { count in
                SettingsRowLabel(title: count.title, systemImage: count.symbol, tint: count.color, value: count.value)
                    .accessibilityElement(children: .combine)
            }
        } header: {
            Text("WHAT YOU DID")
        }

        #if HAS_QURAN
        let surahs = shown.reading.filter { $0.value >= 60 }.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.prefix(6)
        if !surahs.isEmpty {
            Section {
                DataChartBlock(title: String(localized: "Where you read")) {
                    DataRowChart(bars: surahs.map { surah, seconds in
                        DataBar(id: "\(surah)", label: record.atlas.span(surah)?.name ?? surah.formatted(), value: Double(seconds), spoken: YouText.time(seconds))
                    }, figure: { YouText.time(Int($0.value)) }, tint: UsageArea.quran.color) { bar in
                        if let surah = Int(bar.id) { AppNavigation.shared.open(.surah(surah)) }
                    }
                }
            } header: {
                Text("SURAHS")
            }
        }
        #endif
    }
}

// MARK: - What is recorded

/// The switch, what it counts, what it never keeps, where it lives, and a way to erase it: said in full in
/// one place, because the page is about the person.
struct UsageRecordingView: View {
    @Environment(\.appearance) private var appearance
    @State private var isOn = UsageLog.isRecording
    @State private var asksToErase = false
    @State private var isErased = false

    var body: some View {
        List {
            Group {
                Section {
                    SettingsToggle(String(localized: "Record My Stats"), caption: String(localized: "Your time in the app and what you open"), isOn: Binding(
                        get: { isOn },
                        set: { next in
                            isOn = next
                            UsageLog.shared.setRecording(next)
                        }
                    ))
                } footer: {
                    Text("Turned off, nothing new is counted. What is already here stays until you erase it.")
                }

                Section {
                    line("clock.fill", String(localized: "Time on each tab, by the hour"))
                    #if HAS_QURAN
                    line("book.fill", String(localized: "The surahs you read, and for how long"))
                    line("books.vertical.fill", String(localized: "Whether you read pages or a list, and in which riwayah"))
                    line("quote.opening", String(localized: "The ayahs you open"))
                    line("headphones", String(localized: "The surahs and reciters you listen to, and for how long"))
                    #endif
                    #if HAS_HADITH
                    line("text.book.closed.fill", String(localized: "How many hadiths you open, by book"))
                    #endif
                    line("circle.hexagongrid.fill", String(localized: "The dhikr you count, by phrase"))
                    line("square.grid.2x2.fill", String(localized: "The articles and resources you open"))
                    #if HAS_ADHAN
                    line("bell.fill", String(localized: "How long after the adhan you mark a prayer"))
                    #endif
                    line("arrow.left.arrow.right", String(localized: "How you go between tabs, how long you stay, and what brought you in"))
                    line("number", String(localized: "How often you search, share and ask a question"))
                } header: {
                    Text("WHAT IS COUNTED")
                }

                Section {
                    line("magnifyingglass", String(localized: "The words you search for"), kept: false)
                    line("sparkles", String(localized: "The questions you ask"), kept: false)
                    line("location.fill", String(localized: "Where you are"), kept: false)
                } header: {
                    Text("WHAT IS NEVER KEPT HERE")
                }

                Section {
                    SettingsRowLabel(title: String(localized: "Only on This Device"), systemImage: "iphone",
                                     subtitle: String(localized: "And in your own backups. It is never sent to us or to anyone else."), subtitleLineLimit: 3)
                } header: {
                    Text("WHERE IT IS KEPT")
                }

                Section {
                    Button(role: .destructive) {
                        Settings.shared.hapticFeedback()
                        asksToErase = true
                    } label: {
                        Label(isErased ? "Erased" : "Erase Recorded Stats", systemImage: isErased ? "checkmark" : "trash")
                            .foregroundStyle(isErased ? Color.secondary : Color.red)
                    }
                    .disabled(isErased)
                    .holdToConfirm(String(localized: "Erase your recorded stats?"), isPresented: $asksToErase,
                                   action: String(localized: "Erase Recorded Stats"),
                                   message: String(localized: "Your time, reading, listening and opens are erased. This cannot be undone.")) {
                        UsageLog.shared.erase()
                        isErased = true
                    }
                } footer: {
                    Text("Your prayers, streak, ayahs read and badges are kept elsewhere, and stay.")
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("What Is Recorded")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func line(_ symbol: String, _ text: String, kept: Bool = true) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: symbol)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(kept ? appearance.accent : Color.secondary)
                .frame(width: 22)
                .accessibilityHidden(true)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Color.primary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Image(systemName: kept ? "checkmark" : "xmark")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

extension SettingsSearchEntry {
    static let youInNumbersEntries: [SettingsSearchEntry] = [
        .init(title: "Your Stats", path: "Settings", keywords: "stats statistics analytics charts graphs diagrams usage screen time record history activity habits year week streak most read listened hours insights wrapped recap milestones compare last month islamic hijri year moon sky tabs riwayah companions on time fajr friday", destination: .youInNumbers),
        .init(title: "What Is Recorded", path: "Settings → Your Stats", keywords: "privacy record my stats tracking usage data turn off stop erase delete clear recorded time", destination: .usageRecording),
    ]
}

// MARK: - The card in Settings

/// This week, drawn small: the Settings tab's way in. Seven columns by tab, today the last of them.
struct YouInNumbersCard: View {
    /// As one ordinary settings row (the iPad's sidebar).
    var isRow = false
    var open: () -> Void = {}

    @State private var week: [[Int]] = Array(repeating: Array(repeating: 0, count: UsageArea.allCases.count), count: 7)
    @Environment(\.scenePhase) private var scenePhase

    private var total: Int { week.reduce(0) { $0 + $1.reduce(0, +) } }

    private var caption: String {
        total > 0 ? String(localized: "\(YouText.time(total)) this week") : String(localized: "Your days in the app, drawn")
    }

    var body: some View {
        Group {
            if isRow {
                SettingsRowLabel(title: String(localized: "Your Stats"), systemImage: "chart.bar.xaxis", subtitle: caption)
            } else {
                Button {
                    Settings.shared.hapticFeedback()
                    open()
                } label: {
                    HStack(spacing: 12) {
                        AccentIconChip(systemImage: "chart.bar.xaxis", size: 32)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Your Stats")
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(.primary)
                            Text(caption)
                                .font(.caption)
                                .foregroundColor(.secondaryOnGlass)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 8)
                        YouWeekSpark(week: week).equatable().frame(width: 92, height: 36)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 12)
                    .contentShape(Rectangle())
                    .contentSurface(clear: true, rectangle: true)
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Your Stats")
                .accessibilityValue(caption)
                .accessibilityAddTraits(.isButton)
            }
        }
        .onAppear {
            refresh()
            // Your Stats' record, gathered while this card is on screen, so the page opens whole.
            YouRecord.prewarm()
        }
        .onChange(of: scenePhase) { phase in if phase == .active { refresh() } }
    }

    private func refresh() {
        Task { @MainActor in
            let book = await UsageLog.shared.snapshot()
            let keys = YouRecord.keys(from: "", to: Settings.dayKey(), atMost: 7)
            let next = keys.map { key -> [Int] in
                let day = YouDay(book.days[key] ?? [:])
                return UsageArea.allCases.map(day.seconds)
            }
            if next != week { week = next }
        }
    }
}

/// The card's seven columns, with a stub for a day without any.
private struct YouWeekSpark: View, Equatable {
    let week: [[Int]]

    var body: some View {
        Canvas { context, size in
            let days = AppLanguage.isRightToLeft ? Array(week.reversed()) : week
            let most = CGFloat(max(days.map { $0.reduce(0, +) }.max() ?? 0, 600))
            let step = size.width / CGFloat(max(days.count, 1)), width = step * 0.66
            for (index, day) in days.enumerated() {
                let x = (CGFloat(index) + 0.5) * step - width / 2
                let total = CGFloat(day.reduce(0, +))
                let full = max(total / most * size.height, 3)
                let shape = CGRect(x: x, y: size.height - full, width: width, height: full)
                var clipped = context
                clipped.clip(to: Path(roundedRect: shape, cornerRadius: min(width / 3, full / 2)))
                guard total > 0 else {
                    clipped.fill(Path(shape), with: .color(.primary.opacity(0.15)))
                    continue
                }
                var y = size.height
                for (part, seconds) in day.enumerated() where seconds > 0 {
                    let tall = full * CGFloat(seconds) / total
                    clipped.fill(Path(CGRect(x: x, y: y - tall, width: width, height: tall)), with: .color(UsageArea.allCases[part].color))
                    y -= tall
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}
#endif
