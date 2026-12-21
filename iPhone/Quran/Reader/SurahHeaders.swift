import SwiftUI

struct SurahsHeader: View {
    @ObservedObject var quranData = QuranData.shared

    @State private var randomSurah: Surah?

    var headerText: String
    /// The glyph leading the title; REVELATION ORDER passes its own.
    var icon: String

    init(text: String = String(localized: "SURAHS"), icon: String = "book.fill") {
        headerText = text
        self.icon = icon
    }

    var body: some View {
        HStack {
            SectionIconHeader(headerText, icon: icon)

            #if os(iOS)
            Spacer()

            goToSurah
            // The count pill sits left of the shuffle, the section-header family's order. Simple Mode
            // drops the count (CountPill hides itself) and the shuffle; Random Surah moves to the
            // tab's More menu.
            CountPill(count: quranData.quran.count)
            randomSurahLink
                .hiddenInSimple(.surahShuffle)
            #endif
        }
        .onAppear {
            if randomSurah == nil {
                randomSurah = quranData.quran.randomElement()
            }
        }
    }

    #if os(iOS)
    private var randomSurahLink: some View {
        NavigationLink {
            LazyDestination {
                Group {
                    if let randomSurah {
                        SurahView(surah: randomSurah)
                    } else {
                        EmptyStateView("No surah found!", symbol: "book", size: .page)
                    }
                }
                .onDisappear {
                    randomSurah = quranData.quran.randomElement()
                }
            }
        } label: {
            Image(systemName: "shuffle.circle")
                .padding(4)
                .contentSurface()
        }
        // VoiceOver read the symbol's own name, "Shuffle In A Circle".
        .accessibilityLabel("Random Surah")
    }
    
    private var goToSurah: some View {
        EmptyView()
    }
    #endif
}

struct JuzHeader: View {
    @ObservedObject var quranData = QuranData.shared
    #if os(iOS)
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    #endif

    let juz: Juz

    @State private var randomSurah: Surah?
    #if os(iOS)
    @State private var showInfo = false
    /// The juz names in Latin letters instead of Arabic, in every juz header at once, remembered.
    @AppStorage("juzHeaderShowsTransliteration") private var showsTransliteration = false
    #endif

    /// Every surah the juz runs through, except in the two lists that file a surah under the juz it
    /// opens in (Simple Juz, Khatm's Juz grouping): there it counts the rows beneath the header, so
    /// juz 2 and 5 no longer claim a surah over an empty section.
    private var surahCount: Int {
        #if os(iOS)
        if settings.quranSortMode == .simpleJuz || settings.quranSortMode == .khatm {
            return quranData.quran.filter { ($0.firstJuz ?? $0.ayahs.first?.juz) == juz.id }.count
        }
        #endif
        return quranData.surahs(inJuz: juz.id).count
    }

    var body: some View {
        HStack {
            SectionIconHeader(String(localized: "JUZ \(juz.id)"), icon: "square.grid.3x3.fill")
                .lineLimit(1)
                .layoutPriority(1)

            // The juz is named once, in one script. Its transliteration in small capitals beside the Arabic
            // took a line of its own whenever the name was long ("WAMAN YAQNUT ·" over "وَمَن يَقْنُتْ"), two
            // faces and two heights in one header (Abu, 2026-12-20: "only show the arabic for juz headers").
            #if os(iOS)
            nameSwitch
            #else
            Group {
                if AppLanguage.isArabicScript {
                    Text(verbatim: juz.displayName)
                        .arabicName(.footnote, face: .quran)
                } else {
                    // The number, and the name in Arabic at the far edge, as the surah rows under it: the
                    // two scripts beside "JUZ 3" shrank to 8 pt (2026-12-15).
                    Text(verbatim: Settings.shared.cleanedQuranArabic(juz.nameArabic))
                        .arabicName(.caption, face: .quran)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .accessibilityLabel(Text(verbatim: juz.nameTransliteration))
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            #endif

            #if os(iOS)
            // Simple Mode drops the count and the shuffle, as `SurahsHeader` does; the info button stays.
            if surahCount > 0 {
                surahCountBadge
            }
            infoButton
            // Khatm's Juz grouping is about tracking a full read-through, so the random "shuffle to a surah"
            // jump doesn't belong there - hide it in khatm mode.
            if settings.quranSortMode != .khatm {
                randomSurahLink
                    .hiddenInSimple(.sectionShuffles)
            }
            #endif
        }
        .onAppear {
            if randomSurah == nil {
                randomSurah = randomSurahInJuz
            }
        }
    }

    private var surahsInRange: [Surah] {
        quranData.quran.filter { $0.id >= juz.startSurah && $0.id <= juz.endSurah }
    }

    private var randomSurahInJuz: Surah? {
        surahsInRange.randomElement()
    }

    #if os(iOS)
    /// The juz's name, Arabic or transliterated. A tap switches every juz header to the other script
    /// (Abu, 2026-12-20: "If I touch the Arabic juz header make it switch to English and vice versa").
    /// It fills the header between the number and the count, so the space beside a short name is part
    /// of the tap too, and a long name still takes a second line rather than shrinking beside a short one
    /// in the next header (Abu, 2026-12-10: "it's chopped").
    private var nameSwitch: some View {
        Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut(duration: 0.2)) {
                showsTransliteration.toggle()
            }
        } label: {
            Group {
                if showsTransliteration {
                    // Written as the surah names are, and every one a size below the Arabic: in capitals
                    // at the Arabic's size, "QAALA FAMAA KHATBUKUM" took two lines on an iPhone 17 Pro.
                    // All thirty share the size, so no header shrinks alone beside the next one.
                    Text(verbatim: juz.nameTransliteration)
                        .font(.system(.caption, design: .rounded))
                        .transition(.opacity)
                } else if AppLanguage.isArabicScript {
                    Text(verbatim: juz.displayName)
                        .arabicName(.footnote, face: .quran)
                        .transition(.opacity)
                } else {
                    Text(verbatim: Settings.shared.cleanedQuranArabic(juz.nameArabic))
                        .arabicName(.footnote, face: .quran)
                        .transition(.opacity)
                }
            }
            .lineLimit(2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // Read in the interface's own script whichever one is showing: an English voice cannot say the
        // Arabic, and an Arabic voice reads the Arabic best.
        .accessibilityLabel(Text(verbatim: AppLanguage.isArabicScript ? juz.displayName : juz.nameTransliteration))
        .accessibilityValue(showsTransliteration ? Text("Transliteration") : Text("Arabic"))
        .accessibilityHint(Text("Switches every juz name between Arabic and transliteration"))
    }

    private var infoMessage: String {
        let stats = quranData.juzStats(for: juz)
        return String(localized: """
        \(Settings.shared.cleanedQuranArabic(juz.nameArabic))

        Ayahs: \(stats.ayahCount)
        Pages: \(stats.pageCount)
        Words: \(stats.wordCount)
        Letters: \(stats.letterCount)

        Starts: Surah \(juz.startSurah):\(juz.startAyah)
        Ends: Surah \(juz.endSurah):\(juz.endAyah)
        """)
    }

    private var surahCountBadge: some View {
        Text("\(surahCount)")
            .font(.caption2.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(settings.accentColor.color)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .contentSurface(inRow: true)
            .accessibilityLabel("\(surahCount) surahs")
            .hiddenInSimple(.sectionCounts)
    }

    private var infoButton: some View {
        Button {
            settings.hapticFeedback()
            showInfo = true
        } label: {
            Image(systemName: "info.circle")
                .padding(4)
                .contentSurface(inRow: true)
        }
        .buttonStyle(.plain)
        .foregroundStyle(settings.accentColor.color)
        // Anchored to the info button itself, so the dialog pops from where the tap happened.
        // In Arabic the message's first line already names the juz in Arabic: the title is the number.
        .confirmationDialog(
            AppLanguage.isArabicScript ? String(localized: "Juz \(juz.id)") : String(localized: "Juz \(juz.id) - \(juz.nameTransliteration)"),
            isPresented: $showInfo,
            titleVisibility: .visible
        ) {
            Button("Copy Info") {
                settings.hapticFeedback()
                AppClipboard.copy(AppLanguage.isArabicScript
                    ? String(localized: "Juz \(juz.id)") + "\n" + infoMessage
                    : String(localized: "Juz \(juz.id) - \(juz.nameTransliteration)\n\(infoMessage)"))
            }
            Button("OK") {}
        } message: {
            Text(infoMessage)
        }
    }

    private var randomSurahLink: some View {
        NavigationLink {
            LazyDestination {
                Group {
                    if let randomSurah {
                        SurahView(surah: randomSurah)
                    } else {
                        EmptyStateView("No surah found in Juz \(juz.id).", symbol: "book", size: .page)
                    }
                }
                .onDisappear {
                    randomSurah = randomSurahInJuz
                }
            }
        } label: {
            Image(systemName: "shuffle.circle")
                .padding(4)
                .contentSurface(inRow: true)
        }
        // VoiceOver read the symbol's own name, "Shuffle In A Circle".
        .accessibilityLabel("Random Surah")
    }
    #endif
}

struct PageHeader: View {
    let page: Int

    var body: some View {
        HStack {
            SectionIconHeader(String(localized: "PAGE \(page)"), icon: "doc.text.fill")
                .lineLimit(1)

            Spacer()
        }
    }
}

struct SurahSectionHeader: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    // Player state is only READ on watchOS (the wrist playback button). Observing it on iOS re-rendered
    // this header on every play/pause/ayah-advance publish for a body that never looks at it.
    #if os(watchOS)
    @ObservedObject var quranPlayer = QuranPlayer.shared
    #endif

    var surah: Surah
    var compact: Bool = false
    /// One step smaller again than `compact` - the page footer pill's row (user rule: caption2 there).
    var micro: Bool = false
    /// Controls on the strip's trailing edge: the FOLDED page reader's jump menu and play button
    /// (`SurahPageReader.topSurahHeader`). With them the summary and the star move to the leading edge
    /// beside the symbol, and the star gets a finger-sized target, since the strip is then the reader's
    /// only bar.
    /// The controls must be no taller than the summary line: the folded strip is exactly as tall as the
    /// unfolded one (Abu, 2026-11-30: "make sure the height is the same before and after").
    var trailingControls: AnyView? = nil
    /// The list reader's pinned header (Abu, 2026-12-01: "Yes do all of that", of the surah's facts
    /// as a card like a hadith's chips): a tap on the symbol or the summary raises the surah's card
    /// at the summary (`SurahFactsCard`), whose door is the full Surah Info. Nil: the header stands
    /// still, as the page reader's strip does (its whole strip opens Surah Info already).
    var openInfo: (() -> Void)? = nil
    #if os(iOS)
    @State private var showsFacts = false
    #endif

    var body: some View {
        #if os(watchOS)
        // One line: the surah's length, then its star and its play button. The two controls had a line
        // of their own under it until 2026-12-15, a quarter of the first screen with the line.
        HStack(spacing: 4) {
            (surah.revelationSymbolText + Text(verbatim: " " + surah.ayahCountLabel(for: settings.displayQiraahForArabic)
                 + (WatchScreen.isNarrow ? "" : JoinSeparator.dot + surah.pageCountLabel)))
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
                .textCase(nil)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 16) {
                favoriteToggle(hitOutset: 7)
                    .accessibilityLabel(settings.isSurahFavorite(surah: surah.id) ? "Unfavorite" : "Favorite")
                watchPlaybackButton
            }
        }
        .frame(height: 22)
        #else
        if let trailingControls {
            // The folded page's strip: everything pushed to the leading edge, the controls on the right
            // (Abu, 2026-11-30: "push everything to the left though and then add that to the right").
            // The star belongs to the surah, so it sits with the summary, and play is the last thing on
            // the right (Abu, 2026-12-01: "put the star button on the left side after the Surah info so
            // play button is all the way on the right").
            HStack(spacing: 8) {
                revelationSymbol

                ayahSummary

                // A target reaching 7 pt past the star on every side, the row's height untouched.
                favoriteToggle(hitOutset: 7)

                Spacer(minLength: 0)

                trailingControls
            }
        } else {
            // Revelation symbol on the left, ayah/page info centered, favorite star on the right.
            // The symbol and star share the same size so the centered text sits exactly in the middle.
            ZStack {
                factsButton { ayahSummary }
                    .cardPopover(isPresented: $showsFacts) {
                        SurahFactsCard(surah: surah, riwayah: settings.displayQiraahForArabic) {
                            showsFacts = false
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { openInfo?() }
                        }
                        .qiraahCardPresentation()
                    }
                    .padding(.horizontal, 34)
                    .frame(maxWidth: .infinity, alignment: .center)

                HStack {
                    factsButton { revelationSymbol }

                    Spacer()

                    favoriteToggle()
                }
            }
        }
        #endif
    }

    #if os(iOS)
    /// The symbol or the summary, a button raising the surah's card where the header has one.
    @ViewBuilder
    private func factsButton<Label: View>(@ViewBuilder _ label: () -> Label) -> some View {
        if openInfo != nil {
            Button {
                settings.hapticFeedback()
                showsFacts = true
            } label: {
                label().contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("Shows the surah's facts: when it came down, its length and where it stands"))
        } else {
            label()
        }
    }
    #endif

    private var symbolFont: Font {
        #if os(iOS)
        // Micro sizes are absolute, a step under caption2/caption: the strip has to sit comfortably
        // inside its hairline pill (user rule: "make the text and the [symbol] and the star a little
        // smaller to fit comfortably inside").
        micro ? .system(size: 9) : (compact ? .caption : .subheadline)
        #else
        .footnote
        #endif
    }

    /// The favorite star is a touch larger than the revelation symbol; on the watch it is the size of the
    /// play button beside it.
    private var starFont: Font {
        #if os(iOS)
        micro ? .system(size: 11) : (compact ? .subheadline : .body)
        #else
        .system(size: 16, weight: .medium)
        #endif
    }

    private var revelationSymbol: some View {
        Image(surah.revelationSymbolName)
            .font(symbolFont)
            .foregroundStyle(.secondary)
            .accessibilityLabel(surah.type == "makkan" ? Text("Makkan") : Text("Madinan"))
    }

    private var ayahSummary: some View {
        // Compact (the mushaf page header): .subheadline with the smaller side icons - the page reader
        // wants its chrome tight, not tiny.
        Text("\(surah.ayahCountLabel(for: settings.displayQiraahForArabic)) - \(surah.pageCountLabel)")
            .textCase(.uppercase)
            .font(micro ? .system(size: 10, weight: .semibold) : .subheadline)
            #if os(iOS)
            // The page strip's height is fixed, so there it shrinks. The list reader's header takes a
            // second line instead of shrinking to a quarter (Abu, 2026-12-10: "it's chopped").
            .lineLimit(compact ? 1 : 2)
            .multilineTextAlignment(.center)
            .minimumScaleFactor(compact ? 0.6 : 0.85)
            #else
            .lineLimit(1)
            .minimumScaleFactor(0.25)
            #endif
    }
    #if os(watchOS)
    private var watchPlaybackButton: some View {
        Group {
            if quranPlayer.isLoading {
                RotatingGearView()
                    .transition(.opacity)
            } else if quranPlayer.isPlaying {
                Image(systemName: "pause.fill")
                    .foregroundColor(settings.accentColor.color)
                    .font(starFont)
                    .transition(.opacity)
            } else {
                Image(systemName: "play.fill")
                    .foregroundColor(settings.accentColor.color)
                    .font(starFont)
                    .transition(.opacity)
            }
        }
        .frame(width: 20, height: 20)
        // A finger's target without the line growing for it (`favoriteToggle(hitOutset:)`).
        .padding(7)
        .contentShape(Rectangle())
        .accessibilityElement()
        .accessibilityLabel("Play Surah")
        .accessibilityAddTraits(.isButton)
        .onTapGesture {
            settings.hapticFeedback()

            // Playing comes first: the gear also shows while a recitation waits on the network mid-ayah
            // (2026-10-11, `QuranPlayer.observeBuffering`), and a bare `player.pause()` there left
            // `isPlaying` true over silence. The cancel path is for a first load only.
            if quranPlayer.isPlaying {
                quranPlayer.pause(saveInfo: false)
            } else if quranPlayer.isLoading {
                quranPlayer.isLoading = false
                quranPlayer.player?.pause()
            } else {
                quranPlayer.playSurah(surahNumber: surah.id, surahName: surah.nameTransliteration)
            }
        }
        .padding(-7)
    }
    #endif

    /// `hitOutset`: how far the tap target reaches past the star, where it is a bar's control rather
    /// than a mark. Padding that the negative padding after it takes back: the target grows, the
    /// star's frame (and so the row it sits in) does not.
    private func favoriteToggle(hitOutset: CGFloat = 0) -> some View {
        Image(systemName: settings.isSurahFavorite(surah: surah.id) ? "star.fill" : "star")
            .foregroundColor(settings.accentColor.color)
            .font(starFont)
            .confirmPulse(.surah(surah.id), isOn: settings.isSurahFavorite(surah: surah.id), color: settings.accentColor.color)
            .padding(hitOutset)
            .contentShape(Rectangle())
            .onTapGesture {
                settings.hapticFeedback()
                settings.toggleSurahFavoriteOrConfirm(surah: surah.id)
            }
            .padding(-hitOutset)
    }
}

struct HeaderRow: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Actions only (`playBismillah`): observing the player re-ran this row's three highlighted
    /// snippets on every ayah advance while a surah played from its start (Phase 10.4).
    private var quranPlayer: QuranPlayer { .shared }

    let arabicText: String
    let englishTransliteration: String
    let englishTranslation: String
    /// The line in the language the reader chose; nil for the isti'adhah, which is not an ayah.
    var other: AyahMeaning? = nil

    @State private var ayahBeginnerMode = false

    var body: some View {
        #if os(watchOS)
        watchBody
        #else
        phoneBody
        #endif
    }

    #if os(watchOS)
    /// The opening line on a wrist: the Arabic on one line, its meaning small under it, on the page
    /// itself. At the ayahs' own size in a card of its own it filled the screen before ayah 1 (2026-12-15).
    private var watchBody: some View {
        VStack(spacing: 0) {
            HighlightedSnippet(
                source: displayArabicText,
                term: "",
                font: arabicFont,
                accent: settings.accentColor.color,
                fg: settings.accentColor.color,
                beginnerMode: settings.beginnerMode,
                lineLimit: 1,
                highlightAllahNames: settings.highlightAllahNames
            )
            .arabicFontDesign(custom: usesCustomArabicFace)
            .minimumScaleFactor(0.5)

            if settings.isHafsDisplay, let meaning = watchMeaning {
                Text(verbatim: meaning)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .contentDirection(of: meaning)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    /// One line of it: the translation, or the transliteration for a reader who shows that alone.
    private var watchMeaning: String? {
        if let other { return other.text }
        if settings.showEnglishSaheeh || settings.showEnglishMustafa { return englishTranslation }
        return settings.showTransliteration ? englishTransliteration : nil
    }
    #else
    private var phoneBody: some View {
        VStack(alignment: .center, spacing: 2) {
            HighlightedSnippet(
                source: displayArabicText,
                term: "",
                font: arabicFont,
                accent: settings.accentColor.color,
                fg: settings.accentColor.color,
                beginnerMode: settings.beginnerMode || ayahBeginnerMode,
                highlightAllahNames: settings.highlightAllahNames
            )
            .arabicFontDesign(custom: usesCustomArabicFace)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, 8)

            if settings.showTransliteration, settings.isHafsDisplay {
                HighlightedSnippet(
                    source: englishTransliteration,
                    term: "",
                    font: .system(size: settings.englishFontSize),
                    accent: settings.accentColor.color,
                    fg: settings.accentColor.color,
                    highlightAllahNames: settings.highlightAllahNames
                )
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, alignment: .center)
                .leftToRightContent()
                .padding(.vertical, 4)
            }

            if (settings.showEnglishSaheeh || settings.showEnglishMustafa), settings.isHafsDisplay {
                HighlightedSnippet(
                    source: englishTranslation,
                    term: "",
                    font: .system(size: settings.englishFontSize),
                    accent: settings.accentColor.color,
                    fg: settings.accentColor.color,
                    highlightAllahNames: settings.highlightAllahNames
                )
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, alignment: .center)
                .leftToRightContent()
                .padding(.vertical, 4)
            }

            if let other, settings.isHafsDisplay {
                Text(other.text)
                    .font(.system(size: settings.englishFontSize))
                    .foregroundColor(settings.accentColor.color)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .contentDirection(of: other.text)
                    .padding(.vertical, 4)
            }
        }
        // Was -8, which pressed the Arabic's tall marks against the card's top edge - the Quran line
        // read as chopped (user report). -2 keeps the row snug without starving the ink of air.
        .padding(.top, -2)
        .contextMenu {
            Text("Ayah Actions")
                .foregroundStyle(.secondary)

            if !settings.beginnerMode {
                Button {
                    settings.hapticFeedback()
                    withAnimation {
                        ayahBeginnerMode.toggle()
                    }
                } label: {
                    Label("Beginner Mode", systemImage: ayahBeginnerMode ? "textformat.size.larger.ar" : "textformat.size.ar")
                }
            }

            if englishTranslation.contains("name"), settings.isHafsDisplay {
                Button {
                    settings.hapticFeedback()
                    quranPlayer.playBismillah()
                } label: {
                    Label("Play Ayah", systemImage: "play.circle")
                }
            }
        }
    }
    #endif

    private var displayArabicText: String {
        var cleanedText = settings.cleanArabicText ? arabicText.removingArabicDiacriticsAndSigns : arabicText
        if settings.removeArabicDots {
            cleanedText = cleanedText.removingArabicDots
        }
        if settings.beginnerMode || ayahBeginnerMode {
            return cleanedText.beginnerSpaced
        }
        return cleanedText
    }

    /// Picking "Basic" in the font picker means system text, so the bismillah / ta'awwudh stays rounded like
    /// the rest of the UI. (Dots-removed text no longer forces the system face: the bundled ttfs carry real
    /// dotless skeleton glyphs now - `Scripts/patch_dotless_glyphs.py`.)
    private var usesCustomArabicFace: Bool {
        settings.quranUsesCustomArabicFace
    }

    private var arabicFont: Font {
        usesCustomArabicFace
            ? Font.arabic(settings.fontArabic, size: settings.readerArabicSize)
            : .system(size: settings.readerArabicSize)
    }
}

#if os(iOS)
/// A surah's facts in a card at the reader's pinned header (Abu, 2026-12-01: "Yes do all of that", of
/// the header's facts explaining themselves the way a hadith's chips do): its name in both scripts,
/// whether it is Makki or Madani and what that means, its ayahs in the riwayah being read (Hafs's
/// count beside them where it differs), its length, the juz it runs through, its place in the order
/// of revelation, its words and letters, the ayahs the sources except from its Makki or Madani
/// whole, and the door to the full Surah Info.
struct SurahFactsCard: View {
    let surah: Surah
    /// The riwayah being read, for its count of the ayahs.
    let riwayah: String?
    let openInfo: () -> Void

    private var accent: Color { Settings.shared.accentColor.color }
    private var isMakki: Bool { surah.type == "makkan" }

    var body: some View {
        // Its own height where the screen has room, and a scroll where it does not.
        ViewThatFits(in: .vertical) {
            card
            ScrollView { card }
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 12) {
            heading
            Label {
                Text(isMakki ? String(localized: "Makki: it came down before the Hijrah.") : String(localized: "Madani: it came down after the Hijrah."))
            } icon: {
                Image(surah.revelationSymbolName)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundColor(accent)
            tiles
            Text(verbatim: String(localized: "\(surah.wordCount) words") + JoinSeparator.dot + String(localized: "\(surah.letterCount) letters"))
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)
            if let exceptions = surah.revelationExceptions?.trimmingCharacters(in: .whitespacesAndNewlines), !exceptions.isEmpty {
                Text(verbatim: String(localized: "Exceptions: \(exceptions)"))
                    .font(.caption)
            }
            Text("Makki and Madani name the time, not the place: what came down after the Hijrah is Madani even where it came down in Makkah. Lists of the order of revelation differ on some surahs; this is the order the surah list sorts by.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Button {
                Settings.shared.hapticFeedback()
                openInfo()
            } label: {
                Label(String(localized: "Surah Info"), systemImage: "info.circle")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .foregroundColor(accent)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(accent.opacity(0.14)))
            }
            .buttonStyle(.plain)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(16)
        .popoverCardWidth(320)
    }

    /// The name over its meaning and its place in the mushaf, the Arabic name at the far side.
    private var heading: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: surah.displayName)
                    .font(.headline)
                Text(verbatim: [surah.displayMeaning, isMakki ? String(localized: "Makki") : String(localized: "Madani")]
                    .compactMap { $0 }.joined(separator: JoinSeparator.dot))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            // The Arabic beside the transliteration; an Arabic-script interface already writes it.
            if !AppLanguage.isArabicScript {
                Text(verbatim: Surah.arabicLabel(surah.nameArabic))
                    .arabicName(.headline, face: .quran)
                    .foregroundColor(accent)
                    .environment(\.layoutDirection, .rightToLeft)
            }
        }
    }

    /// Its ayahs, pages, juz and place in the order of revelation, a tile each.
    private var tiles: some View {
        let ayahs = surah.numberOfAyahs(for: riwayah)
        let juzs = surah.juzs?.sorted() ?? [surah.firstJuz, surah.lastJuz].compactMap { $0 }
        let juz = juzs.isEmpty ? nil : (juzs.first == juzs.last
                                        ? String(juzs[0]).localizedDigits
                                        : "\(String(juzs.first!).localizedDigits)–\(String(juzs.last!).localizedDigits)")
        let count = 2 + (juz == nil ? 0 : 1) + ((surah.revelationOrder ?? 0) > 0 ? 1 : 0)
        // Equals: the tiles shrink together, then go two to a row, then one, never one label shrunk
        // alone ("REVELATION" came out smaller than "AYAHS" beside it; Abu, 2026-12-10: "it's
        // chopped"). Equal columns, so the fit is judged by the widest tile.
        return ShrinkTogether {
            SummaryTileGrid(columns: count, spacing: 6, alignment: .top) { tileCells(ayahs: ayahs, juz: juz) }
        } fallback: {
            ShrinkTogether {
                SummaryTileGrid(columns: 2, spacing: 6, alignment: .top) { tileCells(ayahs: ayahs, juz: juz) }
            } fallback: {
                SummaryTileGrid(columns: 1, spacing: 6, alignment: .top) { tileCells(ayahs: ayahs, juz: juz) }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func tileCells(ayahs: Int, juz: String?) -> some View {
        tile(String(localized: "Ayahs"), String(ayahs).localizedDigits,
             under: ayahs == surah.numberOfAyahs
                ? nil
                : "\(QiraatProfiles.shortName(of: Settings.Riwayah.hafsTag).localizedDisplay) \(String(surah.numberOfAyahs).localizedDigits)")
        tile(String(localized: "Pages"), SurahPageLength.amount(twelfths: surah.pageLengthTwelfths))
        if let juz {
            tile(String(localized: "Juz"), juz)
        }
        if let order = surah.revelationOrder, order > 0 {
            tile(String(localized: "Revelation"), "#" + String(order).localizedDigits)
        }
    }

    private func tile(_ label: String, _ value: String, under: String? = nil) -> some View {
        VStack(spacing: 1) {
            Text(verbatim: label.localizedUppercase)
                .font(.caption2.weight(.bold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(verbatim: value)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
            if let under {
                Text(verbatim: under)
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .padding(.horizontal, 4)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.primary.opacity(0.07)))
    }
}
#endif

#Preview {
    AlIslamPreviewContainer(embedInNavigation: false) {
        List {
            SurahSectionHeader(surah: AlIslamPreviewData.surah)
        }
        .applyConditionalListStyle(disableNowPlayingInset: true)
    }
}
