import SwiftUI

/// A text style's point size, taking the Dynamic Type size so the caller has read it: a view that bakes
/// the size into a fixed font must depend on `dynamicTypeSize`, or a text-size change never re-renders it
/// (Quality Guide G9). `preferredFont` itself reads the app's current size.
func textStylePointSize(_ style: UIFont.TextStyle, at dynamicTypeSize: DynamicTypeSize) -> CGFloat {
    _ = dynamicTypeSize
    return UIFont.preferredFont(forTextStyle: style).pointSize
}

/// Measured widths for the fixed-format number badges ("100", "10:100"), keyed by template + text style
/// + the resolved font's point size (which tracks Dynamic Type). The measurement - `UIFont.preferredFont`
/// plus an `NSString.size` layout pass - used to run in every row body; the answer only changes when the
/// user's text size does. Main-thread only, like every row body that reads it.
enum BadgeWidthCache {
    private static var cache: [String: CGFloat] = [:]

    static func width(template: String, style: UIFont.TextStyle = .headline) -> CGFloat {
        let font = UIFont.preferredFont(forTextStyle: style)
        let key = "\(template)|\(style.rawValue)|\(font.pointSize)"
        if let cached = cache[key] { return cached }
        let width = (template as NSString).size(withAttributes: [.font: font]).width + 8
        cache[key] = width
        return width
    }
}

/// A slim, unobtrusive progress bar used under the last-read / last-listened rows.
struct TinyProgressBar: View {
    let fraction: Double
    let color: Color

    var body: some View {
        // The base capsule defines the bar's size (full width, fixed height); the fill is an overlay so it
        // never collapses to a sliver while the enclosing list row is still computing its layout.
        Capsule()
            .fill(color.opacity(0.22))
            .frame(height: 3)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .leading) {
                GeometryReader { geo in
                    Capsule()
                        .fill(color)
                        .frame(width: max(0, min(1, fraction)) * geo.size.width, height: 3)
                }
            }
            .accessibilityHidden(true)
    }
}

extension Juz {
    /// Where the juz begins and ends in the reader's own count: `startAyah` and `endAyah` are Hafs's.
    var readerStart: Int { QiraahComparison.readerNumber(forHafs: startAyah, surahID: startSurah) }
    var readerEnd: Int { QiraahComparison.readerSpan(forHafs: endAyah, surahID: endSurah).upperBound }
}

struct SurahRow: View, Equatable {
    /// Read wherever this view bakes a text style's size into a fixed font (`textStyleSize`): nothing
    /// else re-renders it when the user's text size changes (Quality Guide G9).
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// A text style's point size at the current Dynamic Type size (see `dynamicTypeSize`).
    private func textStyleSize(_ style: UIFont.TextStyle) -> CGFloat {
        textStylePointSize(style, at: dynamicTypeSize)
    }

    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    @ObservedObject private var quranContent = QuranContent.shared

    @ObservedObject private var quranDisplay = QuranDisplay.shared

    @ObservedObject private var systemSettings = SystemSettings.shared
    let surah: Surah
    /// Where a juz starts in the surah, or ends in it (`end`), and which juz.
    var ayah: Int?
    var end: Bool?
    var juz: Int?
    let favoriteState: Bool
    let showInfo: Bool
    let accentColor: AccentColor
    let useFontArabic: Bool
    let fontArabic: String
    let khatmCompletedAyahs: Int?
    let khatmTotalAyahs: Int?
    let searchQuery: String
    /// When true, renders the same row content wrapped as a grid card (so grid == list look).
    let grid: Bool
    // Snapshotted at init so `==` can see them: the body reads these through `settings`, and an Equatable view
    // that reads state its `==` ignores renders stale when that state changes.
    let sortModeKey: String
    let displayQiraahKey: String
    /// This surah holds the last-read position - its number pill gets a book badge
    /// (the favorite grammar, with a book instead of a star) so "continue here" reads at a glance.
    let isLastRead: Bool
    /// The listening twin: this surah holds the last-listened full-surah playback position, so the
    /// pill gets a speaker badge. Star > book > speaker when a surah qualifies for more than one.
    let isLastListened: Bool
    /// Compared alongside `accentColor`: with the `.custom` accent, `.color` resolves through this
    /// hex, so an edit to it must fail `==` - comparing only the enum case left visible rows on the
    /// old tint until they scrolled off (the `ReciterRow` fix, applied here too).
    let customAccentHex: String
    /// The Arabic surah name renders through `cleanedQuranArabic`, which reads these two toggles -
    /// snapshotted so flipping either re-renders visible rows. (`removeArabicDots` also feeds the
    /// compared `fontArabic` default, but only on Hafs - on other riwayat only this snapshot moves.)
    let cleanArabicKey: String
    /// "#87" after the Makkah or Madinah sign (`Settings.showRevelationNumber`). Not in the Revelation sort, whose rows
    /// lead with it.
    let showsRevelationNumber: Bool

    init(
        surah: Surah,
        ayah: Int? = nil,
        end: Bool? = nil,
        juz: Int? = nil,
        isFavorite: Bool? = nil,
        hideInfo: Bool? = nil,
        accentColor: AccentColor = Settings.shared.accentColor,
        useFontArabic: Bool = Settings.shared.useFontArabic,
        fontArabic: String = Settings.shared.quranDisplayFontName,
        khatmCompletedAyahs: Int? = nil,
        khatmTotalAyahs: Int? = nil,
        searchQuery: String = "",
        grid: Bool = false
    ) {
        self.surah = surah
        self.ayah = ayah
        self.end = end
        self.juz = juz
        self.favoriteState = isFavorite ?? Settings.shared.isSurahFavorite(surah: surah.id)
        self.showInfo = hideInfo.map { !$0 } ?? Settings.shared.showFullSurahRow
        self.accentColor = accentColor
        self.useFontArabic = useFontArabic
        self.fontArabic = fontArabic
        self.khatmCompletedAyahs = khatmCompletedAyahs
        self.khatmTotalAyahs = khatmTotalAyahs
        self.searchQuery = searchQuery
        self.grid = grid
        self.sortModeKey = Settings.shared.quranSortMode.rawValue
        self.displayQiraahKey = Settings.shared.displayQiraahForArabic ?? ""
        self.isLastRead = Settings.shared.saveLastReadAyah && Settings.shared.lastReadSurah == surah.id
        self.isLastListened = Settings.shared.lastListenedSurah?.surahNumber == surah.id
        self.customAccentHex = Settings.shared.customAccentColorHex
        self.cleanArabicKey = "\(Settings.shared.cleanArabicText ? 1 : 0)\(Settings.shared.removeArabicDots ? 1 : 0)" + Settings.shared.waslSignRaw
        #if os(iOS)
        self.showsRevelationNumber = Settings.shared.showRevelationNumber && Settings.shared.quranSortMode != .revelation
        #else
        self.showsRevelationNumber = false
        #endif
    }

    /// The Makkan or Madinan symbol after a name or a meaning, a step over the words it follows: at a
    /// caption's own size the Green Dome was a smudge.
    private var revelationMark: Text {
        let sign = surah.revelationSymbolText.font(.footnote).foregroundColor(.secondaryOnGlass)
        return revelationNumber.map { sign + Text(verbatim: "\u{00A0}" + $0).foregroundColor(.secondaryOnGlass) } ?? sign
    }

    private var revelationNumber: String? {
        showsRevelationNumber ? surah.revelationNumber : nil
    }

    private var revelationName: String {
        surah.type == "makkan" ? String(localized: "Makkan") : String(localized: "Madinan")
    }

    /// The row in words for VoiceOver: "Surah 1, Al-Fatihah, The Opener, Makkan, 7 ayahs", then whatever
    /// the row is showing about it (where a result starts, khatm progress, favorite, last read).
    private var spokenLabel: String {
        var parts = [String(localized: "Surah \(surah.id)"), surah.displayName, surah.displayMeaning, revelationName,
                     String(localized: "\(ayahCount) ayahs")].compactMap { $0 }
        if showsRevelationNumber, let order = surah.revelationOrder { parts.append(String(localized: "Revelation order \(order)")) }
        if let context = positionContextLine { parts.append(context) }
        if let khatmCompletedAyahs, let khatmTotalAyahs {
            parts.append(String(localized: "\(khatmCompletedAyahs) of \(khatmTotalAyahs) ayahs read"))
        }
        if favoriteState { parts.append(String(localized: "favorite")) }
        if isLastRead { parts.append(String(localized: "last read")) } else if isLastListened { parts.append(String(localized: "last listened")) }
        return parts.joined(separator: ", ")
    }

    private var pageCountLabel: String {
        SurahPageLength.label(twelfths: surah.pageLengthTwelfths)
    }

    private var startPageNumber: Int {
        surah.pageStart ?? surah.ayahs.compactMap(\.page).min() ?? 1
    }

    /// The reader's own count, as the surah's title says it (285 for al-Baqarah in Warsh); Hafs's while the
    /// riwayah's text is still loading.
    private var ayahCount: Int {
        let count = surah.numberOfAyahs(for: displayQiraahKey)
        return count > 0 ? count : surah.numberOfAyahs
    }

    private var ayahAndRevelationLine: Text {
        let line = Text("\(ayahCount) Ayahs \(surah.revelationSymbolText)")
        return revelationNumber.map { line + Text(verbatim: "\u{00A0}" + $0) } ?? line
    }

    private var sortedMetricLine: String? {
        switch settings.quranSortMode {
        case .ayahs:
            return surah.ayahCountLabel(for: settings.displayQiraahForArabic)
        case .page:
            return pageCountLabel
        case .words:
            return String(localized: "Words: \(surah.wordCount)")
        case .letters:
            return String(localized: "Letters: \(surah.letterCount)")
        default:
            return nil
        }
    }

    private var pageLine: String {
        String(localized: "Page \(startPageNumber)") + JoinSeparator.dot + pageCountLabel
    }

    /// Where the juz starts or ends in this surah, naming both: "Starts at 2:142" over the surah's name read as the
    /// surah starting there (Abu, 2026-12-29: "For starts at and ends at for juz make it clearer").
    private var positionContextLine: String? {
        guard let ayah else { return nil }
        let ends = end != nil
        #if os(iOS)
        if let juz {
            if ends {
                return ayah >= ayahCount ? String(localized: "Juz \(juz) ends here") : String(localized: "Juz \(juz) ends at ayah \(ayah)")
            }
            return ayah <= 1 ? String(localized: "Juz \(juz) starts here") : String(localized: "Juz \(juz) starts at ayah \(ayah)")
        }
        #endif
        // The wrist's row is a word narrower, under a header that already names the juz.
        return ends ? String(localized: "Ends at ayah \(ayah)") : String(localized: "Starts at ayah \(ayah)")
    }

    #if os(iOS)
    /// That line as the row draws it, under the name and the meaning: a flag where the juz starts, the checkered one
    /// where it ends, in the accent.
    private func positionLine(_ line: String) -> some View {
        (Text(Image(systemName: end == nil ? "flag.fill" : "flag.checkered")) + Text(verbatim: "\u{00A0}" + line))
            .font(.caption.weight(.semibold))
            .foregroundColor(accentColor.color)
            .lineLimit(2)
    }

    /// "12 of 286 Ayahs" in the khatm, once any of it is read, in the place and the words of the surah's own length,
    /// which says it all before that. One line in a tile too: "286 of 286 ayahs read" broke in two.
    private var khatmFact: Text? {
        guard let khatmCompletedAyahs, let khatmTotalAyahs, khatmCompletedAyahs > 0 else { return nil }
        return isKhatmComplete
            ? Text(Image(systemName: "checkmark")) + Text(verbatim: "\u{00A0}") + Text("All \(khatmTotalAyahs) Ayahs")
            : Text("\(khatmCompletedAyahs) of \(khatmTotalAyahs) Ayahs")
    }

    private func khatmFactLine(_ fact: Text) -> some View {
        fact
            .font(.caption2.weight(.semibold))
            .monospacedDigit()
            .foregroundColor(accentColor.color)
            .lineLimit(2)
    }
    #endif

    private var badgeWidth: CGFloat {
        BadgeWidthCache.width(template: "100")
    }

    /// The khatm's ring curves away from the corners the star and the book stand on, and is half the pill's height.
    private var onRing: Bool { khatmTotalAyahs != nil }

    private var isKhatmComplete: Bool {
        guard let khatmCompletedAyahs, let khatmTotalAyahs else { return false }
        return khatmTotalAyahs > 0 && khatmCompletedAyahs >= khatmTotalAyahs
    }

    /// The number on its pill, or in the khatm inside the ring that fills as the surah is read.
    @ViewBuilder
    private var surahNumber: some View {
        #if os(iOS)
        if let khatmCompletedAyahs, let khatmTotalAyahs {
            KhatmSurahRing(number: surah.id, read: khatmCompletedAyahs, total: khatmTotalAyahs, color: accentColor.color, size: badgeWidth + 2)
                .contentShape(Circle())
        } else {
            numberOnPill
        }
        #else
        numberOnPill
        #endif
    }

    private var numberOnPill: some View {
        Text("\(surah.id)")
            .font(.caption.weight(.bold))
            .foregroundColor(accentColor.color)
            .frame(width: badgeWidth)
            .frame(maxHeight: .infinity)
            .contentSurface(
                useColor: favoriteState ? 0.3 : nil,
                customTint: favoriteState ? accentColor.color : nil,
                inRow: true
            )
    }

    @ViewBuilder
    private var surahNumberPill: some View {
        surahNumber
            .onTapGesture {
                settings.hapticFeedback()
                settings.toggleSurahFavoriteOrConfirm(surah: surah.id)
            }
            .accessibilityLabel("Surah \(surah.id)\(isLastRead ? String(localized: ", last read") : isLastListened ? String(localized: ", last listened") : "")")
            // The favourite star keeps the RIGHT corner - that is where favouriting a surah has always
            // shown up. Reading position moves to the LEFT (user rule), so the two stop competing for one
            // corner: a favourited surah that is also where you left off now shows both badges, where the
            // star used to hide the book outright.
            .overlay(alignment: .topTrailing) {
                if favoriteState {
                    Image(systemName: "star.fill")
                        .font(.caption2)
                        .foregroundStyle(settings.accentColor.color)
                        .confirmPulse(.surah(surah.id), color: settings.accentColor.color)
                        .padding(4)
                        .offset(x: onRing ? 10 : 8, y: onRing ? -10 : -6)
                }
            }
            .overlay(alignment: .topLeading) {
                if isLastRead {
                    Image(systemName: "book.fill")
                        .font(.caption2)
                        .foregroundStyle(settings.accentColor.color)
                        .padding(4)
                        .offset(x: onRing ? -9 : -6, y: onRing ? -11 : -6)
                } else if isLastListened {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.caption2)
                        .foregroundStyle(settings.accentColor.color)
                        .padding(4)
                        .offset(x: onRing ? -9 : -6, y: onRing ? -11 : -6)
                }
            }
            .padding(.vertical, {
                if #available(iOS 26, *) { 0 } else { 8 }
            }())
    }
    
    var body: some View {
        #if os(iOS)
        Group {
            if grid { gridBody } else { listBody }
        }
        // One sentence per surah. Read child by child it was "١, الفَاتِحَة, 1:, Al-Fatihah, The Opener,
        // Kaaba": an Arabic digit, a bare colon, and "Kaaba" where the tile means Makkan.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenLabel)
        // The number pill's tap (list rows) favorites the surah; VoiceOver reaches it here.
        .accessibilityAction(named: favoriteState ? "Unfavorite" : "Favorite") {
            settings.toggleSurahFavoriteOrConfirm(surah: surah.id)
        }
        #else
        watchBody
            .contentShape(Rectangle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spokenLabel)
        #endif
    }

    #if os(watchOS)
    /// The phone's row on a wrist: the number in the accent, the surah's name over one line of facts,
    /// the Arabic name on the trailing edge in both interfaces. Two lines, 44 pt, where it stood 57 with
    /// the number twice and three facts in a row (2026-12-15).
    private var watchBody: some View {
        HStack(spacing: 3) {
            Text(verbatim: "\(surah.id)".localizedDigits)
                .font(.footnote.monospacedDigit().weight(.semibold))
                .foregroundStyle(accentColor.color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: 19, alignment: .leading)

            VStack(alignment: .leading, spacing: 0) {
                // The Arabic interface names the surah once, in Arabic.
                if !AppLanguage.isArabicScript {
                    Text(verbatim: surah.nameTransliteration)
                        .font(.system(.body, design: .rounded).weight(.semibold))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                // The 40 mm face has no room for both names on a line: the Arabic one stands on the
                // facts' line there, where the facts are the short side.
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    watchFacts
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if WatchScreen.isNarrow { watchArabicName }
                }
            }

            if !WatchScreen.isNarrow { watchArabicName }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        // The English name left, the Arabic right, in both interfaces.
        .environment(\.layoutDirection, .leftToRight)
    }

    private var watchArabicName: some View {
        // The Quran's own face, as the phone's row (Abu, 2026-12-15). On the 40 mm face it stands on the
        // short line under the English name, so its marks may reach up beside that name.
        Text(verbatim: Settings.shared.cleanedQuranArabic(surah.nameArabic))
            .arabicName(WatchScreen.isNarrow && !AppLanguage.isArabicScript ? .subheadline : .headline, face: .quran)
            .foregroundStyle(.primary)
            .padding(.top, WatchScreen.isNarrow && !AppLanguage.isArabicScript ? -7 : 0)
            .layoutPriority(1)
    }

    /// What the order the list is in measures, or the surah's length; led by the marks the phone's
    /// number pill wears (a favorite's star, the last read's book, the last listened's speaker).
    private var watchFacts: some View {
        HStack(spacing: 3) {
            if favoriteState { watchMark("star.fill") }
            if isLastRead { watchMark("book.fill") } else if isLastListened { watchMark("speaker.wave.2.fill") }

            Group {
                if let positionContextLine {
                    Text(verbatim: positionContextLine)
                } else if let khatmCompletedAyahs, let khatmTotalAyahs {
                    Text("\(khatmCompletedAyahs)/\(khatmTotalAyahs) ayahs")
                        .foregroundStyle(isKhatmComplete ? accentColor.color : .secondary)
                } else {
                    // The 40 mm face leaves the Kaaba and the mosque to the reader's header: with them
                    // beside the Arabic name each row shrank its line by a different amount.
                    (sortedMetricLine.map { Text(verbatim: $0) }
                        ?? (WatchScreen.isNarrow ? Text("\(ayahCount) Ayahs") : ayahAndRevelationLine))
                }
            }
            .monospacedDigit()
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
    }

    private func watchMark(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 9, weight: .semibold))
            .foregroundStyle(accentColor.color)
    }
    #endif

    #if os(iOS)
    // The normal surah row. Used in both the list and (wrapped as a card) the grid, so favorites look
    // identical to normal surahs in either layout.
    private var listBody: some View {
        HStack(alignment: .center) {
            surahNumberPill
                .padding(.trailing, 2)

            VStack(alignment: .leading, spacing: 2) {
                if AppLanguage.isArabicScript {
                    // The Arabic interface names the surah once: the Arabic name leads the column
                    // (carrying the revelation symbol the English meaning line carries), and neither
                    // the transliteration, the meaning nor the trailing name and number are drawn.
                    HighlightedSnippet(
                        source: Settings.shared.cleanedQuranArabic(surah.nameArabic),
                        term: searchQuery,
                        font: Font.arabic(fontArabic, size: textStyleSize(.title3)),
                        accent: accentColor.color,
                        fg: .primary,
                        trailingSuffix: showInfo ? "" : " ",
                        trailingSuffixFont: .caption,
                        trailingText: showInfo ? nil : revelationMark,
                        lineLimit: 1
                    )
                    .arabicFontDesign(custom: settings.quranDisplayUsesCustomArabicFace)
                    .minimumScaleFactor(0.75)
                } else {
                    // The line limits go INSIDE both snippets: HighlightedSnippet applies its own `.lineLimit`
                    // to the inner Text, so an outer clamp is silently overridden. Two lines, not one
                    // shrunk: a long meaning ("The Woman to be Examined") came out smaller than the short
                    // one in the next row, and still cut at large text (Abu, 2026-12-10: "it's chopped").
                    HighlightedSnippet(
                        source: surah.nameTransliteration,
                        term: searchQuery,
                        font: .subheadline.weight(.semibold),
                        accent: accentColor.color,
                        fg: .primary,
                        lineLimit: 2
                    )

                    HighlightedSnippet(
                        source: surah.localizedMeaning,
                        term: searchQuery,
                        font: .caption,
                        accent: accentColor.color,
                        fg: showInfo ? .primary : .secondaryOnGlass,
                        // A space that does not break: the picture wraps with the last word, never onto
                        // a line of its own (an iPad's portrait sidebar).
                        trailingSuffix: showInfo ? "" : "\u{00A0}",
                        trailingText: showInfo ? nil : revelationMark,
                        lineLimit: 2
                    )
                }

                if let context = positionContextLine { positionLine(context) }

                if showInfo {
                    Text(pageLine)
                        .font(.caption2)
                        .foregroundColor(.secondaryOnGlass)

                    // In the khatm the surah's length is what has been read of it, with the same sign after it.
                    if let khatmFact {
                        khatmFactLine(khatmFact + Text(verbatim: "\u{00A0}") + revelationMark)
                    } else {
                        ayahAndRevelationLine
                            .font(.caption2)
                            .foregroundColor(.secondaryOnGlass)
                    }

                    if let sortedMetricLine,
                       settings.quranSortMode == .words || settings.quranSortMode == .letters {
                        Text(sortedMetricLine)
                            .font(.caption2)
                            .foregroundColor(.secondaryOnGlass)
                    }
                } else if let sortedMetricLine {
                    Text(sortedMetricLine)
                        .font(.caption2)
                        .foregroundColor(.secondaryOnGlass)
                } else if let khatmFact {
                    khatmFactLine(khatmFact)
                }
            }
            .lineLimit(2)
            .minimumScaleFactor(0.85)
            .layoutPriority(1)
            .frame(maxWidth: .infinity, alignment: .leading)

            if !AppLanguage.isArabicScript {
                HStack {
                    HighlightedSnippet(
                        source: Settings.shared.cleanedQuranArabic(surah.nameArabic),
                        term: searchQuery,
                        font: Font.arabic(fontArabic, size: textStyleSize(.title3)),
                        accent: accentColor.color,
                        fg: .primary,
                        // HighlightedSnippet applies its own `.lineLimit` to the inner Text, which would otherwise
                        // override the row's outer `.lineLimit(1)` (the closest modifier wins) and let long Arabic
                        // names like آل عمران wrap to two lines.
                        lineLimit: 1
                    )
                    .arabicFontDesign(custom: settings.quranDisplayUsesCustomArabicFace)

                    Text(surah.idArabic)
                        .font(.custom(Settings.hafsUthmaniFontName, size: textStyleSize(.title1)))
                        .arabicFontDesign(custom: true)
                        .foregroundColor(accentColor.color)
                }
                .minimumScaleFactor(0.5)
            // As wide as it is, up to half the row: given half whatever it held, it broke "Juz 2 starts at ayah 142"
            // in two beside an empty stretch.
            .padding(.leading, 8)
            }
        }
        .lineLimit(1)
        .contentShape(Rectangle())
    }

    /// Custom grid tile: the same information as the list row, re-laid out vertically so it reads
    /// well in a narrow 2-column grid cell.
    ///
    /// CENTERED, every line (Abu, 2026-10-05: "everything that isnt a long thing like an AYAH or a
    /// HADITH ... everything else center"). These are short labels - a name, a number, a count - not
    /// prose, and down a narrow cell a ragged left edge under a centered icon read as misaligned.
    /// Only the summary tiles and the ayah/hadith text tiles stay leading, where the text is prose.
    private var gridBody: some View {
        VStack(alignment: .center, spacing: 2) {
            // Arabic id ornament + name on the top row. The favorite star is the tappable corner overlay
            // (`.gridFavoriteStar`) applied by the enclosing grid tile - NOT a second inline star here, which
            // is what produced the double star on a favorited surah. The id now prefixes the
            // transliteration below (e.g. "1: Al-Fatihah").
            //
            // Symmetric 20pt insets, not one trailing Spacer: the star overlay still needs its corner
            // kept clear, but a centered line has to be inset the SAME amount on both sides or the
            // text centers off the tile's true middle.
            HStack(spacing: khatmTotalAyahs == nil ? 4 : 8) {
                if let khatmCompletedAyahs, let khatmTotalAyahs {
                    KhatmSurahRing(number: surah.id, read: khatmCompletedAyahs, total: khatmTotalAyahs, color: accentColor.color, size: badgeWidth - 2)
                } else {
                    Text(surah.idArabic)
                        .font(.custom(Settings.hafsUthmaniFontName, size: textStyleSize(.title3)))
                        .arabicFontDesign(custom: true)
                        .foregroundColor(accentColor.color)
                }

                HighlightedSnippet(
                    source: Settings.shared.cleanedQuranArabic(surah.nameArabic),
                    term: searchQuery,
                    font: Font.arabic(fontArabic, size: textStyleSize(.title3)),
                    accent: accentColor.color,
                    fg: .primary,
                    lineLimit: 1
                )
                .arabicFontDesign(custom: settings.quranDisplayUsesCustomArabicFace)

                // The Arabic interface has no meaning line below to carry the revelation symbol.
                if AppLanguage.isArabicScript && !showInfo {
                    revelationMark
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            // At the height the Arabic asks for: held to the ring's, it was drawn at half its size.
            .fixedSize(horizontal: false, vertical: true)
            // The star overlay sits in the trailing corner, so this line alone needs room for it.
            // Taking that room from BOTH edges keeps it on the tile's true centre - the same centre
            // the transliteration and English lines below use, which carry no inset. An inset on the
            // trailing side only would clear the star but shift this line left of the other two.
            .padding(.horizontal, 20)

            // "107. Al-Ma'un" is one piece of English content: its own digits and its own direction, or
            // the Arabic interface turned it into ".١٠٧ Al-Ma'un". The Arabic interface draws neither it
            // nor the English meaning: the top line already names the surah in Arabic.
            if !AppLanguage.isArabicScript {
                // One run, number and name, so a name that wraps keeps its number on the first line.
                // The tiles are one board: a long name or meaning takes a second line, its row grows
                // with it, and it never comes out smaller than its neighbour's (Abu, 2026-12-10: "it's
                // chopped"). Inner line limits, as the list row's: an outer clamp is overridden.
                HighlightedSnippet(
                    source: surah.nameTransliteration,
                    term: searchQuery,
                    font: .subheadline.weight(.semibold),
                    accent: accentColor.color,
                    fg: .primary,
                    // The khatm's ring has the number.
                    leadingPrefix: khatmTotalAyahs == nil ? "\(surah.id). " : "",
                    leadingPrefixFont: .subheadline.monospacedDigit().weight(.bold),
                    leadingPrefixColor: accentColor.color,
                    lineLimit: 2
                )
                .leftToRightContent()
                .minimumScaleFactor(0.85)

                HighlightedSnippet(
                    source: surah.localizedMeaning,
                    term: searchQuery,
                    font: .caption,
                    accent: accentColor.color,
                    fg: showInfo ? .primary : .secondaryOnGlass,
                    trailingSuffix: showInfo ? "" : "\u{00A0}",
                    trailingText: showInfo ? nil : revelationMark,
                    lineLimit: 2
                )
                .minimumScaleFactor(0.85)
            }

            if let context = positionContextLine { positionLine(context) }

            if showInfo {
                Text(pageLine)
                    .font(.caption2)
                    .foregroundColor(.secondaryOnGlass)
                    .lineLimit(2)

                if let khatmFact {
                    khatmFactLine(khatmFact + Text(verbatim: "\u{00A0}") + revelationMark)
                } else {
                    ayahAndRevelationLine
                        .font(.caption2)
                        .foregroundColor(.secondaryOnGlass)
                        .lineLimit(2)
                }

                if let sortedMetricLine,
                   settings.quranSortMode == .words || settings.quranSortMode == .letters {
                    Text(sortedMetricLine)
                        .font(.caption2)
                        .foregroundColor(.secondaryOnGlass)
                        .lineLimit(2)
                }
            } else if let sortedMetricLine {
                Text(sortedMetricLine)
                    .font(.caption2)
                    .foregroundColor(.secondaryOnGlass)
                    .lineLimit(2)
            } else if let khatmFact {
                khatmFactLine(khatmFact)
            }

            Spacer(minLength: 0)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        // Favorites are tinted, everything else is clear - see the 99 Names grid for the same reasoning.
        .contentSurface(
            clear: !favoriteState,
            rectangle: true,
            useColor: favoriteState ? 0.25 : nil,
            customTint: favoriteState ? accentColor.color : nil,
            inRow: true
        )
        .contentShape(Rectangle())
    }
    #endif

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.surah == rhs.surah &&
        lhs.ayah == rhs.ayah &&
        lhs.end == rhs.end &&
        lhs.juz == rhs.juz &&
        lhs.favoriteState == rhs.favoriteState &&
        lhs.showInfo == rhs.showInfo &&
        lhs.accentColor == rhs.accentColor &&
        lhs.useFontArabic == rhs.useFontArabic &&
        lhs.fontArabic == rhs.fontArabic &&
        lhs.khatmCompletedAyahs == rhs.khatmCompletedAyahs &&
        lhs.khatmTotalAyahs == rhs.khatmTotalAyahs &&
        lhs.searchQuery == rhs.searchQuery &&
        lhs.grid == rhs.grid &&
        lhs.sortModeKey == rhs.sortModeKey &&
        lhs.displayQiraahKey == rhs.displayQiraahKey &&
        lhs.isLastRead == rhs.isLastRead &&
        lhs.isLastListened == rhs.isLastListened &&
        lhs.customAccentHex == rhs.customAccentHex &&
        lhs.cleanArabicKey == rhs.cleanArabicKey &&
        lhs.showsRevelationNumber == rhs.showsRevelationNumber
    }
}

extension Surah {
    /// "#87": where the surah came in the order of revelation.
    var revelationNumber: String? {
        revelationOrder.map { "#\($0)".localizedDigits }
    }
}

struct SurahAyahRow: View, Equatable {
    /// Read wherever this view bakes a text style's size into a fixed font (`textStyleSize`): nothing
    /// else re-renders it when the user's text size changes (Quality Guide G9).
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// A text style's point size at the current Dynamic Type size (see `dynamicTypeSize`).
    private func textStyleSize(_ style: UIFont.TextStyle) -> CGFloat {
        textStylePointSize(style, at: dynamicTypeSize)
    }

    /// Bumped when an off-main tajweed paint for this row lands (see `arabicTajweedText`).
    @State private var tajweedPaintGeneration = 0
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    var surah: Surah
    var ayah: Ayah
    var note: String? = nil
    var disableTajweedColors: Bool = false
    /// When true, renders the same single-line row content wrapped as a grid card (grid == list look).
    var grid: Bool = false
    /// Multiplier on the Arabic line's font size (default matches the normal row). Pass a smaller value
    /// for compact contexts such as the page/juz starting-ayah lists.
    var arabicScale: CGFloat = 1.1
    /// Folds every settings field the body reads (fonts, tajweed, translation toggles) so `==` stays correct
    /// when the user changes appearance - see `Settings.ayahRenderSettingsSignature`. Captured at
    /// construction, so the parent re-rendering on a settings change delivers a fresh signature.
    var renderSettingsSignature: String = Settings.shared.ayahRenderSettingsSignature

    /// This row builds tajweed AttributedStrings and beginner-mode spaced Arabic in its body, and it sits
    /// in lists (last read, bookmarks, histories) whose parents re-render on every playback tick. The
    /// bookmark state is deliberately NOT compared: it lives in observed `Settings`, whose publish
    /// invalidates this row directly - bypassing `==` - so a toggle always redraws.
    static func == (l: Self, r: Self) -> Bool {
        l.surah.id == r.surah.id && l.ayah.id == r.ayah.id &&
        l.note == r.note &&
        l.disableTajweedColors == r.disableTajweedColors &&
        l.grid == r.grid &&
        l.arabicScale == r.arabicScale &&
        l.renderSettingsSignature == r.renderSettingsSignature
    }

    private var isBookmarked: Bool {
        // Through the indexed accessor, not a scan of the list: this row renders in the bookmarks list,
        // the histories, and the search results, all of which mount many of it at once.
        settings.isBookmarked(surah: surah.id, ayah: ayah.id)
    }

    /// A highlighted ayah's bookmark carries the highlight's color into every list that shows it - the
    /// bookmarks list, the histories, the search results - so the color is a property of the SAVED ayah
    /// rather than something that only exists on the page you highlighted it on.
    private var bookmarkTint: Color {
        settings.bookmarkHighlight(surah: surah.id, ayah: ayah.id)?.color ?? settings.accentColor.color
    }

    private func toggleBookmarkOrConfirm() {
        settings.toggleBookmarkOrConfirm(surah: surah.id, ayah: ayah.id)
    }

    private func arabicDisplayText() -> String {
        let clean = settings.cleanArabicText
        let text = ayah.displayArabicText(surahId: surah.id, clean: clean)
        return settings.beginnerMode ? text.beginnerSpaced : text
    }

    private var shouldShowTajweedColors: Bool {
        if disableTajweedColors { return false }
        return settings.showTajweedColors
            && settings.showArabicText
            && settings.isHafsDisplay
    }

    private func arabicTajweedText() -> AttributedString? {
        guard shouldShowTajweedColors else { return nil }
        // The raw text to paint, and the text on screen (Hide Dots applies with or without Hide
        // Tashkeel; the store's default follows the same setting).
        let text = ayah.rawArabicText(surahId: surah.id)
        let displayText = ayah.displayArabicText(surahId: surah.id, clean: settings.cleanArabicText)
        let renderedDisplayText = settings.beginnerMode ? displayText.beginnerSpaced : displayText
        // The paint completion bumps `tajweedPaintGeneration`, but SwiftUI re-evaluates a body only
        // for state the body READ: a bumped-but-never-read @State is a silent no-op, and the row kept
        // its plain first paint until something else re-rendered it (a tap, a font change, even the
        // screenshot that "verified" this path). Reading it here, inside the body pass, is the
        // dependency (2026-09-05, Abu: "some ayahs have tajweed off unless I tap a word or an ayah").
        _ = tajweedPaintGeneration
        switch TajweedStore.shared.cachedAttributedText(
            surah: surah.id,
            ayah: ayah.id,
            text: text,
            displayText: renderedDisplayText,
            cleanDisplayText: settings.cleanArabicText,
            beginnerSpacing: settings.beginnerMode
        ) {
        case .painted(let styled):
            return styled
        case .nothing:
            return nil
        case nil:
            // Ahead of the warm: never the cluster analysis in body. Paint off main and re-render
            // this one row (the @State bump) when the cache holds it (see `AyahRow`).
            TajweedStore.shared.paintOffMain(
            surah: surah.id,
            ayah: ayah.id,
            text: text,
            displayText: renderedDisplayText,
            cleanDisplayText: settings.cleanArabicText,
            beginnerSpacing: settings.beginnerMode
            ) { tajweedPaintGeneration &+= 1 }
            return nil
        }
    }

    private var tajweedAnimationKey: String {
        // The shared signature, so a custom rule color repaints here as a hidden category does.
        let categorySignature = settings.tajweedCategoryVisibilitySignature
        return [
            settings.showTajweedColors ? "1" : "0",
            settings.cleanArabicText ? "1" : "0",
            settings.removeArabicDots ? "1" : "0",
            settings.beginnerMode ? "1" : "0",
            settings.displayQiraah,
            settings.waslSignRaw,
            categorySignature
        ].joined(separator: "|")
    }
    
    #if os(iOS)
    private var badgeWidth: CGFloat {
        BadgeWidthCache.width(template: "10:100")
    }

    private var listBody: some View {
        HStack {
            VStack {
                ZStack(alignment: .topTrailing) {
                    Text("\(surah.id):\(ayah.id)")
                        .font(.headline)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .frame(width: badgeWidth + 6, alignment: .center)
                        .padding(.vertical, 7)
                        .padding(.horizontal, 4)
                        .contentSurface(
                            useColor: isBookmarked ? 0.3 : nil,
                            customTint: isBookmarked ? bookmarkTint : nil,
                            interactive: false,
                            inRow: true
                        )
                        .onTapGesture {
                            settings.hapticFeedback()
                            toggleBookmarkOrConfirm()
                        }

                    if isBookmarked {
                        Image(systemName: "bookmark.fill")
                            .font(.caption2)
                            .foregroundStyle(bookmarkTint)
                            .confirmPulse(.ayah(surah: surah.id, ayah: ayah.id), color: bookmarkTint)
                            .padding(4)
                            .offset(x: 8, y: -6)
                    }
                }

                Text(surah.displayName)
                    .font(.caption)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .frame(width: 74, alignment: .center)
            .foregroundColor(settings.accentColor.color)
            .padding(.trailing, 8)

            ayahContent
        }
        .padding(.vertical, 2)
    }
    #endif

    /// The English lines' font, and the gap between the lines: smaller on the wrist, where the ayah
    /// has the row's width and the reference its own line above it.
    private var lineFont: Font {
        #if os(watchOS)
        return .footnote
        #else
        return .subheadline
        #endif
    }

    private var lineSpacing: CGFloat? {
        #if os(watchOS)
        return 0
        #else
        return nil
        #endif
    }

    /// The ayah text (note, or Arabic + transliteration + English, single line each) shared by the
    /// list row and the grid tile so they show identical information.
    @ViewBuilder
    private var ayahContent: some View {
        if let note = note {
            Text(note)
                .font(lineFont)
                .foregroundColor(.primary)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .lineLimit(1)
        } else {
            VStack(spacing: lineSpacing) {
                // Under another riwayah the Arabic stands in whatever its switch says, as in the reader: the
                // transliteration and the English are Hafs's, and with Show Arabic off the row had no ayah (2026-12-26).
                if settings.showArabicText || !settings.isHafsDisplay {
                    HighlightedSnippet(
                        source: arabicDisplayText(),
                        term: "",
                        font: Font.arabic(settings.quranDisplayFontName, size: textStyleSize(.subheadline) * arabicScale),
                        accent: settings.accentColor.color,
                        fg: .primary,
                        preStyledSource: arabicTajweedText(),
                        beginnerMode: settings.beginnerMode,
                        lineLimit: 1
                    )
                        .arabicFontDesign(custom: settings.quranDisplayUsesCustomArabicFace)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
                        .environment(\.layoutDirection, .leftToRight)
                }

                if settings.showTransliteration, settings.isHafsDisplay {
                    Text(ayah.textTransliteration)
                        .font(lineFont)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .lineLimit(1)
                        .leftToRightContent()
                }

                // One line of meaning: the language the reader chose, else the English that is on.
                if settings.isHafsDisplay, let other = settings.otherMeaning(surah: surah.id, ayah: ayah.id) {
                    Text(other.text)
                        .font(lineFont)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .lineLimit(1)
                        .contentDirection(of: other.text)
                } else if settings.showEnglishSaheeh, settings.isHafsDisplay {
                    Text(ayah.textEnglishSaheeh)
                        .font(lineFont)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .lineLimit(1)
                        .leftToRightContent()
                } else if settings.showEnglishMustafa, settings.isHafsDisplay {
                    Text(ayah.textEnglishMustafa)
                        .font(lineFont)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .lineLimit(1)
                        .leftToRightContent()
                }
            }
            .foregroundColor(.primary)
        }
    }

    #if os(iOS)
    /// Custom grid tile: the same ayah information as the list row, laid out vertically for a 2-column cell.
    /// Styled to match a favorited `SurahRow` grid tile - accent-tinted conditional glass when bookmarked -
    /// with a tappable bookmark in the corner (the counterpart of SurahRow's corner favorite star).
    ///
    /// The REFERENCE line centres like every other short tile label; `ayahContent` below it stays
    /// leading, because that is the ayah itself (Abu, 2026-10-05: everything centres except "a long
    /// thing like an AYAH or a HADITH"). So this one tile is deliberately mixed: a centered heading
    /// over left-aligned prose.
    private var gridBody: some View {
        VStack(alignment: .center, spacing: 6) {
            // A long reference takes a second line, its row growing with it, rather than shrinking to
            // half beside its neighbour (Abu, 2026-12-10: "it's chopped").
            Text("\(surah.displayName) \(surah.id):\(ayah.id)")
                .font(.subheadline.monospacedDigit().weight(.semibold))
                .foregroundColor(settings.accentColor.color)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .multilineTextAlignment(.center)
                // Both edges, so the centered reference clears the corner bookmark symmetrically.
                .padding(.horizontal, 20)

            // The ayah stays prose: left edge straight, full width of the cell.
            ayahContent
                .frame(maxWidth: .infinity, alignment: .leading)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(12)
        // Always CLEAR glass, even when bookmarked - the accent-filled bookmark icon in the corner carries
        // the state; a tinted card here read as too loud next to the surah grid.
        .contentSurface(clear: true, rectangle: true, inRow: true)
        .overlay(alignment: .topTrailing) {
            Image(systemName: isBookmarked ? "bookmark.fill" : "bookmark")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(isBookmarked ? bookmarkTint : .secondary)
                .confirmPulse(.ayah(surah: surah.id, ayah: ayah.id), isOn: isBookmarked, color: bookmarkTint)
                // Same fix as `gridFavoriteStar`: the target is a 30pt square centered on the GLYPH.
                // The old shape came after the corner paddings and inflated by 10 more, hit-testing a
                // ~40pt+ zone that swallowed the tile's right side (taps opened the bookmark, not the ayah).
                .frame(width: 30, height: 30)
                .contentShape(Rectangle())
                .onTapGesture {
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) { toggleBookmarkOrConfirm() }
                }
                .padding(.top, 1)
                .padding(.trailing, 2)
                .accessibilityLabel(isBookmarked ? "Remove bookmark" : "Add bookmark")
        }
        .contentShape(Rectangle())
    }
    #endif

    #if os(watchOS)
    /// The row on a wrist: where the ayah is on one line, then the ayah, the width of the row. Beside the
    /// reference's own column it had room for three words.
    private var watchBody: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 4) {
                Text(verbatim: "\(surah.displayName) \(surah.id):\(ayah.id)".localizedDigits)
                    .font(.footnote.monospacedDigit().weight(.semibold))
                    .foregroundStyle(settings.accentColor.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                if isBookmarked {
                    Image(systemName: "bookmark.fill")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(bookmarkTint)
                }
            }

            ayahContent
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 3)
    }
    #endif

    var body: some View {
        Group {
            #if os(iOS)
            if grid { gridBody } else { listBody }
            #else
            watchBody
            #endif
        }
        .contentShape(Rectangle())
    }
}

/// Just the Arabic text of an ayah, rendered through the same pipeline as the reading view - same font,
/// tajweed colors, beginner-mode spacing, and Allah highlighting - sized by `scale`. Used for compact
/// previews such as the page/juz dividers in SurahView.
struct AyahArabicSnippet: View, Equatable {
    /// Bumped when an off-main tajweed paint for this row lands (see `arabicTajweedText`).
    @State private var tajweedPaintGeneration = 0
    private let settings = Settings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    let surah: Surah
    let ayah: Ayah
    var scale: CGFloat = 0.8
    var lineLimit: Int? = 1
    /// Same idiom as `SurahAyahRow`: every settings field the body reads, folded into one compared input
    /// captured at construction, so appearance changes fail `==` while unchanged data skips the
    /// tajweed-AttributedString rebuild. Matters in `SurahView`'s page/juz dividers, which re-render with
    /// the reader on every playback tick.
    var renderSettingsSignature: String = Settings.shared.ayahRenderSettingsSignature

    static func == (l: Self, r: Self) -> Bool {
        l.surah.id == r.surah.id && l.ayah.id == r.ayah.id &&
        l.scale == r.scale &&
        l.lineLimit == r.lineLimit &&
        l.renderSettingsSignature == r.renderSettingsSignature
    }

    private var shouldShowTajweedColors: Bool {
        settings.showTajweedColors && settings.showArabicText && settings.isHafsDisplay
    }

    /// The displayed riwayah's print-derived color pack, when it is not Hafs and tajweed is on: the
    /// snippet then colors the way the reader does (`AyahRow.arabicRiwayahTajweedText`), which the
    /// settings preview needs to show a Warsh reader their own colors (2026-11-01).
    private var riwayahTajweedTag: String? {
        #if os(iOS)
        guard settings.showTajweedColors, settings.showArabicText, !settings.isHafsDisplay else { return nil }
        return settings.riwayahTajweedPackTag
        #else
        return nil
        #endif
    }

    private func arabicDisplayText() -> String {
        let text = ayah.displayArabicText(surahId: surah.id, clean: settings.cleanArabicText)
        return settings.beginnerMode ? text.beginnerSpaced : text
    }

    private func arabicTajweedText() -> AttributedString? {
        #if os(iOS)
        if let tag = riwayahTajweedTag {
            // With "Hide Tashkeel and Signs" on, the store colors the FULL text and projects the runs
            // onto the stripped rendering (the reader's rule).
            let reading = settings.riwayahReadingRules
            let fullText: String? = {
                if settings.cleanArabicText {
                    let full = ayah.rawArabicText(surahId: surah.id)
                    return settings.beginnerMode ? full.beginnerSpaced : full
                }
                // Hide Dots alone: the reading rules read the letters with their dots.
                guard reading != nil, settings.removeArabicDots else { return nil }
                let dotted = ayah.displayArabicText(surahId: surah.id, clean: false, removeDots: false)
                return settings.beginnerMode ? dotted.beginnerSpaced : dotted
            }()
            return QiraahTajweedStore.shared.attributedText(
                tag: tag, surah: surah.id, ayah: ayah.id, displayText: arabicDisplayText(),
                beginnerSpacing: settings.beginnerMode,
                hiddenRules: settings.riwayahTajweedHiddenRuleSet,
                fullText: fullText,
                reading: reading
            )
        }
        #endif
        guard shouldShowTajweedColors else { return nil }
        // The raw text to paint, and the text on screen (Hide Dots applies with or without Hide
        // Tashkeel; the store's default follows the same setting).
        let text = ayah.rawArabicText(surahId: surah.id)
        let displayText = ayah.displayArabicText(surahId: surah.id, clean: settings.cleanArabicText)
        let renderedDisplayText = settings.beginnerMode ? displayText.beginnerSpaced : displayText
        // The paint completion bumps `tajweedPaintGeneration`, but SwiftUI re-evaluates a body only
        // for state the body READ: a bumped-but-never-read @State is a silent no-op, and the row kept
        // its plain first paint until something else re-rendered it (a tap, a font change, even the
        // screenshot that "verified" this path). Reading it here, inside the body pass, is the
        // dependency (2026-09-05, Abu: "some ayahs have tajweed off unless I tap a word or an ayah").
        _ = tajweedPaintGeneration
        switch TajweedStore.shared.cachedAttributedText(
            surah: surah.id,
            ayah: ayah.id,
            text: text,
            displayText: renderedDisplayText,
            cleanDisplayText: settings.cleanArabicText,
            beginnerSpacing: settings.beginnerMode
        ) {
        case .painted(let styled):
            return styled
        case .nothing:
            return nil
        case nil:
            // Ahead of the warm: never the cluster analysis in body. Paint off main and re-render
            // this one row (the @State bump) when the cache holds it (see `AyahRow`).
            TajweedStore.shared.paintOffMain(
            surah: surah.id,
            ayah: ayah.id,
            text: text,
            displayText: renderedDisplayText,
            cleanDisplayText: settings.cleanArabicText,
            beginnerSpacing: settings.beginnerMode
            ) { tajweedPaintGeneration &+= 1 }
            return nil
        }
    }

    var body: some View {
        // The Arabic stands in under another riwayah, whatever its switch says (see the row above).
        if settings.showArabicText || !settings.isHafsDisplay {
            HighlightedSnippet(
                source: arabicDisplayText(),
                term: "",
                font: Font.arabic(settings.quranDisplayFontName, size: settings.readerArabicSize * scale),
                accent: settings.accentColor.color,
                fg: .primary,
                preStyledSource: arabicTajweedText(),
                beginnerMode: settings.beginnerMode,
                lineLimit: lineLimit,
                highlightAllahNames: settings.highlightAllahNames
            )
            .arabicFontDesign(custom: settings.quranDisplayUsesCustomArabicFace)
            .multilineTextAlignment(.trailing)
            .frame(maxWidth: .infinity, alignment: .trailing)
            // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
            .environment(\.layoutDirection, .leftToRight)
        }
    }
}

struct AyahSearchResultRow: View, Equatable {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let surah: Surah
    let ayah: Ayah

    let favoriteSurahs: Set<Int>
    let bookmarkedAyahs: Set<String>

    @Binding var searchText: String
    @Binding var scrollToSurahID: Int
    var disableTajweedColors: Bool = false
    /// When true, the Arabic line is rendered smaller (used by the page/juz starting-ayah lists).
    var compactArabic: Bool = false
    var onSelectAyah: ((Int, Int) -> Void)? = nil

    /// Baked at init like every other equatable ayah row's, so a Settings change that alters what this
    /// row draws still redraws it (Quality Guide G9 / `equatable-render-signatures`).
    var renderSettingsSignature: String = Settings.shared.ayahRenderSettingsSignature

    /// Sorting the Quran tab by Pages mounts 604 of these at once, and without `==` every Settings
    /// publish re-diffed all of them - each one rebuilding two swipe-action sets and a full per-ayah
    /// context menu - which is the "lag is crazy" on that sort (Abu, 2026-10-08).
    ///
    /// The bindings and `onSelectAyah` are deliberately absent: a `Binding` is not `Equatable` and the
    /// closure is recreated per pass, so including them would defeat the comparison entirely. They feed
    /// actions, never the drawing. The two sets are compared for THIS row only (its surah's star, its
    /// ayah's bookmark): the swipe actions and the context menu draw their icons and the Bookmark /
    /// Unbookmark label from the sets handed in here, so ignoring them left a bookmarked page row
    /// offering "Bookmark Ayah" until it scrolled off. One lookup each keeps the 604-row sort cheap.
    static func == (l: Self, r: Self) -> Bool {
        l.surah.id == r.surah.id && l.ayah.id == r.ayah.id &&
        l.disableTajweedColors == r.disableTajweedColors &&
        l.compactArabic == r.compactArabic &&
        l.favoriteSurahs.contains(l.surah.id) == r.favoriteSurahs.contains(r.surah.id) &&
        l.isBookmarked == r.isBookmarked &&
        l.renderSettingsSignature == r.renderSettingsSignature
    }

    private var isBookmarked: Bool {
        bookmarkedAyahs.contains("\(surah.id)-\(ayah.id)")
    }

    private var pageJuzLine: String? {
        if let page = ayah.page, let juz = ayah.juz {
            return String(localized: "Page \(page)") + JoinSeparator.dot + String(localized: "Juz \(juz)")
        }
        if let page = ayah.page {
            return String(localized: "Page \(page)")
        }
        if let juz = ayah.juz {
            return String(localized: "Juz \(juz)")
        }
        return nil
    }

    var body: some View {
        let row = VStack(alignment: .leading, spacing: 4) {
            SurahAyahRow(surah: surah, ayah: ayah, disableTajweedColors: disableTajweedColors, arabicScale: compactArabic ? 0.8 : 1.1)
                .equatable()

            if settings.showFullSurahRow, let pageJuzLine {
                // A second line at large text, not a shrink (Abu, 2026-12-10: "it's chopped").
                Label(pageJuzLine, systemImage: "map")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .lineLimit(2)
            }
        }

        Group {
            if let onSelectAyah {
                Button {
                    settings.hapticFeedback()
                    onSelectAyah(surah.id, ayah.id)
                } label: {
                    row
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .contentShape(Rectangle())
            } else {
                NavigationLink(destination: LazyDestination { SurahView(surah: surah, ayah: ayah.id) }) {
                    row
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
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
            bookmarkedAyah: ayah.id,
        )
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

struct AyahSearchRow: View, Equatable {
    /// Read wherever this view bakes a text style's size into a fixed font (`textStyleSize`): nothing
    /// else re-renders it when the user's text size changes (Quality Guide G9).
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// A text style's point size at the current Dynamic Type size (see `dynamicTypeSize`).
    private func textStyleSize(_ style: UIFont.TextStyle) -> CGFloat {
        textStylePointSize(style, at: dynamicTypeSize)
    }

    /// Bumped when an off-main tajweed paint for this row lands (see `arabicTajweedText`).
    @State private var tajweedPaintGeneration = 0
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// The search's Match rule: the cross-language spans follow it like the snippets do.
    @Environment(\.searchWordRule) private var wordRule

    
    let surahName: String
    let surah: Int
    let ayah:  Int
    let query: String
    
    let arabic: String
    let transliteration: String
    let englishSaheeh: String
    let englishMustafa: String
    let page: Int?
    let juz: Int?
    
    let favoriteSurahs: Set<Int>
    let bookmarkedAyahs: Set<String>
    
    @Binding var searchText: String
    @Binding var scrollToSurahID: Int
    var qiraahRefreshKey: String = ""

    /// When true (Quran search grouped by surah): `surah:ayah` label + same Arabic / transliteration / English visibility rules as the full row, without the top surah name line.
    var compact: Bool = false
    var disableTajweedColors: Bool = false
    /// Folds every settings field the body reads (fonts, tajweed, translation toggles) so `==` stays correct
    /// when the user changes appearance - see `Settings.ayahRenderSettingsSignature`.
    var renderSettingsSignature: String = Settings.shared.ayahRenderSettingsSignature

    /// Set when a surah's own search draws the row (the reader's Compact switch, `SurahView.compactResultRow`):
    /// the row then swipes as the reader's rows do (Scroll Down first, then the bookmark; share and copy),
    /// not as the tab's, whose swipes play or scroll to the surah it is already in. Nil in the tabs.
    var reader: ReaderSearch? = nil

    /// Match: Root. The words this row is listed for, by their place in the ayah's Hafs text
    /// (`QuranRankedSearch.Outcome.rowWords`): the row lights those words where they stand, and
    /// what renders them in the lines under it, instead of looking for `query` by its spelling.
    var litWords: [Int]? = nil

    struct ReaderSearch {
        /// Nil outside select mode; in it, whether this ayah is picked. The circle takes the ⋯ slot and
        /// the row's own controls stand down, as in every reader row.
        var selection: Bool? = nil
        let scrollDown: () -> Void
        let share: () -> Void
        let toggleSelection: () -> Void
    }

    private final class NormalizedSources {
        let arabic: String
        let transliteration: String
        let saheeh: String
        let mustafa: String
        /// The translation in another language (`Settings.otherMeaning`), "" while there is none.
        let other: String

        init(arabic: String, transliteration: String, saheeh: String, mustafa: String, other: String) {
            self.arabic = arabic
            self.transliteration = transliteration
            self.saheeh = saheeh
            self.mustafa = mustafa
            self.other = other
        }
    }

    private struct SearchVisibility {
        let mArabic: Bool
        let mTr: Bool
        let mSaheeh: Bool
        let mMustafa: Bool
        let mOther: Bool
        let showArabicLine: Bool
        let showTrLine: Bool
        let showSaheehLine: Bool
        let showMustafaLine: Bool
        let showOtherLine: Bool
        /// When the verse-search index returned this ayah but none of the fields matched under THIS row's
        /// normalization, force the Arabic line to show and guarantee at least one highlighted span - a
        /// search result must never appear with nothing highlighted.
        let forceArabicHighlight: Bool
    }

    private static let normalizedSourcesCache: NSCache<NSString, NormalizedSources> = {
        let cache = NSCache<NSString, NormalizedSources>()
        cache.countLimit = 5000
        return cache
    }()
    
    private var isBookmarked: Bool {
        bookmarkedAyahs.contains("\(surah)-\(ayah)")
    }

    /// Same rule as `SurahAyahRow.bookmarkTint`: highlighted ayahs carry their color into the search and
    /// history rows too, so one saved ayah looks the same wherever it surfaces.
    private var bookmarkTint: Color {
        settings.bookmarkHighlight(surah: surah, ayah: ayah)?.color ?? settings.accentColor.color
    }

    /// The reader row's pill width (`AyahRow` fixes 60pt), measured at the pill's own text style so it
    /// tracks Dynamic Type instead.
    private var badgeWidth: CGFloat {
        BadgeWidthCache.width(template: "10:100", style: .subheadline) + 4
    }

    private var pageJuzLine: String? {
        if let page, let juz {
            return String(localized: "Page \(page)") + JoinSeparator.dot + String(localized: "Juz \(juz)")
        }
        if let page {
            return String(localized: "Page \(page)")
        }
        if let juz {
            return String(localized: "Juz \(juz)")
        }
        return nil
    }

    @ViewBuilder
    private var pageJuzMetadata: some View {
        if settings.showFullSurahRow, let pageJuzLine {
            // A second line at large text, not a shrink (Abu, 2026-12-10: "it's chopped").
            Label(pageJuzLine, systemImage: "map")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .lineLimit(2)
        }
    }

    private func toggleBookmarkOrConfirm() {
        settings.toggleBookmarkOrConfirm(surah: surah, ayah: ayah)
    }

    /// The reader row's pill (`AyahRow`: subheadline, 28pt tall), not a caption one. These rows had
    /// the only small pill in the tab - the exact "S:A" match listed beside them draws `SurahAyahRow`'s
    /// headline pill and the reader its 28pt one - and at 22pt tall it was also the smallest bookmark
    /// target (Abu, 2026-10-22: the "X:Y" button "is sometimes too small"). The ellipsis beside it
    /// grew with it for a while and went back to the compact HadithRow's 22pt on 2026-11-01 (Abu:
    /// "too big"); it still sits in a 28pt slot (`ayahContextMenuModifier(inlineEllipsis:)`).
    @ViewBuilder
    private var ayahReferenceBadge: some View {
        ZStack(alignment: .topTrailing) {
            Text("\(surah):\(ayah)")
                .font(.subheadline.monospacedDigit().weight(.semibold))
                .foregroundColor(settings.accentColor.color)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(width: badgeWidth, height: 28, alignment: .center)
                .contentSurface(
                    useColor: isBookmarked ? 0.3 : nil,
                    customTint: isBookmarked ? bookmarkTint : nil,
                    interactive: false,
                    inRow: true
                )
                .onTapGesture {
                    settings.hapticFeedback()
                    toggleBookmarkOrConfirm()
                }

            if isBookmarked {
                Image(systemName: "bookmark.fill")
                    .font(.caption2)
                    .foregroundStyle(bookmarkTint)
                    .confirmPulse(.ayah(surah: surah, ayah: ayah), color: bookmarkTint)
                    .padding(4)
                    .offset(x: 8, y: -6)
            }
        }
    }

    private var shouldShowTajweedColors: Bool {
        if disableTajweedColors { return false }
        return settings.showTajweedColors
            && settings.showArabicText
            && settings.isHafsDisplay
    }

    private var searchArabicFontName: String {
        settings.quranArabicFontName(for: settings.displayQiraahForArabic)
    }

    private func arabicDisplayText() -> String {
        settings.beginnerMode ? arabic.beginnerSpaced : arabic
    }

    private func arabicTajweedText() -> AttributedString? {
        guard shouldShowTajweedColors else { return nil }
        // The paint completion bumps `tajweedPaintGeneration`, but SwiftUI re-evaluates a body only
        // for state the body READ: a bumped-but-never-read @State is a silent no-op, and the row kept
        // its plain first paint until something else re-rendered it (a tap, a font change, even the
        // screenshot that "verified" this path). Reading it here, inside the body pass, is the
        // dependency (2026-09-05, Abu: "some ayahs have tajweed off unless I tap a word or an ayah").
        _ = tajweedPaintGeneration
        switch TajweedStore.shared.cachedAttributedText(
            surah: surah,
            ayah: ayah,
            text: arabic,
            displayText: arabicDisplayText(),
            cleanDisplayText: settings.cleanArabicText,
            beginnerSpacing: settings.beginnerMode
        ) {
        case .painted(let styled):
            return styled
        case .nothing:
            return nil
        case nil:
            // Ahead of the warm: never the cluster analysis in body. Paint off main and re-render
            // this one row (the @State bump) when the cache holds it (see `AyahRow`).
            TajweedStore.shared.paintOffMain(
            surah: surah,
            ayah: ayah,
            text: arabic,
            displayText: arabicDisplayText(),
            cleanDisplayText: settings.cleanArabicText,
            beginnerSpacing: settings.beginnerMode
            ) { tajweedPaintGeneration &+= 1 }
            return nil
        }
    }

    private var tajweedAnimationKey: String {
        // The shared signature, so a custom rule color repaints here as a hidden category does.
        let categorySignature = settings.tajweedCategoryVisibilitySignature
        return [
            settings.showTajweedColors ? "1" : "0",
            settings.cleanArabicText ? "1" : "0",
            settings.removeArabicDots ? "1" : "0",
            settings.beginnerMode ? "1" : "0",
            settings.displayQiraah,
            settings.waslSignRaw,
            categorySignature,
            query
        ].joined(separator: "|")
    }

    private func normalizedSources() -> NormalizedSources {
        let key = "\(surah):\(ayah)|\(qiraahRefreshKey)|\(arabic.hashValue)|\(transliteration.hashValue)|\(englishSaheeh.hashValue)|\(englishMustafa.hashValue)|\(settings.quranTranslationStamp)" as NSString
        if let cached = Self.normalizedSourcesCache.object(forKey: key) {
            return cached
        }

        let sources = NormalizedSources(
            arabic: settings.cleanSearch(arabic, whitespace: false).removingArabicDiacriticsAndSigns,
            transliteration: settings.transliterationSearchLanes(transliteration),
            saheeh: settings.cleanSearch(englishSaheeh, whitespace: false).removingArabicDiacriticsAndSigns,
            mustafa: settings.cleanSearch(englishMustafa, whitespace: false).removingArabicDiacriticsAndSigns,
            other: settings.otherMeaning(surah: surah, ayah: ayah).map {
                settings.cleanSearch($0.text, whitespace: false).removingArabicDiacriticsAndSigns
            } ?? ""
        )
        Self.normalizedSourcesCache.setObject(sources, forKey: key)
        return sources
    }

    /// A source "matches" the query when it contains the whole phrase contiguously OR matches it loosely as
    /// a phrase-prefix (consecutive words, last is a prefix) - the same close-match rule the verse search
    /// uses. Gating highlights on the strict `contains` alone meant close matches showed the row but never
    /// highlighted; this keeps the two in sync so the matched words always color.
    private func sourceMatchesQuery(_ source: String, normalizedQuery: String) -> Bool {
        guard !normalizedQuery.isEmpty else { return false }
        if source.contains(normalizedQuery) { return true }

        let queryTokens = normalizedQuery.split(separator: " ").map(String.init).filter { !$0.isEmpty }
        guard queryTokens.count >= 1 else { return false }
        // Words apart, the highlighter's own rung (`HighlightedSnippet.matchRanges`): every word of the
        // query, short Latin ones aside, somewhere in the field. A ranked hit's words are seldom side by
        // side ("lord of the worlds" arrives as "lord worlds"), and its translation lines never reached
        // the highlighter: 1:2 showed "Lord of the worlds" unpainted (2026-10-04).
        let words = queryTokens.filter { $0.count >= ($0.containsArabicLetters ? 2 : 3) }
        if words.count > 1, words.allSatisfy({ source.contains($0) }) { return true }
        let sourceTokens = source.split(separator: " ").map(String.init)
        guard sourceTokens.count >= queryTokens.count else { return false }

        for start in 0...(sourceTokens.count - queryTokens.count) {
            var matched = true
            for offset in queryTokens.indices {
                let word = sourceTokens[start + offset]
                let token = queryTokens[offset]
                if offset == queryTokens.count - 1 {
                    if !word.hasPrefix(token) { matched = false; break }
                } else if word != token {
                    matched = false
                    break
                }
            }
            if matched { return true }
        }
        return false
    }

    private func searchVisibility() -> SearchVisibility {
        let normalizedQuery = settings.cleanSearch(query.removingAyahSearchOperators, whitespace: true).removingArabicDiacriticsAndSigns
        let sources = normalizedSources()

        let mArabic = sourceMatchesQuery(sources.arabic, normalizedQuery: normalizedQuery)
        let mTr = sourceMatchesQuery(sources.transliteration, normalizedQuery: normalizedQuery)
        let mSaheeh = sourceMatchesQuery(sources.saheeh, normalizedQuery: normalizedQuery)
        let mMustafa = sourceMatchesQuery(sources.mustafa, normalizedQuery: normalizedQuery)
        let mOther = !sources.other.isEmpty && sourceMatchesQuery(sources.other, normalizedQuery: normalizedQuery)
        // The index that produced this result normalizes/stems differently than sourceMatchesQuery, so a
        // returned ayah can have no field match here. In that case force the Arabic line + a guaranteed span.
        let forceArabicHighlight = !normalizedQuery.isEmpty && !(mArabic || mTr || mSaheeh || mMustafa || mOther)
        let showArabicLine = settings.showArabicText || mArabic || forceArabicHighlight
        let showTrLine = settings.isHafsDisplay && (settings.showTransliteration || mTr)

        let showEnglishLines: (saheeh: Bool, mustafa: Bool) = {
            guard settings.isHafsDisplay else { return (false, false) }
            let userSaheehOn = settings.showEnglishSaheeh
            let userMustafaOn = settings.showEnglishMustafa
            if mSaheeh && mMustafa { return (true, true) }
            if mSaheeh || mMustafa { return (mSaheeh, mMustafa) }
            // One line of meaning with nothing matched in it: the language the reader chose.
            if !sources.other.isEmpty { return (false, false) }
            if userSaheehOn && !userMustafaOn { return (true, false) }
            if userMustafaOn && !userSaheehOn { return (false, true) }
            if userSaheehOn && userMustafaOn { return (true, false) }
            return (false, false)
        }()

        return SearchVisibility(
            mArabic: mArabic,
            mTr: mTr,
            mSaheeh: mSaheeh,
            mMustafa: mMustafa,
            mOther: mOther,
            showArabicLine: showArabicLine,
            showTrLine: showTrLine,
            showSaheehLine: showEnglishLines.saheeh,
            showMustafaLine: showEnglishLines.mustafa,
            showOtherLine: settings.isHafsDisplay && !sources.other.isEmpty
                && (mOther || !(showEnglishLines.saheeh || showEnglishLines.mustafa)),
            forceArabicHighlight: forceArabicHighlight
        )
    }

    /// Cross-language word highlight (iOS, Hafs, non-beginner): an Arabic query also lights the
    /// aligned English words in the translation lines, and an English query also lights the Arabic
    /// tokens whose gloss carries it - so a hit like ضاقت shows WHERE it sits in the translation.
    /// Routed through the word-by-word gloss pack, whose per-ayah alignment is exact.
    ///
    /// Deliberately NOT gated on `visibility` (which only reports LITERAL field matches): the AI
    /// (semantic) results and the string results are the same rows, and a semantic hit is exactly
    /// the case where "where is this in the ayah?" matters most. The alignment itself decides -
    /// when the query's words aren't in this ayah, both directions return no spans anyway. Where
    /// the pack's alignment contract doesn't hold (other riwayat, beginner spacing) this returns
    /// empty and the row renders exactly as before.
    ///
    /// The per-ayah pass finds nothing for a query whose wording isn't literally in this ayah (a
    /// semantic hit, a different inflection), so both directions fall back to the corpus-wide
    /// Quran lexicon - the same path the hadith rows use.
    private func crossLanguageSpans()
    -> (arabic: [NSRange], saheeh: [NSRange], mustafa: [NSRange], transliteration: [NSRange]) {
        #if os(iOS)
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              settings.isHafsDisplay,
              !settings.beginnerMode,
              WordByWordStore.isBundled else { return ([], [], [], []) }

        let displayText = arabicDisplayText()
        // The gloss pack's token order is defined against the RAW (unstripped) text; with "Hide
        // Tashkeel and Signs" off the display text IS raw, so the lookup is skipped.
        let rawText = settings.cleanArabicText
            ? (QuranData.shared.ayah(surah: surah, ayah: ayah)?.displayArabicText(surahId: surah, clean: false) ?? displayText)
            : arabic

        // An Arabic query never matches the transliteration line, so it is on screen only when the
        // setting shows it; a row without it has no word there to light, and skips the line's walk.
        let line = settings.showTransliteration || !trimmed.containsArabicLetters ? transliteration : ""
        return CrossLanguageWordHighlight.quranSpans(
            query: trimmed, surah: surah, ayah: ayah, rawText: rawText, displayText: displayText,
            saheeh: englishSaheeh, mustafa: englishMustafa, transliteration: line,
            wordRule: wordRule
        )
        #else
        return ([], [], [], [])
        #endif
    }

    /// A Match: Root row's own words (`litWords`), lit by place. Nil for every other row, and for a
    /// text that cannot be lined up with the Hafs words: the row then paints `query` by spelling.
    private func litWordSpans()
    -> (arabic: [NSRange], saheeh: [NSRange], mustafa: [NSRange], transliteration: [NSRange])? {
        #if os(iOS)
        guard let litWords, !litWords.isEmpty else { return nil }
        let source = settings.cleanArabicText || !settings.isHafsDisplay ? QuranData.shared.ayah(surah: surah, ayah: ayah) : nil
        let rawText = settings.cleanArabicText ? (source?.displayArabicText(surahId: surah, clean: false) ?? arabic) : arabic
        // The places count the Hafs words: another riwayah keeps them only where it has as many.
        if !settings.isHafsDisplay {
            guard let source, WordTokens.count(in: rawText) == WordTokens.count(in: source.textHafs) else { return nil }
        }
        // The lines under the Arabic follow the cross-language highlight's own guards.
        let lightsMeaning = settings.isHafsDisplay && !settings.beginnerMode && WordByWordStore.isBundled
        return CrossLanguageWordHighlight.quranSpans(
            litWords: litWords, surah: surah, ayah: ayah, rawText: rawText, displayText: arabicDisplayText(),
            beginnerSpaced: settings.beginnerMode,
            saheeh: lightsMeaning ? englishSaheeh : "", mustafa: lightsMeaning ? englishMustafa : "",
            transliteration: lightsMeaning && settings.showTransliteration ? transliteration : "")
        #else
        return nil
        #endif
    }

    /// The ayah in the language the reader chose.
    @ViewBuilder
    private func otherLine(_ visibility: SearchVisibility) -> some View {
        if visibility.showOtherLine, let other = settings.otherMeaning(surah: surah, ayah: ayah) {
            HighlightedSnippet(
                source: other.text,
                term: visibility.mOther ? query : "",
                font: .footnote,
                accent: settings.accentColor.color,
                fg: .secondary
            )
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentDirection(of: other.text)
        }
    }

    @ViewBuilder
    private func buildCompactSearchRow() -> some View {
        let visibility = searchVisibility()
        // A root's row lights its own words by place; every other row, what the query finds.
        let lit = litWordSpans()
        let cross = lit ?? crossLanguageSpans()

        VStack(alignment: .leading, spacing: 8) {
            // The HadithRow header grammar: the reference pill leading, the ellipsis actions button
            // trailing. The button itself is OVERLAID by `ayahContextMenuModifier(inlineEllipsis:)`
            // (which owns the menu items and every sheet they present) - this row just reserves its
            // 28pt slot (the pill's own height) so the header lays out around it. In the reader's
            // select mode the slot holds the circle and the pill lets its taps through to the row.
            HStack(spacing: 8) {
                ayahReferenceBadge
                    .allowsHitTesting(reader?.selection == nil)

                Spacer(minLength: 0)

                if let picked = reader?.selection {
                    let reference = "\(Surah.displayName(id: surah, stored: surahName)) \(surah):\(ayah)"
                    Image(systemName: picked ? "checkmark.circle.fill" : "circle")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 25, height: 25)
                        .foregroundStyle(picked ? settings.accentColor.color : Color.secondary)
                        .frame(width: 28, height: 28)
                        .accessibilityElement()
                        .accessibilityLabel(Text("Select \(reference)"))
                        .accessibilityAddTraits(picked ? [.isButton, .isSelected] : .isButton)
                        .accessibilityAction { reader?.toggleSelection() }
                } else {
                    Color.clear
                        .frame(width: 28, height: 28)
                }
            }

            if visibility.showArabicLine || !cross.arabic.isEmpty {
                HighlightedSnippet(
                    source: arabicDisplayText(),
                    term: lit == nil && (visibility.mArabic || visibility.forceArabicHighlight) ? query : "",
                    font: .custom(searchArabicFontName, size: textStyleSize(.body)),
                    accent: settings.accentColor.color,
                    fg: .primary,
                    preStyledSource: arabicTajweedText(),
                    beginnerMode: settings.beginnerMode,
                    lineLimit: nil,
                    guaranteeMatch: lit == nil && visibility.forceArabicHighlight,
                    extraHighlightRanges: cross.arabic
                )
                .arabicFontDesign(custom: settings.quranDisplayUsesCustomArabicFace)
                .frame(maxWidth: .infinity, alignment: .trailing)
                // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
                .environment(\.layoutDirection, .leftToRight)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
            }

            if visibility.showTrLine {
                HighlightedSnippet(
                    source: transliteration,
                    term: visibility.mTr ? query : "",
                    font: .footnote,
                    accent: settings.accentColor.color,
                    fg: .secondary,
                    extraHighlightRanges: cross.transliteration
                )
                // English content: left to right with the left edge in the Arabic interface too
                // (here and on the translation lines of both row layouts).
                .frame(maxWidth: .infinity, alignment: .leading)
                .leftToRightContent()
            }

            // Cross-language spans FORCE the translation line visible: an Arabic hit whose aligned
            // English words were found must show them even when the user's translation toggle is off.
            if visibility.showSaheehLine || !cross.saheeh.isEmpty {
                HighlightedSnippet(
                    source: englishSaheeh,
                    term: visibility.mSaheeh ? query : "",
                    font: .footnote,
                    accent: settings.accentColor.color,
                    fg: .secondary,
                    extraHighlightRanges: cross.saheeh
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                .leftToRightContent()
            }

            if visibility.showMustafaLine || (!cross.mustafa.isEmpty && !visibility.showSaheehLine && cross.saheeh.isEmpty) {
                HighlightedSnippet(
                    source: englishMustafa,
                    term: visibility.mMustafa ? query : "",
                    font: .footnote,
                    accent: settings.accentColor.color,
                    fg: .secondary,
                    extraHighlightRanges: cross.mustafa
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                .leftToRightContent()
            }

            otherLine(visibility)

            pageJuzMetadata
        }
    }

    @ViewBuilder
    private func buildFullSearchRow() -> some View {
        let visibility = searchVisibility()
        // A root's row lights its own words by place; every other row, what the query finds.
        let lit = litWordSpans()
        let cross = lit ?? crossLanguageSpans()

        VStack(alignment: .leading, spacing: 8) {
            HStack {
                ayahReferenceBadge

                Text(Surah.displayName(id: surah, stored: surahName))
                    .lineLimit(2)
            }
            .font(.caption)
            .foregroundColor(settings.accentColor.color)
            .transition(.opacity)

            if visibility.showArabicLine || !cross.arabic.isEmpty {
                HighlightedSnippet(
                    source: arabicDisplayText(),
                    term: lit == nil && (visibility.mArabic || visibility.forceArabicHighlight) ? query : "",
                    font: .custom(searchArabicFontName, size: textStyleSize(.body)),
                    accent: settings.accentColor.color,
                    fg: .primary,
                    preStyledSource: arabicTajweedText(),
                    beginnerMode: settings.beginnerMode,
                    lineLimit: nil,
                    guaranteeMatch: lit == nil && visibility.forceArabicHighlight,
                    extraHighlightRanges: cross.arabic
                )
                .arabicFontDesign(custom: settings.quranDisplayUsesCustomArabicFace)
                .frame(maxWidth: .infinity, alignment: .trailing)
                // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
                .environment(\.layoutDirection, .leftToRight)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
            }

            if visibility.showTrLine {
                HighlightedSnippet(
                    source: transliteration,
                    term: visibility.mTr ? query : "",
                    font: .footnote,
                    accent: settings.accentColor.color,
                    fg: .secondary,
                    extraHighlightRanges: cross.transliteration
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                .leftToRightContent()
            }

            // Cross-language spans FORCE the translation line visible - see buildCompactSearchRow.
            if visibility.showSaheehLine || !cross.saheeh.isEmpty {
                HighlightedSnippet(
                    source: englishSaheeh,
                    term: visibility.mSaheeh ? query : "",
                    font: .footnote,
                    accent: settings.accentColor.color,
                    fg: .secondary,
                    extraHighlightRanges: cross.saheeh
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                .leftToRightContent()
            }

            if visibility.showMustafaLine || (!cross.mustafa.isEmpty && !visibility.showSaheehLine && cross.saheeh.isEmpty) {
                HighlightedSnippet(
                    source: englishMustafa,
                    term: visibility.mMustafa ? query : "",
                    font: .footnote,
                    accent: settings.accentColor.color,
                    fg: .secondary,
                    extraHighlightRanges: cross.mustafa
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                .leftToRightContent()
            }

            otherLine(visibility)

            pageJuzMetadata
        }
    }

    var body: some View {
        if let reader {
            if reader.selection != nil {
                // Select mode: a tap and a hold build the selection, so no menu and no swipes.
                row
            } else {
                withMenu(readerSwipes(row, reader: reader))
            }
        } else {
            withMenu(
                row
                    .rightSwipeActions(
                        surahID: surah,
                        surahName: surahName,
                        ayahID: ayah,
                        searchText: $searchText,
                        scrollToSurahID: $scrollToSurahID
                    )
                    .leftSwipeActions(
                        surah: surah,
                        favoriteSurahs: favoriteSurahs,
                        bookmarkedAyahs: bookmarkedAyahs,
                        bookmarkedSurah: surah,
                        bookmarkedAyah: ayah
                    )
            )
        }
    }

    private var row: some View {
        Group {
            if compact {
                buildCompactSearchRow()
            } else {
                buildFullSearchRow()
            }
        }
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private func withMenu(_ content: some View) -> some View {
        content
            .ayahContextMenuModifier(
                surah: surah,
                ayah: ayah,
                favoriteSurahs: favoriteSurahs,
                bookmarkedAyahs: bookmarkedAyahs,
                searchText: $searchText,
                scrollToSurahID: $scrollToSurahID,
                // Compact rows carry the HadithRow-style header, whose trailing slot this fills.
                inlineEllipsis: compact
            )
    }

    /// `AyahRow`'s swipes on a searched row: a full swipe from the leading edge jumps to the ayah in the
    /// surah, as a tap does, with the bookmark after it; share and copy on the trailing edge.
    private func readerSwipes(_ content: some View, reader: ReaderSearch) -> some View {
        #if os(iOS)
        content
            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                ScrollDownButton(action: reader.scrollDown)

                Button {
                    settings.hapticFeedback()
                    toggleBookmarkOrConfirm()
                } label: {
                    Label(isBookmarked ? "Unbookmark Ayah" : "Bookmark Ayah",
                          systemImage: isBookmarked ? "bookmark.fill" : "bookmark")
                }
                .tint(settings.accentColor.color)
            }
            .swipeActions(edge: .trailing) {
                Button {
                    settings.hapticFeedback()
                    reader.share()
                } label: {
                    Label("Share Ayah", systemImage: "square.and.arrow.up")
                }
                .tint(settings.accentColor.color)

                Button {
                    settings.hapticFeedback()
                    ShareAyahSheet.copyAyahToPasteboard(surahNumber: surah, ayahNumber: ayah, settings: settings, quranData: .shared)
                } label: {
                    Label("Copy Ayah", systemImage: "doc.on.doc")
                }
                .tint(.secondary)
            }
        #else
        content
        #endif
    }

    static func == (l: Self, r: Self) -> Bool {
        l.surah == r.surah && l.ayah == r.ayah &&
        l.query == r.query &&
        l.qiraahRefreshKey == r.qiraahRefreshKey &&
        l.compact == r.compact &&
        (l.reader == nil) == (r.reader == nil) &&
        l.reader?.selection == r.reader?.selection &&
        l.disableTajweedColors == r.disableTajweedColors &&
        l.page == r.page &&
        l.juz == r.juz &&
        l.favoriteSurahs == r.favoriteSurahs &&
        l.bookmarkedAyahs == r.bookmarkedAyahs &&
        l.litWords == r.litWords &&
        l.renderSettingsSignature == r.renderSettingsSignature
    }
}

#Preview {
    AlIslamPreviewContainer(embedInNavigation: false) {
        List {
            SurahRow(
                surah: AlIslamPreviewData.surah,
            )
            
            SurahAyahRow(
                surah: AlIslamPreviewData.surah,
                ayah: AlIslamPreviewData.ayah
            )
        }
        .applyConditionalListStyle(disableNowPlayingInset: true)
    }
}
