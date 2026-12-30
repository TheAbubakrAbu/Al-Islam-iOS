import SwiftUI
import AVFoundation

struct NowPlayingView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Actions and the `AVPlayer` only: not observed. Playback state comes from `nowPlaying`, which
    /// republishes once per turn instead of once per player write (see `NowPlayingState`).
    private let quranPlayer = QuranPlayer.shared
    @ObservedObject private var nowPlaying = QuranPlayer.shared.nowPlaying
    /// The progress poll runs at 1 s on the reduced tier (Phase 5 step 11).
    @Environment(\.appearance) private var appearance
    /// For the speed chip's menu, which is placed by hand (`speedMenu`).
    @Environment(\.layoutDirection) private var layoutDirection

    @State private var quranView: Bool
    @Binding private var scrollDown: Int
    @Binding private var searchText: String
    private let onOpenPlayback: ((PlaybackContext) -> Void)?
    /// One row even when big: the page reader lays the bar across its whole width when it is wide
    /// (`PageReaderControlsPart.nowPlaying`), where the big player's three stacked rows only cost the
    /// page height.
    private let hostWantsOneRow: Bool
    #if os(iOS)
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    /// The open player on one row: where its host is wide (the page reader), and everywhere on a phone held sideways,
    /// whose height the stacked card would take whole.
    private var singleRow: Bool { hostWantsOneRow || verticalSizeClass == .compact }
    #else
    private var singleRow: Bool { hostWantsOneRow }
    #endif

    @State private var confirmClearQueue = false
    /// The range sheet (`CustomRangeAyahsSheet`): every ayah of the playing custom range. Raised by a
    /// tap on the title block's range line, or by "Range Ayahs" in the context menu.
    @State private var showRangeAyahs = false
    #if DEBUG
    /// "-showRangeAyahsSheet": opens the range sheet 2 s after a custom range starts, for screenshot
    /// runs (a tap cannot be scripted into a launch). Once, from the first bar that sees the range:
    /// several bars are mounted at a time, one per tab's inset.
    private static let debugRangeSheetWanted = ProcessInfo.processInfo.arguments.contains("-showRangeAyahsSheet")
    private static var debugRangeSheetOpened = false
    #endif
    /// What the big player's scrubber shows in place of the playhead, 0...1: the finger while it drags,
    /// then where its seek is headed until the seek lands (`PlaybackScrubber`). The elapsed time follows
    /// it. Nil while the bar follows the recitation.
    @State private var scrubFraction: Double?
    /// Last real playback context, kept so the bar can stay mounted (hidden) after playback stops - tearing
    /// it down inside the stop action was cancelling "Stop Playing". A reference box under `@State`, not a
    /// `@State` value: writing a value here on every context change was a second body evaluation per
    /// ayah advance for every mounted bar, and nothing needs to render when it changes.
    private final class RetainedContext { var value: PlaybackContext? }
    @State private var retained = RetainedContext()

    /// The player whole (the default since 2026-12-29), or folded to one slim row (`collapsedPlayerRow`). There were a
    /// small player and a big one until then, close in height and far apart in use (Abu: "maybe we should just only
    /// have expanded and collapsed, and collapsed actually collapses it").
    /// The page reader hands the size in instead (`expandedOverride`): there the card's room is the
    /// reader's to change in one step, so the card draws the size it has room for and follows the setting
    /// a beat late, through the reader (`SurahPageReader.applyPlayerExpanded`).
    private var isExpanded: Bool { expandedOverride ?? settings.nowPlayingExpanded }
    /// The size to draw, when the host decides it (see `isExpanded`); nil follows the setting. With an
    /// override the switch is NOT animated here: the host fades the card out and in around a
    /// one-step size change, and an animated height would sweep its inset under the page.
    private let expandedOverride: Bool?

    init(
        quranView: Bool = false,
        scrollDown: Binding<Int> = .constant(-1),
        searchText: Binding<String> = .constant(""),
        singleRow: Bool = false,
        expanded: Bool? = nil,
        onOpenPlayback: ((PlaybackContext) -> Void)? = nil
    ) {
        self.quranView = quranView
        _scrollDown = scrollDown
        _searchText = searchText
        self.hostWantsOneRow = singleRow
        self.expandedOverride = expanded
        self.onOpenPlayback = onOpenPlayback
    }

    var body: some View {
        let _ = RenderCounter.hit(quranView ? "NowPlayingView.quran" : (onOpenPlayback != nil ? "NowPlayingView.reader" : "NowPlayingView.bar"))
        #if os(iOS)
        // The parent inset inserts/removes this view with `if isPlaying||isPaused` + `.animation`, which
        // animates BOTH the fade and the height collapse (a `.frame(height:)` between natural and 0 can't
        // animate - it snaps). `retainedContext` keeps the last context so the bar still has content to render
        // while it fades OUT (otherwise `playbackContext` goes nil on stop and there's nothing to fade). The
        // "Stop Playing" action defers `stop()` so this view isn't torn down mid-action (which cancelled it).
        guard let ctx = playbackContext ?? retained.value else {
            return AnyView(EmptyView())
        }

        return
            AnyView(
                VStack(spacing: 8) {
                    // Tapping the bar goes to what's playing. `onOpenPlayback` is honoured wherever it is
                    // supplied - not just on the Quran list (`quranView`) - so the reader can hand the tap
                    // to its own "go to ayah/surah" navigation (page mode lands on the page holding the
                    // ayah, list mode scrolls the surah to it) instead of pushing a second reader.
                    if let onOpenPlayback {
                        Button {
                            settings.hapticFeedback()
                            onOpenPlayback(ctx)
                        } label: {
                            playerRow(isPlaying: nowPlaying.isPlaying)
                        }
                        .buttonStyle(.plain)
                        // The row is one button to VoiceOver, and the controls drawn inside its label cannot be
                        // reached there (2026-12-26): each is an action of the bar's.
                        .accessibilityAction(named: nowPlaying.isPlaying ? Text("Pause") : Text("Play")) {
                            settings.hapticFeedback()
                            if nowPlaying.isPlaying { quranPlayer.pause() } else { quranPlayer.resume() }
                        }
                        .accessibilityAction(named: Text("Previous")) {
                            settings.hapticFeedback()
                            quranPlayer.skipBackward()
                        }
                        .accessibilityAction(named: Text("Next")) {
                            settings.hapticFeedback()
                            quranPlayer.skipForward()
                        }
                    } else if quranView {
                        NavigationLink {
                            LazyDestination {
                                destinationView(for: ctx)
                            }
                        } label: {
                            playerRow(isPlaying: nowPlaying.isPlaying)
                        }
                    } else {
                        playerRow(isPlaying: nowPlaying.isPlaying)
                    }
                }
                // The two card controls, in the same two places at both sizes: the ✕ that stops it at the leading
                // corner, the chevron that folds and unfolds it at the trailing one. In the middle of a bar one row
                // tall. The small player had no ✕, so in a sheet, where there is no other stop button, it could not
                // be turned off (Abu, 2026-12-29).
                .overlay(alignment: isOneRow ? .trailing : .topTrailing) {
                    expandToggleButton
                }
                .overlay(alignment: isOneRow ? .leading : .topLeading) {
                    quitButton
                }
                // The big player's speed menu, over its chip beside the reciter (`speedMark`).
                .overlayPreferenceValue(RecitationSpeedChipBounds.self) { anchor in
                    speedMenu(over: anchor)
                }
                .contextMenu {
                    contextMenu(for: ctx)
                }
                .questionDialog("Clear the queue?", isPresented: $confirmClearQueue, titleVisibility: .visible) {
                    Button("Clear Queue", role: .destructive) {
                        settings.hapticFeedback()
                        quranPlayer.clearSurahQueue()
                    }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("This removes all surahs you've queued up. This can't be undone.")
                }
                .sheet(isPresented: $showRangeAyahs) {
                    CustomRangeAyahsSheet()
                }
                .cornerRadius(24)
                // No side padding of its own: the rows inside bring 12, where the page reader's footer under
                // this card starts too. 8 more here put the title 20 in, out of line with it (Abu,
                // 2026-12-22: "is the horizontal padding for now playing too much").
                // Always use the rounded-rectangle glass so the shape never morphs between a capsule and a
                // rectangle when expanding/collapsing. Animating the glass shape change crashed the glass
                // renderer (and caused the temporary Quran-layout shift), so we keep one stable shape.
                .conditionalGlassEffect(rectangle: true)
                // Fades in/out as the parent inserts/removes the bar (gated on isPlaying||isPaused).
                .transition(.opacity)
                // Capture the context on appear AND on change. `onChange` alone misses the very first value
                // (continuous surah playback never changes the key), leaving `retainedContext` nil - so on
                // stop the bar fell back to EmptyView and vanished without fading. Capturing on appear fixes it.
                .onAppear {
                    if let pc = playbackContext { retained.value = pc }
                    #if DEBUG
                    debugOpenRangeSheetIfWanted()
                    #endif
                }
                .onChange(of: playbackContextKey) { _ in
                    if let pc = playbackContext { retained.value = pc }
                }
                #if DEBUG
                .onChange(of: nowPlaying.isPlayingCustomRange) { _ in
                    debugOpenRangeSheetIfWanted()
                }
                #endif
            )
        #else
        guard let playbackContext else {
            return AnyView(EmptyView())
        }
        return
            AnyView(
                Section {
                    playerRow(isPlaying: nowPlaying.isPlaying)
                        .listRowInsets(EdgeInsets(top: 6, leading: 10, bottom: 8, trailing: 8))
                        .transition(.opacity)
                }
            )
        #endif
    }

    /// Identity of the current playback context (nil when stopped). Used to refresh `retainedContext`.
    private var playbackContextKey: String? {
        guard let pc = playbackContext else { return nil }
        return "\(pc.surah.id):\(pc.ayahNumber):\(pc.isPlaying)"
    }

    private var playbackContext: PlaybackContext? {
        guard
            let surahNumber = nowPlaying.currentSurahNumber,
            let surah = quranPlayer.quranData.quran.first(where: { $0.id == surahNumber }),
            nowPlaying.isPlaying || nowPlaying.isPaused || nowPlaying.isStarting
        else {
            return nil
        }

        return PlaybackContext(
            surah: surah,
            // In the reader's own count, which every door this opens takes (2026-12-26).
            ayahNumber: nowPlaying.readerAyahNumber ?? 1,
            isPlaying: nowPlaying.isPlaying
        )
    }

    private var bookmarkIndex: Int? {
        let surah = nowPlaying.currentSurahNumber ?? 1
        let ayah = nowPlaying.currentAyahNumber ?? 1
        return settings.bookmarkIndex(surah: surah, ayah: ayah)
    }

    private var bookmark: BookmarkedAyah? {
        settings.bookmarkedAyah(surah: nowPlaying.currentSurahNumber ?? 1, ayah: nowPlaying.currentAyahNumber ?? 1)
    }

    private var isBookmarkedHere: Bool {
        bookmarkIndex != nil
    }

    private var currentNote: String {
        settings.bookmarkNoteText(surah: nowPlaying.currentSurahNumber ?? 1, ayah: nowPlaying.currentAyahNumber ?? 1)
    }

    @ViewBuilder
    private func destinationView(for context: PlaybackContext) -> some View {
        if nowPlaying.isPlayingSurah {
            SurahView(surah: context.surah)
        } else {
            SurahView(surah: context.surah, ayah: context.ayahNumber)
        }
    }

    @ViewBuilder
    private func transportButtons(isPlaying: Bool) -> some View {
        // Skip (previous/next ayah or surah) is the smaller control so the ±10s seek can be the prominent one.
        Image(systemName: "backward.fill")
            .font(.body)
            .foregroundColor(settings.accentColor.color)
            .contentShape(Rectangle())
            .onTapGesture {
                settings.hapticFeedback()
                quranPlayer.skipBackward()
            }

        #if os(iOS)
        // Fine seek (±10s) is the emphasized control in the in-app player, for both surah and ayah playback.
        Image(systemName: "gobackward.10")
            .font(.title3)
            .foregroundColor(settings.accentColor.color)
            .contentShape(Rectangle())
            .onTapGesture {
                settings.hapticFeedback()
                quranPlayer.seek(by: -10)
            }

        playPauseButton(isPlaying: isPlaying, font: .title)
        #else
        Image(systemName: isPlaying ? "pause.fill" : "play.fill")
            .font(.system(size: 26))
            .foregroundColor(settings.accentColor.color)
            .contentShape(Rectangle())
            .onTapGesture {
                settings.hapticFeedback()
                isPlaying ? quranPlayer.pause() : quranPlayer.resume()
            }
        #endif

        #if os(iOS)
        Image(systemName: "goforward.10")
            .font(.title3)
            .foregroundColor(settings.accentColor.color)
            .contentShape(Rectangle())
            .onTapGesture {
                settings.hapticFeedback()
                quranPlayer.seek(by: 10)
            }
        #endif

        Image(systemName: "forward.fill")
            .font(.body)
            .foregroundColor(settings.accentColor.color)
            .contentShape(Rectangle())
            .onTapGesture {
                settings.hapticFeedback()
                quranPlayer.skipForward()
            }
    }

    /// Big-player transport row with the live progress bar on top and the elapsed/duration times sharing the
    /// same line as the controls (saves vertical space vs. a separate progress block). Polls on a timeline.
    @ViewBuilder
    private func transportRowWithProgress(isPlaying: Bool) -> some View {
        // Half-second cadence only while audio actually advances. The card persists across pause, and
        // the periodic timeline kept redrawing this subtree twice a second over a frozen progress bar;
        // paused, one lazy tick keeps it alive, and the play/pause @Published change re-renders (and
        // re-schedules) immediately on resume.
        PlaybackClock(isPlaying: isPlaying) {
            // The observer-fed playhead, never `currentTime()`: that call waits on the item's MediaToolbox
            // lock, and this tick stalled the main thread 5-13 s while a stream started or a seek landed
            // (sampled, 2026-10-13; see `QuranPlayer.lastKnownSeconds`).
            let elapsed = quranPlayer.lastKnownSeconds
            let rawTotal = CMTimeGetSeconds(quranPlayer.player?.currentItem?.duration ?? .zero)
            let total = (rawTotal.isFinite && rawTotal > 0) ? rawTotal : 0
            let playedElapsed = elapsed.isFinite ? max(0, elapsed) : 0
            // While the scrubber is held the time follows the finger, not the recitation.
            let safeElapsed = scrubFraction.map { $0 * total } ?? playedElapsed

            VStack(spacing: 6) {
                // The bar's slot stays while the item has no duration yet (an ayah still loading, the
                // hand-off between two), as the bar's empty track. Dropping it made the card 9 pt
                // shorter on a value no view observes (it is polled from the item here), and the page
                // reader freezes the card's band at the height it first measures: frozen without the
                // bar, the bar's return squeezed the title and reciter to half their size (2026-11-21).
                if total > 0 {
                    scrubber(elapsed: playedElapsed, total: total)
                } else {
                    Capsule()
                        .fill(settings.accentColor.color.opacity(0.22))
                        .frame(height: 3)
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
                }

                // This row must never be wider than the card it sits in. Two rigid 40 pt time labels,
                // two spacers with their default minimum, and 18 pt between five icons added up to a
                // minimum width of ~323 pt, and a phone's reader offers this card 314: the row pushed
                // the WHOLE reader out to 411 pt on a 402 pt screen (measured 2026-09-21). The page
                // reader then composed every page 9 pt wider than the screen, every cached render
                // missed (the width is in the cache key), and expanding the player, and stopping
                // playback while expanded, both showed the spinner over a page that was just there.
                // Flexible everything: the labels shrink to their text, the spacers to nothing.
                HStack(spacing: 8) {
                    Text(total > 0 ? Self.formatMMSS(safeElapsed).localizedDigits : "")
                        .frame(minWidth: 0, idealWidth: 40, maxWidth: 40, alignment: .leading)

                    Spacer(minLength: 0)

                    HStack(spacing: 14) {
                        transportButtons(isPlaying: isPlaying)
                    }

                    Spacer(minLength: 0)

                    Text(total > 0 ? Self.formatMMSS(total).localizedDigits : "")
                        .frame(minWidth: 0, idealWidth: 40, maxWidth: 40, alignment: .trailing)
                }
                .font(.caption2)
                .foregroundColor(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                // Past this the buttons, big already, took the times' room and left "0(" of each. The name over
                // them grows on.
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            }
            // Media transport never mirrors: rewind stays left of play, the bar fills left to right,
            // elapsed time on the left (the Arabic interface flipped all of it).
            .environment(\.layoutDirection, .leftToRight)
            // The progress bar / times tick every 0.5s and on play/resume. Opt this subtree out of any
            // implicit animation inherited from the player card so the bar jumps to its position instead of
            // easing - otherwise resuming (and each tick) shows a weird sliding/lurching animation.
            .transaction { $0.animation = nil }
        }
    }

    /// The big player's progress bar, which takes a finger (Abu, 2026-10-11: "make the progress view
    /// scrollable for playing view"). It seeks when let go, and holds the spot it was let go at until the
    /// seek lands, so the bar never jumps back to the old position for a tick (`PlaybackScrubber`).
    @ViewBuilder
    private func scrubber(elapsed: Double, total: Double) -> some View {
        #if os(iOS)
        PlaybackScrubber(
            fraction: elapsed / total,
            total: total,
            color: settings.accentColor.color,
            shownFraction: $scrubFraction
        ) { seconds, landed in
            quranPlayer.seek(toSeconds: seconds, completion: landed)
        }
        #else
        // The watch's card has no big player to scrub; the bar only shows where the recitation is.
        TinyProgressBar(fraction: elapsed / total, color: settings.accentColor.color)
        #endif
    }

    private static func formatMMSS(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded()))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%02d:%02d", m, s)
    }

    #if DEBUG
    /// See `debugRangeSheetWanted`. The reader's bar only (`onOpenPlayback`): the Quran root's bar
    /// mounts too, behind the pushed reader, and a sheet raised from a host that is not on screen
    /// never presents (and the once-flag would then be spent on it).
    private func debugOpenRangeSheetIfWanted() {
        guard Self.debugRangeSheetWanted, !Self.debugRangeSheetOpened, onOpenPlayback != nil,
              nowPlaying.isPlayingCustomRange else { return }
        Self.debugRangeSheetOpened = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { showRangeAyahs = true }
    }
    #endif

    /// A range set to repeat forever (`QuranPlayer.infiniteRepeat`): its counts are per pass.
    private var customRangeLoops: Bool {
        nowPlaying.customRangeRepeatSection == QuranPlayer.infiniteRepeat
    }

    /// Whether the range repeats at all: each ayah more than once, or the section more than once
    /// (forever included). Without repeats the counts line says nothing ("Ayah 1/1 · Section 1/1").
    private var customRangeRepeats: Bool { Self.rangeRepeats(nowPlaying) }

    private static func rangeRepeats(_ nowPlaying: NowPlayingState) -> Bool {
        nowPlaying.customRangeRepeatPerAyah > 1 || nowPlaying.customRangeRepeatSection > 1
    }

    /// "Ayahs 1–10 · 3/30": the range, and which play of the whole run this is. A range that runs into
    /// later surahs names both ends: "18:75–19:98 · 3/300".
    private func customRangeLineOne(start: Int, end: Int) -> String {
        let current = nowPlaying.customRangeCurrentIndex ?? 1
        let section = customRangeLoops ? 1 : nowPlaying.customRangeRepeatSection
        let total = nowPlaying.customRangeTotalItems
            ?? max(1, (end - start + 1) * nowPlaying.customRangeRepeatPerAyah * section)
        if let startSurah = nowPlaying.customRangeStartSurahNumber,
           let endSurah = nowPlaying.customRangeEndSurahNumber, startSurah != endSurah {
            return "\(startSurah):\(start)\u{2013}\(endSurah):\(end) \u{00B7} \(current)/\(total)"
        }
        return String(localized: "Ayahs \(start)\u{2013}\(end) \u{00B7} \(current)/\(total)")
    }

    /// "Ayah 1/3 · Section 1/∞": the repeat counts.
    private func customRangeLineTwo() -> String {
        let ayahProgress = nowPlaying.customRangeCurrentRepeatWithinAyah ?? 1
        let ayahTotal = max(1, nowPlaying.customRangeRepeatPerAyah)
        let sectionProgress = nowPlaying.customRangeRepeatSectionIndex ?? 1
        let sectionTotal = customRangeLoops ? "\u{221E}" : "\(max(1, nowPlaying.customRangeRepeatSection))"
        return String(localized: "Ayah \(ayahProgress)/\(ayahTotal) · Section \(sectionProgress)/\(sectionTotal.localizedDigits)")
    }

    /// The lines the title block stacks, which are what set the card's height: the title, the reciter,
    /// a custom range's range line, and (the Watch's card only) that range's repeat counts.
    ///
    /// The page reader holds the card's band at the height it measured (`MushafReader.playerBand`) and
    /// measures again when this changes. Until 2026-11-21 nothing did: a range started over a recitation
    /// already playing (cached audio, so the bar never went down in between) put four lines into the
    /// two-line card's height, and every line allowed to shrink did, the title to half its size.
    struct TitleLines: Equatable {
        var title = false
        var reciter = false
        var range = false
        /// The range repeats: folded into the range line, or a line of its own on the Watch.
        var repeats = false
    }

    /// `TitleLines` for the state the card draws. The title mirrors `displayTitle`.
    static func titleLines(_ nowPlaying: NowPlayingState) -> TitleLines {
        let range = nowPlaying.isPlayingCustomRange
            && nowPlaying.customRangeStartAyah != nil && nowPlaying.customRangeEndAyah != nil
        let rangeTitle = nowPlaying.isPlayingCustomRange
            && nowPlaying.currentSurahNumber != nil && nowPlaying.currentAyahNumber != nil
        return TitleLines(
            title: rangeTitle || nowPlaying.nowPlayingTitle != nil || nowPlaying.isStarting,
            reciter: nowPlaying.nowPlayingReciter != nil || nowPlaying.isStarting,
            range: range,
            repeats: range && rangeRepeats(nowPlaying)
        )
    }

    /// For a custom range, keep the top title short (just "Name S:A") since the per-ayah/section detail
    /// shows on its own lines below. Other playback uses the full now-playing title.
    private var displayTitle: String? {
        if nowPlaying.isPlayingCustomRange,
           let surahNumber = nowPlaying.currentSurahNumber,
           let ayahNumber = nowPlaying.currentAyahNumber,
           let surah = quranPlayer.quranData.quran.first(where: { $0.id == surahNumber }) {
            return "\(surah.displayName) \(surahNumber):\(ayahNumber)"
        }
        #if os(iOS)
        if nowPlaying.isStarting { return startingTitle }
        #endif
        return nowPlaying.nowPlayingTitle
    }

    #if os(iOS)
    /// What was asked for, by name, while it loads: the player writes its own title once there is something to hear,
    /// and until then still holds the last one's.
    private var startingTitle: String? {
        guard let number = nowPlaying.currentSurahNumber,
              let surah = quranPlayer.quranData.quran.first(where: { $0.id == number }) else { return nil }
        guard let ayah = nowPlaying.currentAyahNumber else { return String(localized: "Surah \(number): \(surah.displayName)") }
        return "\(surah.displayName) \(number):\(ayah)"
    }
    #endif

    #if os(iOS)
    /// A bar one row tall: folded, or the wide reader's.
    private var isOneRow: Bool { singleRow || !isExpanded }

    /// The room each card control takes at its end of a one-row bar, and its touch target at both sizes.
    private static let cardControl: CGFloat = 40

    private func cardControlLabel(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.footnote.weight(.semibold))
            .foregroundColor(.secondary)
            .frame(width: Self.cardControl, height: Self.cardControl)
            .contentShape(Rectangle())
    }

    /// Leading button that stops playback and dismisses the bar, mirroring the size button opposite
    /// it (Abu, 2026-10-07: "top left should be quit button"). Same action as the context menu's "Stop
    /// Playing", including the deferred `stop()`: this bar is the button's own host, so tearing it down
    /// synchronously inside the action cancels the action before it runs.
    private var quitButton: some View {
        Button {
            settings.hapticFeedback()
            DispatchQueue.main.async { quranPlayer.stop() }
        } label: {
            cardControlLabel("xmark")
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Stop playing")
    }

    /// Trailing button that folds the player to one row and opens it again.
    private var expandToggleButton: some View {
        Button {
            settings.hapticFeedback()
            // Toggle WITHOUT a global withAnimation. A global transaction animated the whole enclosing
            // List, which squished the ayah/surah rows and scrolled the Quran list back to the top. The
            // collapsed<->expanded size change is animated locally by `.animation(value: isExpanded)` on
            // playerRow, so only this card animates.
            settings.nowPlayingExpanded.toggle()
        } label: {
            cardControlLabel(isExpanded ? "chevron.down" : "chevron.up")
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isExpanded ? "Collapse player" : "Expand player")
        .accessibilityIdentifier("nowPlayingSize")
    }

    /// Play or pause, and a turning mark in its place while there is nothing to hear yet.
    private func playPauseButton(isPlaying: Bool, font: Font) -> some View {
        PlayPauseMark(isPlaying: isPlaying, isLoading: nowPlaying.isLoading, isStarting: nowPlaying.isStarting,
                      font: font, color: settings.accentColor.color)
            .contentShape(Rectangle())
            .onTapGesture {
                // Nothing to pause yet: the ✕ is the way out.
                guard !nowPlaying.isStarting else { return }
                settings.hapticFeedback()
                // No withAnimation: wrapping play/pause in an animation transaction made the glass card
                // briefly flash a black backing behind the (expanded) player. The icon swap alone needs
                // no animation, and isPlaying||isPaused stays true across pause/resume so nothing else moves.
                isPlaying ? quranPlayer.pause() : quranPlayer.resume()
            }
    }
    #endif

    @ViewBuilder
    private func playerRow(isPlaying: Bool) -> some View {
        #if os(iOS)
        Group {
            if isExpanded && singleRow {
                singleRowExpandedPlayer(isPlaying: isPlaying)
            } else if isExpanded {
                expandedPlayerRow(isPlaying: isPlaying)
            } else {
                collapsedPlayerRow(isPlaying: isPlaying)
            }
        }
        .transition(.opacity)
        // No `.animation(value: isPlaying || isPaused)` here: the appearance/disappearance of the player on
        // start/stop is already animated by the enclosing inset (`nowPlayingInset`), and a second animation
        // at this level fought with it - producing the weird morph when resuming and when playback ended.
        // Animate only the collapsed<->expanded size change locally, from this single source. The expand button
        // no longer wraps the toggle in a global `withAnimation` (that animated the whole List - squishing
        // rows and resetting the Quran scroll), so there's no longer a second animation to fight with.
        // No animation at all under a host-driven size (`expandedOverride`): see `isExpanded`.
        .animation(expandedOverride == nil ? .easeInOut : nil, value: isExpanded)
        #else
        // What is playing and who recites it, the close button across from them, the transport under
        // both: the card says what it is without a header over it.
        VStack(spacing: 5) {
            HStack(alignment: .top, spacing: 6) {
                VStack(alignment: .leading, spacing: 0) {
                    titleBlock(expanded: false)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                stopButton
            }

            HStack(spacing: 30) {
                transportButtons(isPlaying: isPlaying)
            }
            .environment(\.layoutDirection, .leftToRight)
        }
        .transition(.opacity)
        .animation(.easeInOut, value: nowPlaying.isPlaying)
        #endif
    }

    #if os(iOS)
    /// Big player: centered title, then a transport row with the progress bar on top and the times inline.
    private func expandedPlayerRow(isPlaying: Bool) -> some View {
        VStack(spacing: 8) {
            VStack(alignment: .center, spacing: 1) {
                titleBlock(expanded: true)
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .multilineTextAlignment(.center)
            // Horizontal inset keeps the centered title clear of the two card controls.
            .padding(.horizontal, 30)

            // Under a host-driven size (`expandedOverride`) the progress row stays through the card's
            // fade-out: the page reader removes the card's room only once it has faded, and dropping
            // this row the moment playback ends made the card 9 pt shorter mid-fade, which moved the
            // page under it and taught the reader a band it never rests at (2026-10-11).
            if nowPlaying.isPlaying || nowPlaying.isPaused || nowPlaying.isStarting || expandedOverride != nil {
                transportRowWithProgress(isPlaying: isPlaying)
            } else {
                HStack(spacing: 14) {
                    transportButtons(isPlaying: isPlaying)
                }
                .environment(\.layoutDirection, .leftToRight)
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 12)
    }

    /// The big player as ONE row (`singleRow`): the title leading, the progress bar with its times in
    /// the middle, the whole transport trailing (Abu, 2026-09-29: "should be all horizontal and take up
    /// both sides" under the two-page spread).
    private func singleRowExpandedPlayer(isPlaying: Bool) -> some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 1) {
                titleBlock(expanded: true)
            }
            .frame(minWidth: 120, maxWidth: .infinity, alignment: .leading)
            // Clearance for the leading quit button, mirroring the trailing clearance on the controls.
            .padding(.leading, 30)

            // Kept through a host-driven fade-out, as in `expandedPlayerRow`.
            if nowPlaying.isPlaying || nowPlaying.isPaused || expandedOverride != nil {
                inlineProgress(isPlaying: isPlaying)
                    .frame(minWidth: 120, maxWidth: .infinity)
            }

            HStack(spacing: 14) {
                transportButtons(isPlaying: isPlaying)
            }
            .environment(\.layoutDirection, .leftToRight)
            .fixedSize()
            // Clearance for the expand button, as on the small player.
            .padding(.trailing, 30)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
    }

    /// The elapsed time, the progress bar and the duration on one line, for the one-row big player.
    /// The same timeline and cadence as `transportRowWithProgress`.
    private func inlineProgress(isPlaying: Bool) -> some View {
        PlaybackClock(isPlaying: isPlaying) {
            // The observer-fed playhead, never `currentTime()`: that call waits on the item's MediaToolbox
            // lock, and this tick stalled the main thread 5-13 s while a stream started or a seek landed
            // (sampled, 2026-10-13; see `QuranPlayer.lastKnownSeconds`).
            let elapsed = quranPlayer.lastKnownSeconds
            let rawTotal = CMTimeGetSeconds(quranPlayer.player?.currentItem?.duration ?? .zero)
            let total = (rawTotal.isFinite && rawTotal > 0) ? rawTotal : 0
            let playedElapsed = elapsed.isFinite ? max(0, elapsed) : 0
            let safeElapsed = scrubFraction.map { $0 * total } ?? playedElapsed

            HStack(spacing: 8) {
                Text(total > 0 ? Self.formatMMSS(safeElapsed).localizedDigits : "")
                    .frame(minWidth: 0, idealWidth: 40, maxWidth: 48, alignment: .trailing)

                if total > 0 {
                    scrubber(elapsed: playedElapsed, total: total)
                } else {
                    TinyProgressBar(fraction: 0, color: settings.accentColor.color)
                }

                Text(total > 0 ? Self.formatMMSS(total).localizedDigits : "")
                    .frame(minWidth: 0, idealWidth: 40, maxWidth: 48, alignment: .leading)
            }
            // A scrubber, like the transport beside it, never mirrors.
            .environment(\.layoutDirection, .leftToRight)
            .font(.caption2)
            .monospacedDigit()
            .foregroundColor(.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            // Jumps to each tick, never eases (see `transportRowWithProgress`).
            .transaction { $0.animation = nil }
        }
    }

    /// Folded: the least the player can be and still be one, a slim row with what is playing, play or pause, and how
    /// far along it is as a hairline under them. A tap on the name opens it again; previous, next and the 10 second
    /// steps are in its hold menu.
    private func collapsedPlayerRow(isPlaying: Bool) -> some View {
        HStack(spacing: 4) {
            collapsedTitle
                .frame(maxWidth: .infinity, minHeight: Self.cardControl, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture {
                    settings.hapticFeedback()
                    settings.nowPlayingExpanded = true
                }

            speedMark(expanded: false)

            playPauseButton(isPlaying: isPlaying, font: .title3)
                .frame(width: 44, height: Self.cardControl)
        }
        .padding(.horizontal, Self.cardControl)
        .overlay(alignment: .bottom) {
            collapsedProgress(isPlaying: isPlaying)
                .padding(.horizontal, 20)
        }
    }

    /// The name, and after it whoever recites, or where a range has got to, when the row has room for both.
    private var collapsedTitle: some View {
        let title = Text((displayTitle ?? "").localizedDigits)
            .font(.subheadline.weight(.semibold))
            .foregroundColor(.primary)
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                title.fixedSize()
                if let beside = collapsedDetail {
                    Text(beside)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize()
                }
            }
            title.minimumScaleFactor(0.7)
        }
        .lineLimit(1)
    }

    private var collapsedDetail: String? {
        if nowPlaying.isStarting { return String(localized: "Loading…") }
        if Self.titleLines(nowPlaying).range,
           let current = nowPlaying.customRangeCurrentIndex, let total = nowPlaying.customRangeTotalItems {
            return "\(current)/\(total)".localizedDigits
        }
        return nowPlaying.nowPlayingReciter
    }

    private func collapsedProgress(isPlaying: Bool) -> some View {
        PlaybackClock(isPlaying: isPlaying) {
            // The observer-fed playhead, never `currentTime()` (see `transportRowWithProgress`).
            let elapsed = quranPlayer.lastKnownSeconds
            let total = CMTimeGetSeconds(quranPlayer.player?.currentItem?.duration ?? .zero)
            let known = total.isFinite && total > 0 && elapsed.isFinite && !nowPlaying.isStarting
            Capsule()
                .fill(settings.accentColor.color)
                .frame(height: 2)
                .scaleEffect(x: known ? min(1, max(0, elapsed / total)) : 0, anchor: .leading)
                .background(Capsule().fill(settings.accentColor.color.opacity(0.18)))
                .environment(\.layoutDirection, .leftToRight)
                .transaction { $0.animation = nil }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
    #endif

    @ViewBuilder
    private func titleBlock(expanded: Bool) -> some View {
        // The short "Name S:A" title. The big player used to mirror Control Center's full
        // title, which for a range packs "(Ayah 1/3) (Sec 1/2)" into the bold headline over a caption
        // reciter: the detail was the biggest thing on the card and the reciter the smallest (Abu,
        // 2026-10-19: "reciter is small but the range is big"). The detail now sits under the reciter
        // at the reciter's size, as the small player always drew it, and opens the range sheet.
        if let title = displayTitle {
            Text(title.localizedDigits)
                .foregroundColor(.primary)
                #if os(iOS)
                .font(.headline.bold())
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                #else
                .font(.system(.body, design: .rounded).weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                #endif
        }

        if let reciter = reciterLine {
            #if os(iOS)
            // The speed rides the reciter line: how it is being recited sits beside who recites it.
            HStack(spacing: 6) {
                Text(reciter)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)

                speedMark(expanded: expanded)
            }
            #else
            Text(reciter)
                .font(.footnote)
                .foregroundColor(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            #endif
        }

        // Custom range: the "Ayahs 1–10 · 3/30" line under the reciter, opening the range
        // sheet. The player folds the repeat counts into it (it has the width); the Watch's card
        // keeps them on their own line, and only while something repeats. Drawn from `titleLines`,
        // the account the page reader sizes the card's band by, so the two cannot disagree.
        let lines = Self.titleLines(nowPlaying)
        if lines.range,
           let start = nowPlaying.customRangeStartAyah,
           let end = nowPlaying.customRangeEndAyah {
            let lineOne = customRangeLineOne(start: start, end: end)
            rangeLine(expanded && lines.repeats ? lineOne + " \u{00B7} " + customRangeLineTwo() : lineOne)

            if !expanded, lines.repeats {
                Text(customRangeLineTwo())
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
        }
    }

    /// Who recites, or that it is still loading.
    private var reciterLine: String? {
        #if os(iOS)
        if nowPlaying.isStarting { return String(localized: "Loading…") }
        #endif
        return nowPlaying.nowPlayingReciter
    }

    #if os(iOS)
    /// The recitation speed beside the reciter (RecitationSpeed.swift).
    ///
    /// On the big player it is always there, and it is a control. The chip drawn here only holds
    /// the place: it is hidden, and reports where it is. The one that shows is the label of the menu
    /// `speedMenu(over:)` lays over that spot from OUTSIDE the bar's own button, the way the two
    /// corner buttons sit, so a tap on it opens the speeds and never reaches the bar. Folded, the
    /// player shows the chip only for a speed that is not 1×, and there it is a read-out: the hold
    /// menu's Speed row changes it.
    @ViewBuilder
    private func speedMark(expanded: Bool) -> some View {
        let speed = RecitationSpeed.nearest(to: settings.recitationSpeed)
        if expanded {
            RecitationSpeedChip(speed: speed, accent: settings.accentColor.color)
                .hidden()
                .anchorPreference(key: RecitationSpeedChipBounds.self, value: .bounds) { $0 }
        } else if speed != RecitationSpeed.normal {
            RecitationSpeedChip(speed: speed, accent: settings.accentColor.color)
                .accessibilityLabel("Recitation speed, \(RecitationSpeed.label(speed).localizedDigits)")
        }
    }

    /// How far the speed menu's touch target rises above its chip (`speedMenu`).
    private static let speedTargetRise: CGFloat = 14

    /// The big player's speed menu, drawn over the place `speedMark` holds. Its touch target is
    /// larger than the 13 pt line the chip sits on, and comes out of the air around the chip, not
    /// out of the layout: the card keeps its height, which the page reader's fitted page depends on.
    /// The extra height is all ABOVE the chip. The scrubber's touch band starts right under the
    /// reciter line, and a target that reached down into it opened the speeds for a touch meant
    /// to seek.
    @ViewBuilder
    private func speedMenu(over anchor: Anchor<CGRect>?) -> some View {
        if let anchor {
            GeometryReader { proxy in
                let chip = proxy[anchor]
                let speed = RecitationSpeed.nearest(to: settings.recitationSpeed)
                // The anchor answers in left-origin points whatever the interface's direction, and
                // `position` counts from the right under Arabic or Urdu: unmirrored, the menu sat on
                // the reciter's name, the chip's mirror image across the card.
                let centre = layoutDirection == .rightToLeft ? proxy.size.width - chip.midX : chip.midX
                Menu {
                    RecitationSpeedPicker()
                } label: {
                    RecitationSpeedChip(speed: speed, accent: settings.accentColor.color)
                        .frame(width: chip.width + 16, height: chip.height + Self.speedTargetRise, alignment: .bottom)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Recitation speed")
                .accessibilityValue(RecitationSpeed.label(speed).localizedDigits)
                .position(x: centre, y: chip.midY - Self.speedTargetRise / 2)
            }
        }
    }
    #endif

    /// The range line, which opens the range sheet on iOS. A tap gesture, not a Button: the block sits
    /// inside the bar's own NavigationLink / Button, where the transport icons already take their taps
    /// the same way. The watch has no sheet, so there it is the plain caption.
    @ViewBuilder
    private func rangeLine(_ text: String) -> some View {
        #if os(iOS)
        HStack(spacing: 3) {
            Text(text)
            Image(systemName: "chevron.forward")
                .font(.system(size: 8, weight: .bold))
        }
        .font(.caption2.weight(.medium))
        .foregroundColor(settings.accentColor.color)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .contentShape(Rectangle())
        .onTapGesture {
            settings.hapticFeedback()
            showRangeAyahs = true
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Range ayahs, \(text)")
        #else
        Text(text)
            .font(.caption2)
            .foregroundColor(.secondary)
            .lineLimit(1)
        #endif
    }

    private var stopButton: some View {
        Button {
            settings.hapticFeedback()
            // No withAnimation: the player's disappearance is animated by the view's own `.animation(value:)`.
            quranPlayer.stop()
        } label: {
            Image(systemName: "xmark.circle.fill")
                #if os(watchOS)
                .font(.system(size: 20))
                .symbolRenderingMode(.hierarchical)
                // A finger's target, without the card growing for it.
                .padding(6)
                .contentShape(Rectangle())
                .padding(-6)
                #else
                .imageScale(.large)
                #endif
        }
        #if os(watchOS)
        // The row has other controls: a plain List button would take the whole row's tap.
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        #endif
        // On the phone too: the name was the Watch's alone, and VoiceOver read the phone's as
        // the symbol's name (2026-12-25).
        .accessibilityLabel("Stop Playing")
        .tint(.secondary)
    }

    /// The playing ayah as the reader numbers it, which is how a bookmark is kept: the player counts by Hafs.
    /// Nil while a whole surah plays, which names no ayah. Until 2026-12-25 that case read as ayah 1, so
    /// "Bookmark Ayah" ten minutes into Ya-Sin saved 36:1, or offered to remove 36:1's bookmark.
    private var playingReaderAyah: Int? {
        guard let surah = nowPlaying.currentSurahNumber, let ayah = nowPlaying.currentAyahNumber else { return nil }
        return QiraahComparison.readerNumber(forHafs: ayah, surahID: surah)
    }

    /// Previous, the ±10s seek pair and next, as a palette-style row of the folded player's context menu.
    ///
    /// Folded only: the open player already shows all four inline. The slim row has room for play and pause,
    /// and long-pressing is how you reach the rest. Calls the player's own API, as the open player's row does.
    @ViewBuilder
    private var seekControlGroup: some View {
        // iOS-only: watchOS has no `ControlGroup` at all, and no context menu on this bar either.
        #if os(iOS)
        if #available(iOS 16.4, *) {
            ControlGroup {
                skipButton(forward: false)
                seekButton(by: -10)
                seekButton(by: 10)
                skipButton(forward: true)
            }
            .controlGroupStyle(.compactMenu)
        } else {
            // Pre-16.4 has no compact/palette control group; the same actions as ordinary menu rows.
            skipButton(forward: false)
            seekButton(by: -10)
            seekButton(by: 10)
            skipButton(forward: true)
        }
        #endif
    }

    private func skipButton(forward: Bool) -> some View {
        Button {
            settings.hapticFeedback()
            forward ? quranPlayer.skipForward() : quranPlayer.skipBackward()
        } label: {
            Label(forward ? "Next" : "Previous", systemImage: forward ? "forward.fill" : "backward.fill")
        }
    }

    private func seekButton(by seconds: Double) -> some View {
        Button {
            settings.hapticFeedback()
            quranPlayer.seek(by: seconds)
        } label: {
            Label(
                seconds < 0 ? String(localized: "Back 10 Seconds").localizedDigits : String(localized: "Forward 10 Seconds").localizedDigits,
                systemImage: seconds < 0 ? "gobackward.10" : "goforward.10"
            )
        }
    }

    @ViewBuilder
    private func contextMenu(for context: PlaybackContext) -> some View {
        let isFavorite = settings.isSurahFavorite(surah: context.surah.id)
        // Taken once, as the menu is built: the tick and the tap are then for the same ayah, even if the
        // reciter has moved on to the next one by the time the row is tapped.
        let bookmarkAyah = playingReaderAyah
        let isBookmarked = bookmarkAyah.map { settings.isBookmarked(surah: context.surah.id, ayah: $0) } ?? false

        Button(role: .destructive) {
            settings.hapticFeedback()
            // Defer stop so the menu action fully completes before this bar (the menu's host) is removed - 
            // removing it synchronously inside the action cancelled the stop.
            DispatchQueue.main.async { quranPlayer.stop() }
        } label: {
            Label("Stop Playing", systemImage: "xmark.circle.fill")
        }

        Divider()

        // The range sheet's second door (the first is the range line on the card itself).
        if nowPlaying.isPlayingCustomRange {
            Button {
                settings.hapticFeedback()
                showRangeAyahs = true
            } label: {
                Label("Range Ayahs", systemImage: "list.number")
            }

            Divider()
        }

        #if os(iOS)
        // The speed, in both sizes: folded there is no chip to tap, and here the open one's
        // choice is a hold away too.
        Menu {
            RecitationSpeedPicker()
        } label: {
            Label("Speed", systemImage: "speedometer")
        }
        #endif

        Button {
            settings.hapticFeedback()
            quranPlayer.playSurah(surahNumber: context.surah.id, surahName: context.surah.nameTransliteration)
        } label: {
            Label("Play from Beginning", systemImage: "memories")
        }

        Button {
            settings.hapticFeedback()
            quranPlayer.addSurahToQueue(surahNumber: context.surah.id, surahName: context.surah.nameTransliteration)
        } label: {
            Label("Add Current Surah to Queue", systemImage: "text.line.last.and.arrowtriangle.forward")
        }

        if !nowPlaying.surahQueue.isEmpty {
            Button(role: .destructive) {
                settings.hapticFeedback()
                confirmClearQueue = true
            } label: {
                Label("Clear Queue (\(nowPlaying.surahQueue.count))", systemImage: "text.badge.xmark")
            }
        }

        Divider()

        #if os(iOS)
        if let bookmarkAyah {
            // One is the surah's and one the ayah's, so each says which.
            MenuRow {
                MenuRowToggle(String(localized: "Favorite Surah"), systemImage: isFavorite ? "star.fill" : "star",
                              isOn: isFavorite, columns: 2) {
                    settings.toggleSurahFavoriteOrConfirm(surah: context.surah.id)
                }
                MenuRowToggle(String(localized: "Bookmark Ayah"), systemImage: isBookmarked ? "bookmark.fill" : "bookmark",
                              isOn: isBookmarked, columns: 2) {
                    settings.toggleBookmarkOrConfirm(surah: context.surah.id, ayah: bookmarkAyah)
                }
            }
        } else {
            // A whole surah names no ayah to bookmark, and a row of buttons never holds one alone.
            Button(role: isFavorite ? .destructive : nil) {
                settings.hapticFeedback()
                settings.toggleSurahFavoriteOrConfirm(surah: context.surah.id)
            } label: {
                Label(
                    isFavorite ? "Unfavorite Surah" : "Favorite Surah",
                    systemImage: isFavorite ? "star.fill" : "star"
                )
            }
        }
        #else
        Button(role: isFavorite ? .destructive : nil) {
            settings.hapticFeedback()
            settings.toggleSurahFavoriteOrConfirm(surah: context.surah.id)
        } label: {
            Label(
                isFavorite ? "Unfavorite Surah" : "Favorite Surah",
                systemImage: isFavorite ? "star.fill" : "star"
            )
        }

        if let bookmarkAyah {
            Button(role: isBookmarked ? .destructive : nil) {
                settings.hapticFeedback()
                settings.toggleBookmarkOrConfirm(surah: context.surah.id, ayah: bookmarkAyah)
            } label: {
                Label(
                    isBookmarked ? "Unbookmark Ayah" : "Bookmark Ayah",
                    systemImage: isBookmarked ? "bookmark.fill" : "bookmark"
                )
            }
        }
        #endif

        #if os(iOS)
        // In a reader the play button is Stop while this bar is up, which takes Test Mode's usual home
        // (that button's menu) away until the recitation ends, so its rows ride here meanwhile. Only the
        // readers supply `onOpenPlayback`.
        if onOpenPlayback != nil {
            Divider()

            QuranTestModeMenuSection(
                settings: settings,
                available: !(settings.quranPageMode && settings.resolvedMushafPageLanguage.isPDF)
            )
        }
        #endif

        if quranView {
            Divider()

            Button {
                settings.hapticFeedback()
                searchText = ""
                scrollDown = context.surah.id
                self.endEditing()
            } label: {
                Label("Scroll To Surah", systemImage: "arrow.down.circle")
            }
        }

        // Last, nearest the thumb: folded there is no transport but play and pause, so these are the
        // rest of it. The open player already shows them inline and skips this.
        if !isExpanded {
            Divider()

            seekControlGroup
        }
    }
}

/// The big player's clock. A bar is mounted with every list, so several copies exist at once (the other tabs',
/// the list under a reader), and each ticked twice a second for as long as a recitation played, seen or not.
/// It ticks only where it can be seen: on another tab, under a pushed page or with the app in the background
/// it rests, and it starts again from the moment it returns (2026-12-26). Under a sheet it keeps going: a
/// sheet leaves the bar in sight.
private struct PlaybackClock<Content: View>: View {
    @Environment(\.appearance) private var appearance
    /// False until it appears: a bar put in while its tab is hidden never starts.
    @State private var isOnScreen = false
    /// From the app's own notifications, not the environment's scene phase: that one reads "background" for
    /// good inside a hosting controller made by hand, which would stop the clock there.
    @State private var isInBackground = false
    let isPlaying: Bool
    @ViewBuilder let content: () -> Content

    var body: some View {
        let ticks = isPlaying && isOnScreen && !isInBackground
        TimelineView(.periodic(from: .now, by: ticks ? (appearance.isReducedTier ? 1 : 0.5) : 3600)) { _ in
            content()
        }
        #if os(iOS)
        .onAppear {
            isOnScreen = true
            isInBackground = UIApplication.shared.applicationState == .background
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in isInBackground = true }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in isInBackground = false }
        #else
        .onAppear { isOnScreen = true }
        #endif
        .onDisappear { isOnScreen = false }
    }
}

#if os(iOS)
/// Play, pause, or a turning mark while there is nothing to hear. At once for something just asked for; for a stall
/// or the join between two ayahs only once it has lasted, so an ordinary recitation never blinks.
private struct PlayPauseMark: View {
    let isPlaying: Bool
    let isLoading: Bool
    let isStarting: Bool
    let font: Font
    let color: Color

    @State private var stalled = false

    var body: some View {
        let waits = isStarting || (isLoading && stalled)
        // The two symbols share one box, so nothing beside them moves for the swap.
        ZStack {
            Image(systemName: "pause.fill").hidden()
            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                .opacity(waits ? 0 : 1)
        }
        .font(font)
        .foregroundColor(color)
        .overlay {
            if waits { ProgressView().tint(color).accessibilityLabel("Loading…") }
        }
        .task(id: isLoading) {
            stalled = false
            guard isLoading else { return }
            try? await Task.sleep(nanoseconds: 300_000_000)
            if !Task.isCancelled { stalled = true }
        }
    }
}
#endif

struct PlaybackContext {
    let surah: Surah
    let ayahNumber: Int
    let isPlaying: Bool
}

#if os(iOS)
/// A progress bar you can drag or tap to seek: the big player's. It draws at `TinyProgressBar`'s 3 pt,
/// thickening with a knob while held, and takes its touches from a 24 pt band around the bar that adds
/// nothing to the layout: the card keeps its height, which the page reader's fitted page depends on.
///
/// While a finger is on it, and after it lets go until the seek lands, the bar shows that spot instead of
/// the playhead, and reports it through `shownFraction` for the elapsed time beside it. `onSeek` seeks to
/// the given seconds and calls back once the seek has landed. The bar always runs left to right, like the
/// times either side of it (the app's interface is English only).
struct PlaybackScrubber: View {
    let fraction: Double
    let total: Double
    let color: Color
    @Binding var shownFraction: Double?
    let onSeek: (Double, @escaping () -> Void) -> Void

    /// The finger's position while it drags. A `@GestureState`, so it resets on its own however the drag
    /// ends: lifted, or taken away by the card's long-press menu, an edge gesture, or the bar leaving the
    /// screen at an ayah hand-off. Held in plain state, a drag that was cancelled froze the bar.
    @GestureState private var dragFraction: Double?
    /// Where a released drag's seek is headed, until it lands.
    @State private var pendingFraction: Double?
    /// Numbers the seeks, so only the LATEST one's landing lets go of `pendingFraction`: an earlier seek
    /// landing during a second drag must not drop the bar back for a moment.
    @State private var seekCount = 0

    /// The invisible band around the 3 pt bar that answers to touch.
    private static let touchBand: CGFloat = 24

    private static let spokenTime: DateComponentsFormatter = {
        let formatter = DateComponentsFormatter()
        formatter.unitsStyle = .full
        formatter.allowedUnits = [.hour, .minute, .second]
        return formatter
    }()

    var body: some View {
        let shown = min(1, max(0, dragFraction ?? pendingFraction ?? fraction))
        let isDragging = dragFraction != nil
        let thickness: CGFloat = isDragging ? 6 : 3

        Capsule()
            .fill(color.opacity(0.22))
            .frame(height: 3)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .leading) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(color.opacity(0.22))
                            .frame(height: thickness)
                        Capsule()
                            .fill(color)
                            .frame(width: shown * geo.size.width, height: thickness)
                        if isDragging {
                            Circle()
                                .fill(color)
                                .frame(width: 12, height: 12)
                                .offset(x: shown * geo.size.width - 6)
                        }
                    }
                    .frame(height: geo.size.height)
                    // The band that takes the touches: grown to `touchBand`, given the gesture, then
                    // shrunk back, so it answers across 24 pt but is laid out at the bar's 3 pt.
                    .padding(.vertical, (Self.touchBand - 3) / 2)
                    .contentShape(Rectangle())
                    .gesture(scrub(width: geo.size.width))
                    .padding(.vertical, -(Self.touchBand - 3) / 2)
                }
            }
            .animation(.easeOut(duration: 0.15), value: isDragging)
            .environment(\.layoutDirection, .leftToRight)
            .onChange(of: dragFraction) { drag in shownFraction = drag ?? pendingFraction }
            .onChange(of: pendingFraction) { pending in shownFraction = dragFraction ?? pending }
            .onDisappear { shownFraction = nil }
            .accessibilityElement()
            .accessibilityLabel("Playback Position")
            .accessibilityValue(String(localized: "\(Self.spoken(shown * total)) of \(Self.spoken(total))"))
            .accessibilityAdjustableAction { direction in
                let step: Double = direction == .increment ? 10 : -10
                onSeek(min(total, max(0, shown * total + step))) {}
            }
    }

    private func scrub(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($dragFraction) { value, state, _ in
                state = position(of: value.location.x, width: width)
            }
            .onEnded { value in
                let landed = position(of: value.location.x, width: width)
                seekCount += 1
                let seek = seekCount
                pendingFraction = landed
                onSeek(landed * total) {
                    if seek == seekCount { pendingFraction = nil }
                }
            }
    }

    private func position(of x: CGFloat, width: CGFloat) -> Double {
        guard width > 0 else { return 0 }
        return min(1, max(0, Double(x / width)))
    }

    private static func spoken(_ seconds: Double) -> String {
        spokenTime.string(from: max(0, seconds.rounded())) ?? ""
    }
}
#endif

#if DEBUG
/// Real playback state for the canvas. The card renders from `QuranPlayer.shared.nowPlaying`, which in
/// a preview is the STOPPED snapshot - so an unseeded preview of this file shows an empty bar and tells
/// you nothing about the thing you are editing. `previewSeed` writes the slice the card reads, using a
/// real surah out of `QuranData.shared` so the Arabic name, the transliteration and the ayah count are
/// the shipped ones rather than invented strings.
private func seedNowPlaying(expanded: Bool,
                            playing: Bool = true,
                            ayah: Int = 5,
                            queue: Bool = false) -> Surah {
    let surah = AlIslamPreviewData.quranData.quran.first(where: { $0.id == 18 })
        ?? AlIslamPreviewData.surah
    AlIslamPreviewData.seedPersisted("nowPlayingExpanded", expanded)
    QuranPlayer.shared.nowPlaying.previewSeed { snapshot in
        snapshot.isPlaying = playing
        snapshot.isPaused = !playing
        snapshot.isLoading = false
        snapshot.currentSurahNumber = surah.id
        snapshot.currentAyahNumber = ayah
        snapshot.isPlayingSurah = true
        snapshot.nowPlayingTitle = "\(surah.nameTransliteration) \(surah.id):\(ayah)"
        snapshot.nowPlayingReciter = "Mishary Rashid Alafasy"
        snapshot.surahQueue = queue
            ? [SurahQueueItem(surahNumber: 36, surahName: "Ya-Sin"),
               SurahQueueItem(surahNumber: 55, surahName: "Ar-Rahman"),
               SurahQueueItem(surahNumber: 67, surahName: "Al-Mulk")]
            : []
    }
    // The bar only mounts under a list when playback is live.
    PlaybackVisibility.shared.update(live: playing)
    return surah
}

/// Both card controls at once, in the shapes that position them differently: the open card pins them to
/// its top corners over a centred title; the folded row and the wide one-row player centre them
/// vertically at the edges. Check in this preview that neither overlaps the title at its longest.
#Preview("Player - collapsed vs expanded") {
    let surah = seedNowPlaying(expanded: false)
    return AlIslamPreviewContainer(embedInNavigation: false) {
        ScrollView {
            VStack(spacing: 28) {
                Group {
                    Text("Collapsed - quit, title, play or pause, expand")
                    NowPlayingView(quranView: true)

                    Text("Expanded - transport, scrubber, both corner buttons")
                    NowPlayingView(quranView: true)
                        .onAppear { AlIslamPreviewData.seedPersisted("nowPlayingExpanded", true) }

                    Text("One row (wide page reader) - buttons centre at the edges")
                    NowPlayingView(quranView: false, singleRow: true)
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 24)
        }
        .overlay(alignment: .bottom) {
            Text("Now playing: \(surah.nameArabic) - \(surah.numberOfAyahs) ayahs")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}

/// Paused, and with a queue behind it: the title block and the transport both change, and the context
/// menu's "Clear the queue?" path only exists when `surahQueue` is non-empty.
#Preview("Player - paused with a queue") {
    _ = seedNowPlaying(expanded: true, playing: false, ayah: 12, queue: true)
    return AlIslamPreviewContainer(embedInNavigation: false) {
        NowPlayingView(quranView: true)
    }
}

/// The bar as every non-Quran tab actually gets it: installed by `PlaybackVisibility` as a bottom
/// safe-area inset UNDER a real List. This is the shape the 2026-10-07 inset-order fix was about - the
/// player must sit ABOVE a screen's own floating bottom bar, never beneath it.
///
/// iOS only: `SearchBar` and `adaptiveSafeArea` are both iOS-only, and the watch has no floating bar.
#if os(iOS)
#Preview("Player - over a list, with a search bar") {
    _ = seedNowPlaying(expanded: false)
    return AlIslamPreviewContainer {
        List {
            Section("A list under the player") {
                ForEach(AlIslamPreviewData.quranData.quran.prefix(12), id: \.id) { surah in
                    HStack {
                        Text("\(surah.id)").foregroundStyle(.secondary).monospacedDigit()
                        Text(surah.nameTransliteration)
                        Spacer()
                        Text(surah.nameArabic)
                    }
                }
            }
        }
        .navigationTitle("Inset order")
        .applyConditionalListStyle()
        .adaptiveSafeArea(edge: .bottom) {
            SearchBar(text: .constant(""))
                .padding(.horizontal, 24)
                .padding(.bottom, BottomBarCushion.standard)
        }
    }
}
#endif
#endif
