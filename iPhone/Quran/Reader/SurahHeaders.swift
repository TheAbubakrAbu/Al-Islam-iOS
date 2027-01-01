import SwiftUI

struct SurahsHeader: View {
    var headerText: String
    /// The glyph leading the title; REVELATION ORDER passes its own.
    var icon: String
    /// The Quran tab's sort, beside the title of the list it orders. No count (there are always 114) and
    /// no shuffle since 2026-12-22: Random Surah is in the tab's More menu and its play menu.
    var sortControl: AnyView?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(text: String = String(localized: "SURAHS"), icon: String = "book.fill", sortControl: AnyView? = nil) {
        headerText = text
        self.icon = icon
        self.sortControl = sortControl
    }

    var body: some View {
        // The sort drops under the title at the accessibility text sizes, where beside it REVELATION ORDER
        // had room only for "REVE- / LATION / ORDER".
        SectionHeaderLine(headerText, icon: icon,
                          forceStacked: sortControl != nil && dynamicTypeSize.isAccessibilitySize) {
            sortControl
        }
    }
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
    /// How much of the juz is read, 0 to 1, in the khatm's list; nil in every other.
    var khatmShare: Double? = nil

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
            if surahCount > 0 {
                surahCountBadge
            }
            infoButton
            // Khatm's Juz grouping is about tracking a full read-through, so how much of the juz is read stands
            // where the random "shuffle to a surah" jump does in the others.
            if let khatmShare {
                khatmShareBadge(khatmShare)
            } else if settings.quranSortMode != .khatm {
                randomSurahLink
            }
            #endif
        }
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

    private var surahCountBadge: some View {
        Text("\(surahCount)")
            .font(.caption2.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(settings.accentColor.color)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .contentSurface(inRow: true)
            .accessibilityLabel("\(surahCount) surahs")
    }

    private func khatmShareBadge(_ share: Double) -> some View {
        let full = share >= 1
        return Group {
            if full {
                Image(systemName: "checkmark")
            } else {
                Text(verbatim: DataChartFormat.percent((share * 100).rounded(.down), digits: 0))
            }
        }
        .font(.caption2.weight(.semibold))
        .monospacedDigit()
        .foregroundStyle(full ? Color.white : settings.accentColor.color)
        .padding(.horizontal, 8)
        .padding(.vertical, full ? 5 : 4)
        .background { if full { Capsule().fill(settings.accentColor.color) } }
        .contentSurface(inRow: true)
        .accessibilityLabel(Text("\(Int((share * 100).rounded(.down)))% completed"))
    }

    private var infoButton: some View {
        Button {
            settings.hapticFeedback()
            showInfo.toggle()
        } label: {
            Image(systemName: "info.circle")
                .padding(4)
                .contentSurface(inRow: true)
        }
        .buttonStyle(.plain)
        .foregroundStyle(settings.accentColor.color)
        // A card at the button (Abu, 2026-12-29: "when I click info it opens a confirmation dialog instead do popover").
        .accessibilityLabel("Juz Info")
        .cardPopover(isPresented: $showInfo) {
            JuzInfoCard(juz: juz)
                .compactPopover()
        }
    }

    private var randomSurahLink: some View {
        NavigationLink {
            LazyDestination { ShuffledSurahReader(juz: juz) }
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

#if os(iOS)
/// The surah a shuffle opened, picked as the reader opens and kept while it is up: the header used to pick the
/// next one as this screen disappeared, and a switch to another tab is a disappear too, so the open reader turned
/// into another surah (2026-12-26). Picked by the header as it came on screen, the choice could also be missing:
/// in Simple Juz, juz 2 and 5 answered "No surah found" (Abu, 2026-12-29).
private struct ShuffledSurahReader: View {
    let juz: Juz
    @State private var surah: Surah?

    init(juz: Juz) {
        self.juz = juz
        _surah = State(initialValue: QuranData.shared.quran.filter { (juz.startSurah...juz.endSurah).contains($0.id) }.randomElement())
    }

    var body: some View {
        if let surah {
            // A surah already under way when the juz begins opens where the juz does, not at its own first ayah.
            SurahView(surah: surah, ayah: surah.id == juz.startSurah && juz.startAyah > 1 ? juz.readerStart : nil)
        } else {
            EmptyStateView("No surah found in Juz \(juz.id).", symbol: "book", size: .page)
        }
    }
}

/// A juz's card, from the info button beside its name: where it starts and ends, by the surah's name, and how much is
/// in it.
struct JuzInfoCard: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    let juz: Juz

    private var tint: Color { Settings.shared.accentColor.color }
    private var arabicName: String { Settings.shared.cleanedQuranArabic(juz.nameArabic) }

    private func surahName(_ id: Int) -> String {
        QuranData.shared.surah(id)?.displayName ?? String(localized: "Surah \(id)")
    }

    var body: some View {
        let stats = QuranData.shared.juzStats(for: juz)
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Juz \(juz.id)")
                        .font(.headline)
                    // The Arabic interface names the juz once, in Arabic.
                    if !AppLanguage.isArabicScript {
                        Text(verbatim: juz.nameTransliteration.shownMarks)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 8)
                Text(verbatim: arabicName)
                    .arabicName(.title3, face: .quran)
                    .foregroundStyle(tint)
            }

            VStack(alignment: .leading, spacing: 10) {
                end(String(localized: "Starts"), "flag.fill", surah: juz.startSurah, ayah: juz.readerStart)
                end(String(localized: "Ends"), "flag.checkered", surah: juz.endSurah, ayah: juz.readerEnd)
            }

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 8) {
                    count(stats.ayahCount, String(localized: "Ayahs"))
                    count(stats.pageCount, String(localized: "Pages"))
                    count(stats.wordCount, String(localized: "Words"))
                    count(stats.letterCount, String(localized: "Letters"))
                }
                VStack(spacing: 10) {
                    HStack(alignment: .top, spacing: 8) {
                        count(stats.ayahCount, String(localized: "Ayahs"))
                        count(stats.pageCount, String(localized: "Pages"))
                    }
                    HStack(alignment: .top, spacing: 8) {
                        count(stats.wordCount, String(localized: "Words"))
                        count(stats.letterCount, String(localized: "Letters"))
                    }
                }
            }

            Button {
                Settings.shared.hapticFeedback()
                AppClipboard.copy(copiedText(stats))
            } label: {
                Label("Copy", systemImage: "doc.on.doc")
            }
            .buttonStyle(.cardButton(tint: tint))
        }
        .padding(16)
        .popoverCardWidth(300)
    }

    /// Where the juz starts or ends: the surah by name, and the ayah in the reader's own count.
    private func end(_ title: String, _ symbol: String, surah: Int, ayah: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: 18)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(verbatim: String(localized: "\(surahName(surah)), ayah \(ayah)").localizedDigits)
                    .font(.body.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func count(_ number: Int, _ label: String) -> some View {
        VStack(spacing: 1) {
            Text(verbatim: number.formatted())
                .font(.subheadline.weight(.semibold).monospacedDigit())
            Text(verbatim: label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func copiedText(_ stats: QuranData.JuzStats) -> String {
        let title = AppLanguage.isArabicScript ? String(localized: "Juz \(juz.id)") : String(localized: "Juz \(juz.id)") + JoinSeparator.dot + juz.nameTransliteration
        return title + "\n" + String(localized: """
        \(arabicName)

        Starts: \(surahName(juz.startSurah)) \(juz.startSurah):\(juz.readerStart)
        Ends: \(surahName(juz.endSurah)) \(juz.endSurah):\(juz.readerEnd)

        Ayahs: \(stats.ayahCount)
        Pages: \(stats.pageCount)
        Words: \(stats.wordCount)
        Letters: \(stats.letterCount)
        """)
    }
}
#endif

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

#if os(watchOS)
/// The watch's line over a surah: its length, its star and its play button. The phone says the length in the
/// reader's title (`SurahView.surahTitleLabel`), and the strip that carried this there went with the folded page.
struct SurahSectionHeader: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject var quranPlayer = QuranPlayer.shared

    var surah: Surah

    var body: some View {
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
    }

    /// The star is the size of the play button beside it.
    private var starFont: Font { .system(size: 16, weight: .medium) }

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
        // What the tap below does now (2026-12-26): it said Play Surah while a tap paused.
        .accessibilityLabel(quranPlayer.isPlaying ? String(localized: "Pause")
                            : quranPlayer.isLoading ? String(localized: "Stop") : String(localized: "Play Surah"))
        .accessibilityAddTraits(.isButton)
        .onTapGesture {
            settings.hapticFeedback()

            // Playing comes first: the gear also shows while a recitation waits on the network mid-ayah
            // (2026-10-11, `QuranPlayer.observeBuffering`), and a bare `player.pause()` there left
            // `isPlaying` true over silence. The cancel path is for a first load only.
            if quranPlayer.isPlaying {
                quranPlayer.pause()
            } else if quranPlayer.isLoading {
                // Stopped, not paused: the item went on loading and started once it was ready.
                quranPlayer.stop()
            } else if quranPlayer.isPaused, quranPlayer.currentSurahNumber == surah.id {
                // Paused in this surah: it goes on from where it stopped. With no branch for it, Pause and
                // then Play began the surah again at 0:00, forty minutes into al-Baqarah, and the pause
                // had not saved the place either (2026-12-25).
                quranPlayer.resume()
            } else {
                quranPlayer.playSurahAsking(surahNumber: surah.id, surahName: surah.nameTransliteration)
            }
        }
        .padding(-7)
    }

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
#endif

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
    /// The basmalah is drawn as the page draws it, the printed mushaf's one ornament (Abu, 2027-01-01: "Should we use
    /// basmallah font for list too?"). The isti'adhah has no such ornament and stays in the reader's own letters. The whole
    /// card is in the accent color, as the basmalah is on the page: it opens the surah and is not one of its ayahs.
    var isBasmalah = false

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
            if isBasmalah, !(settings.beginnerMode || ayahBeginnerMode) {
                Text(verbatim: QuranGlyphFont.bismillahOrnament)
                    .font(.custom(QuranGlyphFont.commonName, size: settings.readerArabicSize * 1.12))
                    .arabicFontDesign(custom: true)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .foregroundStyle(settings.accentColor.color)
                    .accessibilityLabel(Text(verbatim: arabicText))
            } else {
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
            }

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

            if isBasmalah, settings.isHafsDisplay {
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
