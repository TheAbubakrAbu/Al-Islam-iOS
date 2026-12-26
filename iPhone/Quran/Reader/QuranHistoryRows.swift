import SwiftUI

/// The weekday for entries inside the last week, e.g. "Mon".
private let historyWeekdayFormatter: DateFormatter = {
    let f = DateFormatter()
    f.setLocalizedDateFormatFromTemplate("EEE")
    return f
}()

/// Month + day for anything older than a week, e.g. "Jul 12".
private let historyDayFormatter: DateFormatter = {
    let f = DateFormatter()
    f.setLocalizedDateFormatFromTemplate("MMMd")
    return f
}()

/// The "when" for a history entry as an actual time rather than a relative age: "Today 5:30 PM",
/// "Yesterday 5:30 PM", "Mon 5:30 PM", "Jul 12 5:30 PM". Shown next to each history item so the
/// expanded list reads as a timeline.
func formatHistoryTimestamp(_ date: Date) -> String {
    let calendar = Calendar.current
    let time = ClockFormat.string(date)

    if calendar.isDateInToday(date) { return String(localized: "Today \(time)") }
    if calendar.isDateInYesterday(date) { return String(localized: "Yesterday \(time)") }

    let daysAgo = calendar.dateComponents(
        [.day],
        from: calendar.startOfDay(for: date),
        to: calendar.startOfDay(for: Date())
    ).day ?? 0

    if daysAgo > 0 && daysAgo < 7 {
        return "\(historyWeekdayFormatter.string(from: date)) \(time)"
    }
    return "\(historyDayFormatter.string(from: date)) \(time)"
}

/// The clock time alone ("5:30 PM"), for a row under a day's header (`historyDayGroups`).
func formatHistoryTime(_ date: Date) -> String {
    ClockFormat.string(date)
}

/// A History screen's day header for what was read that day: "Today", "Yesterday", else the date
/// ("Dec 11, 2026"), in capitals as section headers are.
private let historyDayHeaderFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateStyle = .medium
    f.timeStyle = .none
    f.doesRelativeDateFormatting = true
    return f
}()

/// What was read, grouped by the day it was read, newest day first, each day's entries in the order
/// given: the Quran and Hadith History screens' "READ · TODAY" sections (2026-12-13, one grammar
/// for both; the Quran listed one run with times, the Hadith day groups without).
func historyDayGroups<Entry>(_ entries: [Entry], date: (Entry) -> Date) -> [(title: String, entries: [Entry])] {
    let calendar = Calendar.current
    var groups: [Date: [Entry]] = [:]
    var order: [Date] = []
    for entry in entries {
        let day = calendar.startOfDay(for: date(entry))
        if groups[day] == nil { order.append(day) }
        groups[day, default: []].append(entry)
    }
    return order.map { day in
        (title: String(localized: "READ · \(historyDayHeaderFormatter.string(from: day).localizedUppercase)"),
         entries: groups[day] ?? [])
    }
}

/// The tightest "when" that still means something, for the summary tiles' crowded title rows:
/// the bare time today ("5:30 PM"), "\(n)d" inside a week ("1d", "6d"), then "Jul 12". Even
/// "Yesterday" was too wide next to "Last Read Hadith" on a half-width tile.
func formatCompactHistoryTimestamp(_ date: Date) -> String {
    let calendar = Calendar.current
    if calendar.isDateInToday(date) { return ClockFormat.string(date) }

    let daysAgo = calendar.dateComponents(
        [.day],
        from: calendar.startOfDay(for: date),
        to: calendar.startOfDay(for: Date())
    ).day ?? 0

    if daysAgo > 0 && daysAgo < 7 { return String(localized: "\(daysAgo)d") }
    return historyDayFormatter.string(from: date)
}

/// A small trailing timestamp caption for a history row.
func historyTimestampLabel(_ date: Date) -> some View {
    Text(formatHistoryTimestamp(date))
        .font(.caption2)
        .monospacedDigit()
        .foregroundStyle(.secondary)
        .lineLimit(1)
        // The label is now a date + time, so keep it whole and let the ayah beside it truncate instead.
        .fixedSize(horizontal: true, vertical: false)
}

/// Formats a duration as H:MM:SS once it reaches an hour, otherwise MM:SS.
@inline(__always)
func formatMMSS(_ seconds: Double) -> String {
    let total = max(0, Int(seconds.rounded()))
    let h = total / 3600
    let m = (total % 3600) / 60
    let s = total % 60
    if h > 0 {
        return String(format: "%d:%02d:%02d", h, m, s)
    }
    return String(format: "%02d:%02d", m, s)
}

#if os(iOS)
struct LastListenedSurahRow: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var quranData = QuranData.shared
    /// Actions only: not observed. Play state and the history lists publish on their own objects
    /// (see `NowPlayingState`), so an ayah advance no longer re-evaluates the summary tiles.
    private let quranPlayer = QuranPlayer.shared
    @ObservedObject private var playbackPhase = QuranPlayer.shared.phase
    @ObservedObject private var playbackHistory = QuranPlayer.shared.history

    let lastListenedSurah: LastListenedSurah
    let favoriteSurahs: Set<Int>
    
    @Binding var searchText: String
    @Binding var scrollToSurahID: Int
    var qiraahRefreshKey: String = ""
    @Binding var showListeningHistory: Bool
    var onSelectSurah: ((Int) -> Void)? = nil


    var body: some View {
        guard let surah = quranData.surah(lastListenedSurah.surahNumber)
        else { return AnyView(EmptyView()) }

        return AnyView(
            Section(header:
                HStack {
                    SectionIconHeader(String(localized: "LAST LISTENED SURAH"), icon: "headphones", accentTitle: true)

                    Spacer()

                    if !playbackHistory.listeningHistory.isEmpty {
                        Image(systemName: showListeningHistory ? "minus.circle" : "plus.circle")
                            .foregroundColor(settings.accentColor.color)
                            .padding(4)
                            .contentSurface()
                            .onTapGesture {
                                settings.hapticFeedback()
                                
                                withAnimation {
                                    showListeningHistory.toggle()
                                }
                            }
                    }
                }
            ) {
                VStack {
                    Group {
                        if let onSelectSurah {
                            Button {
                                settings.hapticFeedback()
                                onSelectSurah(surah.id)
                            } label: {
                                lastListenedTitleRow(surah: surah)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .contentShape(Rectangle())
                        } else {
                            NavigationLink(destination: LazyDestination {
                                SurahView(surah: surah)
                                    .transition(.opacity)
                                    .animation(.easeInOut, value: lastListenedSurah.surahName)
                            }) {
                                lastListenedTitleRow(surah: surah)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                            }
                            .contentShape(Rectangle())
                        }
                    }
                    .padding(.bottom, 1)

                    // The reciter and the time on one line while both fit, the time under the reciter
                    // when they don't; neither shrinks (2026-12-10).
                    BesideOrBelow {
                        Text(lastListenedSurah.reciter.displayNameWithEnglishQiraah)
                            .font(.caption)
                            .foregroundColor(.primary)
                            .lineLimit(2)
                    } value: {
                        Text("\(formatMMSS(lastListenedSurah.currentDuration).localizedDigits) / \(formatMMSS(lastListenedSurah.fullDuration).localizedDigits)")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }

                    TinyProgressBar(
                        fraction: lastListenedSurah.fullDuration > 0 ? lastListenedSurah.currentDuration / lastListenedSurah.fullDuration : 0,
                        color: settings.accentColor.color
                    )
                    .padding(.top, 3)
                    .opacity(playbackPhase.isPlaying || playbackPhase.isPaused ? 0.35 : 1)
                    .animation(.easeInOut, value: playbackPhase.isPlaying || playbackPhase.isPaused)
                }
                .padding(.vertical, 8)
                .contentShape(Rectangle())

                if showListeningHistory && !playbackHistory.listeningHistory.isEmpty {
                    // Each entry's surah is looked up before the ForEach and the two-armed row sits in
                    // one view, so a row is one view by its type (see `OneRow`).
                    ForEach(playbackHistory.listeningHistory.paired { quranData.surah($0.surahNumber) }, id: \.item.id) { entry in
                        let item = entry.item
                        let historySurah = entry.found
                        OneRow {
                            if let onSelectSurah {
                                Button {
                                    settings.hapticFeedback()
                                    onSelectSurah(historySurah.id)
                                } label: {
                                    listeningHistoryLabel(item)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .contentShape(Rectangle())
                            } else {
                                NavigationLink(destination: LazyDestination { SurahView(surah: historySurah) }) {
                                    listeningHistoryLabel(item)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .contentShape(Rectangle())
                                }
                                .contentShape(Rectangle())
                            }
                        }
                    }
                }
            }
            .rightSwipeActions(
                surahID: surah.id,
                surahName: surah.nameTransliteration,
                certainReciter: true,
                searchText: $searchText,
                scrollToSurahID: $scrollToSurahID
            )
            .leftSwipeActions(surah: surah.id, favoriteSurahs: favoriteSurahs)
            #if os(iOS)
            .contextMenu {
                Text("Surah Actions")
                    .foregroundStyle(.secondary)

                Button(role: .destructive) {
                    settings.hapticFeedback()
                    withAnimation {
                        settings.lastListenedSurah = nil
                    }
                } label: {
                    Label("Remove", systemImage: "minus.circle")
                }

                MenuRow {
                    MenuRowButton(String(localized: "Play Last Listened"), systemImage: "play.fill", columns: 2) {
                        quranPlayer.playSurah(
                            surahNumber: lastListenedSurah.surahNumber,
                            surahName: lastListenedSurah.surahName,
                            certainReciter: true
                        )
                    }
                    MenuRowButton(String(localized: "Play from Beginning"), systemImage: "memories", columns: 2) {
                        quranPlayer.playSurah(
                            surahNumber: lastListenedSurah.surahNumber,
                            surahName: surah.nameTransliteration
                        )
                    }
                }

                SurahContextMenu(
                    surahID: surah.id,
                    surahName: surah.nameTransliteration,
                    favoriteSurahs: favoriteSurahs,
                    searchText: $searchText,
                    scrollToSurahID: $scrollToSurahID,
                    lastListened: true
                )
            }
            #endif
            .animation(.easeInOut, value: playbackPhase.isPlaying || playbackPhase.isPaused)
        )
    }

    private func lastListenedTitleRow(surah: Surah) -> some View {
        HStack {
            // Wraps to a second line rather than shrinking to half size (2026-12-10).
            Text("Surah \(lastListenedSurah.surahNumber): \(lastListenedSurah.displaySurahName)")
                .font(.title2.bold())
                .foregroundColor(settings.accentColor.color)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            Spacer()

            ShortcutMenu(hold: MenuShortcut(String(localized: "Play Last Listened")) {
                settings.hapticFeedback()
                quranPlayer.playSurah(surahNumber: lastListenedSurah.surahNumber,
                                      surahName: lastListenedSurah.surahName, certainReciter: true)
            }) {
                Text("Last Listened")
                    .foregroundStyle(.secondary)

                Button {
                    settings.hapticFeedback()
                    quranPlayer.playSurah(
                        surahNumber: lastListenedSurah.surahNumber,
                        surahName: lastListenedSurah.surahName,
                        certainReciter: true)
                } label: {
                    Label("Play Last Listened", systemImage: "play.fill")
                }

                Button {
                    settings.hapticFeedback()
                    quranPlayer.playSurah(
                        surahNumber: lastListenedSurah.surahNumber,
                        surahName: surah.nameTransliteration)
                } label: {
                    Label("Play from Beginning", systemImage: "memories")
                }
            } label: {
                Image(systemName: "play.fill")
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 22, height: 22)
                    .foregroundColor(settings.accentColor.color)
                    .minimumScaleFactor(0.75)
                    .transition(.opacity)
                    .opacity(!playbackPhase.isPlaying && !playbackPhase.isPaused ? 1 : 0.35)
                    // The opacity only depends on whether playback is active, so animate on that one value.
                    .animation(.easeInOut, value: playbackPhase.isPlaying || playbackPhase.isPaused)
                    .contentShape(Rectangle())
            }
            .disabled(playbackPhase.isPlaying || playbackPhase.isPaused)
        }
    }

    private func listeningHistoryLabel(_ item: ListeningHistoryItem) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                // A long name or reciter wraps rather than shrinking, so every row of the history
                // reads at one size (2026-12-10).
                Text("Surah \(item.surahNumber): \(item.displaySurahName)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(settings.accentColor.color.opacity(0.75))
                    .lineLimit(2)

                Text(item.reciter.displayNameWithEnglishQiraah)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(2)

                // Where the user stopped, when the entry knows it (entries from older builds don't).
                if let current = item.currentDuration, let full = item.fullDuration, full > 0 {
                    Text("\(formatMMSS(current).localizedDigits) / \(formatMMSS(full).localizedDigits)")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            historyTimestampLabel(item.timestamp)

            #if os(iOS)
            // Play controls for the history entry: from the top, or - when the stopped position is known - 
            // picking up exactly where the user left off (the same resume path Last Listened uses).
            ShortcutMenu(hold: MenuShortcut(String(localized: "Play from Beginning")) {
                settings.hapticFeedback()
                quranPlayer.playSurah(surahNumber: item.surahNumber, surahName: item.surahName)
            }) {
                Text("Surah \(item.surahNumber): \(item.displaySurahName)")
                    .foregroundStyle(.secondary)

                if let current = item.currentDuration, item.fullDuration != nil, current > 1 {
                    Button {
                        settings.hapticFeedback()
                        // Resuming makes this entry the Last Listened again, with its own reciter and
                        // position, after filing the surah it displaces (`resumeHistoryItem`).
                        quranPlayer.resumeHistoryItem(item)
                    } label: {
                        Label("Resume from \(formatMMSS(current).localizedDigits)", systemImage: "play.fill")
                    }
                }

                Button {
                    settings.hapticFeedback()
                    quranPlayer.playSurah(
                        surahNumber: item.surahNumber,
                        surahName: item.surahName
                    )
                } label: {
                    Label("Play from Beginning", systemImage: "memories")
                }
            } label: {
                Image(systemName: "play.fill")
                    .font(.footnote)
                    .foregroundColor(settings.accentColor.color.opacity(0.75))
                    .frame(width: 26, height: 26)
                    .contentShape(Rectangle())
            }
            #endif
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Summary rows

/// One item of a tab's YOUR SUMMARY. Every item of both tabs is this one row, whatever it holds: a colored tile, the
/// place it leads to in bold ("Al-Baqarah 2:30"), what it is under that ("Continue Reading"), and ▶ at the end; then
/// the text that is there to be read, over the row's whole width. A tap anywhere opens it, ▶ plays it, a hold has the
/// rest. Nothing folds, nothing has to be chosen first, and no row looks different from the one above it.
///
/// Started over on 2026-12-24 (Abu: "the play and open buttons it's just all horrible. Start from scratch"). What stood
/// here before, so that none of it comes back: a grid of half-width tiles (too narrow for a name, let alone a verse),
/// lines whose name sat left and whose reference sat right, and lines that unfolded one at a time with an arrow on the
/// others and Play, Open and ⋯ as wide buttons ("wayyy too big"), as pills, then as two ringed circles over the title.
///
/// The first item leads: it is what the tab is opened for most, so it alone wears a wash of its color, a larger name,
/// a filled ▶, and how far along the reader is.
struct SummaryRow<PlayButton: View, MenuItems: View, Detail: View>: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// What the UI tests find the row by: "summaryLine.reading", "summaryLine.ayahOfTheDay", ...
    let id: String
    /// Where the tap leads: "Al-Baqarah 2:30".
    let name: String
    /// What the item is: "Continue Reading".
    let kind: String
    let icon: String
    let chip: (fill: Color, glyph: Color)
    var isLead = false
    let open: () -> Void
    @ViewBuilder var playButton: PlayButton
    @ViewBuilder var menu: () -> MenuItems
    /// Under the name: the verse, the narration, how far the listening got. Each part brings its own air above it.
    @ViewBuilder var detail: Detail

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            open()
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                head
                detail
            }
            // The text keeps its IDEAL height: a VStack offers each child an equal share of the height it is given, and
            // a Text offered less than its lines need cuts itself to fit the offer.
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(SummaryRowButtonStyle())
        .accessibilityIdentifier("summaryLine.\(id)")
        // Beside the row's own button, not in its label: a button inside a button never gets the tap. Centered on the
        // tile and the name however tall a large text size makes them.
        .overlay(alignment: Alignment(horizontal: .trailing, vertical: .summaryHead)) {
            playButton.environment(\.summaryLead, isLead ? chip : nil)
        }
        // A whole number of points tall, so the hairline under it starts on a pixel (`WholePointHeight`).
        .modifier(WholePointHeight())
        .contextMenu(menuItems: menu)
        .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
        .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
        .rowWash(isLead ? chip.fill.opacity(0.16) : nil)
    }

    private var head: some View {
        HStack(spacing: SummaryMetrics.chipGap) {
            // At the accessibility sizes the name needs the tile's room more than the tile does.
            if !dynamicTypeSize.isAccessibilitySize {
                AccentIconChip(systemImage: icon, tint: chip.fill, size: SummaryMetrics.chipSize, glyph: chip.glyph)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(name.localizedDigits)
                    .font(isLead ? .title3.weight(.bold) : .headline)
                    .foregroundColor(.primary)
                Text(kind)
                    .font(.subheadline)
                    .foregroundColor(.secondaryOnGlass)
            }
            .lineLimit(2)
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            // The room ▶ stands in.
            Color.clear.frame(width: SummaryPlayGlyph.side, height: 1)
        }
        .frame(minHeight: 44)
        .alignmentGuide(.summaryHead) { $0[VerticalAlignment.center] }
    }
}

private extension VerticalAlignment {
    /// The middle of a summary row's first line, where ▶ stands (`SummaryRow`).
    enum SummaryHead: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { context[VerticalAlignment.center] }
    }

    static let summaryHead = VerticalAlignment(SummaryHead.self)
}

/// A summary row under the finger dims, the way a list row answers a touch.
private struct SummaryRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .pointerHighlight(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .opacity(configuration.isPressed ? 0.5 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// ▶ on a summary row: the soft accent disc of the previous and next surah buttons, with 44 pt to touch. On the row that
/// leads it is filled, in its tile's colors.
struct SummaryPlayGlyph: View {
    enum Phase { case idle, loading, playing }

    /// The disc's own width; the button around it is larger than it looks.
    static let side: CGFloat = 34

    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @Environment(\.summaryLead) private var lead
    let phase: Phase
    /// What a tap does while it plays: a recitation pauses, a voice reading a hadith stops.
    var pauses = true

    var body: some View {
        let accent = Settings.shared.accentColor.color
        ZStack {
            Circle().fill(lead?.fill ?? accent.opacity(0.16))
            if phase == .loading {
                ProgressView().controlSize(.small).tint(lead?.glyph)
            } else {
                Image(systemName: phase == .idle ? "play.fill" : pauses ? "pause.fill" : "stop.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(lead?.glyph ?? accent)
                    // A triangle's middle is left of its box's.
                    .offset(x: phase == .idle ? 1 : 0)
            }
        }
        .frame(width: Self.side, height: Self.side)
        .frame(width: 44, height: 44)
        .contentShape(Circle())
        // The touch room hangs past the row's edge, so the disc itself lines up with the text above and below it.
        .padding(.trailing, (Self.side - 44) / 2)
    }
}

private struct SummaryLeadKey: EnvironmentKey {
    static let defaultValue: (fill: Color, glyph: Color)? = nil
}

private extension EnvironmentValues {
    /// The colors of the row that leads, for the ▶ on it; nil on every other row.
    var summaryLead: (fill: Color, glyph: Color)? {
        get { self[SummaryLeadKey.self] }
        set { self[SummaryLeadKey.self] = newValue }
    }
}

/// Which ▶ of the summaries started what is playing: with one on every row, only that one turns into a pause.
final class SummaryPlayback: ObservableObject {
    static let shared = SummaryPlayback()
    @Published var item: String?
}

/// A Quran item's ▶: plays it, then pauses and resumes it.
struct SummaryQuranPlayButton: View {
    let item: String
    let surah: Int
    let play: () -> Void
    @ObservedObject private var phase = QuranPlayer.shared.phase
    @ObservedObject private var playback = SummaryPlayback.shared

    private var state: SummaryPlayGlyph.Phase {
        guard playback.item == item else { return .idle }
        if phase.isLoading { return .loading }
        return phase.isPlaying && QuranPlayer.shared.currentSurahNumber == surah ? .playing : .idle
    }

    var body: some View {
        let state = state
        Button {
            Settings.shared.hapticFeedback()
            let player = QuranPlayer.shared
            if state == .playing {
                player.pause()
            } else if phase.isPaused, playback.item == item, player.currentSurahNumber == surah {
                player.resume()
            } else {
                playback.item = item
                play()
            }
        } label: {
            SummaryPlayGlyph(phase: state)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(state == .playing ? Text("Pause") : Text("Play"))
        .accessibilityIdentifier("summaryPlay.\(item)")
    }
}

/// How far through its surah, its book or its recording an item is: a thin bar, and nothing more to read.
struct SummaryProgress: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    let share: Double
    /// What VoiceOver says for it: "30 of 286".
    let spoken: String

    var body: some View {
        TrackedBar(fraction: share, height: 4, color: Settings.shared.accentColor.color)
            .padding(.top, 10)
            .accessibilityElement()
            .accessibilityLabel(Text(verbatim: spoken))
    }
}

/// The rows' shared measures. File scope: the rows are generic and cannot hold static stored constants.
enum SummaryMetrics {
    static let chipSize: CGFloat = 36
    static let chipGap: CGFloat = 12

    /// A row's Arabic: title3, the size a verse reads at, and no larger than 34 pt at the accessibility sizes, where
    /// uncapped it left room for four words in two lines.
    static func arabicSize(at size: DynamicTypeSize) -> CGFloat {
        min(textStylePointSize(.title3, at: size), 34)
    }

    /// `name` at exactly `arabicSize`. A FIXED size: `Font.custom(_:size:)` scales with the text
    /// size again on top of a size that already follows it, and at the accessibility sizes the
    /// 34 pt this asks for was drawn near 66.
    static func arabicFont(_ name: String, at size: DynamicTypeSize) -> Font {
        let points = arabicSize(at: size)
        return name == Settings.systemArabicFontName
            ? .system(size: points, design: .rounded)
            : .custom(name, fixedSize: points)
    }

    /// How many lines of each script a row's text gets.
    static func detailLines(at size: DynamicTypeSize) -> Int {
        size.isAccessibilitySize ? 3 : 2
    }
}

/// A summary row's verse: the Arabic in the reader's own face and colours, then whichever
/// transliteration and translation the reader shows, up to two lines of each. The row is the
/// screen's width, so most ayahs are here whole; a long one ends in an ellipsis and opens on a tap.
struct SummaryVerseLines: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Read because the Arabic bakes a text style's size into a fixed font.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let surah: Surah
    let ayah: Ayah

    private var arabicText: String {
        let text = ayah.displayArabicText(surahId: surah.id, clean: settings.cleanArabicText)
        return settings.beginnerMode ? text.beginnerSpaced : text
    }

    private var tajweedText: AttributedString? {
        guard settings.showTajweedColors, settings.showArabicText, settings.isHafsDisplay else { return nil }
        let text = ayah.displayArabicText(surahId: surah.id, clean: false)
        let displayText = settings.cleanArabicText ? ayah.displayArabicText(surahId: surah.id, clean: true) : text
        return TajweedStore.shared.attributedText(
            surah: surah.id,
            ayah: ayah.id,
            text: text,
            displayText: settings.beginnerMode ? displayText.beginnerSpaced : displayText,
            cleanDisplayText: settings.cleanArabicText,
            beginnerSpacing: settings.beginnerMode
        )
    }

    private var translation: String? {
        guard settings.isHafsDisplay else { return nil }
        if let other = settings.otherMeaning(surah: surah.id, ayah: ayah.id) { return other.text }
        if settings.showEnglishSaheeh { return ayah.textEnglishSaheeh }
        if settings.showEnglishMustafa { return ayah.textEnglishMustafa }
        return nil
    }

    var body: some View {
        // A third line of each at the accessibility text sizes, where two hold only a few words.
        let lines = SummaryMetrics.detailLines(at: dynamicTypeSize)
        VStack(alignment: .leading, spacing: 6) {
            // Under another riwayah the Arabic stands in whatever its switch says, as in the reader.
            if settings.showArabicText || !settings.isHafsDisplay {
                HighlightedSnippet(
                    source: arabicText,
                    term: "",
                    font: SummaryMetrics.arabicFont(settings.quranDisplayFontName, at: dynamicTypeSize),
                    accent: settings.accentColor.color,
                    fg: .primary,
                    preStyledSource: tajweedText,
                    beginnerMode: settings.beginnerMode,
                    lineLimit: lines
                )
                .arabicFontDesign(custom: settings.quranDisplayUsesCustomArabicFace)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
                // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
                .environment(\.layoutDirection, .leftToRight)
            }

            if settings.showTransliteration, settings.isHafsDisplay {
                Text(ayah.textTransliteration)
                    .font(.footnote)
                    .foregroundColor(.secondaryOnGlass)
                    .lineLimit(lines)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .leftToRightContent()
            }

            if let translation {
                Text(translation)
                    .font(.subheadline)
                    .foregroundColor(.primary)
                    .lineLimit(lines)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentDirection(of: translation)
            }
        }
        .padding(.top, 8)
    }
}

#endif

struct LastReadAyahRow: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Actions only: not observed. Play state and the history lists publish on their own objects
    /// (see `NowPlayingState`), so an ayah advance no longer re-evaluates the summary tiles.
    private let quranPlayer = QuranPlayer.shared
    @ObservedObject private var playbackPhase = QuranPlayer.shared.phase
    @ObservedObject private var playbackHistory = QuranPlayer.shared.history
    @ObservedObject private var quranData = QuranData.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    let surah: Surah
    let ayah: Ayah

    let favoriteSurahs: Set<Int>
    let bookmarkedAyahs: Set<String>
    
    @Binding var searchText: String
    @Binding var scrollToSurahID: Int
    @Binding var showReadingHistory: Bool
    var onSelectAyah: ((Int, Int) -> Void)? = nil

    private var isBookmarked: Bool {
        bookmarkedAyahs.contains("\(surah.id)-\(ayah.id)")
    }
    
    private var noteToShow: String? {
        noteText(surahID: surah.id, ayahID: ayah.id)
    }

    private func noteText(surahID: Int, ayahID: Int) -> String? {
        guard let idx = settings.bookmarkedAyahs.firstIndex(where: { $0.surah == surahID && $0.ayah == ayahID }) else {
            return nil
        }
        let t = settings.bookmarkedAyahs[idx].note?.trimmingCharacters(in: .whitespacesAndNewlines)
        return (t?.isEmpty == false) ? t : nil
    }

    /// The ayah row plus its progress bar as a single tappable unit, so swipe/context actions cover both
    /// and there is no stray standalone row (which left a large gap when the ayah had no note).
    private var lastReadRowContent: some View {
        VStack(alignment: .leading, spacing: WatchMetric.pick(6, watch: 1)) {
            SurahAyahRow(surah: surah, ayah: ayah, note: noteToShow)
                .equatable()
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            TinyProgressBar(
                fraction: Double(ayah.id) / Double(max(1, surah.numberOfAyahs(for: settings.displayQiraahForArabic))),
                color: settings.accentColor.color
            )
            .padding(.bottom, WatchMetric.pick(0, watch: 5))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    /// A reading-history entry: the ayah, dimmed, with a trailing "when" timestamp.
    private func readHistoryLabel(surah: Surah, ayah: Ayah, timestamp: Date) -> some View {
        HStack(spacing: 8) {
            SurahAyahRow(surah: surah, ayah: ayah, note: noteText(surahID: surah.id, ayahID: ayah.id))
                .equatable()
                .opacity(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)

            historyTimestampLabel(timestamp)
        }
        .contentShape(Rectangle())
    }

    var body: some View {
        Section(header:
            HStack {
                SectionIconHeader(String(localized: "LAST READ AYAH"), icon: "clock.arrow.circlepath", accentTitle: true)

                Spacer()

                if !playbackHistory.readingHistory.isEmpty {
                    Image(systemName: showReadingHistory ? "minus.circle" : "plus.circle")
                        .foregroundColor(settings.accentColor.color)
                        .padding(4)
                        .contentSurface()
                        .onTapGesture {
                            settings.hapticFeedback()
                            
                            withAnimation {
                                showReadingHistory.toggle()
                            }
                        }
                }
            }
        ) {
            Group {
                if let onSelectAyah {
                    Button {
                        settings.hapticFeedback()
                        onSelectAyah(surah.id, ayah.id)
                    } label: {
                        lastReadRowContent
                    }
                    .buttonStyle(.plain)
                    .contentShape(Rectangle())
                } else {
                    NavigationLink(destination: LazyDestination { SurahView(surah: surah, ayah: ayah.id) }) {
                        lastReadRowContent
                    }
                    .tag(surah.id)
                    .contentShape(Rectangle())
                }
            }
            .rightSwipeActions(
                surahID: surah.id,
                surahName: surah.nameTransliteration,
                ayahID: ayah.id,
                searchText: $searchText,
                scrollToSurahID: $scrollToSurahID
            )
            .leftSwipeActions(
                surah: surah.id,
                favoriteSurahs: favoriteSurahs,
                bookmarkedAyahs: bookmarkedAyahs,
                bookmarkedSurah: surah.id,
                bookmarkedAyah: ayah.id
            )
            .ayahContextMenuModifier(
                surah: surah.id,
                ayah: ayah.id,
                favoriteSurahs: favoriteSurahs,
                bookmarkedAyahs: bookmarkedAyahs,
                searchText: $searchText,
                scrollToSurahID: $scrollToSurahID,
                lastRead: true
            )

            if showReadingHistory && !playbackHistory.readingHistory.isEmpty {
                // Each entry's surah and ayah are looked up before the ForEach and the two-armed row
                // sits in one view, so a row is one view by its type (see `OneRow`).
                let entries = playbackHistory.readingHistory.paired { item in
                    quranData.surah(item.surahNumber).flatMap { surah in
                        quranData.ayah(surah: item.surahNumber, ayah: max(1, item.ayahNumber)).map { (surah: surah, ayah: $0) }
                    }
                }
                ForEach(entries, id: \.item.id) { entry in
                    let item = entry.item
                    let surah = entry.found.surah
                    let ayah = entry.found.ayah
                    OneRow {
                        if let onSelectAyah {
                            Button {
                                settings.hapticFeedback()
                                onSelectAyah(surah.id, ayah.id)
                            } label: {
                                readHistoryLabel(surah: surah, ayah: ayah, timestamp: item.timestamp)
                            }
                            .buttonStyle(.plain)
                            .contentShape(Rectangle())
                        } else {
                            NavigationLink(destination: LazyDestination { SurahView(surah: surah, ayah: ayah.id) }) {
                                readHistoryLabel(surah: surah, ayah: ayah, timestamp: item.timestamp)
                            }
                            .contentShape(Rectangle())
                        }
                    }
                    .rightSwipeActions(
                        surahID: surah.id,
                        surahName: surah.nameTransliteration,
                        ayahID: ayah.id,
                        searchText: $searchText,
                        scrollToSurahID: $scrollToSurahID
                    )
                    .leftSwipeActions(
                        surah: surah.id,
                        favoriteSurahs: favoriteSurahs,
                        bookmarkedAyahs: bookmarkedAyahs,
                        bookmarkedSurah: surah.id,
                        bookmarkedAyah: ayah.id
                    )
                    // No `lastRead:` here, as on the listening history's rows: that flag leads the
                    // menu with Remove, which clears the LAST READ position, so holding an older
                    // history entry and tapping Remove wiped the card above and kept the entry.
                    .ayahContextMenuModifier(
                        surah: surah.id,
                        ayah: ayah.id,
                        favoriteSurahs: favoriteSurahs,
                        bookmarkedAyahs: bookmarkedAyahs,
                        searchText: $searchText,
                        scrollToSurahID: $scrollToSurahID
                    )
                }
            }
        }
    }
}

#if os(iOS)
/// The last individual ayah the user listened to (single ayah or custom range). Mirrors LastReadAyahRow.
struct LastListenedAyahRow: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Actions only: not observed. Play state and the history lists publish on their own objects
    /// (see `NowPlayingState`), so an ayah advance no longer re-evaluates the summary tiles.
    private let quranPlayer = QuranPlayer.shared
    @ObservedObject private var playbackPhase = QuranPlayer.shared.phase
    @ObservedObject private var playbackHistory = QuranPlayer.shared.history
    @ObservedObject private var quranData = QuranData.shared

    let surah: Surah
    let ayah: Ayah
    let favoriteSurahs: Set<Int>
    let bookmarkedAyahs: Set<String>

    @Binding var searchText: String
    @Binding var scrollToSurahID: Int
    @Binding var showAyahListeningHistory: Bool
    var onSelectAyah: ((Int, Int) -> Void)? = nil
    @State private var showCustomRangeSheet = false

    private var rowContent: some View {
        HStack(spacing: 8) {
            SurahAyahRow(surah: surah, ayah: ayah)
                .equatable()
                .frame(maxWidth: .infinity, alignment: .leading)

            // Resume: play from this ayah and keep going through the surah (task: "play from ayah so it keeps
            // playing after"). A child onTapGesture (not a nested Button) so it works inside the row's
            // navigation wrapper, the same pattern the grid favorite star uses.
            Image(systemName: "play.circle.fill")
                .font(.title3)
                .foregroundStyle(settings.accentColor.color)
                .contentShape(Rectangle().inset(by: -8))
                .onTapGesture {
                    settings.hapticFeedback()
                    quranPlayer.playAyah(surahNumber: surah.id, ayahNumber: ayah.id, continueRecitation: true)
                }
                .accessibilityLabel("Play from this ayah")
        }
        .contentShape(Rectangle())
    }

    /// A history entry's row: the ayah, dimmed, with a trailing "when" timestamp.
    private func ayahHistoryLabel(histSurah: Surah, histAyah: Ayah, timestamp: Date) -> some View {
        HStack(spacing: 8) {
            SurahAyahRow(surah: histSurah, ayah: histAyah)
                .equatable()
                .opacity(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)

            historyTimestampLabel(timestamp)
        }
        .contentShape(Rectangle())
    }

    /// The history's entries beside the surah and ayah each names, the ones not loaded left out:
    /// looked up before the ForEach, so a row is never an `if let` (see `OneRow`).
    private var historyEntries: [(item: AyahListeningHistoryItem, found: (surah: Surah, ayah: Ayah))] {
        playbackHistory.ayahListeningHistory.paired { item in
            quranData.surah(item.surahNumber).flatMap { surah in
                let number = QiraahComparison.readerNumber(forHafs: item.ayahNumber, surahID: surah.id)
                return surah.ayahs.first(where: { $0.id == number }).map { (surah: surah, ayah: $0) }
            }
        }
    }

    private func historyRow(_ item: AyahListeningHistoryItem, histSurah: Surah, histAyah: Ayah) -> some View {
        OneRow {
            if let onSelectAyah {
                Button {
                    settings.hapticFeedback()
                    onSelectAyah(histSurah.id, histAyah.id)
                } label: {
                    ayahHistoryLabel(histSurah: histSurah, histAyah: histAyah, timestamp: item.timestamp)
                }
                .buttonStyle(.plain)
                .contentShape(Rectangle())
            } else {
                NavigationLink(destination: LazyDestination { SurahView(surah: histSurah, ayah: histAyah.id) }) {
                    ayahHistoryLabel(histSurah: histSurah, histAyah: histAyah, timestamp: item.timestamp)
                }
                .contentShape(Rectangle())
            }
        }
        .rightSwipeActions(
            surahID: histSurah.id,
            surahName: histSurah.nameTransliteration,
            ayahID: histAyah.id,
            searchText: $searchText,
            scrollToSurahID: $scrollToSurahID
        )
        .leftSwipeActions(
            surah: histSurah.id,
            favoriteSurahs: favoriteSurahs,
            bookmarkedAyahs: bookmarkedAyahs,
            bookmarkedSurah: histSurah.id,
            bookmarkedAyah: histAyah.id
        )
        .ayahContextMenuModifier(
            surah: histSurah.id,
            ayah: histAyah.id,
            favoriteSurahs: favoriteSurahs,
            bookmarkedAyahs: bookmarkedAyahs,
            searchText: $searchText,
            scrollToSurahID: $scrollToSurahID
        )
    }

    var body: some View {
        Section(header:
            HStack {
                SectionIconHeader(String(localized: "LAST LISTENED AYAH"), icon: "headphones", accentTitle: true)

                Spacer()

                if !playbackHistory.ayahListeningHistory.isEmpty {
                    Image(systemName: showAyahListeningHistory ? "minus.circle" : "plus.circle")
                        .foregroundColor(settings.accentColor.color)
                        .padding(4)
                        .contentSurface()
                        .onTapGesture {
                            settings.hapticFeedback()
                            withAnimation {
                                showAyahListeningHistory.toggle()
                            }
                        }
                }
            }
        ) {
            Group {
                if let onSelectAyah {
                    Button {
                        settings.hapticFeedback()
                        onSelectAyah(surah.id, ayah.id)
                    } label: {
                        rowContent
                    }
                    .buttonStyle(.plain)
                    .contentShape(Rectangle())
                } else {
                    NavigationLink(destination: LazyDestination { SurahView(surah: surah, ayah: ayah.id) }) {
                        rowContent
                    }
                    .tag(surah.id)
                    .contentShape(Rectangle())
                }
            }
            .rightSwipeActions(
                surahID: surah.id,
                surahName: surah.nameTransliteration,
                ayahID: ayah.id,
                searchText: $searchText,
                scrollToSurahID: $scrollToSurahID
            )
            .leftSwipeActions(
                surah: surah.id,
                favoriteSurahs: favoriteSurahs,
                bookmarkedAyahs: bookmarkedAyahs,
                bookmarkedSurah: surah.id,
                bookmarkedAyah: ayah.id
            )
            .contextMenu {
                Text("Last Listened Ayah")
                    .foregroundStyle(.secondary)

                Button(role: .destructive) {
                    settings.hapticFeedback()
                    withAnimation {
                        settings.lastListenedAyah = nil
                    }
                } label: {
                    Label("Remove", systemImage: "minus.circle")
                }

                AyahPlayMenuRow(surah: surah.id, ayah: ayah.id) { showCustomRangeSheet = true }

                Menu {
                    ayahPlayFromMenuItems(surah: surah.id, ayah: ayah.id, settings: settings,
                                          quranPlayer: quranPlayer)
                } label: {
                    Label("Play From Ayah", systemImage: "play.circle.fill")
                }
            }
            .sheet(isPresented: $showCustomRangeSheet) {
                PlayCustomRangeSheet(
                    surah: surah,
                    initialStartAyah: ayah.id,
                    initialEndAyah: PlayCustomRangeSheet.defaultEndAyah(
                        startAyah: ayah.id,
                        surah: surah,
                        displayQiraah: settings.displayQiraahForArabic
                    ),
                    onPlay: { selection in quranPlayer.playCustomRange(selection) },
                    onCancel: { showCustomRangeSheet = false }
                )
                .environmentObject(settings)
            }

            if showAyahListeningHistory && !playbackHistory.ayahListeningHistory.isEmpty {
                ForEach(historyEntries, id: \.item.id) { entry in
                    historyRow(entry.item, histSurah: entry.found.surah, histAyah: entry.found.ayah)
                }
            }
        }
    }
}

#endif

/// Compact, Arabic-only ayah row: the ayah reference (and an optional leading label like "Page 3")
/// plus the Arabic text with tajweed + all reading settings applied, sized down to read nicely in
/// page/juz search results and the Pages browse list.

#if os(iOS)
// MARK: - The Quran tab's history screen

/// Everything the Quran tab remembers, on one screen: what you read, what you listened to (surah and
/// ayah), the Ayah of the Day on earlier days, and your recent searches. The hadith tab's History
/// door, for the Quran (Abu, 2026-09-07).
///
/// The summary tiles each unfold their OWN slice inline; this is the whole of it in one place, so a
/// reader who wants "where was I last week" does not have to open four tiles. Every row pushes
/// through `onOpen`, the tab's own `push(surahID:ayahID:)`, so a history row lands in the reader
/// exactly like a bookmark does.
struct QuranHistoryView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var quranData = QuranData.shared
    @ObservedObject private var playbackHistory = QuranPlayer.shared.history
    @Environment(\.dismiss) private var dismiss

    /// Pushes the reader at this ayah (nil ayah = the surah's top).
    let onOpen: (Int, Int?) -> Void

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter
    }()

    /// The last ten days' Ayah of the Day, oldest last - the same walk the summary tile's expansion does.
    private var recentAyahsOfTheDay: [(dayLabel: String, surah: Surah, ayah: Ayah)] {
        (0..<10).compactMap { daysBack in
            guard let date = Calendar.current.date(byAdding: .day, value: -daysBack, to: Date()),
                  let ref = settings.ayahOfTheDayReference(for: date),
                  let surah = quranData.surah(ref.surahID),
                  let ayah = quranData.ayah(surah: ref.surahID, ayah: QiraahComparison.readerNumber(forHafs: ref.ayahID, surahID: ref.surahID))
            else { return nil }
            return (Self.dayFormatter.string(from: date), surah, ayah)
        }
    }

    var body: some View {
        let _ = RenderCounter.hit("QuranHistoryView")
        let reading = playbackHistory.readingHistory
        let listenedAyahs = playbackHistory.ayahListeningHistory
        let listenedSurahs = playbackHistory.listeningHistory
        // Each row's surah and ayah are looked up HERE, not inside the ForEach. A row that is an
        // `if let` is not one view by its type, and the List then deletes and re-inserts the section's
        // off-screen rows when this body runs again after a scroll (measured 2026-11-17; see
        // `SummaryTileGrid.body`). An item whose ayah is not loaded gives no row, as before, and its
        // section still shows by the history itself, as before.
        let readingRows = reading.compactMap { item in
            quranData.surah(item.surahNumber).flatMap { surah in
                surah.ayahs.first(where: { $0.id == max(1, item.ayahNumber) }).map { (item: item, surah: surah, ayah: $0) }
            }
        }
        // A listened ayah is kept by the player's count (Hafs); the row shows and opens it as the reader
        // counts (2026-12-25: under Warsh the row named, and the tap opened, the ayah after it).
        let listenedAyahRows = listenedAyahs.compactMap { item in
            quranData.surah(item.surahNumber).flatMap { surah in
                let number = QiraahComparison.readerNumber(forHafs: item.ayahNumber, surahID: surah.id)
                return surah.ayahs.first(where: { $0.id == number }).map { (item: item, surah: surah, ayah: $0) }
            }
        }
        let listenedSurahRows = listenedSurahs.compactMap { item in
            quranData.surah(item.surahNumber).map { (item: item, surah: $0) }
        }
        let daily = settings.showAyahOfTheDay ? recentAyahsOfTheDay : []
        let searches = settings.quranSearchHistory

        List {
            Group {
                // What the screen is, said once at the top rather than as a caption on the door that
                // opens it (Abu, 2026-09-07). The article kit's lead card, as the Hadith tab's History
                // opens (2026-10-26); it was a plain paragraph here.
                Section {
                    ArticleLead(String(localized: "Everything this tab remembers: the ayahs you read, what you listened to, the Ayah of the Day on earlier days, and your recent searches. Tap any of them to open it in the reader."),
                                eyebrow: String(localized: "IN SHORT"))
                }

                if reading.isEmpty, listenedAyahs.isEmpty, listenedSurahs.isEmpty, daily.isEmpty, searches.isEmpty {
                    Section {
                        EmptyStateView(String(localized: "Nothing yet. Read an ayah, play a surah or search, and it collects here."),
                                       symbol: "clock.arrow.circlepath", size: .page)
                    }
                }

                // What you read, a section per day with the time on each row ("READ · TODAY"), the
                // Hadith History's grammar (2026-12-13; one WHAT YOU READ run until then).
                ForEach(historyDayGroups(readingRows, date: { $0.item.timestamp }), id: \.title) { group in
                    Section(header: Text(group.title)) {
                        ForEach(group.entries, id: \.item.id) { row in
                            ayahRow(surah: row.surah, ayah: row.ayah, caption: nil, timestamp: row.item.timestamp, timeOnly: true)
                        }
                    }
                }

                if !listenedAyahs.isEmpty {
                    Section(header: Text("AYAHS YOU LISTENED TO")) {
                        ForEach(listenedAyahRows, id: \.item.id) { row in
                            ayahRow(surah: row.surah, ayah: row.ayah,
                                    caption: row.item.reciter.displayNameWithEnglishQiraah,
                                    timestamp: row.item.timestamp)
                        }
                    }
                }

                if !listenedSurahs.isEmpty {
                    Section(header: Text("SURAHS YOU LISTENED TO")) {
                        ForEach(listenedSurahRows, id: \.item.id) { row in
                            surahRow(surah: row.surah,
                                     reciter: row.item.reciter.displayNameWithEnglishQiraah,
                                     timestamp: row.item.timestamp)
                        }
                    }
                }

                if !daily.isEmpty {
                    Section(header: Text("AYAH OF THE DAY, EARLIER")) {
                        ForEach(Array(daily.enumerated()), id: \.element.dayLabel) { index, entry in
                            // Today's row IS the current ayah, not history - full brightness.
                            ayahRow(surah: entry.surah, ayah: entry.ayah,
                                    caption: entry.dayLabel, timestamp: nil, dimmed: index != 0)
                        }
                    }
                }

                if !searches.isEmpty {
                    Section(header: Text("RECENT SEARCHES")) {
                        ForEach(searches, id: \.self) { term in
                            Button {
                                settings.hapticFeedback()
                                QuranSearchHandoff.shared.request(term)
                                dismiss()
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: "magnifyingglass")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Text(term)
                                        .font(.subheadline)
                                        .foregroundColor(.primary)
                                    Spacer(minLength: 0)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("History")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// `timeOnly`: the row sits under its day's header, so the clock time is the whole "when".
    private func ayahRow(surah: Surah, ayah: Ayah, caption: String?, timestamp: Date?, timeOnly: Bool = false, dimmed: Bool = true) -> some View {
        Button {
            settings.hapticFeedback()
            onOpen(surah.id, ayah.id)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                if let caption {
                    Text(caption)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                // The "when" sits over SurahAyahRow's 65 pt number-pill column, the summary
                // expansions' grammar. At least the column's width, never clipped to it: "1:41 PM"
                // at a larger text size is wider than the pill, and read "1:41 P..." (2026-12-13).
                if let timestamp {
                    Text(timeOnly ? formatHistoryTime(timestamp) : formatCompactHistoryTimestamp(timestamp))
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .fixedSize()
                        .frame(minWidth: 65)
                }

                SurahAyahRow(surah: surah, ayah: ayah)
                    .equatable()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .opacity(dimmed ? 0.75 : 1)
        }
        .buttonStyle(.plain)
    }

    private func surahRow(surah: Surah, reciter: String, timestamp: Date) -> some View {
        Button {
            settings.hapticFeedback()
            onOpen(surah.id, nil)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(formatCompactHistoryTimestamp(timestamp))
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Text("\(surah.id) - \(surah.displayName)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(settings.accentColor.color)

                Text(reciter)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .opacity(0.75)
        }
        .buttonStyle(.plain)
    }
}
#endif
