import SwiftUI
#if os(iOS)
import UIKit
#endif

/// The one format every ayah sheet titles itself with: "Surah Name S:A" (or "Surah Name S:A-B" for a sheet
/// that covers a range, e.g. a tafsir that groups several ayahs). Kept in a single helper so the sheets can
/// never drift apart again ("Preview", "Qiraah Comparison", ... all used to invent their own).
/// `english` keeps the transliteration for a title the on-device model reads (`SummarizeSheet.title`);
/// a title on screen shows the interface's name (`Surah.displayName`) and the interface's digits.
func ayahSheetTitle(surahNumber: Int, ayahNumber: Int, endAyah: Int? = nil, english: Bool = false) -> String {
    let surah = QuranData.shared.surah(surahNumber)
    let name = (english ? surah?.nameTransliteration : surah?.displayName) ?? String(localized: "Surah")
    let reference: String
    if let endAyah, endAyah > ayahNumber {
        reference = "\(surahNumber):\(ayahNumber)-\(endAyah)"
    } else {
        reference = "\(surahNumber):\(ayahNumber)"
    }
    return "\(name) \(english ? reference : reference.localizedDigits)"
}

/// The other language's form of `ayahSheetTitle`, for a reference line that names the ayah both ways
/// (Abu, 2026-10-26, the ayah actions sheet: the English on one side, "do the same thing in Arabic" on
/// the other, a spacer between them, as the reader's title pill names a surah): the Arabic name with
/// Arabic-Indic digits under an English interface, the transliteration with Western digits under an
/// Arabic one.
func ayahSheetCounterpartTitle(surahNumber: Int, ayahNumber: Int, endAyah: Int? = nil) -> String? {
    if AppLanguage.isArabicScript {
        return ayahSheetTitle(surahNumber: surahNumber, ayahNumber: ayahNumber, endAyah: endAyah, english: true)
    }
    guard let surah = QuranData.shared.surah(surahNumber) else { return nil }
    let reference: String
    if let endAyah, endAyah > ayahNumber {
        reference = "\(surahNumber):\(ayahNumber)-\(endAyah)"
    } else {
        reference = "\(surahNumber):\(ayahNumber)"
    }
    let arabicIndic = String(reference.map { ch -> Character in
        guard let digit = ch.wholeNumberValue, let scalar = UnicodeScalar(0x0660 + digit) else { return ch }
        return Character(scalar)
    })
    return "\(Surah.arabicLabel(surah.nameArabic)) \(arabicIndic)"
}

#if os(iOS)
extension AyahHighlightColor {
    /// The swatch as a real image rather than a tinted SF Symbol: a menu forces its own tint onto symbol
    /// images, so `Image(systemName: "circle.fill").foregroundStyle(color)` comes out accent-colored in
    /// every row - which defeats a color picker. An `alwaysOriginal` UIImage keeps the color it was drawn
    /// with. Cached because a menu rebuilds its rows on every render pass of the row that owns it.
    private static var swatchCache: [String: Image] = [:]

    /// Memory-warning purge (AppLifecycle); the swatches redraw on the next menu.
    static func purgeSwatchCache() { swatchCache.removeAll() }

    /// `selected` draws the checkmark INSIDE the swatch. A menu row can't carry both a colored icon and a
    /// trailing checkmark (the trailing mark belongs to `Picker`, which can't express "tap the active
    /// color to clear it"), so the swatch does both jobs.
    func swatchImage(selected: Bool) -> Image {
        let key = "\(rawValue)-\(selected)"
        if let cached = Self.swatchCache[key] { return cached }

        let size = CGSize(width: 20, height: 20)
        let rendered = UIGraphicsImageRenderer(size: size).image { context in
            UIColor(color).setFill()
            context.cgContext.fillEllipse(in: CGRect(origin: .zero, size: size).insetBy(dx: 2, dy: 2))

            guard selected else { return }
            let check = UIImage(
                systemName: "checkmark",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .bold)
            )?.withTintColor(.white, renderingMode: .alwaysOriginal)
            let box = CGRect(x: 4, y: 4, width: 12, height: 12)
            check?.draw(in: box)
        }

        let image = Image(uiImage: rendered.withRenderingMode(.alwaysOriginal))
        Self.swatchCache[key] = image
        return image
    }
}
#endif

/// The highlighter's palette, as menu rows. Every surface that offers highlighting (the list rows'
/// long-press menu, page mode's actions sheet) renders THIS, so the palette, the checkmark state, and the
/// bookmark-on-highlight rule can never drift apart between them.
///
/// Picking a color bookmarks the ayah if it wasn't already (`setBookmarkHighlight`), and picking the color
/// it already wears lifts the highlight - the same tap-to-toggle grammar the bookmark button itself has.
@ViewBuilder
func ayahHighlightMenuItems(surah: Int, ayah: Int, settings: Settings) -> some View {
    highlightPaletteMenuItems(
        current: settings.bookmarkHighlight(surah: surah, ayah: ayah),
        settings: settings,
        toggle: { settings.toggleBookmarkHighlight(surah: surah, ayah: ayah, color: $0) },
        remove: { settings.setBookmarkHighlight(surah: surah, ayah: ayah, color: nil) }
    )
}

#if os(iOS)
/// The highlighter inside an ayah's or a hadith's own menu: six dots on one line under the name of the color
/// it wears, one tap where a submenu took two (2026-12-22), as the actions sheet has them. A tile or a bar
/// button whose whole menu is the highlighter opens the colors with their names (`highlightPaletteMenuItems`).
struct HighlightMenuRow: View {
    let current: AyahHighlightColor?
    let settings: Settings
    let toggle: (AyahHighlightColor) -> Void
    let remove: () -> Void

    private var title: String {
        current.map { String(localized: "Highlight: \($0.title)") } ?? String(localized: "Highlight")
    }

    var body: some View {
        if #available(iOS 17.0, *) {
            ControlGroup {
                ForEach(AyahHighlightColor.allCases) { color in
                    Button {
                        settings.hapticFeedback()
                        withAnimation(.easeInOut) { toggle(color) }
                    } label: {
                        Label { Text(color.title) } icon: { color.swatchImage(selected: current == color) }
                    }
                }
            } label: {
                Text(verbatim: title)
            }
            .controlGroupStyle(.palette)
            // A palette stays open under a tap, still showing the color from before it (seen on iOS 27).
            .menuActionDismissBehavior(.enabled)

            // Tapping the color it wears lifts it too; the words are for whoever does not know that. The
            // bookmark stays.
            if current != nil {
                Button(role: .destructive) {
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) { remove() }
                } label: {
                    Label("Remove Highlight", systemImage: "highlighter")
                }
            }
        } else {
            Menu {
                highlightPaletteMenuItems(current: current, settings: settings, toggle: toggle, remove: remove)
            } label: {
                Label(title, systemImage: "highlighter")
            }
        }
    }
}

/// `HighlightMenuRow` for an ayah. `current` comes from the row or sheet the menu is on: read in here it was
/// the color from before the last tap, since nothing this view was given had changed.
struct AyahHighlightMenuRow: View {
    let surah: Int
    let ayah: Int
    let current: AyahHighlightColor?
    let settings: Settings

    var body: some View {
        HighlightMenuRow(
            current: current,
            settings: settings,
            toggle: { settings.toggleBookmarkHighlight(surah: surah, ayah: ayah, color: $0) },
            remove: { settings.setBookmarkHighlight(surah: surah, ayah: ayah, color: nil) }
        )
    }
}
#endif

/// The palette itself, for anything that wears a highlight: an ayah (`ayahHighlightMenuItems`) or a
/// hadith (`HadithRow`, the bookmark rows; Abu, 2026-12-13: "Hadith gets Quran-only features").
/// One builder, so the six colors, their swatches and checkmark, and Remove Highlight read the same
/// in every menu. `toggle` gets the color tapped: the caller lifts a highlight that already wears it.
/// `offersRemove` is for a selection of several, highlighted in more than one color.
@ViewBuilder
func highlightPaletteMenuItems(
    current: AyahHighlightColor?,
    offersRemove: Bool? = nil,
    settings: Settings,
    toggle: @escaping (AyahHighlightColor) -> Void,
    remove: @escaping () -> Void
) -> some View {
    #if os(iOS)
    // Two rows of three, each a dot over its name (2026-12-21; six lines until then).
    ForEach(MenuRowTitle.rows(of: AyahHighlightColor.allCases), id: \.self) { colors in
        MenuRow {
            ForEach(colors) { color in
                Button {
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) { toggle(color) }
                } label: {
                    Label { Text(color.title) } icon: { color.swatchImage(selected: current == color) }
                }
            }
        }
    }
    #else
    ForEach(AyahHighlightColor.allCases) { color in
        Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut) { toggle(color) }
        } label: {
            Label(color.title, systemImage: current == color ? "checkmark.circle.fill" : "circle.fill")
        }
    }
    #endif

    if offersRemove ?? (current != nil) {
        Divider()

        Button(role: .destructive) {
            settings.hapticFeedback()
            withAnimation(.easeInOut) { remove() }
        } label: {
            // Removing the highlight deliberately keeps the bookmark - the label says so, because a
            // destructive-red row otherwise reads as "this will unsave the ayah".
            Label("Remove Highlight", systemImage: "highlighter")
        }
    }
}

/// "Play From Ayah" as a MENU of how far the recitation carries (Abu, 2026-10-07: "play from ayah ... it
/// becomes a menu and then theres play til end of page, or end of surah or end of juz or end of
/// infinitely"). Every surface that offers Play From Ayah renders THIS, so the four scopes, their order
/// and their wording can never drift apart between the actions sheet, the rows' ellipsis menu, the
/// long-press context menu and the history rows - the same parity rule the highlight palette follows
/// (`ayahHighlightMenuItems`, and [[ayah-menu-parity-and-search-paint]]).
///
/// The order runs smallest to largest: Page, Surah, Juz, then the whole Quran (Abu, 2026-10-11: "play
/// from ayah should be page before surah"). End of Surah led until then, as the behaviour Play From Ayah
/// had before the menu existed; the one-tap shortcuts that pick no scope still default to it. End of Juz
/// and Forever cross surah boundaries; Forever stops at the end of An-Nas rather than looping back to
/// Al-Fatihah.
///
/// `onPick` fires after the player is told, so a sheet can dismiss itself (the actions sheet does; the
/// menus pass nothing). `title` is the caption over them where they stand open in a longer menu.
@ViewBuilder
func ayahPlayFromMenuItems(
    title: String? = nil,
    surah: Int,
    ayah: Int,
    settings: Settings,
    quranPlayer: QuranPlayer,
    onPick: (() -> Void)? = nil
) -> some View {
    #if os(iOS)
    MenuRow(title) {
        MenuRowButton(String(localized: "Until End of Page"), systemImage: "doc.plaintext") {
            quranPlayer.playAyah(surahNumber: surah, ayahNumber: ayah,
                                 continueRecitation: true, continueScope: .page)
            onPick?()
        }
        MenuRowButton(String(localized: "Until End of Surah"), systemImage: "book.closed") {
            quranPlayer.playAyah(surahNumber: surah, ayahNumber: ayah,
                                 continueRecitation: true, continueScope: .surah)
            onPick?()
        }
        MenuRowButton(String(localized: "Until End of Juz"), systemImage: "square.stack.3d.up") {
            quranPlayer.playAyah(surahNumber: surah, ayahNumber: ayah,
                                 continueRecitation: true, continueScope: .juz)
            onPick?()
        }
    }
    #else
    Button {
        settings.hapticFeedback()
        quranPlayer.playAyah(surahNumber: surah, ayahNumber: ayah,
                             continueRecitation: true, continueScope: .page)
        onPick?()
    } label: {
        Label("Until End of Page", systemImage: "doc.plaintext")
    }

    Button {
        settings.hapticFeedback()
        quranPlayer.playAyah(surahNumber: surah, ayahNumber: ayah,
                             continueRecitation: true, continueScope: .surah)
        onPick?()
    } label: {
        Label("Until End of Surah", systemImage: "book.closed")
    }

    Button {
        settings.hapticFeedback()
        quranPlayer.playAyah(surahNumber: surah, ayahNumber: ayah,
                             continueRecitation: true, continueScope: .juz)
        onPick?()
    } label: {
        Label("Until End of Juz", systemImage: "square.stack.3d.up")
    }

    Divider()
    #endif

    Button {
        settings.hapticFeedback()
        quranPlayer.playAyah(surahNumber: surah, ayahNumber: ayah,
                             continueRecitation: true, continueScope: .forever)
        onPick?()
    } label: {
        Label("Until the End of the Quran", systemImage: "infinity")
    }
}

#if os(iOS)
/// Play This, By Word and Range side by side, each in a word or two that keep to one line, in the ayah sheet's order: every ayah menu that plays an ayah has this
/// row (in the reader that is the ▶ alone, not the ⋯ beside it). The ayah's sheet has the same three with their longer names, where there is room for them (Abu, 2026-12-23: "for context menu/menu we need play this and custom
/// range at least").
struct AyahPlayMenuRow: View {
    let surah: Int
    let ayah: Int
    /// Raises Play Custom Range on this ayah.
    let onCustomRange: () -> Void

    var body: some View {
        MenuRow {
            MenuRowButton(String(localized: "Play This"), systemImage: "play.circle") {
                QuranPlayer.shared.playAyah(surahNumber: surah, ayahNumber: ayah)
            }

            // Each word's own clip in turn, lit as it sounds (WordClipPlayer); the same button stops it.
            Button {
                Settings.shared.hapticFeedback()
                WordClipPlayer.shared.toggle(surah: surah, ayah: ayah)
            } label: {
                WordByWordMenuLabel(surah: surah, ayah: ayah)
            }

            MenuRowButton(String(localized: "Range", comment: "A button that plays a range of ayahs the reader chooses, between Play This and By Word. One short word."), systemImage: "slider.horizontal.3", action: onCustomRange)
        }
    }
}

/// How every ayah menu that plays ends (Abu, 2026-12-29: "Play from ayah should probably just be a menu and it and play
/// this and range and whatnot should be at the bottom"): Play From Ayah behind its own line, over the row of three.
struct AyahPlayMenuGroup: View {
    let surah: Int
    let ayah: Int
    let onCustomRange: () -> Void

    var body: some View {
        Menu {
            ayahPlayFromMenuItems(surah: surah, ayah: ayah, settings: .shared, quranPlayer: .shared)
        } label: {
            Label("Play From Ayah", systemImage: "forward")
        }

        AyahPlayMenuRow(surah: surah, ayah: ayah, onCustomRange: onCustomRange)
    }
}

/// An ayah's own play menu, under the ▶ on its row, and the only one in the reader since the ⋯ beside it stopped playing
/// (Abu, 2026-12-25: "that's all for the play button and in the play button I want play from here"): who recites and how
/// often, then the playing itself, last (`AyahPlayMenuGroup`).
struct AyahPlaybackMenuItems: View {
    private let settings = Settings.shared
    private var quranPlayer: QuranPlayer { .shared }

    let surah: Int
    let ayah: Int
    let onChooseReciter: () -> Void
    let onCustomRange: () -> Void

    var body: some View {
        Button {
            settings.hapticFeedback()
            onChooseReciter()
        } label: {
            ChooseReciterMenuLabel()
        }

        Menu {
            RepeatCountMenuItems { count in
                quranPlayer.playAyah(surahNumber: surah, ayahNumber: ayah, repeatCount: count)
            }
        } label: {
            Label("Repeat Ayah", systemImage: "repeat")
        }

        Divider()

        AyahPlayMenuGroup(surah: surah, ayah: ayah, onCustomRange: onCustomRange)
    }
}

/// The deeper study of an ayah as one submenu, in the reader's ⋯ and the Quran tab's hold menu: similar ayahs, the
/// repeated phrases, the two comparisons and the AI summary. See Tafsir stays outside it, the study action a reader
/// reaches for most. Nothing when none of them applies. `open` raises the sheet, each host in its own way.
///
/// Similar Ayahs and Mutashabihat read against the Hafs text (the pack's targets and phrases are Hafs wording), as
/// the tafsir does: `readsHafs`. They show whenever the pack is bundled: probing "does THIS ayah have matches"
/// would parse 4.5 MB of JSON on menu open, so the sheet handles the no-matches case instead.
@ViewBuilder
func ayahStudyMenu(
    surah: Int,
    ayah: Int,
    readsHafs: Bool,
    settings: Settings,
    open: @escaping (AyahSecondarySheet) -> Void
) -> some View {
    let similar = readsHafs && SimilarAyahsStore.isBundled
    let mutashabihat = readsHafs && MutashabihatStore.isBundled
    let qiraah = settings.showQiraahDetails
    let translation = settings.isHafsDisplay
    // Hidden without Apple Intelligence rather than present and dead (the OnDeviceAsk pattern).
    let summarize = readsHafs && AyahSummarizeSheet.isOffered

    if similar || mutashabihat || qiraah || translation || summarize {
        Menu {
            if similar {
                // How many, and in how many surahs, under the title (Abu, 2026-11-28: "mention it
                // all when I hold down an ayah"): from the index, not the sheet's pack.
                let similarCount = SimilarAyahIndex.shared.count(surah: surah, ayah: ayah)
                Button {
                    settings.hapticFeedback()
                    open(.similarAyahs)
                } label: {
                    Label {
                        Text("Similar Ayahs")
                        if similarCount.ayahs > 0 {
                            Text(verbatim: SimilarAyahCountText.full(similarCount))
                        }
                    } icon: {
                        Image(systemName: "doc.text.magnifyingglass")
                    }
                }
            }

            // The repeated phrases (mutashabihat): the same sheet, opened on its phrases tab.
            if mutashabihat {
                let phraseCount = SimilarAyahIndex.shared.phraseCount(surah: surah, ayah: ayah)
                Button {
                    settings.hapticFeedback()
                    open(.mutashabihat)
                } label: {
                    Label {
                        Text("Mutashabihat")
                        if phraseCount > 0 {
                            Text(verbatim: SimilarAyahCountText.phrases(phraseCount))
                        }
                    } icon: {
                        Image(systemName: "text.quote")
                    }
                }
            }

            if (similar || mutashabihat) && (qiraah || translation) {
                Divider()
            }

            if qiraah {
                Button {
                    settings.hapticFeedback()
                    open(.qiraah)
                } label: {
                    Label("Qiraah Comparison", systemImage: "character.book.closed.fill.ar")
                }
            }

            if translation {
                Button {
                    settings.hapticFeedback()
                    open(.translations)
                } label: {
                    Label("Translation Comparison", systemImage: "character.book.closed")
                }
            }

            // The on-device summary of the ayah's tafsirs and translations.
            if summarize {
                Divider()

                Button {
                    settings.hapticFeedback()
                    open(.summarize)
                } label: {
                    Label("Summarize with AI", systemImage: "text.append")
                }
            }
        } label: {
            Label("Study Ayah", systemImage: "books.vertical")
        }
    }
}

/// A surah's play menu, row for row, wherever a surah is played from: the list reader's play button,
/// the page reader's footer and its folded top strip, and the About this Surah sheet (Abu, 2026-11-30:
/// "Needs to be consistency in play Surah button as well as choose reciter like genuinely"). The list
/// and page readers each carried their own copy of this menu, and the sheet a third, smaller one with
/// its own words ("Play 2×", "Play Forever", a RECITER card with "Change"); one list means the rows,
/// their order and their wording cannot drift apart again.
///
/// Choose Reciter leads, then the special ways (Custom Range, Repeat, Random), then the plain ones: Play Last
/// Listened (naming the surah), Play Ayah by Ayah, and Play Surah at the bottom, nearest the thumb (hosts keep declared
/// order with `fixedMenuOrder`). One line each and nothing under "Other Options" (Abu, 2026-12-23: "play button more
/// options looks messy and hard to understand"); the two that look alike say in a few words how they differ. With more
/// than one surah on screen (`onScreen`: page 604 carries 112, 113 and 114), Play Surah and Play Ayah
/// by Ayah ask which. Test Mode is not here: it is a way of READING, so it sits with the other reading
/// choices in the menu under the surah's name (Abu, 2026-11-30: "Should test mode be at the top instead of the bottom
/// player icon?").
struct SurahPlaybackMenuItems: View {
    private let settings = Settings.shared
    /// The riwayah (`isHafsDisplay`), Simple Mode's trims and the last listened surah, which the rows
    /// read: observed here so a menu built before one changed never shows the old rows.
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    private var quranPlayer: QuranPlayer { .shared }

    let surah: Surah
    /// Every surah on screen, in reading order. Empty or one: the rows act on `surah`.
    var onScreen: [Surah] = []
    /// Opens the reciter list (the host owns the sheet). Nil leaves the row out, as About this Surah
    /// does: its own reciter button sits right beside the play button (Abu, 2026-11-30).
    var onChooseReciter: (() -> Void)?
    /// Opens the custom range sheet (the host owns it). Nil leaves the row out.
    var onPlayCustomRange: (() -> Void)?
    /// Fires once playback has started from any row, so a sheet can close itself.
    var onStarted: (() -> Void)? = nil
    /// The menu of a page about one surah (Surah Info): the last listened surah is offered there only when it is
    /// that surah, as a way back into it (Abu, 2026-12-29: "for Surah info no point in having the play button have
    /// last listened Surah"). In the readers it is always there, whichever surah is open.
    var isAboutOneSurah = false

    private var asksWhichSurah: Bool { onScreen.count > 1 }

    /// "112: Al-Ikhlas", as the surah grid writes it.
    private static func choiceTitle(_ surah: Surah) -> String {
        "\(surah.id): \(surah.displayName)".localizedDigits
    }

    var body: some View {
        let canResumeLast = settings.lastListenedSurah?.surahNumber == surah.id

        // The reciter first, with a divider under it, so every play menu opens on who will recite.
        if let onChooseReciter {
            Button {
                settings.hapticFeedback()
                onChooseReciter()
            } label: {
                ChooseReciterMenuLabel()
            }

            Divider()
        }

        // Simple Mode drops these: Play Custom Range is the play button's hold, the repeats live in that
        // range's sheet, and the random picks go.
        if !settings.hides(.playOtherOptions) {
            // Ayah-level playback in a Hafs display only: the ayah audio is Hafs-numbered, so in
            // Warsh the highlight ran an ayah ahead for the whole surah (Quality Guide A5).
            if settings.isHafsDisplay, let onPlayCustomRange {
                Button {
                    settings.hapticFeedback()
                    onPlayCustomRange()
                } label: {
                    Label("Play Custom Range", systemImage: "slider.horizontal.3")
                }
            }

            Menu {
                RepeatCountMenuItems { count in
                    quranPlayer.playSurah(surahNumber: surah.id, surahName: surah.nameTransliteration,
                                          repeatCount: count)
                    onStarted?()
                }
            } label: {
                Label("Repeat Surah", systemImage: "repeat")
            }

            if settings.isHafsDisplay {
                Menu {
                    MenuRow {
                        MenuRowButton(String(localized: "Random Ayah"), systemImage: "shuffle.circle", columns: 2) {
                            playRandomAyah()
                        }
                        MenuRowButton(String(localized: "Random Reciter"), systemImage: "person.wave.2", columns: 2) {
                            playRandomReciter()
                        }
                    }
                } label: {
                    Label {
                        Text("Play Random", comment: "A menu line that opens two choices: a random ayah, or the surah by a random reciter.")
                    } icon: {
                        Image(systemName: "shuffle")
                    }
                }
            } else {
                Button {
                    settings.hapticFeedback()
                    playRandomReciter()
                } label: {
                    Label("Play Random Reciter", systemImage: "person.wave.2")
                }
            }

            Divider()
        }

        // In the readers, always there once something has been listened to, named, whichever surah is on screen
        // (Abu, 2026-12-20: "always have play last listened (X) where X is surah name no matter what").
        if let last = settings.lastListenedSurah, canResumeLast || !isAboutOneSurah {
            Button {
                settings.hapticFeedback()
                quranPlayer.playSurah(surahNumber: last.surahNumber, surahName: last.surahName,
                                      certainReciter: true)
                onStarted?()
            } label: {
                if isAboutOneSurah {
                    Label("Continue from \(formatMMSS(last.currentDuration).localizedDigits)", systemImage: "play.fill")
                } else {
                    Label("Play Last Listened (\(last.displaySurahName))", systemImage: "play.fill")
                }
            }
        }

        // Play Surah at the visual BOTTOM, nearest the thumb on a bottom bar, Play Ayah by Ayah over it. No
        // reciter caption: the Choose Reciter row already names the reciter (Abu, 2026-09-21: "no point in
        // saying the name twice").
        let playTitle = canResumeLast ? String(localized: "Play from Beginning") : String(localized: "Play Surah")
        if asksWhichSurah {
            if settings.isHafsDisplay {
                Menu {
                    ForEach(onScreen, id: \.id) { candidate in
                        Button {
                            settings.hapticFeedback()
                            playAyahByAyah(candidate)
                        } label: {
                            Text(Self.choiceTitle(candidate))
                        }
                    }
                } label: {
                    Label("Play Ayah by Ayah", systemImage: "list.number")
                }
            }

            Menu {
                ForEach(onScreen, id: \.id) { candidate in
                    Button {
                        settings.hapticFeedback()
                        playSurah(candidate)
                    } label: {
                        Text(Self.choiceTitle(candidate))
                    }
                }
            } label: {
                Label("Play Surah", systemImage: "memories")
            }
        } else {
            if settings.isHafsDisplay {
                Button {
                    settings.hapticFeedback()
                    playAyahByAyah(surah)
                } label: {
                    Image(systemName: "list.number")
                    Text("Play Ayah by Ayah")
                    Text("Follows along on the page", comment: "Under Play Ayah by Ayah in the play menu: the ayah being recited is lit and the page moves with it.")
                }
            }

            Button {
                settings.hapticFeedback()
                playSurah(surah)
            } label: {
                Image(systemName: "memories")
                Text(verbatim: playTitle)
                if settings.isHafsDisplay {
                    Text("One full recording", comment: "Under Play Surah in the play menu: the whole surah as one piece of audio.")
                }
            }
        }
    }

    private func playSurah(_ surah: Surah) {
        quranPlayer.playSurah(surahNumber: surah.id, surahName: surah.nameTransliteration)
        onStarted?()
    }

    private func playAyahByAyah(_ surah: Surah) {
        quranPlayer.playAyah(surahNumber: surah.id, ayahNumber: 1, continueRecitation: true)
        onStarted?()
    }

    private func playRandomAyah() {
        let ayahs = surah.ayahs.filter {
            $0.existsInQiraah(settings.displayQiraahForArabic, surahID: surah.id)
        }
        guard let randomAyah = ayahs.randomElement() else { return }
        quranPlayer.playAyah(surahNumber: surah.id, ayahNumber: randomAyah.id, continueRecitation: true)
        onStarted?()
    }

    /// One who recorded this surah, reading this riwayah where possible (R3): picked from all of them, a
    /// partial reciter was saved as the choice and the surah then failed.
    private func playRandomReciter() {
        guard let reciter = QuranPlayer.randomReciter(recording: surah.id,
                                                      displayQiraah: settings.displayQiraahForArabic) else { return }
        settings.setSelectedReciter(reciter)
        playSurah(surah)
    }
}

/// The "Apply Settings" menu body, shared by the list row's ellipsis menu, the ayah actions sheet's tile
/// and the multi-select bar (Abu, 2026-09-05): one checkmark row per display option, each flipping the
/// EFFECTIVE state of every ayah in `refs` (see `AyahDisplayOverrides.toggle`), several at once, and a
/// reset back to the app settings whenever any of them pins something. "Word by Word" is offered only
/// where the inline study layout can draw: the list reader, on Hafs.
@MainActor
@ViewBuilder
func ayahDisplayMenuItems(refs: Set<HighlightedAyahRef>, settings: Settings,
                          offersWordByWord: Bool) -> some View {
    let overrides = AyahDisplayOverrides.shared
    // The rows' checkmarks are read when the rows are BUILT, not on every opening of the menu: a pin
    // made from this menu left its own row unchecked the next time the menu opened, and the next tap
    // on that row then turned the pin OFF again (Abu, 2026-11-08: "select ayahs apply settings
    // doesn't work"; reproduced on the simulator from the Select Ayahs bar: Hide Tashkeel applied,
    // re-opened unchecked, tapped again and the tashkeel came back). The rows take a new identity
    // whenever the effective state of any option changes, so every opening builds them from the
    // store. The hosts all observe `AyahDisplayOverrides`, so a pin re-runs this builder.
    let stateCode = String(AyahDisplayOption.allCases.map { option -> Character in
        overrides.allOn(option, for: refs, settings: settings) ? "1" : "0"
    })

    ForEach(AyahDisplayOption.allCases, id: \.self) { option in
        if option != .wordByWord || (offersWordByWord && settings.isHafsDisplay) {
            Toggle(isOn: Binding(
                get: { overrides.allOn(option, for: refs, settings: settings) },
                set: { _ in
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) {
                        overrides.toggle(option, for: refs, settings: settings)
                    }
                }
            )) {
                Label(option.title, systemImage: option.systemImage)
            }
            // The app root styles every Toggle as a padded switch (`PaddedSwitchToggleStyle`), and
            // that style reaches into menu content too: on iOS 26 the menu then drew each row as
            // the label plus an empty second line with a stray checkmark (Abu, 2026-09-07: "what
            // the heck, this looks weird"). The automatic style hands the row back to the menu,
            // which renders it as the native checkmark row.
            .toggleStyle(.automatic)
        }
    }
    .id(stateCode)

    if overrides.hasOverride(refs) {
        Divider()

        Button(role: .destructive) {
            settings.hapticFeedback()
            withAnimation(.easeInOut) {
                overrides.reset(refs)
            }
        } label: {
            Label("Reset to App Settings", systemImage: "arrow.counterclockwise")
        }
    }
}
#endif

struct SurahContextMenu: View {
    private let settings = Settings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject var quranData = QuranData.shared
    /// Playback state from the coalesced snapshot, actions on the player (Phase 10.4).
    @ObservedObject private var nowPlaying = QuranPlayer.shared.nowPlaying
    private var quranPlayer: QuranPlayer { .shared }

    let surahID: Int
    let surahName: String

    let favoriteSurahs: Set<Int>

    @Binding var searchText: String
    @Binding var scrollToSurahID: Int

    var lastListened: Bool?

    private var isFavorite: Bool {
        favoriteSurahs.contains(surahID)
    }

    private var canAddToQueue: Bool {
        nowPlaying.isPlaying || nowPlaying.isPaused
    }

    var body: some View {
        #if DEBUG
        let _ = RenderCounter.hit("SurahContextMenu")
        #endif
        #if os(iOS)
        if let surah = quranData.surah(surahID) {
            MenuRow {
                MenuRowToggle(String(localized: "Favorite"), systemImage: isFavorite ? "star.fill" : "star", isOn: isFavorite) {
                    withAnimation(.easeInOut) { settings.toggleSurahFavoriteOrConfirm(surah: surahID) }
                }
                MenuRowButton(String(localized: "Share"), systemImage: "square.and.arrow.up") {
                    AppLinkShare.share(FocusItem.surah(surah).pageShare)
                }
                MenuRowButton(String(localized: "Full Screen"), systemImage: "arrow.up.left.and.arrow.down.right") {
                    FocusOverlayPresenter.shared.present(.surah(surah))
                }
            }
        }
        #else
        Button(role: isFavorite ? .destructive : .cancel) {
            settings.hapticFeedback()
            withAnimation(.easeInOut) {
                settings.toggleSurahFavoriteOrConfirm(surah: surahID)
            }
        } label: {
            Label(
                isFavorite ? "Unfavorite Surah" : "Favorite Surah",
                systemImage: isFavorite ? "star.fill" : "star"
            )
        }
        #endif

        #if os(iOS)
        // In the khatm, the surah as a whole: read elsewhere, or to be read again.
        if settings.quranSortMode == .khatm, settings.isHafsDisplay, let surah = quranData.surah(surahID) {
            let read = settings.khatmCompletedCount(for: surah)
            Divider()
            if read < surah.numberOfAyahs {
                Button {
                    settings.hapticFeedback()
                    withAnimation { settings.markKhatmSurahComplete(surah) }
                } label: {
                    Label("Mark Surah as Read", systemImage: "checkmark.circle")
                }
            }
            if read > 0 {
                Button {
                    settings.hapticFeedback()
                    RemovalConfirmation.present(title: String(localized: "Reset Khatm Progress?"), message: surah.displayName,
                                                confirmTitle: String(localized: "Reset Progress")) {
                        settings.resetKhatmProgress(for: surah)
                    }
                } label: {
                    Label("Mark Surah as Unread", systemImage: "arrow.counterclockwise")
                }
            }
        }
        #endif

        // The playback rows are a group of their own. Each is conditional, so their divider shows
        // only when one of them does.
        if settings.isHafsDisplay || lastListened == nil || canAddToQueue {
            Divider()
        }

        // An ayah's audio is Hafs-numbered, so the pick is a Hafs ayah (never one of the textless ids
        // minted for the beta riwayat) and the option shows in a Hafs display only (A5).
        if settings.isHafsDisplay {
        Button {
            settings.hapticFeedback()

            if let surah = quranData.surah(surahID) {
                if let randomAyah = surah.ayahs.filter({ !$0.textHafs.isEmpty }).randomElement() {
                    quranPlayer.playAyah(
                        surahNumber: surahID,
                        ayahNumber: randomAyah.id,
                        continueRecitation: true
                    )
                }
            }
        } label: {
            Label("Play Random Ayah", systemImage: "shuffle.circle")
        }
        }

        if lastListened == nil {
            Button {
                settings.hapticFeedback()

                quranPlayer.playSurah(surahNumber: surahID, surahName: surahName)
            } label: {
                #if os(iOS)
                ReciterCaptionedMenuLabel(title: String(localized: "Play Surah"), systemImage: "play.fill")
                #else
                Label("Play Surah", systemImage: "play.fill")
                #endif
            }
        }

        if canAddToQueue {
            Button {
                settings.hapticFeedback()
                quranPlayer.addSurahToQueue(surahNumber: surahID, surahName: surahName)
            } label: {
                Label("Add to Queue", systemImage: "text.line.last.and.arrowtriangle.forward")
            }
        }

        Divider()

        Button {
            settings.hapticFeedback()

            // Animated only while browsing: out of a search the whole list comes back first (`QuranView`).
            withAnimation(searchText.isEmpty ? .default : nil) {
                searchText = ""
                scrollToSurahID = surahID
                self.endEditing()
            }
        } label: {
            Text("Scroll To Surah")
            Image(systemName: "arrow.down.circle")
        }
    }
}

#if os(iOS)
enum TafsirAuthor: String, CaseIterable, Identifiable {
    // English (originally quranapi.pages.dev; now bundled as .tpk packs).
    case ibnKathir = "Ibn Kathir"
    case maarifUlQuran = "Maarif Ul Quran"
    case tazkirulQuran = "Tazkirul Quran"
    // Arabic (originally spa5k/tafsir_api; now bundled as .tpk packs).
    case ibnKathirArabic = "Tafsir Ibn Kathir (Arabic)"
    case tabariArabic = "Tafsir al-Tabari (Arabic)"
    case saadiArabic = "Tafsir as-Sa'di (Arabic)"

    var id: String { rawValue }

    /// The bundled pack for this edition (Resources/Data/Tafsir/{slug}.tpk, built by
    /// Tafsir-Corpus/build_tpk.py, then Scripts/tafsir_quran_words.py for the ayahs it quotes).
    var packSlug: String {
        switch self {
        case .ibnKathir:       return "en-tafsir-ibn-kathir"
        case .maarifUlQuran:   return "en-tafsir-maarif-ul-quran"
        case .tazkirulQuran:   return "en-tafsir-tazkirul-quran"
        case .ibnKathirArabic: return "ar-tafsir-ibn-kathir"
        case .tabariArabic:    return "ar-tafsir-al-tabari"
        case .saadiArabic:     return "ar-tafsir-as-saadi"
        }
    }

    var isArabic: Bool {
        switch self {
        case .ibnKathirArabic, .tabariArabic, .saadiArabic: return true
        default: return false
        }
    }

    static var englishCases: [TafsirAuthor] { allCases.filter { !$0.isArabic } }
    static var arabicCases: [TafsirAuthor] { allCases.filter { $0.isArabic } }

    var shortTitle: String {
        switch self {
        case .ibnKathir:       return "Ibn Kathir"
        case .maarifUlQuran:   return "Maarif"
        case .tazkirulQuran:   return "Tazkirul"
        case .ibnKathirArabic: return "ابنُ كَثِير"
        case .tabariArabic:    return "الطَّبَرِي"
        case .saadiArabic:     return "السَّعدِي"
        }
    }

    /// The heading shown above the tafsir body.
    var displayTitle: String {
        switch self {
        case .ibnKathirArabic: return "تَفسِيرُ ابنِ كَثِير"
        case .tabariArabic:    return "تَفسِيرُ الطَّبَرِي"
        case .saadiArabic:     return "تَفسِيرُ السَّعدِي"
        default:               return rawValue
        }
    }

    func matches(_ author: String) -> Bool {
        normalized(author) == normalized(rawValue)
    }

    private func normalized(_ text: String) -> String {
        text
            .lowercased()
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: "_", with: "")
            .replacingOccurrences(of: " ", with: "")
    }
}

/// The standard "this content comes from the Internet" card, used by the online translation
/// comparison so online-backed sheets all disclose it the same way. (The tafsir sheet no longer
/// qualifies - every tafsir is bundled and read offline.)
struct OnlineNoticeCard: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Loaded from the Internet", systemImage: "icloud.and.arrow.down")
                .font(.subheadline.weight(.semibold))

            Text(text)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.secondary.opacity(0.1))
        )
    }
}

/// One tafsir entry as the sheets consume it. `groupVerse` is the source's own group sentence,
/// verbatim ("You are reading a tafsir for the group of verses 2:4 to 2:5"), which the sheet's
/// existing parser turns into the "Al-Baqarah 2:4-5" title; the Arabic editions carry none.
struct AyahTafsirEntry: Identifiable {
    let author: String
    let groupVerse: String?
    /// The ayahs of this surah the passage covers (the pack's own run), the asked ayah always among them.
    let passageAyahs: ClosedRange<Int>
    /// As the pack has it, with the editors' notes in it (`TafsirNotes`): what the page draws.
    let content: String

    /// The passage without the notes: what is copied, shared, and read by the on-device model.
    var prose: String { TafsirNotes.without(content) }

    var id: String { author }
}

/// One group of a whole-surah tafsir (`TafsirStore.surahGroups`): ayahs `start...end`, and whether the
/// edition has a passage for them (read with `entry` at `start`).
struct TafsirSurahGroup: Identifiable, Equatable {
    let start: Int
    let end: Int
    let hasTafsir: Bool

    var id: Int { start }
    var range: ClosedRange<Int> { start...end }
}

/// The tafsir data layer: six memory-mapped bundled packs (Resources/Data/Tafsir/*.tpk), one per
/// edition. Everything is on disk inside the app, so every read is synchronous and offline - there
/// is no fetch, no cache to warm, and no download machinery. Opening a pack costs its ~75 KB ayah
/// index; a read decompresses one ~256 KB block through the shared TafsirBlockCache.
@MainActor
final class TafsirStore {
    static let shared = TafsirStore()

    private init() {
        // The decompressed blocks are rebuildable from the bundle in a millisecond each - under
        // real memory pressure they all go rather than letting jetsam make the decision (the
        // HadithStore pattern). The packs stay mapped: a memory map is not resident memory.
        NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main
        ) { _ in
            TafsirBlockCache.shared.purge()
        }
    }

    private var packs: [String: TafsirPack] = [:]
    /// Slugs whose bundled pack failed to open (missing from the bundle, or corrupt) - remembered
    /// so a broken pack is probed once, not on every read.
    private var failed: Set<String> = []

    private func pack(_ author: TafsirAuthor) -> TafsirPack? {
        let slug = author.packSlug
        if let open = packs[slug] { return open }
        guard !failed.contains(slug) else { return nil }
        guard let url = TafsirPack.bundledURL(slug), let pack = TafsirPack(slug: slug, url: url) else {
            failed.insert(slug)
            return nil
        }
        packs[slug] = pack
        return pack
    }

    /// One edition's tafsir for one ayah - synchronous, instant, always offline.
    func entry(author: TafsirAuthor, surah: Int, ayah: Int) -> AyahTafsirEntry? {
        guard let entry = pack(author)?.entry(surah: surah, ayah: ayah) else { return nil }
        return AyahTafsirEntry(author: author.rawValue, groupVerse: entry.groupVerse,
                               passageAyahs: min(entry.groupStart, ayah)...max(entry.groupEnd, ayah), content: entry.content)
    }

    /// One edition's tafsir for a WHOLE surah, in the edition's own groups, every ayah accounted for
    /// (Abu, 2026-11-30: "tafsir of full surah ... different tafsirs have different groupings but I want
    /// ALL the ayahs"). Each group is a run of ayahs that share one passage (the pack's group bounds), so
    /// a passage is read once, under all the ayahs it explains; a run of ayahs the edition says nothing
    /// about is a group with no passage, so no ayah is ever skipped. Read from the index alone: the
    /// passages themselves are decoded as each group comes on screen (`entry`).
    func surahGroups(author: TafsirAuthor, surah: Int, ayahCount: Int) -> [TafsirSurahGroup] {
        guard ayahCount > 0 else { return [] }
        let pack = pack(author)
        var groups: [TafsirSurahGroup] = []
        var ayah = 1
        while ayah <= ayahCount {
            if let bounds = pack?.group(surah: surah, ayah: ayah) {
                // The group runs from THIS ayah: a passage whose bounds start earlier was already
                // read with the group before it, and its end never runs past the surah.
                let end = min(max(bounds.end, ayah), ayahCount)
                groups.append(TafsirSurahGroup(start: ayah, end: end, hasTafsir: true))
                ayah = end + 1
            } else if let last = groups.last, !last.hasTafsir, last.end == ayah - 1 {
                groups[groups.count - 1] = TafsirSurahGroup(start: last.start, end: ayah, hasTafsir: false)
                ayah += 1
            } else {
                groups.append(TafsirSurahGroup(start: ayah, end: ayah, hasTafsir: false))
                ayah += 1
            }
        }
        return groups
    }

    /// Delete the pre-pack download cache, once. Before the editions shipped inside the app they
    /// were fetched to `Application Support/TafsirCache`, and a reader who had downloaded them all
    /// is carrying up to ~345 MB there that nothing will ever read again - and with the Downloads
    /// screen gone, no way to find it. Runs off-main at launch, and only until it succeeds.
    /// (The HadithStore.purgeLegacyDownloadCache pattern.)
    static func purgeLegacyDownloadCache() {
        let flag = "tafsirLegacyCachePurged"
        guard !UserDefaults.standard.bool(forKey: flag) else { return }
        Task.detached(priority: .background) {
            guard let base = try? FileManager.default.url(
                for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: false
            ) else { return }
            let directory = base.appendingPathComponent("TafsirCache", isDirectory: true)
            if FileManager.default.fileExists(atPath: directory.path) {
                try? FileManager.default.removeItem(at: directory)
            }
            await MainActor.run { UserDefaults.standard.set(true, forKey: flag) }
        }
    }
}

#endif

struct AyahContextMenuModifier<Attachment: MenuAttachment>: ViewModifier {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// NOT @ObservedObject (Phase 10.8): the body only calls `surah(_:)`, an index lookup; observing
    /// re-ran this modifier on every realized search/bookmark/grid row for each QuranData publish.
    private var quranData: QuranData { .shared }
    /// NOT @ObservedObject: the player is only ever touched inside button-action closures here, never
    /// in the render path - but observing it re-ran this modifier's body on every visible ayah row
    /// each time the player published (it publishes `currentAyahNumber` once per ayah while a surah
    /// plays). Observation invalidates whether or not the body reads the object.
    private var quranPlayer: QuranPlayer { .shared }

    let surah: Int
    let ayah: Int

    let favoriteSurahs: Set<Int>
    let bookmarkedAyahs: Set<String>

    @Binding var searchText: String
    @Binding var scrollToSurahID: Int

    let lastRead: Bool
    /// When true, the menu leads with "Hide for Today" + "Remove" (the Ayah of the Day card).
    var ayahOfTheDay: Bool = false
    /// When true, an ellipsis actions button is overlaid at the row's top-trailing corner - the
    /// HadithRow header grammar for the compact search rows, which reserve a 22pt slot for it. The
    /// button opens the SAME menu the long-press does, from the same modifier, so both entrances
    /// share every sheet and confirmation for free.
    var inlineEllipsis: Bool = false
    /// Grid tiles: the menu opens from a press-and-hold on the tile itself (`GridTileMenu`) and the
    /// tap runs `gridTileAction`, instead of a `contextMenu`. A `contextMenu` inside a grid lifts the
    /// WHOLE List row - every tile in the section at once - as its preview (Abu, 2026-09-19).
    var gridTileAction: (() -> Void)? = nil

    @State var showAyahSheet = false

    @State private var showingNoteSheet = false
    @State private var draftNote: String = ""
    @State private var showCustomRangeSheet = false
    /// The per-ayah Play/Repeat submenus offer the reciter too, so a recitation can be started with
    /// the right voice without leaving the ayah (Abu, 2026-09-19).
    @State private var showReciterPickerSheet = false
    @State private var showTafsirSheet = false
    /// About this Surah, after See Tafsir as in the ayah sheet and the reader's ⋯ (2026-12-13).
    @State private var showSurahInfoSheet = false
    @State private var showSimilarAyahsSheet = false
    @State private var showMutashabihatSheet = false
    @State private var showQiraahComparisonSheet = false
    @State private var showEnglishComparisonSheet = false
    @State private var showSelectTextSheet = false
    @State private var showSummarizeSheet = false

    private var isBookmarked: Bool {
        bookmarkedAyahs.contains("\(surah)-\(ayah)")
    }

    func containsProfanity(_ text: String) -> Bool {
        textContainsProfanity(text)
    }

    private func isNoteAllowed(_ text: String) -> Bool {
        !containsProfanity(text)
    }

    private var bookmarkIndex: Int? {
        settings.bookmarkIndex(surah: surah, ayah: ayah)
    }

    private var bookmark: BookmarkedAyah? {
        settings.bookmarkedAyah(surah: surah, ayah: ayah)
    }

    private var isBookmarkedHere: Bool { bookmarkIndex != nil }
    private var currentNote: String {
        settings.bookmarkNoteText(surah: surah, ayah: ayah)
    }

    #if os(iOS)
    /// `ayahStudyMenu`, each of its sheets presented from here.
    private var studyMenu: some View {
        ayahStudyMenu(surah: surah, ayah: ayah, readsHafs: settings.isHafsDisplay, settings: settings) { sheet in
            switch sheet {
            case .similarAyahs: showSimilarAyahsSheet = true
            case .mutashabihat: showMutashabihatSheet = true
            case .qiraah: showQiraahComparisonSheet = true
            case .translations: showEnglishComparisonSheet = true
            case .summarize: showSummarizeSheet = true
            default: break
            }
        }
    }

    /// Add Note on its own; once a note is saved, one row holds Edit and Remove (`NoteMenuRow`) instead of
    /// two rows (the reader rows' `noteMenuItems`).
    @ViewBuilder
    private var noteMenuItems: some View {
        if currentNote.isEmpty {
            Button {
                // Saving the note bookmarks the ayah: doing it here left a bookmark behind a cancelled note.
                settings.hapticFeedback()
                draftNote = currentNote
                showingNoteSheet = true
            } label: {
                Label("Add Note", systemImage: "note.text")
            }
        } else {
            NoteMenuRow {
                draftNote = currentNote
                showingNoteSheet = true
            } remove: {
                removeNote()
            }
        }
    }
    #endif

    private func setNote(_ text: String?) {
        settings.setBookmarkNote(surah: surah, ayah: ayah, note: text)
    }

    private func removeNote() {
        settings.removeBookmarkNoteWithUndo(surah: surah, ayah: ayah)
    }

    @State private var confirmDeleteForever = false

    /// Bookmarks the ayah, or asks before removing the bookmark (`Settings.toggleBookmarkOrConfirm`).
    private func toggleBookmarkOrConfirm() {
        settings.toggleBookmarkOrConfirm(surah: surah, ayah: ayah)
    }

    /// The full action list, shared verbatim by the long-press context menu and (when
    /// `inlineEllipsis` is on) the header ellipsis Menu - one list, two entrances, the HadithRow
    /// grammar. Lives on this modifier because every sheet it opens presents from here.
    #if os(iOS)
    /// Who is reciting, and a way to change it, inside the Play and Repeat submenus.
    @ViewBuilder
    private var chooseReciterButton: some View {
        Button {
            settings.hapticFeedback()
            showReciterPickerSheet = true
        } label: {
            ChooseReciterMenuLabel()
        }
    }

    @ViewBuilder
    private func menuItems(surahObj: Surah?) -> some View {
        // The reader rows' ⋯ menu block for block (user rule 2026-09-05: every ayah menu offers the same
        // actions in the same order), minus Apply Settings, whose per-ayah pins only the readers draw,
        // plus the surah's own actions as a last submenu. Four groups, ten rows at most (Abu,
        // 2026-10-21: "make sure not too long if need be put menus in menus"; it was twenty-three).
        // Named by the ayah's reference, as the hadith menus name their hadith (2026-12-13), over the three
        // things done most to an ayah, side by side (2026-12-21): Copy Ayah and Share Ayah closed the menu.
        MenuRow(surahObj.map { "\($0.displayName) \($0.id):\(ayah)" }) {
            MenuRowToggle(String(localized: "Bookmark"), systemImage: isBookmarked ? "bookmark.fill" : "bookmark",
                          isOn: isBookmarked) { toggleBookmarkOrConfirm() }
            MenuRowButton(String(localized: "Copy"), systemImage: "doc.on.doc") {
                ShareAyahSheet.copyAyahToPasteboard(surahNumber: surah, ayahNumber: ayah, settings: settings, quranData: quranData)
            }
            MenuRowButton(String(localized: "Share"), systemImage: "square.and.arrow.up") { showAyahSheet = true }
        }

        if ayahOfTheDay {
            Button(role: .destructive) {
                settings.hapticFeedback()
                withAnimation {
                    // The DAILY day (Fajr rollover by default), the key the card compares
                    // against: the calendar day hid nothing between midnight and Fajr (A10).
                    settings.ayahOfTheDayHiddenDate = settings.dailyDayKey()
                }
            } label: { Label("Hide for Today", systemImage: "eye.slash") }

            Button(role: .destructive) {
                settings.hapticFeedback()
                confirmDeleteForever = true
            } label: { Label("Remove", systemImage: "minus.circle") }

            Divider()
        } else if lastRead {
            // Remove only. Delete Forever used to turn the Show Last Read Ayah switch off, and that
            // switch left Quran Settings on 2026-10-25: a hide with no way back is no option at all.
            Button(role: .destructive) {
                settings.hapticFeedback()
                withAnimation {
                    settings.lastReadSurah = 0
                    settings.lastReadAyah = 0
                }
            } label: { Label("Remove", systemImage: "minus.circle") }

            Divider()
        }

        // Directly under the bookmark, because it IS a bookmark action: picking a color saves
        // the ayah and paints its bookmark in that color.
        AyahHighlightMenuRow(surah: surah, ayah: ayah, current: settings.bookmarkHighlight(surah: surah, ayah: ayah),
                             settings: settings)

        noteMenuItems

        Divider()

        if settings.isHafsDisplay {
            Button {
                settings.hapticFeedback()
                showTafsirSheet = true
            } label: {
                Label("See Tafsir", systemImage: "text.book.closed")
            }
        }

        // About this Surah, where the ayah sheet and the reader's ⋯ have it (Abu, 2026-12-13: "Also
        // have a button for Surah info").
        Button {
            settings.hapticFeedback()
            showSurahInfoSheet = true
        } label: {
            Label("Surah Info", systemImage: "info.circle")
        }

        studyMenu

        Button {
            settings.hapticFeedback()
            showSelectTextSheet = true
        } label: {
            // Not `highlighter`: that is the Highlight row's, three rows up in this same menu. The
            // actions sheet's symbol for it, so the row and the tile are one thing (2026-11-18).
            Label("Select Text", systemImage: "selection.pin.in.out")
        }

        // The surah's seven actions behind its name, where they used to run on inline under the ayah's.
        if let surah = surahObj {
            Menu {
                SurahContextMenu(
                    surahID: surah.id,
                    surahName: surah.nameTransliteration,
                    favoriteSurahs: favoriteSurahs,
                    searchText: $searchText,
                    scrollToSurahID: $scrollToSurahID
                )
            } label: {
                Label("Surah \(surah.displayName)", systemImage: "book.closed")
            }
        }

        // Playing is the menu's last group, as in the reader's ▶ (Abu, 2026-12-29). Who recites and how often stay one
        // submenu, since no ▶ sits beside a Quran tab row to hold them.
        if settings.isHafsDisplay {
            Divider()

            Menu {
                chooseReciterButton

                Menu {
                    RepeatCountMenuItems { count in
                        quranPlayer.playAyah(surahNumber: surah, ayahNumber: ayah, repeatCount: count)
                    }
                } label: {
                    Label("Repeat Ayah", systemImage: "repeat")
                }
            } label: {
                Label("Ayah Playback", systemImage: "music.note.list")
            }

            AyahPlayMenuGroup(surah: surah, ayah: ayah) { showCustomRangeSheet = true }
        }
    }
    #endif

    @ViewBuilder
    func body(content: Content) -> some View {
        // O(1) dictionary lookup, not an O(114) linear scan. This `body` re-evaluates whenever
        // `settings` publishes, and the modifier sits on every history/bookmark/favorite row - the
        // linear scan added up across all visible rows.
        let surahObj = quranData.surah(surah)

        #if os(iOS)
        // The menu goes on through `Attachment`, a type the caller picked, never an `if` here: this
        // modifier sits on List rows (bookmarks, history, search results), and a branch made each of
        // them a row the List builds to count (see `MenuAttachment`, `OneRow`).
        content
            .modifier(Attachment(items: AnyView(menuItems(surahObj: surahObj)), tileAction: gridTileAction))
            .overlay(alignment: .topTrailing) {
                if inlineEllipsis {
                    Menu {
                        menuItems(surahObj: surahObj)
                    } label: {
                        // The compact HadithRow's size (a 19 pt glyph in a 22 pt glass square), not the
                        // reader's 25/28: the reference pill beside it grew to 28 pt on 2026-10-22 and
                        // this button grew with it, which read as too big next to the hadith results'
                        // (Abu, 2026-11-01: "for ayah search the 3 ellipses button is too big ... is
                        // fine with Hadith"). Centered in the 28 pt slot the row reserves, which stays
                        // the hit target.
                        Image(systemName: "ellipsis.circle")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 19, height: 19)
                            .foregroundColor(settings.readerControlInk)
                            // The glass fills the 28pt slot, the reference pill's height (2026-11-16:
                            // hugging the 19pt glyph, the button sat 9pt shorter than the pill beside
                            // it). The glyph keeps the size Abu picked on 2026-11-01.
                            .frame(width: 28, height: 28)
                            .contentSurface(inRow: true)
                            .contentShape(Rectangle())
                    }
                    // Lands in the 28pt slot the compact search row reserves at its header's
                    // trailing edge, beside its 28pt reference pill; the 2pt matches the row's own
                    // vertical padding.
                    .padding(.top, 2)
                }
            }
            .sheet(isPresented: $showAyahSheet) {
                ShareAyahSheet(
                    surahNumber: surah,
                    ayahNumber: ayah
                )
                .smallMediumSheetPresentation(startLarge: ShareAyahSheet.opensLarge())
            }
            .sheet(isPresented: $showTafsirSheet) {
                if let surahObj = surahObj {
                    AyahTafsirSheet(
                        surahName: surahObj.nameTransliteration,
                        surahNumber: surahObj.id,
                        ayahNumber: ayah
                    )
                    .smallMediumSheetPresentation()
                }
            }
            .sheet(isPresented: $showSurahInfoSheet) {
                if let surahObj = surahObj {
                    SurahInfoSheet(surahName: surahObj.nameTransliteration, surahNumber: surahObj.id)
                        .environmentObject(settings)
                        .environmentObject(QuranData.shared)
                }
            }
            .sheet(isPresented: $showSimilarAyahsSheet) {
                SimilarAyahsSheet(surahNumber: surah, ayahNumber: ayah)
            }
            .sheet(isPresented: $showMutashabihatSheet) {
                SimilarAyahsSheet(surahNumber: surah, ayahNumber: ayah, initialTab: .phrases)
            }
            .sheet(isPresented: $showSelectTextSheet) {
                if let surahObj = surahObj, let ayahObj = quranData.ayah(surah: surah, ayah: ayah) {
                    SelectAyahTextSheet(surah: surahObj, ayah: ayahObj)
                        .smallMediumSheetPresentation()
                }
            }
            .sheet(isPresented: $showSummarizeSheet) {
                AyahSummarizeSheet(surahNumber: surah, ayahNumber: ayah)
            }
            .reciterPickerSheet(isPresented: $showReciterPickerSheet)
            .sheet(isPresented: $showCustomRangeSheet) {
                if let surahObj = surahObj {
                    PlayCustomRangeSheet(
                        surah: surahObj,
                        initialStartAyah: ayah,
                        initialEndAyah: PlayCustomRangeSheet.defaultEndAyah(
                            startAyah: ayah,
                            surah: surahObj,
                            displayQiraah: settings.displayQiraahForArabic
                        ),
                        onPlay: { selection in
                            quranPlayer.playCustomRange(selection)
                        },
                        onCancel: { showCustomRangeSheet = false }
                    )
                    .environmentObject(settings)
                    // Detents: the sheet's own (it opens at full height).
                }
            }
            .sheet(isPresented: $showQiraahComparisonSheet) {
                AyahQiraahComparisonSheet(surahNumber: surah, ayahNumber: ayah)
                    .smallMediumSheetPresentation()
                    .environmentObject(settings)
                    .environmentObject(quranData)
            }
            .sheet(isPresented: $showEnglishComparisonSheet) {
                AyahEnglishComparisonSheet(surahNumber: surah, ayahNumber: ayah)
                    .smallMediumSheetPresentation()
                    .environmentObject(settings)
                    .environmentObject(quranData)
            }
            .sheet(isPresented: $showingNoteSheet) {
                if let surah = surahObj {
                    NoteEditorSheet(
                        title: String(localized: "Note for \(surah.displayName) \(surah.id):\(ayah)"),
                        text: $draftNote,
                        onAttemptSave: { text in
                            if isNoteAllowed(text) {
                                setNote(text)
                                return true
                            } else {
                                return false
                            }
                        },
                        onCancel: {},
                        onSave: { setNote(draftNote) }
                    )
                    .smallMediumSheetPresentation()
                }
            }
            .confirmationDialog("Remove Ayah of the Day?", isPresented: $confirmDeleteForever, titleVisibility: .visible) {
                Button("Remove", role: .destructive) {
                    settings.hapticFeedback()
                    withAnimation {
                        settings.showAyahOfTheDay = false
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("You can re-enable Ayah of the Day later in Quran Settings.")
            }
        #else
        content
        #endif
    }
}

extension View {
    func ayahContextMenuModifier(
        surah: Int,
        ayah: Int,
        favoriteSurahs: Set<Int>,
        bookmarkedAyahs: Set<String>,
        searchText: Binding<String>,
        scrollToSurahID: Binding<Int>,
        lastRead: Bool = false,
        ayahOfTheDay: Bool = false,
        inlineEllipsis: Bool = false
    ) -> some View {
        self.modifier(AyahContextMenuModifier<RowMenuAttachment>(
            surah: surah,
            ayah: ayah,
            favoriteSurahs: favoriteSurahs,
            bookmarkedAyahs: bookmarkedAyahs,
            searchText: searchText,
            scrollToSurahID: scrollToSurahID,
            lastRead: lastRead,
            ayahOfTheDay: ayahOfTheDay,
            inlineEllipsis: inlineEllipsis,
            gridTileAction: nil
        ))
    }

    /// The same menu on a grid TILE: the tile's whole face opens it on a hold, and a tap is
    /// `gridTileAction` (`TileMenuAttachment`). The watch has no tile menu and draws the tile alone.
    func ayahContextMenuModifier(
        surah: Int,
        ayah: Int,
        favoriteSurahs: Set<Int>,
        bookmarkedAyahs: Set<String>,
        searchText: Binding<String>,
        scrollToSurahID: Binding<Int>,
        lastRead: Bool = false,
        ayahOfTheDay: Bool = false,
        inlineEllipsis: Bool = false,
        gridTileAction: @escaping () -> Void
    ) -> some View {
        #if os(iOS)
        self.modifier(AyahContextMenuModifier<TileMenuAttachment>(
            surah: surah,
            ayah: ayah,
            favoriteSurahs: favoriteSurahs,
            bookmarkedAyahs: bookmarkedAyahs,
            searchText: searchText,
            scrollToSurahID: scrollToSurahID,
            lastRead: lastRead,
            ayahOfTheDay: ayahOfTheDay,
            inlineEllipsis: inlineEllipsis,
            gridTileAction: gridTileAction
        ))
        #else
        self.modifier(AyahContextMenuModifier<RowMenuAttachment>(
            surah: surah,
            ayah: ayah,
            favoriteSurahs: favoriteSurahs,
            bookmarkedAyahs: bookmarkedAyahs,
            searchText: searchText,
            scrollToSurahID: scrollToSurahID,
            lastRead: lastRead,
            ayahOfTheDay: ayahOfTheDay,
            inlineEllipsis: inlineEllipsis,
            gridTileAction: nil
        ))
        #endif
    }
}

struct LeftSwipeActions: ViewModifier {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let surah: Int
    let favoriteSurahs: Set<Int>
    let bookmarkedAyahs: Set<String>?
    let bookmarkedSurah: Int?
    let bookmarkedAyah: Int?
    /// A search result's jump to the surah's own row, first on the edge (`ScrollDownButton`).
    var scrollDown: (() -> Void)? = nil

    private var isFavorite: Bool {
        favoriteSurahs.contains(surah)
    }

    private var isBookmarked: Bool {
        if let bookmarkedAyahs, let s = bookmarkedSurah, let a = bookmarkedAyah {
            return bookmarkedAyahs.contains("\(s)-\(a)")
        }
        return false
    }

    private var bookmarkIndex: Int? {
        let surah = bookmarkedSurah ?? 1
        let ayah = bookmarkedAyah ?? 1

        return settings.bookmarkIndex(surah: surah, ayah: ayah)
    }

    private var bookmark: BookmarkedAyah? {
        settings.bookmarkedAyah(surah: bookmarkedSurah ?? 1, ayah: bookmarkedAyah ?? 1)
    }

    private var isBookmarkedHere: Bool { bookmarkIndex != nil }

    private var currentNote: String {
        settings.bookmarkNoteText(surah: bookmarkedSurah ?? 1, ayah: bookmarkedAyah ?? 1)
    }

    private func toggleBookmarkOrConfirm(_ surah: Int, _ ayah: Int) {
        settings.toggleBookmarkOrConfirm(surah: surah, ayah: ayah)
    }

    func body(content: Content) -> some View {
        content
            #if os(iOS)
            .swipeActions(edge: .leading) {
                if let scrollDown { ScrollDownButton(action: scrollDown) }

                Button {
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) {
                        settings.toggleSurahFavoriteOrConfirm(surah: surah)
                    }
                } label: {
                    // Named, here and below (2026-12-26): VoiceOver offers a swipe by its label, and read these by
                    // the names of their symbols.
                    Label(isFavorite ? "Unfavorite Surah" : "Favorite Surah", systemImage: isFavorite ? "star.fill" : "star")
                }
                .tint(settings.accentColor.color)

                if let s = bookmarkedSurah, let a = bookmarkedAyah {
                    Button {
                        settings.hapticFeedback()
                        toggleBookmarkOrConfirm(s, a)
                    } label: {
                        Label(isBookmarked ? "Unbookmark Ayah" : "Bookmark Ayah", systemImage: isBookmarked ? "bookmark.fill" : "bookmark")
                    }
                    .tint(settings.accentColor.color)
                }
            }
            #endif
    }
}

public extension View {
    func leftSwipeActions(
        surah: Int,
        favoriteSurahs: Set<Int>,
        bookmarkedAyahs: Set<String>? = nil,
        bookmarkedSurah: Int? = nil,
        bookmarkedAyah: Int? = nil,
        scrollDown: (() -> Void)? = nil
    ) -> some View {
        modifier(LeftSwipeActions(
            surah: surah,
            favoriteSurahs: favoriteSurahs,
            bookmarkedAyahs: bookmarkedAyahs,
            bookmarkedSurah: bookmarkedSurah,
            bookmarkedAyah: bookmarkedAyah,
            scrollDown: scrollDown
        ))
    }
}

struct RightSwipeActions: ViewModifier {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// The swipe's play button is offered under Hafs only (`isHafsDisplay`), so the riwayah is watched:
    /// it publishes when a display setting changes, when the rows are drawn again anyway.
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    /// NOT @ObservedObject - action-closure use only; see AyahContextMenuModifier's note. This
    /// modifier also sits on every row, so player publishes fanned out across the whole list.
    private var quranPlayer: QuranPlayer { .shared }

    let surahID: Int
    let surahName: String
    let ayahID: Int?
    let certainReciter: Bool

    @Binding var searchText: String
    @Binding var scrollToSurahID: Int

    private func endEditing() {
        #if os(iOS)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #endif
    }

    func body(content: Content) -> some View {
        content
            #if os(iOS)
            .swipeActions(edge: .trailing) {
                Button {
                    settings.hapticFeedback()
                    quranPlayer.playSurah(
                        surahNumber: surahID,
                        surahName: surahName,
                        certainReciter: certainReciter
                    )
                } label: {
                    Label("Play Surah", systemImage: "play.fill")
                }
                .tint(settings.accentColor.color)

                // Only where the row's number is the recitation's (2026-12-25): the row counts as the reader
                // does and the player by Hafs, so under Warsh this recited the ayah before the one swiped.
                // The menus and the row buttons already keep a single ayah's play to Hafs.
                if let ayah = ayahID, settings.isHafsDisplay {
                    Button {
                        settings.hapticFeedback()
                        quranPlayer.playAyah(surahNumber: surahID, ayahNumber: ayah)
                    } label: {
                        Label("Play Ayah", systemImage: "play.circle")
                    }
                }

                Button {
                    settings.hapticFeedback()
                    withAnimation(searchText.isEmpty ? .default : nil) {
                        searchText = ""
                        scrollToSurahID = surahID
                        endEditing()
                    }
                } label: {
                    Label("Scroll To Surah", systemImage: "arrow.down.circle")
                }
                .tint(.secondary)
            }
            #endif
    }
}

public extension View {
    func rightSwipeActions(
        surahID: Int,
        surahName: String,
        ayahID: Int? = nil,
        certainReciter: Bool = false,
        searchText: Binding<String>,
        scrollToSurahID: Binding<Int>
    ) -> some View {
        modifier(RightSwipeActions(
            surahID: surahID,
            surahName: surahName,
            ayahID: ayahID,
            certainReciter: certainReciter,
            searchText: searchText,
            scrollToSurahID: scrollToSurahID
        ))
    }
}

#if os(iOS)
import SwiftUI

struct NoteEditorSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let title: String
    @Binding var text: String
    /// How many of the ayahs or hadiths this note is for already carry one of their own: saving asks first.
    var replacing: Int = 0
    /// Saves the note, or answers false when it may not be kept (the editor then says so).
    var onAttemptSave: (String) -> Bool
    var onCancel: () -> Void
    var onSave: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    // Both questions are asked from in here: hung on the view under the sheet, "Note not saved" could not
    // show over it, and the checkmark seemed to do nothing.
    @State private var confirmReplace = false
    /// The text the editor opened with, taken a moment after it appears: the presenters fill their draft in
    /// their own `onAppear`, which may run after this view's.
    @State private var original: String?

    private let maxChars: Int = 300

    private var characterCount: Int { text.count }
    private var remaining: Int { max(0, maxChars - characterCount) }
    private var isEmpty: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        SheetNavigationContainer {
            // It scrolls: at half height the box and the reminder are taller than the sheet, and centred in it
            // the box's first line lay under the title and its buttons.
            ScrollView { VStack(spacing: 12) {
                let cardFill   = Color(UIColor.secondarySystemBackground)
                let cardStroke = Color.primary.opacity(0.12)

                TextEditor(text: $text)
                    .padding(12)
                    .background(Color.clear)
                    .frame(height: 220)
                    .modifier(HideEditorScrollBackground())
                    .textInputAutocapitalization(.sentences)
                    .disableAutocorrection(false)
                    .accessibilityLabel("Note")
                    .onChange(of: text) { newValue in
                        if newValue.count > maxChars {
                            text = String(newValue.prefix(maxChars))
                        }
                    }
                    .background(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(cardFill)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .stroke(cardStroke, lineWidth: 1)
                    )

                Text("\(remaining) characters left")
                    .font(.footnote)
                    .monospacedDigit()
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Character limit")
                    .accessibilityValue("\(maxChars) limit, \(remaining) remaining")

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: "hands.sparkles")
                            .imageScale(.large)
                        Text("A respectful reminder")
                            .font(.headline)
                    }
                    .foregroundColor(.accentColor)

                    Text("Your note will appear next to the Quran, the Words of Allah ﷻ. Please keep it dignified and beneficial.")
                        .font(.subheadline)

                    VStack(alignment: .leading, spacing: 6) {
                        Label("Avoid profanity or insults", systemImage: "checkmark.seal")
                        Label("No mockery, slurs, or indecency", systemImage: "checkmark.seal")
                        Label("Keep remarks relevant and respectful", systemImage: "checkmark.seal")
                    }
                    .font(.footnote)
                    .foregroundColor(.secondary)

                    Text("May Allah ﷻ reward you, protect you, and keep us all firm upon the truth.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
                .padding()
                .accessibilityElement(children: .combine)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
                .background(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(cardFill)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(cardStroke, lineWidth: 1)
                )
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity) }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .accentWashedBackground()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) {
                        settings.hapticFeedback()
                        onCancel()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.semibold))
                    }
                    .tint(settings.accentColor.color)
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        settings.hapticFeedback()
                        if replacing > 0 { confirmReplace = true } else { save() }
                    } label: {
                        Image(systemName: "checkmark")
                            .font(.body.weight(.semibold))
                    }
                    .tint(settings.accentColor.color)
                    .disabled(isEmpty)
                }
            }
        }
        // A note being written is not thrown away by a pull on the sheet (2026-12-25): the draft lives only in
        // the presenter, which starts again from the saved note, so reaching down to read the ayah behind
        // lost everything typed. The X still cancels, and an untouched note still pulls down.
        .interactiveDismissDisabled(original != nil && text != original)
        .onAppear {
            DispatchQueue.main.async { if original == nil { original = text } }
        }
        .questionDialog("Replace Notes?", isPresented: $confirmReplace, titleVisibility: .visible) {
            Button("Replace", role: .destructive) { save() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Notes already written here: \(replacing). Saving puts this one in their place.")
        }
    }

    private func save() {
        guard onAttemptSave(text) else {
            AppNotice.shared.failed(String(localized: "Note not saved") + "\n" + String(localized: "Please keep notes Islamic and respectful."))
            return
        }
        // A note worth writing down is a small win for the review prompt
        // (AppReview.swift). Only remembered: the reading resumes as this closes.
        AppReviewManager.shared.bank(.small)
        dismiss()
    }
}

private struct HideEditorScrollBackground: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content.scrollContentBackground(.hidden)
        } else {
            content
                .onAppear {
                    UITextView.appearance().backgroundColor = .clear
                }
        }
    }
}

private struct SurahContextMenuPreviewContent: View {
    @State private var searchText = ""
    @State private var scrollToSurahID = 0

    var body: some View {
        Menu("Open Surah Actions") {
            SurahContextMenu(
                surahID: AlIslamPreviewData.surah.id,
                surahName: AlIslamPreviewData.surah.nameTransliteration,
                favoriteSurahs: [],
                searchText: $searchText,
                scrollToSurahID: $scrollToSurahID
            )
        }
        .padding()
    }
}

// The generic focus overlay lives in Helpers and knows nothing about the Quran; a surah teaches it how to
// render itself here, so the overlay stays usable in an app that ships without a Quran.
extension FocusItem {
    static func surah(_ surah: Surah) -> FocusItem {
        // The name honours Hide Tashkeel / Hide Dots like the list rows and toolbar title do.
        let displayName = Settings.shared.cleanedQuranArabic(surah.nameArabic)
        // Counted as the row that was held counts them: the reader's riwayah.
        let own = surah.numberOfAyahs(for: Settings.shared.displayQiraahForArabic)
        let ayahCount = own > 0 ? own : surah.numberOfAyahs
        let footnote = String(localized: "\(surah.type.capitalized.localizedDisplay) · \(ayahCount) ayahs")
        // In Arabic the hero already IS the name and there is no English meaning: the caption carries
        // the type and length alone, and the share text names the surah once.
        if AppLanguage.isArabicScript {
            return FocusItem(
                id: "surah-\(surah.id)",
                arabic: displayName,
                title: footnote,
                secondaryArabic: surah.idArabic,
                shareLabel: String(localized: "Share Surah"),
                shareText: String(localized: "Surah \(surah.id): \(surah.displayName)") + "\n" + footnote
            )
            .linked(to: .surah(surah.id), title: String(localized: "Surah \(surah.id): \(surah.displayName)"))
        }
        return FocusItem(
            id: "surah-\(surah.id)",
            arabic: displayName,
            title: "\(surah.id) · \(surah.nameTransliteration)",
            subtitle: surah.localizedMeaning,
            footnote: footnote,
            secondaryArabic: surah.idArabic,
            shareLabel: String(localized: "Share Surah"),
            shareText: String(localized: """
            Surah \(surah.id) - \(surah.nameTransliteration) (\(displayName))
            \(surah.localizedMeaning)
            \(surah.type.capitalized.localizedDisplay) · \(ayahCount) ayahs
            """)
        )
        .linked(to: .surah(surah.id), title: String(localized: "Surah \(surah.id): \(surah.displayName)"))
    }
}

#Preview {
    AlIslamPreviewContainer(embedInNavigation: false) {
        SurahContextMenuPreviewContent()
    }
}

/// Lets you pull text out of an ayah by hand: drag over any part of the Arabic, the transliteration, or a
/// translation and copy exactly that.
///
/// The reader already has "Copy Ayah", but that copies the whole thing in a fixed format. Selecting inside a row in
/// the surah list is fussy at best, because the row is competing for the same drag with the list's scroll. Lifting
/// the text into a sheet of its own gives the selection somewhere to live, and each block also gets a one-tap copy
/// for when the whole block is what you wanted.
struct SelectAyahTextSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @Environment(\.dismiss) private var dismiss

    let surah: Surah
    let ayah: Ayah

    @State private var copiedLabel: String?
    // The sheet's own riwayah, seeded from the reading view's, so switching here never disturbs the reader.
    @State private var selectedQiraah: String = Settings.normalizeLegacyRiwayahTag(Settings.shared.displayQiraah)

    // The reader's riwayah at open time - the numbering `ayah.id` was tapped under. Smart matching
    // anchors through Hafs from this origin; `selectedQiraah` moves with the picker, this never does.
    private let originQiraah: String = Settings.normalizeLegacyRiwayahTag(Settings.shared.displayQiraah)

    // Same preference the comparison sheet stores: follow the WORDS across riwayat (numbering differs),
    // not the raw number.
    @AppStorage("qiraahSmartComparison") private var smartAyahMatching = true

    // The sheet's own cleanup switches - the reading view's exact Hide Tashkeel / Hide Dots options,
    // seeded from its settings but scoped to the text you are selecting here.
    @State private var hideTashkeel = Settings.shared.cleanArabicText
    @State private var hideDots = Settings.shared.removeArabicDots

    // The sheet's own Arabic face, seeded from what the reader is showing for the current riwayah -
    // switching here restyles only the text being selected, never the reading view.
    @State private var selectedFontName: String = Settings.shared.quranArabicFontName(
        for: Settings.normalizeLegacyRiwayahTag(Settings.shared.displayQiraah)
    )

    private var usesCustomArabicFace: Bool {
        selectedFontName != Settings.systemArabicFontName
    }

    /// The tapped ayah's Hafs anchor (identity when the reader was on Hafs or a Kufi-counted riwayah).
    private var anchorHafsAyah: Int {
        QiraahComparison.hafsAnchor(surahID: surah.id, ayahNumber: ayah.id, tag: originQiraah, quranData: QuranData.shared)
    }

    /// The ayah whose ARABIC the sheet serves under `selectedQiraah`. Smart matching resolves the
    /// riwayah's own number for the tapped words via the Hafs anchor; off, the tapped ayah as-is (the
    /// old direct read, which for merged/shifted numbering shows whatever verse sits at that number).
    private var arabicAyah: Ayah {
        guard smartAyahMatching else { return ayah }
        let tag = Settings.Riwayah.canonicalTag(selectedQiraah)
        let number: Int
        if tag.isEmpty {
            number = anchorHafsAyah
        } else if let alignment = QiraahComparison.alignment(surahID: surah.id, tag: tag, quranData: QuranData.shared) {
            number = alignment.riwayahNumberForHafs[anchorHafsAyah] ?? ayah.id
        } else {
            number = ayah.id
        }
        return surah.ayahs.first(where: { $0.id == number }) ?? ayah
    }

    /// Hafs-keyed companions (transliteration, both translations) read from the Hafs anchor when smart
    /// matching is on, so they always describe the words in the Arabic block above.
    private var hafsAyah: Ayah {
        guard smartAyahMatching else { return ayah }
        return surah.ayahs.first(where: { $0.id == anchorHafsAyah }) ?? ayah
    }

    /// Smart matching finds the tapped words unnumbered in the selected riwayah: its alignment maps
    /// their Hafs ayah to nothing (the basmalah in the Madani count of al-Fatiha). `QiraahAyahResolver`
    /// calls that unavailable; `arabicAyah` falling back to the tapped number served that riwayah's
    /// unrelated ayah instead (Warsh 1:1's al-hamd under the basmalah's translation).
    private var anchorUnnumberedInSelectedQiraah: Bool {
        guard smartAyahMatching else { return false }
        let tag = Settings.Riwayah.canonicalTag(selectedQiraah)
        guard !tag.isEmpty,
              let alignment = QiraahComparison.alignment(surahID: surah.id, tag: tag, quranData: QuranData.shared) else { return false }
        return alignment.riwayahNumberForHafs[anchorHafsAyah] == nil
    }

    /// The rest of a split ayah: the selected riwayah's ayahs after `arabicAyah` that carry the same
    /// ONE Hafs ayah (al-Fatiha's last ayah is two in the Madani count), joined after it as
    /// `QiraahAyahResolver` joins them, so the Arabic block covers the whole translation below it.
    private var arabicSplitTail: [Ayah] {
        guard smartAyahMatching else { return [] }
        let tag = Settings.Riwayah.canonicalTag(selectedQiraah)
        guard !tag.isEmpty,
              let alignment = QiraahComparison.alignment(surahID: surah.id, tag: tag, quranData: QuranData.shared) else { return [] }
        let anchor = anchorHafsAyah
        var tail: [Ayah] = []
        var last = arabicAyah.id
        while alignment.hafsRangeForRiwayah[last + 1] == anchor...anchor,
              let piece = surah.ayahs.first(where: { $0.id == last + 1 }),
              piece.existsInQiraah(tag, surahID: surah.id) {
            tail.append(piece)
            last += 1
        }
        return tail
    }

    private var ayahExistsInSelectedQiraah: Bool {
        !anchorUnnumberedInSelectedQiraah && arabicAyah.existsInQiraah(selectedQiraah, surahID: surah.id)
    }

    /// Smart Ayah Matching only matters once the sheet's riwayah has moved away from the one the
    /// ayah was tapped under - on the same riwayah the resolution is the identity, so the toggle
    /// is noise (same rule as the share sheet).
    private var selectedQiraahDiffersFromOrigin: Bool {
        Settings.Riwayah.canonicalTag(selectedQiraah) != Settings.Riwayah.canonicalTag(originQiraah)
    }

    private var arabicText: String {
        // Resolve the FULL text (`clean: false`) and apply this sheet's own switches, like the share and
        // comparison sheets do. Passing `clean: hideTashkeel` would route through textCleanArabic, which
        // reads the READER's global Hide Dots itself - so the sheet's Hide Tashkeel would also strip dots
        // and its Hide Dots toggle couldn't restore them.
        // Words the selected riwayah does not number are shown in Hafs, as the share sheet shares them
        // (`unnumberedNotice`), not as that riwayah's ayah of the same number.
        let unnumbered = anchorUnnumberedInSelectedQiraah
        let base = unnumbered ? hafsAyah : arabicAyah
        var text = (unnumbered ? [base] : [base] + arabicSplitTail)
            .map {
                $0.displayArabicText(surahId: surah.id, clean: false, removeDots: false,
                                     qiraahOverride: unnumbered ? Settings.Riwayah.hafsTag : selectedQiraah)
            }
            .joined(separator: " ")
        if hideTashkeel {
            if surah.id == 1 && base.id == 1 && Ayah.opensWithTaawwudh(text) {
                text = Ayah.bismillahCleanArabic
            } else {
                text = text.removingArabicDiacriticsAndSigns
            }
        }
        if hideDots { text = text.removingArabicDots }
        return text
    }

    private var arabicFontName: String {
        selectedFontName
    }

    /// The riwayah section footer: names the resolved number when smart matching moved it, explains
    /// the numbering drift otherwise.
    private var riwayahFooterText: String {
        if smartAyahMatching {
            if arabicAyah.id != ayah.id {
                return String(localized: "Switching the riwayah changes the Arabic text only. Smart Ayah Matching: these words sit at ayah \(arabicAyah.id) in this riwayah (ayah numbering differs between riwayat), so that ayah is shown.")
            }
            return String(localized: "Switching the riwayah changes the Arabic text only. Ayah numbering can differ between riwayat: no ayah is ever missing, but some are joined or split differently. Smart Ayah Matching follows the words, so the matching ayah is shown even where numbering differs.")
        }
        return String(localized: "Switching the riwayah changes the Arabic text only. Ayah numbering can differ between riwayat: no ayah is ever missing, but some are joined or split differently (for example, \"Alif Lam Meem\" and \"Dhalika al-Kitab...\" form a single ayah in most qiraat). With Smart Ayah Matching off, the exact tapped number is shown as-is.")
    }

    /// The share sheet's notice for words the selected riwayah does not count as an ayah (the
    /// basmalah in the Madani count of al-Fatiha): they are not a neighbouring ayah's words, so the
    /// "not separate" line would be wrong, and the block below shows them in Hafs.
    private var unnumberedNotice: String {
        let riwayah = Settings.Riwayah.option(for: selectedQiraah).displayLabel(omitsDefaultSuffix: true)
        return String(localized: "\(riwayah) does not count these words as an ayah, so the Hafs text is shown.")
    }

    var body: some View {
        SheetNavigationContainer {
            List {
                Group {
                    // The riwayah whose Arabic is being selected stays a row: it picks the content.
                    // Everything that shapes the text (the face, the two cleanup switches, Smart Ayah
                    // Matching) is in the toolbar menu, so the text blocks come first (Design
                    // Grammar 6, the Qiraah Comparison sheet's layout; Abu, 2026-10-27).
                    if settings.showQiraahDetails {
                        Section {
                            ArabicTextRiwayahPicker(selection: $selectedQiraah, useMenuRow: true)
                        } footer: {
                            if anchorUnnumberedInSelectedQiraah {
                                Text(unnumberedNotice)
                            } else if selectedQiraahDiffersFromOrigin {
                                Text(riwayahFooterText)
                            }
                        }
                    }

                    if ayahExistsInSelectedQiraah || anchorUnnumberedInSelectedQiraah {
                        selectableBlock(
                            title: String(localized: "ARABIC"),
                            text: arabicText,
                            font: usesCustomArabicFace
                                ? .custom(arabicFontName, size: settings.fontArabicSize)
                                : .system(size: settings.fontArabicSize, design: .rounded),
                            isArabic: true
                        )
                    } else {
                        Section(header: Text("ARABIC")) {
                            Text("This ayah is not separate in this riwayah; its words are part of a neighboring ayah.")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                    }

                    if !hafsAyah.textTransliteration.isEmpty {
                        selectableBlock(
                            title: String(localized: "TRANSLITERATION"),
                            text: hafsAyah.textTransliteration,
                            font: .system(size: settings.englishFontSize),
                            isArabic: false
                        )
                    }

                    if let other = settings.otherMeaning(surah: surah.id, ayah: hafsAyah.id) {
                        selectableBlock(
                            title: other.name.localizedUppercase,
                            text: other.text,
                            font: .system(size: settings.englishFontSize),
                            isArabic: false
                        )
                    }

                    if !hafsAyah.textEnglishSaheeh.isEmpty {
                        selectableBlock(
                            title: "SAHEEH INTERNATIONAL",
                            text: hafsAyah.textEnglishSaheeh,
                            font: .system(size: settings.englishFontSize),
                            isArabic: false
                        )
                    }

                    if !hafsAyah.textEnglishMustafa.isEmpty {
                        selectableBlock(
                            title: "CLEAR QURAN (MUSTAFA KHATTAB)",
                            text: hafsAyah.textEnglishMustafa,
                            font: .system(size: settings.englishFontSize),
                            isArabic: false
                        )
                    }

                    Section {
                        Text("Press and drag over any part of the text above to select it, then copy. The button on each block copies that whole block.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .themedListRowBackground()
            }
            .applyConditionalListStyle()
            .navigationTitle(ayahSheetTitle(surahNumber: surah.id, ayahNumber: ayah.id))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) { optionsMenu }
            }
            .sheetDismissToolbar()
        }
    }

    /// What shapes the Arabic block, as the toolbar options menu: the face (six, so a submenu), the
    /// two cleanup switches, and Smart Ayah Matching once the riwayah has moved off the reader's.
    /// Shapes only the text in this sheet; the reading view keeps its own settings.
    private var optionsMenu: some View {
        Menu {
            ArabicFaceMenuRows(faces: [
                (Settings.hafsUthmaniFontName, String(localized: "Uthmani"), Settings.hafsUthmaniFontName),
                (Settings.warshUthmaniFontName, String(localized: "Maghribi"), Settings.warshUthmaniFontName),
                (Settings.indopakFontName, String(localized: "Indopak"), Settings.indopakFontName),
            ] + Settings.HijaziMarkStyle.allCases.map {
                // The Hijazi face's three mark styles, one row of their own.
                ($0.fontName, String(localized: "Hijazi (\($0.label))"), $0.fontName)
            } + [
                (Settings.kufiFontName, String(localized: "Kufi"), Settings.kufiFontName),
                (Settings.systemArabicFontName, String(localized: "Basic"), Settings.systemArabicFontName),
            ], selection: selectedFontName) { selectedFontName = $0 }
            // `.automatic`, not the app's padded switch: inside a menu that style draws double-height
            // rows with stray checkmarks (see the memory note on menu toggles).
            Toggle(isOn: $hideTashkeel) {
                Label("Hide Tashkeel and Signs", systemImage: "textformat")
                Text("Select the bare lettering")
            }
            .toggleStyle(.automatic)
            // Independent, like the settings page it is seeded from: gating this row on the one
            // above made "dots hidden, tashkeel shown" unreachable here too.
            Toggle(isOn: $hideDots) {
                Label("Hide Dots", systemImage: "circle.dotted")
                Text("Down to the Uthmani rasm")
            }
            .toggleStyle(.automatic)
            // The same words across riwayat (anchored through Hafs, like the comparison sheet) vs.
            // whatever verse sits at the raw tapped number. Only shown once the picker has moved
            // off the riwayah the ayah was tapped under: on the same riwayah the resolution is the
            // identity (same rule as the share sheet).
            if settings.showQiraahDetails, selectedQiraahDiffersFromOrigin {
                Divider()
                Toggle(isOn: $smartAyahMatching) {
                    Label("Smart Ayah Matching", systemImage: "wand.and.stars")
                    Text("Follow the same words where the numbering differs")
                }
                .toggleStyle(.automatic)
            }
        } label: {
            Image(systemName: "slider.horizontal.3")
        }
        .fixedMenuOrder()
        .tint(settings.accentColor.color)
        .accessibilityLabel("Text options")
    }

    @ViewBuilder
    private func selectableBlock(title: String, text: String, font: Font, isArabic: Bool) -> some View {
        Section {
            // A real (read-only) UITextView, not `Text(...).textSelection(.enabled)` - see the note
            // on `SelectableTextView` in Helpers/SelectableText.swift for why the modifier can't do
            // this job inside a List. This sheet was where that was first worked out; the type now
            // lives in Helpers so the rest of the app's prose can use it too.
            SelectableTextView(
                text: text,
                font: resolvedUIFont(font, isArabic: isArabic),
                isArabic: isArabic,
                lineSpacing: isArabic ? 8 : 2
            )
            // The transliteration and the translations keep their own direction in the Arabic interface.
            .contentDirection(of: text, applies: !isArabic)
            .padding(.vertical, 4)
        } header: {
            HStack {
                Text(title)

                Spacer()

                Button {
                    settings.hapticFeedback()
                    UIPasteboard.general.string = text.sentText
                    withAnimation(.easeInOut) { copiedLabel = title }
                    // Long enough to read, short enough that it doesn't linger into the next copy.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        withAnimation(.easeInOut) {
                            if copiedLabel == title { copiedLabel = nil }
                        }
                    }
                } label: {
                    Label(
                        copiedLabel == title ? "Copied" : "Copy",
                        systemImage: copiedLabel == title ? "checkmark" : "doc.on.doc"
                    )
                    .font(.caption.weight(.semibold))
                    .foregroundColor(settings.accentColor.color)
                }
                .buttonStyle(.plain)
                .textCase(nil)
            }
        }
    }

    /// The sheet's fonts are declared as SwiftUI `Font`s; the text view needs `UIFont`s. Resolved here rather
    /// than plumbed through, so the call sites keep reading the way the rest of the app's Arabic sites do.
    private func resolvedUIFont(_ font: Font, isArabic: Bool) -> UIFont {
        if isArabic {
            let size = CGFloat(settings.fontArabicSize)
            if usesCustomArabicFace, let custom = UIFont(name: arabicFontName, size: size) {
                return custom
            }
            return .roundedSystemFont(ofSize: size)
        }
        return .roundedSystemFont(ofSize: CGFloat(settings.englishFontSize))
    }
}

#endif
