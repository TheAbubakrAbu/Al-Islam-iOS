import SwiftUI
import UIKit

#if os(iOS)

enum AyahSecondarySheet: String, Identifiable {
    case tafsir, similarAyahs, mutashabihat, qiraah, translations, customRange, note, share, selectText
    /// "Summarize with AI" on the ayah itself (2026-09-21, parity with the hadith rows, which had it
    /// on their menu while the ayah offered it only inside the tafsir and comparison sheets).
    case summarize
    /// The reciter list, for the reader row's ▶ menu (Choose Reciter at its top, as in the Quran tab's
    /// Ayah Playback submenu). The actions sheet opens its own copy on top of itself instead, so picking a
    /// voice never closes the sheet you were about to play from.
    case reciter
    /// About this Surah, the sheet the reader's surah header opens, from the ayah's own actions (Abu,
    /// 2026-12-13: "Also have a button for Surah info").
    case surahInfo
    var id: String { rawValue }

    /// Whether the sheet rises at the large detent whatever the sheet beneath it did: the share editor when it
    /// opens on its card, the reciter list, which names the current reciter under its title (Abu, 2026-12-13), and
    /// every sheet you came to READ (Abu's rule, 2026-11-09: "if it can all fit ... it should open half, else ...
    /// open full screen"). At half height Tafsir showed none of the tafsir (2026-12-31).
    var opensLarge: Bool {
        switch self {
        case .share: return ShareAyahSheet.opensLarge()
        case .surahInfo, .reciter, .tafsir, .similarAyahs, .mutashabihat, .qiraah, .translations, .selectText: return true
        default: return false
        }
    }
}

/// The channel the "Keep Sheet Open" setting uses (Abu, 2026-09-19).
///
/// With the setting ON, a secondary sheet is presented BY the actions sheet rather than by the
/// reader that hosts it: SwiftUI silently drops a `.sheet` raised from a view whose own sheet is
/// already up, so the reader cannot stack one itself. The reader therefore posts the request here
/// and `AyahActionsSheet` - which is on screen and free to present - picks it up.
///
/// A singleton rather than a binding because the request crosses from the reader's `presentRowSheet`
/// into a sheet body it does not own; there is at most one ayah actions sheet up at a time, so one
/// slot is enough.
@MainActor
final class AyahSheetStack: ObservableObject {
    static let shared = AyahSheetStack()
    private init() {}

    /// The sheet the actions sheet should stack on top of itself, cleared when it closes.
    @Published var pending: AyahSecondarySheet?
    /// Set by a stacked range sheet that played a range wider than the actions sheet's own ayah
    /// (2026-10-31), or by a stacked Share Ayah sheet that copied or shared (2026-11-04): the actions
    /// sheet reads it when `pending` clears and closes itself too.
    var closeHostWhenCleared = false

    func present(_ sheet: AyahSecondarySheet) {
        pending = sheet
    }
}

/// One of the sheets an ayah row asks its host to present (Phase 5 step 6). A list row used to carry
/// twelve presentation modifiers of its own, ~100-150 presentation hosts churned per screenful of
/// scrolling; `SurahView` hosts ONE `.sheet(item:)` now and the rows route requests through
/// `AyahRow.onRequestSheet`, the way the page reader already did with `SecondarySheetRequest`.
enum AyahRowSheetKind: Equatable {
    /// The long-press actions sheet (`AyahActionsSheet`).
    case actions
    case secondary(AyahSecondarySheet)
    /// The word-by-word meaning card.
    case word(TappedWord)
    /// The riwayah word card (non-Hafs word tap).
    case riwayahWord(RiwayahTappedWord)
}

struct AyahRowSheetRequest: Identifiable {
    let surah: Surah
    let ayah: Ayah
    let kind: AyahRowSheetKind
    /// Whether the ACTIONS sheet opens at the large detent, decided here, ONCE, as the request is made:
    /// the decision measures the ayah card (`AyahActionsSheet.opensLarge(surah:ayah:)`), and the host's
    /// body, which presents the sheet, re-evaluates on every reader change while the sheet is up.
    /// False for every other kind (they open medium, or set their own detents).
    let opensLarge: Bool
    /// Whether the ACTIONS sheet's card folds its translations, decided with the height.
    let foldsTranslations: Bool

    init(surah: Surah, ayah: Ayah, kind: AyahRowSheetKind) {
        self.surah = surah
        self.ayah = ayah
        self.kind = kind
        if case .actions = kind {
            foldsTranslations = AyahActionsSheet.foldsTranslations(surah: surah, ayah: ayah)
            opensLarge = AyahActionsSheet.opensLarge(surah: surah, ayah: ayah, folded: foldsTranslations)
        } else {
            foldsTranslations = false
            opensLarge = false
        }
    }

    var id: String {
        let kindKey: String
        switch kind {
        case .actions: kindKey = "actions"
        case .secondary(let sheet): kindKey = sheet.rawValue
        case .word(let tapped): kindKey = "word\(tapped.index)"
        case .riwayahWord(let tapped): kindKey = "rword\(tapped.index)"
        }
        return "\(surah.id):\(ayah.id):\(kindKey)"
    }
}

/// The body of a row-sheet host: every sheet a list row can ask for, built from the request.
struct AyahRowSheetContent: View {
    private let settings = Settings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var quranData = QuranData.shared
    private var quranPlayer: QuranPlayer { .shared }

    let request: AyahRowSheetRequest
    /// The actions sheet asked for another sheet: the host closes this one first, then presents it.
    let onRequestSecondary: (AyahSecondarySheet) -> Void
    let onDismiss: () -> Void
    /// The actions sheet's "Select Ayahs" tile: the reader closes the sheet and starts select mode
    /// with this ayah checked. Nil where the host has no select mode (the tile is left out).
    let onSelectAyahs: (() -> Void)?

    init(request: AyahRowSheetRequest,
         onRequestSecondary: @escaping (AyahSecondarySheet) -> Void,
         onDismiss: @escaping () -> Void,
         onSelectAyahs: (() -> Void)? = nil) {
        self.request = request
        self.onRequestSecondary = onRequestSecondary
        self.onDismiss = onDismiss
        self.onSelectAyahs = onSelectAyahs
    }

    var body: some View {
        let surah = request.surah
        let ayah = request.ayah

        Group {
            switch request.kind {
            case .actions:
                // The list reader can draw the inline study layout, so its actions sheet offers the
                // per-ayah "Word by Word" pin; the page reader's cannot. One host serves both readers
                // now (the page reader routes its sheets here too), so the mode decides.
                AyahActionsSheet(surah: surah, ayah: ayah, onRequestSheet: onRequestSecondary,
                                 offersWordByWord: !settings.quranPageMode, opensLarge: request.opensLarge,
                                 foldsTranslations: request.foldsTranslations,
                                 onSelectAyahs: onSelectAyahs)
                    .smallMediumSheetPresentation(startLarge: request.opensLarge)

            case .word(let tapped):
                WordMeaningSheet(
                    surah: surah,
                    ayah: ayah,
                    word: tapped.word,
                    meaning: tapped.meaning,
                    position: tapped.index + 1,
                    total: tapped.total
                )
                .environmentObject(settings)

            case .riwayahWord(let tapped):
                RiwayahWordSheet(
                    surah: surah,
                    ayah: ayah,
                    tag: tapped.tag,
                    word: tapped.word,
                    index: tapped.index,
                    total: tapped.total
                )
                .environmentObject(settings)

            case .secondary(let kind):
                if kind == .customRange {
                    // The range sheet carries its own detents (it opens at full height).
                    secondary(kind, surah: surah, ayah: ayah)
                } else {
                    // The share editor opens tall when it opens on its card (`ShareAyahSheet.opensLarge`),
                    // About this Surah always (`AyahSecondarySheet.opensLarge`).
                    secondary(kind, surah: surah, ayah: ayah)
                        .smallMediumSheetPresentation(startLarge: kind.opensLarge)
                }
            }
        }
    }

    @ViewBuilder
    private func secondary(_ kind: AyahSecondarySheet, surah: Surah, ayah: Ayah) -> some View {
        AyahSecondarySheetContent(kind: kind, surah: surah, ayah: ayah, onDismiss: onDismiss)
    }
}

/// One secondary sheet's body, built from its kind. Extracted from `AyahRowSheetContent` so the
/// actions sheet can present the SAME sheet on top of itself when "Keep Sheet Open" is on
/// (Abu, 2026-09-19) - one builder, so the stacked copy can never drift from the swapped one.
struct AyahSecondarySheetContent: View {
    private let settings = Settings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var quranData = QuranData.shared
    private var quranPlayer: QuranPlayer { .shared }

    let kind: AyahSecondarySheet
    let surah: Surah
    let ayah: Ayah
    let onDismiss: () -> Void

    var body: some View {
        content
    }

    @ViewBuilder
    private var content: some View {
        switch kind {
        case .tafsir:
            AyahTafsirSheet(surahName: surah.nameTransliteration, surahNumber: surah.id, ayahNumber: ayah.id)

        case .similarAyahs:
            SimilarAyahsSheet(surahNumber: surah.id, ayahNumber: ayah.id)

        case .mutashabihat:
            SimilarAyahsSheet(surahNumber: surah.id, ayahNumber: ayah.id, initialTab: .phrases)

        case .qiraah:
            AyahQiraahComparisonSheet(surahNumber: surah.id, ayahNumber: ayah.id)
                .environmentObject(settings)
                .environmentObject(quranData)

        case .translations:
            AyahEnglishComparisonSheet(surahNumber: surah.id, ayahNumber: ayah.id)
                .environmentObject(settings)
                .environmentObject(quranData)

        case .customRange:
            PlayCustomRangeSheet(
                surah: surah,
                initialStartAyah: ayah.id,
                initialEndAyah: PlayCustomRangeSheet.defaultEndAyah(
                    startAyah: ayah.id,
                    surah: surah,
                    displayQiraah: settings.displayQiraahForArabic
                ),
                onPlay: { selection in
                    quranPlayer.playCustomRange(selection)
                    // Keep Sheet Open While Playing holds the actions sheet under this one only for a
                    // range of ITS ayah alone (Abu, 2026-10-31: "it's nice seeing the ayah nice and big
                    // but it's annoying when the ayah changes, so if many ayahs then dismiss"). Any
                    // wider range, or a Recent Ranges row, closes the actions sheet once this one is down.
                    if AyahSheetStack.shared.pending == .customRange,
                       !(settings.keepAyahSheetOpenOnPlay && selection.isOnly(surah: surah.id, ayah: ayah.id)) {
                        AyahSheetStack.shared.closeHostWhenCleared = true
                    }
                    onDismiss()
                },
                onCancel: { onDismiss() }
            )
            .environmentObject(settings)

        case .note:
            AyahNoteSheet(surah: surah, ayah: ayah)

        case .share:
            // Stacked on the actions sheet (Keep Sheet Open), a copy or a completed share closes that
            // sheet too once this one is down (Abu, 2026-11-04: "why doesn't share ayah collapse the
            // ayah sheet"): sharing is what the ayah was opened for. A cancel or the X still lands
            // back on the actions.
            ShareAyahSheet(surahNumber: surah.id, ayahNumber: ayah.id, onShared: {
                if AyahSheetStack.shared.pending == .share {
                    AyahSheetStack.shared.closeHostWhenCleared = true
                }
            })

        case .selectText:
            SelectAyahTextSheet(surah: surah, ayah: ayah)

        case .summarize:
            AyahSummarizeSheet(surahNumber: surah.id, ayahNumber: ayah.id)

        case .reciter:
            // The picker the Tafsir sheet and the Quran tab open (`ReciterPickerSheet`), with this
            // host's detents: picking a reciter closes it.
            SheetNavigationContainer {
                ReciterListView(dismissAfterSelectingReciter: true)
                    .environmentObject(settings)
                    .sheetDismissToolbar()
            }

        case .surahInfo:
            SurahInfoSheet(surahName: surah.nameTransliteration, surahNumber: surah.id)
                .environmentObject(settings)
                .environmentObject(quranData)
        }
    }
}

/// The ayah's own "Summarize with AI" sheet: the model reads all three families for the ayah (the
/// bundled tafsirs first, then the riwayat and the translations - `AyahAISources`), the same
/// gathering the tafsir sheet's sparkles button does, reached from the row instead. One builder for
/// the row menu, the tab rows' menu and the actions sheet, so none of the three can drift.
struct AyahSummarizeSheet: View {
    let surahNumber: Int
    let ayahNumber: Int

    var body: some View {
        #if canImport(FoundationModels)
        SummarizeSheet(
            title: "\(AyahAISources.combinedTitlePrefix) of \(ayahSheetTitle(surahNumber: surahNumber, ayahNumber: ayahNumber, english: true))",
            displayTitle: AyahAISources.combinedDisplayTitle(of: ayahSheetTitle(surahNumber: surahNumber, ayahNumber: ayahNumber)),
            sourceText: "",
            multiSource: true,
            gatherSource: {
                // This sheet is numbered by Hafs already (`ReaderNumbering`): converted again, the summary was
                // of the verse beside it under another riwayah (2026-12-26).
                let anchor = ayahNumber
                let online = await AyahAISources.fetchOnlineTranslations(surahNumber: surahNumber, hafsAyah: anchor)
                return OnDeviceAsk.combinedSource(
                    AyahAISources.combinedSections(
                        surahNumber: surahNumber,
                        ayahNumber: ayahNumber,
                        emphasis: .tafsir,
                        onlineTranslations: online,
                        hafsNumbered: true
                    )
                )
            },
            excludedNote: AyahAISources.arabicExcludedNote
        )
        #else
        EmptyView()
        #endif
    }

    /// Whether the entry points should offer the sheet at all: Apple Intelligence on, and a Hafs
    /// reading (the tafsirs and translations are Hafs-keyed; the anchor covers the other riwayat's
    /// numbering, but a beta text's words may not be the ones the sources discuss).
    static var isOffered: Bool {
        #if canImport(FoundationModels)
        return OnDeviceAsk.isAvailable
        #else
        return false
        #endif
    }
}

/// The note editor plus the draft it edits. A small view of its own so the *parent* can present the editor
/// without owning the draft text and the profanity check.
struct AyahNoteSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    let surah: Surah
    let ayah: Ayah

    @State private var draftNote = ""

    private func isNoteAllowed(_ text: String) -> Bool {
        !textContainsProfanity(text)
    }

    var body: some View {
        NoteEditorSheet(
            title: String(localized: "Note for \(surah.displayName) \(surah.id):\(ayah.id)"),
            text: $draftNote,
            onAttemptSave: { text in
                if isNoteAllowed(text) {
                    settings.setBookmarkNote(surah: surah.id, ayah: ayah.id, note: text)
                    return true
                } else {
                    return false
                }
            },
            onCancel: {},
            onSave: { settings.setBookmarkNote(surah: surah.id, ayah: ayah.id, note: draftNote) }
        )
        .onAppear { draftNote = settings.bookmarkNoteText(surah: surah.id, ayah: ayah.id) }
    }
}

/// The "here is the ayah you touched" card, shared by the page actions sheet and the tafsir sheet (Abu,
/// 2026-09-05: "make it use the same exact code ... so it looks and acts the exact same"): the ayah(s) in
/// the reader's own rendering - the Quran face, tajweed colors, tashkeel / dots choices, beginner spacing
/// and the ayah's own pins - as ONE continuous run with inline number markers, every word opening its
/// card on a SINGLE tap, a plain-text toggle, the reference caption, the translation, and any notes. A
/// tafsir group hands in several ayahs; the actions sheet hands in one.
struct AyahPreviewCard: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var displayOverrides = AyahDisplayOverrides.shared

    let surah: Surah
    let ayahs: [Ayah]
    /// The minus | % | plus size stepper. The tafsir sheet's card turns it off (Abu, 2026-10-22: "for
    /// tafsir dont have + or -"); the card still draws at the remembered scale, so the two sheets match.
    var showsSizeStepper: Bool = true
    /// A size of its own instead of the remembered `ayahPreviewCardScale`. The tafsir sheet pins 0.8
    /// (Abu, 2026-10-28: "for tafsir for the ayah it is so big make it like 80% and make it fixed"):
    /// the card there sits above pages of commentary, and the actions sheet's stepper at 145% made it
    /// fill the screen. With a fixed scale the stepper never shows.
    var fixedScale: Double? = nil
    /// Draw the Hafs text whatever the reader's riwayah. The tafsir sheet sets it: a tafsir explains the
    /// Hafs ayah of that number, and under Warsh the only rows that open one draw Hafs (`ListedAyahRow`,
    /// the comparison sheets' Hafs row), so the card above it must match ("Al-Fatihah 1:2" over
    /// Warsh's ar-Rahman ar-Rahim read as the wrong verse).
    var drawsHafs: Bool = false
    /// Start with the translations folded to the first lines of the reader's own, Show More under them.
    var foldsTranslations: Bool = false
    @State private var showsAllTranslations = false
    private var isFolded: Bool { foldsTranslations && !showsAllTranslations }

    /// More than about three lines of one translation: over a tafsir, that much and its neighbor push the commentary
    /// off the screen, so they start folded there.
    static func hasLongTranslations(_ ayahs: [Ayah]) -> Bool {
        ayahs.reduce(0) { $0 + $1.textEnglishMustafa.count } > 180
    }

    /// Hafs on screen: the reader's riwayah, or this card's own choice (`drawsHafs`).
    private var showsHafs: Bool { drawsHafs || settings.isHafsDisplay }

    /// Show the ayah as PLAIN standard text - full tashkeel and dots, no tajweed coloring, no Allah
    /// highlight, no beginner spacing - while the reader has any of those shaping it (user rule).
    /// Card-local; the reader keeps its own. The Allah highlight joined the list on 2026-09-16 (Abu:
    /// "choosing plain text ... doesn't get rid of highlight Allah").
    #if DEBUG
    /// "-previewPlainText" opens the card already in plain text (the toggle is not tappable headlessly).
    @State private var showPlainText = ProcessInfo.processInfo.arguments.contains("-previewPlainText")
    #else
    @State private var showPlainText = false
    #endif

    /// The tapped word's card (the Hafs gloss + tajweed-rules card, or the riwayah word card), presented
    /// OVER the sheet this card sits in, so closing it returns here. `item:` so tapping a different word
    /// re-presents with the new word.
    @State private var tappedWord: PreviewTappedWord?
    @State private var tappedRiwayahWord: PreviewTappedRiwayahWord?

    private struct PreviewTappedWord: Identifiable {
        let segment: Int
        let ayah: Ayah
        let index: Int
        let word: String
        let meaning: String
        let total: Int
        var id: String { "\(ayah.id).\(index)" }
    }

    private struct PreviewTappedRiwayahWord: Identifiable {
        let segment: Int
        let ayah: Ayah
        let index: Int
        let word: String
        let total: Int
        let tag: String
        var id: String { "\(ayah.id).\(index)" }
    }

    /// One ayah's rendering inputs, resolved once per body pass.
    private struct Piece {
        let ayah: Ayah
        let segment: WordByWordSegment
        let glosses: [String]
        /// The words a tapped word is read from: the segment's text, or under Beginner Mode its
        /// unspaced copy (word N of one is word N of the other).
        let words: String
        /// Non-Hafs: the riwayah whose word card a tapped word opens (its pack is bundled).
        let riwayahWordTag: String?
        /// Whether the reader's choices shape this ayah at all - the plain-text button appears when
        /// there is something to undo.
        let modified: Bool
    }

    /// Non-Hafs: a tapped word opens the riwayah word card instead (its rules + the Hafs counterpart) -
    /// same rule as the list rows, only when the riwayah's pack is bundled.
    private var riwayahWordTag: String? {
        guard !showsHafs else { return nil }
        let tag = Settings.Riwayah.canonicalTag(settings.displayQiraahForArabic ?? "")
        return !tag.isEmpty && QiraahTajweedStore.shared.isAvailable(tag: tag) ? tag : nil
    }

    /// `plain`: the card's plain-text switch (`showPlainText`), or false for a measurement made before
    /// the card exists (`estimatedHeight`).
    private func piece(for ayah: Ayah, plain: Bool) -> Piece {
        let choices = displayOverrides.choices(surah: surah.id, ayah: ayah.id, settings: settings)
        let clean = choices.hideTashkeel && !plain
        let dots = choices.hideDots && !plain
        let beginner = choices.beginner && !plain
        // "" is Hafs to the text functions; nil would be the reader's riwayah.
        let qiraah = drawsHafs ? "" : settings.displayQiraahForArabic
        let raw = ayah.rawArabicText(surahId: surah.id, qiraahOverride: qiraah)
        let base = ayah.displayArabicText(surahId: surah.id, clean: clean, removeDots: dots, qiraahOverride: qiraah)
        let display = beginner ? base.beginnerSpaced : base

        let tajweedOn = !plain && choices.tajweed && settings.showArabicText
        let hafsTajweed = tajweedOn && showsHafs
        let riwayahTajweedTag = tajweedOn && !drawsHafs ? settings.riwayahTajweedPackTag : nil

        // A riwayah's reading rules, and under Hide Dots alone the dotted text they read.
        let reading = riwayahTajweedTag == nil ? nil : settings.riwayahReadingRules
        let dottedTwin: String? = {
            guard reading != nil, dots, !clean else { return nil }
            let dotted = ayah.displayArabicText(surahId: surah.id, clean: false, removeDots: false, qiraahOverride: qiraah)
            return beginner ? dotted.beginnerSpaced : dotted
        }()

        // The tajweed-colored run, when either store paints this ayah.
        let preStyled: AttributedString? = {
            if hafsTajweed,
               let styled = TajweedStore.shared.attributedText(
                   surah: surah.id, ayah: ayah.id, text: raw, displayText: display,
                   cleanDisplayText: clean, beginnerSpacing: beginner, removeArabicDots: dots
               ) {
                return styled
            }
            if let tag = riwayahTajweedTag,
               let styled = QiraahTajweedStore.shared.attributedText(
                   tag: tag, surah: surah.id, ayah: ayah.id, displayText: display,
                   beginnerSpacing: beginner,
                   hiddenRules: settings.riwayahTajweedHiddenRuleSet,
                   fullText: clean ? (beginner ? raw.beginnerSpaced : raw) : dottedTwin,
                   reading: reading
               ) {
                return styled
            }
            return nil
        }()

        // Hafs: glosses lined up with the run's tokens, so a tapped word opens the same meaning +
        // tajweed card the list rows offer. Empty (but still tappable) when the pack can't line up -
        // the card then shows the word's rules without a gloss. Under Beginner Mode the words are the
        // unspaced copy's, which the spaced run still parts into (`WordTokens.ranges(in:
        // beginnerSpaced:)`); nil when the two count differently, and then no word is trusted (the
        // reader rows do the same, `AyahRow.beginnerWords`).
        let words: String? = beginner
            ? (WordTokens.ranges(in: display, beginnerSpaced: true).count == WordTokens.count(in: base) ? base : nil)
            : display
        let glosses: [String] = showsHafs && words != nil
            ? (WordByWordStore.shared.glosses(
                surah: surah.id, ayah: ayah.id,
                rawText: ayah.rawArabicText(surahId: surah.id, qiraahOverride: ""),
                displayText: words ?? display
              ) ?? [])
            : []
        let wordTag = words == nil ? nil : riwayahWordTag

        let tajweedCanPaint = settings.showArabicText
            && (showsHafs || settings.riwayahTajweedPackTag != nil)
        let modified = choices.hideTashkeel || choices.hideDots || choices.beginner
            || (choices.tajweed && tajweedCanPaint) || choices.highlightAllah

        return Piece(
            ayah: ayah,
            segment: WordByWordSegment(
                displayText: display,
                preStyled: preStyled,
                ayahNumberArabic: AyahNumberGlue.number(ayah.id),
                glosses: glosses,
                alwaysTappable: (showsHafs && glosses.isEmpty && words != nil) || wordTag != nil,
                highlightAllahNames: choices.highlightAllah && !plain,
                beginnerSpacing: beginner
            ),
            glosses: glosses,
            words: words ?? display,
            riwayahWordTag: wordTag,
            modified: modified
        )
    }

    private var selectedWord: WordByWordRef? {
        if let tappedWord { return WordByWordRef(segment: tappedWord.segment, index: tappedWord.index) }
        if let tappedRiwayahWord { return WordByWordRef(segment: tappedRiwayahWord.segment, index: tappedRiwayahWord.index) }
        return nil
    }

    private func select(_ ref: WordByWordRef, pieces: [Piece]) {
        guard pieces.indices.contains(ref.segment) else { return }
        let piece = pieces[ref.segment]
        let tokens = WordTokens.tokens(in: piece.words)
        guard tokens.indices.contains(ref.index) else { return }
        if let tag = piece.riwayahWordTag {
            tappedRiwayahWord = PreviewTappedRiwayahWord(
                segment: ref.segment, ayah: piece.ayah, index: ref.index,
                word: tokens[ref.index], total: tokens.count, tag: tag
            )
        } else if showsHafs {
            tappedWord = PreviewTappedWord(
                segment: ref.segment, ayah: piece.ayah, index: ref.index,
                word: tokens[ref.index],
                meaning: piece.glosses.indices.contains(ref.index) ? piece.glosses[ref.index] : "",
                total: piece.glosses.isEmpty ? tokens.count : piece.glosses.count
            )
        }
    }

    /// The same reference format every ayah sheet uses; a group reads e.g. "Al-Baqarah 2:1-5".
    private var title: String? {
        guard let first = ayahs.first, let last = ayahs.last else { return nil }
        return ayahSheetTitle(surahNumber: surah.id, ayahNumber: first.id, endAyah: last.id > first.id ? last.id : nil)
    }

    /// The reference in the other language, at the far end of the same line (`ayahSheetCounterpartTitle`).
    private var counterpartTitle: String? {
        guard let first = ayahs.first, let last = ayahs.last else { return nil }
        return ayahSheetCounterpartTitle(surahNumber: surah.id, ayahNumber: first.id, endAyah: last.id > first.id ? last.id : nil)
    }

    private struct TranslationBlock: Identifiable {
        let name: String
        let text: String
        /// Its line of an ayah and that line's part of what renders a word; nil for another language, which has none.
        var line: ((Ayah) -> String)? = nil
        var lit: ((CrossLanguageWordHighlight.QuranSpans) -> [NSRange])? = nil
        /// The translators' footnotes and where their numbers stand in `text`.
        var marks: [FootnoteMark] = []
        var notes: [Footnote] = []
        var id: String { name }
    }

    /// The translation in another language the reader chose, then BOTH bundled ones, each joined into one
    /// paragraph (numbered inline when the group spans several), the reader's current one first
    /// (`Settings.oneMeaning`). Empty on a non-Hafs display, whose numbering they do not follow.
    private var translationBlocks: [TranslationBlock] {
        guard showsHafs else { return [] }
        let saheehNotes = footnotes(of: .saheeh, \.textEnglishSaheeh), mustafaNotes = footnotes(of: .clearQuran, \.textEnglishMustafa)
        let saheeh = TranslationBlock(name: "Saheeh International", text: joinedTranslation(\.textEnglishSaheeh),
                                      line: { $0.textEnglishSaheeh }, lit: { $0.saheeh },
                                      marks: saheehNotes.marks, notes: saheehNotes.notes)
        let mustafa = TranslationBlock(name: "Clear Quran (Mustafa Khattab)", text: joinedTranslation(\.textEnglishMustafa),
                                       line: { $0.textEnglishMustafa }, lit: { $0.mustafa },
                                       marks: mustafaNotes.marks, notes: mustafaNotes.notes)
        let currentIsSaheeh = settings.showEnglishSaheeh || !settings.showEnglishMustafa
        return ([otherBlock].compactMap { $0 } + (currentIsSaheeh ? [saheeh, mustafa] : [mustafa, saheeh])).filter { !$0.text.isEmpty }
    }

    /// A translation's notes on the card's ayahs, counted through when there are several, with their places in
    /// the paragraph `joinedTranslation` makes of them.
    private func footnotes(of translation: TranslationFootnotes, _ line: KeyPath<Ayah, String>) -> (marks: [FootnoteMark], notes: [Footnote]) {
        guard settings.showTranslationFootnotes, WatchMetric.pick(true, watch: false) else { return ([], []) }
        let whole = joinedTranslation(line) as NSString
        var marks: [FootnoteMark] = [], notes: [Footnote] = [], from = 0
        for ayah in ayahs {
            let own = ayah[keyPath: line], trimmed = own.trimmingCharacters(in: .whitespacesAndNewlines)
            let run = whole.range(of: trimmed, range: NSRange(location: from, length: whole.length - from))
            guard !trimmed.isEmpty, run.location != NSNotFound else { continue }
            from = NSMaxRange(run)
            guard let found = translation.notes(surah: surah.id, ayah: ayah.id, text: own) else { continue }
            let shift = run.location - (own as NSString).range(of: trimmed).location, counted = marks.count
            marks += found.marks.map { FootnoteMark(offset: $0.offset + shift, number: $0.number + counted) }
            notes += found.notes.map { Footnote(number: $0.number.map { $0 + counted }, text: $0.text) }
        }
        return (marks, notes)
    }

    private var otherBlock: TranslationBlock? {
        let meanings = ayahs.compactMap { ayah in settings.otherMeaning(surah: surah.id, ayah: ayah.id).map { (ayah.id, $0) } }
        guard let name = meanings.first?.1.name else { return nil }
        return TranslationBlock(name: name, text: meanings.map { number, meaning in
            meanings.count > 1 && !meaning.carriesNumber ? "\(meaning.text) (\(number))" : meaning.text
        }.joined(separator: " "),
        notes: WatchMetric.pick(true, watch: false) ? meanings.compactMap(\.1.notes).flatMap {
            FootnoteStyle.apart($0, numbers: FootnoteStyle.bracketedNumbers(in: $0), keepsMark: true)
        } : [])
    }

    /// A block's text as the card draws it: the lit words, then the footnotes' numbers, which move the letters after them.
    private func shownText(_ block: TranslationBlock, playing: WordHighlightState.PlayingWord?) -> AttributedString {
        var text = litText(block, playing: playing)
        // The other languages' marks are in the text. Several ayahs together can each have a [1], and then none opens.
        let own = block.notes.contains { $0.mark != nil } ? FootnoteStyle.bracketedNumbers(in: block.text) : []
        if !own.isEmpty, Set(own.map(\.number)).count == own.count {
            text.foregroundColor = .secondary
            text = FootnoteStyle.linking(text, source: block.text, numbers: own, accent: settings.accentColor.accent1)
        }
        return FootnoteStyle.marked(text, source: block.text, marks: block.marks,
                                    accent: settings.accentColor.accent1, opensNotes: true, ink: .secondary)
    }

    /// A block's text with the words that render the recited word, or the one whose card is open, washed as that word
    /// is above it.
    private func litText(_ block: TranslationBlock, playing: WordHighlightState.PlayingWord?) -> AttributedString {
        var out = AttributedString(block.text)
        guard let line = block.line, let lit = block.lit else { return out }
        let target: (ayah: Ayah, spans: CrossLanguageWordHighlight.QuranSpans)?
        if let playing, let ayah = ayahs.first(where: { $0.id == playing.ayah }) {
            target = CrossLanguageWordHighlight.rendering(word: playing.index, of: playing.count, surah: surah.id, ayah: ayah, transliteration: false)
                .map { (ayah, $0) }
        } else if let tappedWord {
            target = CrossLanguageWordHighlight.rendering(token: tappedWord.index, of: piece(for: tappedWord.ayah, plain: showPlainText).words,
                                                          surah: surah.id, ayah: tappedWord.ayah, transliteration: false)
                .map { (tappedWord.ayah, $0) }
        } else {
            target = nil
        }
        guard let target else { return out }
        let own = line(target.ayah), trimmed = own.trimmingCharacters(in: .whitespacesAndNewlines)
        let whole = block.text as NSString
        // The ayah's own text inside the joined paragraph; its spans count from its untrimmed start.
        let run = whole.range(of: trimmed)
        let lead = (own as NSString).range(of: trimmed).location
        guard run.location != NSNotFound, lead != NSNotFound else { return out }
        for span in lit(target.spans) {
            let shifted = NSRange(location: run.location + span.location - lead, length: span.length)
            guard shifted.location >= 0, NSMaxRange(shifted) <= whole.length, let range = Range(shifted, in: block.text),
                  let start = AttributedString.Index(range.lowerBound, within: out),
                  let end = AttributedString.Index(range.upperBound, within: out) else { continue }
            out[start..<end].backgroundColor = settings.accentColor.color.opacity(0.3)
        }
        return out
    }

    private func joinedTranslation(_ keyPath: KeyPath<Ayah, String>) -> String {
        ayahs.compactMap { ayah -> String? in
            let text = ayah[keyPath: keyPath].trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return nil }
            return ayahs.count > 1 ? "\(text) (\(ayah.id))" : text
        }.joined(separator: " ")
    }

    /// The card's Arabic size: the reader's own, clamped to what fits a sheet, times the remembered
    /// `ayahPreviewCardScale`. The clamp is applied BEFORE the scale so the multiplier always means
    /// the same thing whatever the reader is set to.
    private var cardFontSize: CGFloat {
        let base = min(max(CGFloat(settings.fontArabicSize), 20), 36)
        return (base * CGFloat(fixedScale ?? settings.ayahPreviewCardScale)).rounded()
    }

    /// The stepper only where the size is the reader's to change.
    private var showsStepper: Bool { showsSizeStepper && fixedScale == nil }

    /// The reference line and the translations under it. Also what `estimatedHeight` measures, hosted
    /// offscreen, so the estimate and the card can never disagree on a wrap.
    private func captionsBlock(title: String) -> some View {
        VStack(alignment: .leading, spacing: Self.captionSpacing) {
            // The reference both ways (Abu, 2026-10-26): the interface's name leading, the
            // other language's trailing, a spacer between them, as the reader's title pill
            // names the surah in both scripts.
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                Spacer(minLength: 8)
                if let counterpartTitle {
                    Text(counterpartTitle)
                }
            }
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)

            ForEach(isFolded ? Array(translationBlocks.prefix(1)) : translationBlocks) { block in
                VStack(alignment: .leading, spacing: Self.translationNameSpacing) {
                    Text(block.name)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(settings.accentColor.accent1)

                    // The word lit in the Arabic, recited or tapped, is lit in what renders it too.
                    PlayingWordHost(surah: surah.id, ayahs: ayahs.map(\.id)) { playing in
                        Text(shownText(block, playing: playing))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.leading)
                            .lineLimit(isFolded ? 2 : nil)
                            .fixedSize(horizontal: false, vertical: true)
                            .opensFootnotes(block.notes, accent: settings.accentColor.accent1)
                    }

                    if !isFolded, !block.notes.isEmpty {
                        FootnotesDisclosure(count: block.notes.count, size: Self.captionSize, accent: settings.accentColor.accent1) {
                            FootnoteList(notes: block.notes, size: Self.captionSize, accent: settings.accentColor.accent1)
                        }
                        .padding(.top, 2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                // Each translation in its own direction, whatever the interface's.
                .contentDirection(of: block.text)
                .padding(.top, Self.translationTopPadding)
            }

            if foldsTranslations, !translationBlocks.isEmpty {
                Button {
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) { showsAllTranslations.toggle() }
                } label: {
                    HStack(spacing: 4) {
                        Text(showsAllTranslations ? "Show Less" : "Show More")
                        Image(systemName: showsAllTranslations ? "chevron.up" : "chevron.down")
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(settings.accentColor.accent1)
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// One bookmark note under its ayah, numbered when the card holds several. Measured by
    /// `estimatedHeight` the same way as the captions.
    private func noteRow(ayah: Ayah, note: String) -> some View {
        HStack(alignment: .top, spacing: Self.noteIconSpacing) {
            Image(systemName: "note.text")
                .font(.caption2)
                .foregroundStyle(settings.accentColor.accent1)
                .padding(.top, 1)

            Text(ayahs.count > 1 ? "\(String(ayah.id).localizedDigits). \(note)" : note)
                .font(.caption)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, Self.noteHorizontalPadding)
        .padding(.vertical, Self.noteVerticalPadding)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(settings.accentColor.accent1.opacity(0.08))
        )
    }

    // MARK: Height before layout

    /// The card's chrome, named once so the body and `estimatedHeight` cannot drift apart.
    private static let rowSpacing: CGFloat = 6
    private static let horizontalPadding: CGFloat = 12
    private static let verticalPadding: CGFloat = 10
    private static let stepperButtonSize: CGFloat = 26
    private static let captionSpacing: CGFloat = 3
    /// `.caption2` in points, for the footnotes, which are set by size.
    private static var captionSize: CGFloat { UIFont.preferredFont(forTextStyle: .caption2).pointSize }
    private static let translationTopPadding: CGFloat = 2
    private static let translationNameSpacing: CGFloat = 1
    private static let noteIconSpacing: CGFloat = 6
    private static let noteHorizontalPadding: CGFloat = 10
    private static let noteVerticalPadding: CGFloat = 8

    /// The card's height at `width` BEFORE it is on screen, for the ayah actions sheet's opening detent
    /// (`AyahActionsSheet.opensLarge(surah:ayah:)`). The Arabic run is measured for real
    /// (`WordByWordText.measuredHeight`: the TextKit layout the card draws, at the same width and
    /// size); the captions and the notes are the body's own views laid out offscreen; the chrome is
    /// the body's own numbers above, each used by the modifier it stands for. Plain text off, as a
    /// fresh card opens. `-ayahSheetFitLog` prints the estimate beside the laid-out height to check it
    /// (2026-11-09, three simulators: the run and the card matched to the point).
    func estimatedHeight(width: CGFloat) -> CGFloat {
        let inner = width - 2 * Self.horizontalPadding
        guard inner > 0 else { return 0 }
        let pieces = ayahs.map { piece(for: $0, plain: false) }
        var rows: [(String, CGFloat)] = []

        if showsStepper || pieces.contains(where: \.modified) {
            rows.append(("stepper", Self.stepperButtonSize))
        }

        if pieces.isEmpty {
            rows.append(("unavailable", Self.lineHeight(.subheadline)))
        } else {
            let run = WordByWordText(
                segments: pieces.map(\.segment),
                fontName: settings.quranDisplayUsesCustomArabicFace ? settings.quranDisplayFontName : nil,
                fontSize: cardFontSize,
                tapsRequired: 1,
                selectable: true,
                selectedWord: nil,
                onSelectWord: { _ in }
            )
            rows.append(("run", run.measuredHeight(width: inner)))
        }

        if let title {
            rows.append(("captions", Self.hostedHeight(captionsBlock(title: title), width: inner)))
        }

        for ayah in ayahs {
            let note = settings.bookmarkNoteText(surah: surah.id, ayah: ayah.id)
            guard !note.isEmpty else { continue }
            rows.append(("note", Self.hostedHeight(noteRow(ayah: ayah, note: note), width: inner)))
        }

        let total = 2 * Self.verticalPadding + rows.map(\.1).reduce(0, +)
            + CGFloat(max(0, rows.count - 1)) * Self.rowSpacing
        #if DEBUG
        Self.lastBreakdown = "width=\(Int(width)) " + rows.map { "\($0.0)=\(Int($0.1.rounded()))" }.joined(separator: " ")
        #endif
        return total
    }

    #if DEBUG
    /// The last estimate's rows, for `-ayahSheetFitLog`.
    static var lastBreakdown = ""
    #endif

    private static func lineHeight(_ style: UIFont.TextStyle) -> CGFloat {
        ceil(UIFont.preferredFont(forTextStyle: style).lineHeight)
    }

    /// A SwiftUI view's height at `width`, laid out offscreen by a hosting controller. The captions and
    /// the notes are plain `Text`, so this is exact; a UIKit string measurement of the same words
    /// wrapped a line earlier than `Text` did (2026-11-09).
    private static func hostedHeight<V: View>(_ view: V, width: CGFloat) -> CGFloat {
        let host = UIHostingController(rootView: view.frame(width: width))
        let size = host.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
        return ceil(size.height)
    }

    private func stepScale(_ direction: Double) {
        let range = Settings.ayahPreviewScaleRange
        let next = (settings.ayahPreviewCardScale + direction * Settings.ayahPreviewScaleStep)
        let clamped = min(max((next * 100).rounded() / 100, range.lowerBound), range.upperBound)
        guard clamped != settings.ayahPreviewCardScale else { return }
        settings.hapticFeedback()
        withAnimation(.easeInOut(duration: 0.15)) { settings.ayahPreviewCardScale = clamped }
    }

    /// Minus | percentage | plus. The number is the affordance that says the setting is remembered -
    /// without it, two identical circles give no hint that the size persists.
    private var sizeStepper: some View {
        let range = Settings.ayahPreviewScaleRange
        return HStack(spacing: 8) {
            stepperButton("minus", enabled: settings.ayahPreviewCardScale > range.lowerBound) { stepScale(-1) }

            Text("\(Int((settings.ayahPreviewCardScale * 100).rounded()))%")
                .font(.caption2.weight(.semibold).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(minWidth: 34)
                .contentShape(Rectangle())
                .onTapGesture {
                    // Tap the number to go back to the reader's size.
                    guard settings.ayahPreviewCardScale != 1.0 else { return }
                    settings.hapticFeedback()
                    withAnimation(.easeInOut(duration: 0.15)) { settings.ayahPreviewCardScale = 1.0 }
                }
                .accessibilityLabel("Ayah size \(Int((settings.ayahPreviewCardScale * 100).rounded())) percent, tap to reset")

            stepperButton("plus", enabled: settings.ayahPreviewCardScale < range.upperBound) { stepScale(1) }
        }
    }

    private func stepperButton(_ systemImage: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.caption2.weight(.bold))
                .foregroundStyle(enabled ? settings.accentColor.accent1 : .secondary)
                .frame(width: Self.stepperButtonSize, height: Self.stepperButtonSize)
                .contentShape(Rectangle())
                .conditionalGlassEffect(clear: true, circle: true)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(systemImage == "plus" ? "Larger" : "Smaller")
    }

    var body: some View {
        let pieces = ayahs.map { piece(for: $0, plain: showPlainText) }
        let anyModified = pieces.contains { $0.modified }

        return VStack(spacing: Self.rowSpacing) {
            // The controls ride ABOVE the Arabic (Abu, 2026-10-22: "put the + and - and the zoom in at
            // the top so when i shrink and enlarge it doesnt move the buttons"): under it, every step
            // of the size moved the row the stepper sat on. The row is skipped only when it would be
            // empty (a tafsir card with nothing to plain-text).
            //
            // Plain standard text on demand (user rule): with tajweed colors, the Allah highlight, hidden
            // tashkeel, hidden dots or beginner spacing shaping the run, one tap shows the ayah exactly
            // as written (full marks, no coloring) without touching the reader's settings. The size
            // stepper shares the line (Abu, 2026-09-19): the card's Arabic is the thing being read, and
            // the reader's own size is not always the right one inside a sheet.
            if showsStepper || anyModified {
                HStack(spacing: 10) {
                    if showsStepper {
                        sizeStepper
                    }

                    Spacer(minLength: 8)

                    if anyModified {
                        Button {
                            settings.hapticFeedback()
                            withAnimation(.easeInOut) { showPlainText.toggle() }
                        } label: {
                            Label(showPlainText ? "Show Reader's Text" : "Show Plain Text",
                                  systemImage: showPlainText ? "paintpalette" : "textformat")
                                .font(.caption2.weight(.medium))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(settings.accentColor.accent1)
                    }
                }
                .frame(maxWidth: .infinity)
            }

            if pieces.isEmpty {
                EmptyStateView("Arabic ayah unavailable.", symbol: "book")
            } else {
                // Rendered through the word-by-word TextKit view so every word is tappable - ONE tap
                // here (Abu, 2026-09-05), where the reader rows take two: there is no row tap to collide
                // with. At the reader's own size (Abu, 2026-09-07: "why is the ayah in arabic so
                // small" - it used to be little more than half of it): the sheet scrolls, so a long
                // ayah costs a swipe rather than pushing the actions off it. Clamped only for the
                // accessibility sizes.
                //
                // Selectable (Abu, 2026-10-22: the word card's hero selects, "allow me to do the same
                // thing" on the held ayah): a press-and-drag on the run highlights any part of it and
                // offers Copy / Look Up on exactly that range. A tap still opens the word.
                // The recited word (a recitation behind the sheet, or Play Word by Word from it) lights
                // on the card too; the host re-renders this run alone on each word.
                PlayingWordHost(surah: surah.id, ayahs: ayahs.map(\.id)) { playingWord in
                    WordByWordText(
                        segments: pieces.map(\.segment),
                        fontName: settings.quranDisplayUsesCustomArabicFace ? settings.quranDisplayFontName : nil,
                        fontSize: cardFontSize,
                        tapsRequired: 1,
                        selectable: true,
                        selectedWord: selectedWord,
                        playingWord: playingWord.flatMap { word in
                            guard let segment = pieces.firstIndex(where: { $0.ayah.id == word.ayah }),
                                  let token = QuranWords.tokenIndex(ofWord: word.index,
                                                                    in: pieces[segment].segment.displayText,
                                                                    expecting: word.count,
                                                                    beginnerSpaced: pieces[segment].segment.beginnerSpacing)
                                  else { return nil }
                            return WordByWordRef(segment: segment, index: token)
                        },
                        onSelectWord: { ref in select(ref, pieces: pieces) }
                    )
                    .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .ayahSheetFitProbe("run")
            }

            // The reference caption, then the ayah's ACTUAL text in BOTH bundled translations, each
            // under its name (Abu, 2026-10-22: "include mustafa khattab clear quran for tafsir and when
            // i long hold an ayah"), the reader's current one first: one flowing paragraph each,
            // numbered inline when the group spans several.
            if let title {
                captionsBlock(title: title)
            }

            // The bookmark notes, right under the ayahs they belong to - they existed only behind "Edit
            // Note", so the one place you tapped the ayah never showed you what you'd written about it.
            ForEach(ayahs.filter { !settings.bookmarkNoteText(surah: surah.id, ayah: $0.id).isEmpty }) { ayah in
                noteRow(ayah: ayah, note: settings.bookmarkNoteText(surah: surah.id, ayah: ayah.id))
            }
        }
        .padding(.horizontal, Self.horizontalPadding)
        .padding(.vertical, Self.verticalPadding)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.primary.opacity(0.05))
        )
        .sheet(item: $tappedWord) { tapped in
            WordMeaningSheet(
                surah: surah,
                ayah: tapped.ayah,
                word: tapped.word,
                meaning: tapped.meaning,
                position: tapped.index + 1,
                total: tapped.total
            )
            .environmentObject(settings)
        }
        .sheet(item: $tappedRiwayahWord) { tapped in
            RiwayahWordSheet(
                surah: surah,
                ayah: tapped.ayah,
                tag: tapped.tag,
                word: tapped.word,
                index: tapped.index,
                total: tapped.total
            )
            .environmentObject(settings)
        }
    }
}

/// The same actions the list view offers on an ayah - bookmark, note, tafsir, compare, playback, copy, share - 
/// reconstructed from `(surah, ayah)` and presented as a sheet when an ayah is tapped in page mode.
///
/// Anything that opens ANOTHER sheet is not presented from here. It's reported through `onRequestSheet`, and the
/// parent closes this sheet first and then presents the new one, so you never end up with a sheet stacked on a
/// sheet.
struct AyahActionsSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var quranData = QuranData.shared
    /// Actions only (`playAyah`): the sheet reads no player state, and observing it rebuilt the whole
    /// action grid on every ayah advance of a recitation running behind the sheet (Phase 10.4).
    private var quranPlayer: QuranPlayer { .shared }
    /// The per-ayah pins (beginner spacing, tajweed, tashkeel, dots, ...), shared with the list rows, the
    /// preview card and the page composer - so the "Apply Settings" tile's menu shows the ayah's real
    /// current state and a pin re-composes the page behind the sheet.
    @ObservedObject private var displayOverrides = AyahDisplayOverrides.shared
    /// The "Keep Sheet Open" channel: non-nil while a secondary sheet is stacked over this one.
    @ObservedObject private var sheetStack = AyahSheetStack.shared
    /// Play Word by Word's run (publishes on start and stop only): the tile reads Play or Stop.
    @ObservedObject private var wordClips = WordClipPlayer.shared
    @Environment(\.dismiss) private var dismiss
    /// The reciter list, presented ON this sheet rather than swapped for it, so the voice can be
    /// changed and the ayah played without leaving the actions (Abu, 2026-10-25).
    /// What the recitation is doing with this ayah. A copy that changes three times in a listen: the sheet is too
    /// heavy to follow the player itself, which publishes with every ayah and stall.
    @State private var recital = Recital.silent
    @State private var showReciterPicker = false
    /// The displayed riwayah changed under this sheet (see `closeAfterRiwayahChange`).
    @State private var riwayahChanged = false

    let surah: Surah
    let ayah: Ayah
    var onRequestSheet: ((AyahSecondarySheet) -> Void)?
    /// Whether the host can draw the inline study layout (the list reader), so the "Apply Settings"
    /// menu offers the per-ayah "Word by Word" pin.
    var offersWordByWord: Bool = false
    /// The detent this sheet opened at (`AyahRowSheetRequest.opensLarge`), so a sheet stacked on it
    /// (`StackedSecondaryPresentation`) rises to the same height instead of deciding again.
    var opensLarge: Bool = false
    /// The card starts with its translations folded behind Show More (`AyahActionsSheet.foldsTranslations`).
    var foldsTranslations: Bool = false
    /// Starts the reader's select mode with this ayah checked (the "Select Ayahs" tile). Nil where
    /// the host has no select mode, or is already in it: no tile then.
    var onSelectAyahs: (() -> Void)? = nil

    /// The rows' width, which their titles' shared size is worked out from (`rowWidth`).
    @State private var contentWidth: CGFloat = 0

    private var isBookmarked: Bool { settings.bookmarkIndex(surah: surah.id, ayah: ayah.id) != nil }
    private var currentNote: String { settings.bookmarkNoteText(surah: surah.id, ayah: ayah.id) }
    private var currentHighlight: AyahHighlightColor? {
        settings.bookmarkHighlight(surah: surah.id, ayah: ayah.id)
    }
    private var canShowTafsir: Bool { settings.isHafsDisplay }
    /// The comparison tile is worth showing as soon as either comparison is available.
    private var canCompare: Bool { settings.showQiraahDetails || settings.isHafsDisplay }

    /// After Play This Ayah or Repeat Ayah: the sheet closes, unless "Keep Sheet Open While Playing"
    /// is on (Abu, 2026-10-25: "sometimes when its playing i want to read the big sheet"). Play From
    /// Ayah does not come through here since 2026-10-26 (Abu: "play from ayah shouldn't count for
    /// keeping sheet opened, only repeat and play this ayah"): the recitation moves on through the page
    /// or surah, so the sheet's own ayah is not what is playing; it closes. Play Custom Range never comes
    /// through here either: its own sheet plays, and since 2026-10-31 it keeps this sheet only for a
    /// range of this one ayah (see `AyahSecondarySheetContent`).
    private func closeAfterPlaying() {
        if !settings.keepAyahSheetOpenOnPlay { dismiss() }
    }

    /// A reciter of another riwayah picked on top of this sheet switches the display off Hafs, and
    /// `ayah` is a NUMBER: under the new riwayah the card shows that riwayah's ayah of the number
    /// (other words where the counts differ) and Bookmark and Note file under it. The sheet closes
    /// instead, once nothing is presented on top of it (a presenter dismissed while its child is
    /// still leaving is ignored), a beat later as the hosts' own sheet swaps wait.
    private func closeAfterRiwayahChange() {
        guard riwayahChanged, !showReciterPicker, sheetStack.pending == nil else { return }
        riwayahChanged = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { dismiss() }
    }

    // MARK: The opening detent

    /// The sheet content's geometry, named once so the body and the fit decision stay in step.
    static let contentHorizontalPadding: CGFloat = 16
    static let contentTopPadding: CGFloat = 8
    static let contentSpacing: CGFloat = 14
    /// The first strip of actions, which the medium detent has to show for the sheet to open there: a
    /// strip with one-line titles is 69 pt tall, with two-line ones about 84. The Listen row's titles
    /// are two lines in English too since 2026-12-20 ("Play" over "This"), so it is counted at that.
    static let firstActionRowHeight: CGFloat = 84
    /// How much of the accent a strip's glass carries: more than a pill's, since the strips lead.
    static let stripTint: Double = 0.16
    /// A pill's height; its ends are half of it.
    static let pillHeight: CGFloat = 46
    /// The tiles' corner, gentler than `GlassCorner.rectangle`: at 24 pt a 62 pt tile is most of the
    /// way to a capsule. Share Ayah under them takes the same corner, so the block reads as one.
    static let actionTileCornerRadius: CGFloat = 18
    /// Between two tiles, and between a group's rows.
    static let actionTileSpacing: CGFloat = 10
    /// Between two groups of tiles, where the menus draw a divider.
    static let actionGroupSpacing: CGFloat = 18
    /// Between a group's word and its first row.
    static let sectionHeaderSpacing: CGFloat = 8
    /// A content card's corner in this sheet: the ayah card's.
    static let cardCornerRadius: CGFloat = 16
    /// How much of its colour a tile's glass carries (the accent, or the highlight an ayah wears).
    static let actionTileTint: Double = 0.10
    /// Air under the first row of actions before the medium detent counts as "fits". A hair only: the
    /// room is measured above the home indicator's safe area, under which the sheet's own background
    /// goes on, so a row that ends at the fold still has 34 pt of sheet beneath it (al-Fatihah 1:7 ends
    /// 6 pt above the fold and opens medium; a 12 pt allowance sent it large, 2026-11-09).
    private static let fitAllowance: CGFloat = 4
    /// The Now Playing bar at the sheet's foot while a recitation plays (`SheetNavigationContainer`),
    /// counted generously: over-counting only tips a borderline card to the large detent. Open it is a card with
    /// its controls, folded one line.
    private static var nowPlayingBarAllowance: CGFloat { Settings.shared.nowPlayingExpanded ? 112 : 64 }

    /// Whether the sheet opens at the large detent: when the ayah card and one full row of actions
    /// would NOT both fit at the medium one (Abu, 2026-11-08: "if it can all fit and there are some
    /// other options it should open half, else if the whole ayah won't fit open full screen"). The card
    /// is measured before the sheet exists (`AyahPreviewCard.estimatedHeight`: the run's real TextKit
    /// layout at the reader's size, the captions at their fonts) and set against the room the medium
    /// detent leaves under the sheet's navigation bar; the other detent stays a drag away either way.
    /// Until 2026-11-08 a 24-Hafs-word proxy decided, which opened a 23-word ayah at a large reader
    /// size with no action in sight and a short one at a huge card size folded in half; the proxy
    /// (`opensLargeByLength`) is the fallback when there is no portrait window to measure against.
    /// Phones only: `SheetPresentationModifier` presents large on every other idiom regardless.
    static func opensLarge(surah: Surah, ayah: Ayah, folded: Bool = false) -> Bool {
        guard UIDevice.current.userInterfaceIdiom == .phone else { return false }
        guard let window = ayahSheetKeyWindow(),
              window.bounds.width > 0, window.bounds.height > window.bounds.width else {
            return opensLargeByLength(for: ayah)
        }
        let recorded = AyahSheetMediumRoom.recorded(for: window)
        var room = recorded ?? mediumDetentRoomEstimate(in: window)
        if PlaybackVisibility.shared.showsNowPlaying { room -= nowPlayingBarAllowance }
        let card = AyahPreviewCard(surah: surah, ayahs: [ayah], foldsTranslations: folded)
            .estimatedHeight(width: sheetWidth(in: window) - 2 * contentHorizontalPadding)
        let needed = contentTopPadding + card + contentSpacing + firstActionRowHeight + fitAllowance
        #if DEBUG
        if AyahSheetFitProbe.enabled {
            NSLog("AyahSheetFit decide %d:%d window=%.0fx%.0f safe(top=%.0f,bottom=%.0f) card=%.1f [%@] needed=%.1f room=%.1f (%@) -> %@",
                  surah.id, ayah.id, window.bounds.width, window.bounds.height,
                  window.safeAreaInsets.top, window.safeAreaInsets.bottom, card, AyahPreviewCard.lastBreakdown,
                  needed, room, recorded == nil ? "estimated" : "measured", needed > room ? "large" : "medium")
        }
        #endif
        return needed > room
    }

    /// Whether the card starts with its translations folded: when, even at full height, the whole card would push
    /// Play, Bookmark, Note, Copy and Share off the screen (2:255 did, by a whole screen). The Arabic is never
    /// folded, and an ayah that leaves the buttons in view shows everything. The hadith's sheet folds too.
    static func foldsTranslations(surah: Surah, ayah: Ayah) -> Bool {
        guard UIDevice.current.userInterfaceIdiom == .phone, let window = ayahSheetKeyWindow(),
              window.bounds.width > 0, window.bounds.height > window.bounds.width else { return false }
        var room = window.bounds.height - window.safeAreaInsets.top - largeSheetBar - mainActionsHeight
        if PlaybackVisibility.shared.showsNowPlaying { room -= nowPlayingBarAllowance }
        return AyahPreviewCard(surah: surah, ayahs: [ayah])
            .estimatedHeight(width: sheetWidth(in: window) - 2 * contentHorizontalPadding) > room
    }

    /// From the safe area's top to the card, at the large detent.
    private static let largeSheetBar: CGFloat = 78
    /// The Listen panel, the marks under it and the gaps around them.
    private static let mainActionsHeight: CGFloat = 250

    /// The width the sheet lays its content out in: the window's, less 8 pt on iOS 26, whose sheets
    /// inset their scrolling content by 4 pt a side (the card measured 40 pt narrower than the window
    /// on three simulators, 2026-11-09).
    private static func sheetWidth(in window: UIWindow) -> CGFloat {
        if #available(iOS 26.0, *) { return window.bounds.width - 8 }
        return window.bounds.width
    }

    /// What the medium detent shows of the sheet's scrolling content, above the home indicator, until a
    /// sheet has stood at that detent and MEASURED it (`AyahSheetMediumRoom`, which the decision prefers).
    /// Not derivable with confidence: on iOS 26 the medium sheet floats and its height follows the
    /// device (365.7 pt of room on an iPhone 17 Pro, 407.7 on a 17 Pro Max, the same safe areas either
    /// side; the large sheet's top sits at the Dynamic Island on those and 10 pt under the status bar on
    /// an iPhone 16e), so this fits those readings: half the window under the status bar, less 40.
    /// Before iOS 26, UIKit's medium is half of the large detent (the window less the status bar and a
    /// 10 pt gap), with the 56 pt navigation bar and the bottom safe area inside it.
    private static func mediumDetentRoomEstimate(in window: UIWindow) -> CGFloat {
        let bounds = window.bounds, safe = window.safeAreaInsets
        if #available(iOS 26.0, *) {
            return ((bounds.height - safe.top) / 2).rounded(.down) - 40
        }
        return ((bounds.height - safe.top - 10) / 2).rounded(.down) - 56 - safe.bottom
    }

    /// The length proxy the decision falls back on without a window to measure against: 24 Hafs words
    /// and up opens large. Counted on the Hafs text whatever riwayah is displayed.
    static func opensLargeByLength(for ayah: Ayah) -> Bool {
        WordTokens.tokens(in: ayah.textHafs).count >= 24
    }

    /// One entry in the grid. `repeatMenu` is the odd one out - it opens a menu rather than firing an action - 
    /// so it carries no `action`.
    private struct AyahAction: Identifiable {
        /// The two tiles that open a menu instead of firing an action: the repeat count and the comparison
        /// (qiraah vs translation) both need a choice before anything happens.
        enum Kind { case button, repeatMenu, playFromMenu, comparisonMenu, highlightMenu, settingsMenu, noteMenu }

        let id: String
        let title: String
        let systemImage: String
        var kind: Kind = .button
        /// What VoiceOver reads where the title alone is not the whole story (Choose Reciter names
        /// the reciter, which the one-line tile has no room for).
        var accessibilityLabel: String? = nil
        var accessibilityHint: String? = nil
        /// A number on the action's symbol: how many similar ayahs or repeated phrases it opens.
        var badge: Int? = nil
        /// Asked for and on its way: a turning mark in the symbol's place.
        var busy = false
        /// The grey line under the title where the action is a row of the toolbar's menus: how many
        /// under Similar Ayahs and Mutashabihat, as the row's own menus write it. (Choose Reciter uses the shared
        /// `ChooseReciterMenuLabel`, which names the reciter.)
        var menuSubtitle: String? = nil
        var action: () -> Void = {}
    }

    private enum Recital {
        case silent, loading, playing

        static func now(surah: Int, ayah: Int) -> Recital { of(QuranPlayer.shared.nowPlaying.snapshot, surah: surah, ayah: ayah) }

        static func of(_ player: NowPlayingState.Snapshot, surah: Int, ayah: Int) -> Recital {
            guard player.currentSurahNumber == surah, player.currentAyahNumber == ayah else { return .silent }
            if player.isStarting { return .loading }
            return player.isPlaying ? .playing : .silent
        }
    }

    // MARK: The actions, in the menus' groups
    //
    // The ayah menus' order and wording (the reader's ⋯ and ▶ menus, the Quran tab's long press), group
    // for group: mark, study, play, then the text. Abu, 2026-10-25: "make sure context menu is consistent
    // with long hold ayah sheet", and again 2026-11-18: "context menu for quran isnt the same as long
    // hold ayah". The Quran tab's hold menu, read top to bottom with its submenus opened, IS this list;
    // the sheet lays flat what a menu nests (Study Ayah, Ayah Playback), and nothing here is named or
    // ordered differently. Which tiles exist depends on the riwayah, the packs and whether the ayah has
    // a note, so the panel's columns are decided from their number (`AyahActionLayout`).

    /// Bookmark, Highlight, Note.
    private var markActions: [AyahAction] {
        var list: [AyahAction] = [
            AyahAction(
                id: "bookmark",
                title: isBookmarked ? String(localized: "Unbookmark Ayah") : String(localized: "Bookmark Ayah"),
                systemImage: isBookmarked ? "bookmark.fill" : "bookmark",
                action: {
                    settings.hapticFeedback()
                    settings.toggleBookmarkOrConfirm(surah: surah.id, ayah: ayah.id)
                }
            ),
            // Next to the bookmark tile, because it is one: picking a color saves the ayah and colors its
            // bookmark. The tile itself wears the current color, so page mode can answer "what did I mark
            // this in?" without opening the menu.
            AyahAction(
                id: "highlight",
                title: currentHighlight.map { String(localized: "Highlight: \($0.title)") } ?? String(localized: "Highlight"),
                systemImage: "highlighter",
                kind: .highlightMenu
            ),
        ]

        // Add Note on its own; once a note is saved, one Note tile opens Edit Note and Remove Note, the
        // menus' row of the two (it was two tiles here).
        if currentNote.isEmpty {
            list.append(AyahAction(
                id: "note",
                title: String(localized: "Add Note"),
                systemImage: "note.text",
                action: {
                    // Saving the note bookmarks the ayah: doing it here left a bookmark behind a cancelled note.
                    settings.hapticFeedback()
                    onRequestSheet?(.note)
                }
            ))
        } else {
            list.append(AyahAction(id: "note", title: String(localized: "Note"), systemImage: "note.text", kind: .noteMenu))
        }

        return list
    }

    /// See Tafsir, the menus' Study Ayah submenu laid flat, then Apply Settings.
    private var studyActions: [AyahAction] {
        var list: [AyahAction] = []

        if canShowTafsir {
            list.append(AyahAction(id: "tafsir", title: String(localized: "See Tafsir"), systemImage: "text.book.closed", action: {
                settings.hapticFeedback()
                onRequestSheet?(.tafsir)
            }))
        }

        // About this Surah, the surah header's sheet, from the ayah (Abu, 2026-12-13: "Also have a button
        // for Surah info"). Every riwayah: it is about the surah, not the Hafs text. The reader's ⋯ and
        // the Quran tab's hold menu carry it in the same place.
        list.append(AyahAction(id: "surahInfo", title: String(localized: "Surah Info"), systemImage: "info.circle", action: {
            settings.hapticFeedback()
            onRequestSheet?(.surahInfo)
        }))

        // Similar Ayahs reads against the Hafs text like the tafsir, and shows whenever the pack is
        // bundled (the sheet handles the no-matches case). The Quran tab's rows offered it and the
        // readers didn't. The tile says how many (Abu, 2026-11-29: "I just mean it mentions how many
        // there are and then u can click on it"): the close matches, from the index, in its corner.
        if canShowTafsir, SimilarAyahsStore.isBundled {
            let similarCount = SimilarAyahIndex.shared.count(surah: surah.id, ayah: ayah.id)
            let title = String(localized: "Similar Ayahs")
            list.append(AyahAction(
                id: "similar", title: title, systemImage: "doc.text.magnifyingglass",
                accessibilityLabel: similarCount.ayahs > 0 ? title + ", " + SimilarAyahCountText.full(similarCount) : nil,
                badge: similarCount.ayahs > 0 ? similarCount.ayahs : nil,
                menuSubtitle: similarCount.ayahs > 0 ? SimilarAyahCountText.full(similarCount) : nil,
                action: {
                    settings.hapticFeedback()
                    onRequestSheet?(.similarAyahs)
                }
            ))
        }

        // The repeated phrases (mutashabihat) live in the same sheet as Similar Ayahs, on their
        // own tab; this tile opens straight onto it.
        if canShowTafsir, MutashabihatStore.isBundled {
            let phraseCount = SimilarAyahIndex.shared.phraseCount(surah: surah.id, ayah: ayah.id)
            let title = String(localized: "Mutashabihat")
            list.append(AyahAction(
                id: "mutashabihat", title: title, systemImage: "text.quote",
                accessibilityLabel: phraseCount > 0 ? title + ", " + SimilarAyahCountText.phrases(phraseCount) : nil,
                badge: phraseCount > 0 ? phraseCount : nil,
                menuSubtitle: phraseCount > 0 ? SimilarAyahCountText.phrases(phraseCount) : nil,
                action: {
                    settings.hapticFeedback()
                    onRequestSheet?(.mutashabihat)
                }
            ))
        }

        // Qiraah and translation are the same idea - see this ayah rendered another way - so they're one tile
        // holding both, rather than two that look like unrelated features.
        if canCompare {
            list.append(AyahAction(
                id: "comparison",
                title: String(localized: "Compare Ayah"),
                systemImage: "arrow.left.arrow.right.square",
                kind: .comparisonMenu
            ))
        }

        // Last of the study tiles, where the menus' Study Ayah submenu ends with it. Absent on a device
        // without Apple Intelligence rather than present and dead (the OnDeviceAsk pattern).
        if canShowTafsir, AyahSummarizeSheet.isOffered {
            list.append(AyahAction(id: "summarize", title: String(localized: "Summarize with AI"), systemImage: "text.append", action: {
                settings.hapticFeedback()
                onRequestSheet?(.summarize)
            }))
        }

        // Was a per-ayah "Beginner" toggle: now the whole "Apply Settings" menu (Abu, 2026-09-05) - beginner
        // spacing, tajweed, tashkeel, dots, Highlight Allah (and word by word in the list), several at once,
        // pinned to THIS ayah, with a reset when it differs from the app. The tile wears the accent while
        // the ayah pins anything, so page mode can answer "is this ayah different?" without opening it.
        // Sits right after the study tiles, where the reader rows' ellipsis menu puts it.
        if settings.showArabicText {
            let pinned = displayOverrides.hasOverride([HighlightedAyahRef(surahID: surah.id, ayahID: ayah.id)])
            list.append(AyahAction(
                id: "settings",
                title: String(localized: "Apply Settings"),
                systemImage: pinned ? NewerSymbol.named("slider.horizontal.2.square") : "slider.horizontal.3",
                kind: .settingsMenu
            ))
        }

        return list
    }

    /// The Quran tab's hold menu from Play This Ayah down, its Ayah Playback submenu laid flat: Play
    /// This Ayah, Play Word by Word, Choose Reciter, Repeat Ayah, Play Custom Range, Play From Ayah.
    /// Six tiles, two full rows. Until 2026-11-18 the sheet ran them its own way round (Repeat first,
    /// Play This Ayah last) and kept the reciter as a row in the options card. Hafs only, like the
    /// menus' playback. Repeat and Play This close the sheet unless Keep Sheet Open While Playing is
    /// on (`closeAfterPlaying`); Play From always closes it, and Custom Range opens its own sheet.
    private var playActions: [AyahAction] {
        guard settings.isHafsDisplay else { return [] }
        var list: [AyahAction] = []

        // While this ayah is on its way or playing, the same tile is what stops it.
        list.append(AyahAction(id: "play",
                               title: recital == .silent ? String(localized: "Play This Ayah") : String(localized: "Stop Playing"),
                               systemImage: recital == .silent ? "play.circle" : "stop.circle",
                               busy: recital == .loading, action: {
            settings.hapticFeedback()
            guard Recital.now(surah: surah.id, ayah: ayah.id) == .silent else {
                quranPlayer.stop()
                return
            }
            quranPlayer.playAyah(surahNumber: surah.id, ayahNumber: ayah.id)
            closeAfterPlaying()
        }))

        // Play Word by Word (Abu, 2026-11-02): quran.com's clip of each word in turn, the word lit
        // on the card above as it sounds (WordClipPlayer). The sheet stays up, following along being
        // the point; the same tile stops the run.
        let wordsPlaying = wordClips.isPlaying(surah: surah.id, ayah: ayah.id)
        list.append(AyahAction(id: "wordByWord",
                               title: wordsPlaying ? String(localized: "Stop Word by Word") : String(localized: "Play Word by Word"),
                               systemImage: wordsPlaying ? "stop.circle" : "text.word.spacing", action: {
            settings.hapticFeedback()
            WordClipPlayer.shared.toggle(surah: surah.id, ayah: ayah.id)
        }))

        // Who recites, where the menus' Ayah Playback submenu opens with it. The list rises on top
        // of this sheet and closes on a pick, back to the tiles. The tile has one line, so the
        // reciter's name is VoiceOver's to read; the list itself marks the current one.
        list.append(AyahAction(
            id: "reciter",
            title: String(localized: "Choose Reciter"),
            systemImage: "headphones",
            accessibilityLabel: String(localized: "Reciter: \(settings.currentReciterDisplayName)"),
            accessibilityHint: String(localized: "Opens the reciter list"),
            action: {
                settings.hapticFeedback()
                showReciterPicker = true
            }
        ))

        list.append(AyahAction(id: "repeat", title: String(localized: "Repeat Ayah"), systemImage: "repeat", kind: .repeatMenu))

        list.append(AyahAction(id: "customRange", title: String(localized: "Play Custom Range"), systemImage: "slider.horizontal.3", action: {
            settings.hapticFeedback()
            // With Keep Sheet Open While Playing on, the range sheet stacks on this one, so a
            // range of this one ayah can hand the sheet back (see `AyahSecondarySheetContent`);
            // otherwise the host swaps it in, as for every other secondary sheet.
            if settings.keepAyahSheetOpenOnPlay {
                sheetStack.present(.customRange)
            } else {
                onRequestSheet?(.customRange)
            }
        }))

        // A MENU since 2026-10-07 (Abu: "play from ayah ... it becomes a menu and then theres play
        // til end of page, or end of surah or end of juz or end of infinitely"). The tile itself is
        // unchanged; picking how far it carries is the choice the menu asks for.
        list.append(AyahAction(id: "playFrom", title: String(localized: "Play From Ayah"), systemImage: "play.circle.fill",
                               kind: .playFromMenu))

        return list
    }

    /// Select Text, Copy Ayah and, in a reader, Select Ayahs, one row over the Share Ayah bar that
    /// closes the group (Abu, 2026-11-18). Select Text and Copy Ayah were the grid's last two tiles,
    /// and with sixteen tiles Copy Ayah sat alone on a seventh row. Select Ayahs joined them the same
    /// day, in the ⋯ menu's order (`AyahRow.menuBlock`): three across in a reader, the pair as halves
    /// where the host has no select mode or is already in it.
    ///
    /// `selection.pin.in.out` for Select Text, in the menus too since 2026-11-18: they wore the
    /// Highlight row's own `highlighter`, two rows of one menu under one symbol.
    private var textActions: [AyahAction] {
        var list = [
            AyahAction(id: "selectText", title: String(localized: "Select Text"), systemImage: "selection.pin.in.out", action: {
                settings.hapticFeedback()
                onRequestSheet?(.selectText)
            }),
            AyahAction(id: "copy", title: String(localized: "Copy Ayah"), systemImage: "doc.on.doc", action: {
                settings.hapticFeedback()
                ShareAyahSheet.copyAyahToPasteboard(surahNumber: surah.id, ayahNumber: ayah.id,
                                                    settings: settings, quranData: quranData)
                dismiss()
            }),
        ]
        if let onSelectAyahs {
            // The reader closes the sheet itself as select mode starts.
            list.append(AyahAction(id: "selectAyahs", title: String(localized: "Select Ayahs"), systemImage: "checkmark.circle", action: {
                settings.hapticFeedback()
                onSelectAyahs()
            }))
        }
        return list
    }

    /// The Button or Menu behind an action, under any label: a tile's, a pill's, a row's, or a menu
    /// row's `Label` (inside a menu, a nested Menu is a submenu).
    @ViewBuilder
    private func control<L: View>(for item: AyahAction, @ViewBuilder label: () -> L) -> some View {
        switch item.kind {
        case .repeatMenu:
            Menu {
                // The menus' Repeat Ayah submenu, header included.
                RepeatCountMenuItems { count in
                    quranPlayer.playAyah(surahNumber: surah.id, ayahNumber: ayah.id, repeatCount: count)
                    closeAfterPlaying()
                }
                // Play Custom Range is its own tile beside this one; it no longer ends this
                // menu as well (the menus' one-home rule, 2026-10-21).
            } label: {
                label()
            }

        case .playFromMenu:
            Menu {
                // Always closes, whatever Keep Sheet Open While Playing says: the recitation
                // carries on past this ayah (see `closeAfterPlaying`).
                ayahPlayFromMenuItems(surah: surah.id, ayah: ayah.id, settings: settings,
                                      quranPlayer: quranPlayer) { dismiss() }
            } label: {
                label()
            }
            // Page first, top to bottom, wherever the tile sits: a tile low in the sheet opens
            // its menu upward, and the automatic order would put Page at the bottom.
            .fixedMenuOrder()

        case .comparisonMenu where !(settings.showQiraahDetails && settings.isHafsDisplay):
            // One choice (no riwayah details, or a non-Hafs display): the tile opens it directly
            // instead of a menu holding a single row.
            Button {
                settings.hapticFeedback()
                onRequestSheet?(settings.isHafsDisplay ? .translations : .qiraah)
            } label: {
                label()
            }
            .buttonStyle(.plain)

        case .comparisonMenu:
            Menu {
                if settings.showQiraahDetails {
                    Button {
                        settings.hapticFeedback()
                        onRequestSheet?(.qiraah)
                    } label: {
                        Label("Qiraah Comparison", systemImage: "character.book.closed.fill.ar")
                    }
                }
                if settings.isHafsDisplay {
                    Button {
                        settings.hapticFeedback()
                        onRequestSheet?(.translations)
                    } label: {
                        Label("Translation Comparison", systemImage: "character.book.closed")
                    }
                }
            } label: {
                label()
            }

        case .noteMenu:
            // The menus' Edit and Remove Note row: shown once the ayah has a note.
            Menu {
                noteMenuRow
            } label: {
                label()
            }

        case .highlightMenu:
            Menu {
                ayahHighlightMenuItems(surah: surah.id, ayah: ayah.id, settings: settings)
            } label: {
                label()
            }

        case .settingsMenu:
            Menu {
                ayahDisplayMenuItems(refs: [HighlightedAyahRef(surahID: surah.id, ayahID: ayah.id)],
                                     settings: settings, offersWordByWord: offersWordByWord)
            } label: {
                label()
            }

        case .button:
            Button(action: item.action) {
                label()
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: The Listen panel, the strip, the highlighter's dots, then the rest in a panel
    //
    // Abu, 2026-12-09: "holding down an ayah with all those options there's too many is overwhelming
    // how can I make it prettier and less overwhelming". Shown three ways as real screens (the tiles
    // that shipped, a short list of rows and menus, pills under a word per group), he picked the pills,
    // with their rows filled the way the tiles filled theirs. The sheet's two switches moved to a menu
    // in its toolbar (`optionsMenu`).
    //
    // Over the pills stood four squares, Bookmark and Note beside Play This and Play From, and the rest
    // of the playing was a group of pills further down. Abu, 2026-12-19: "Put choose reciter underneath
    // play this and play from also we gotta make that row look better ... maybe put all the listen stuff
    // in the first row". So each row holds ONE kind of thing now: every way to play the ayah in one
    // panel with the reciter under it, then Bookmark, Note, Copy and Share in a strip of the same make
    // (the symbol over a short title, as the system's menus draw a row of actions). Since 2026-12-26 the
    // pills are a panel of that make too (`studyPanel`), so the whole sheet is drawn one way.

    /// Every way to play this ayah, in one row: Play This and Play From first, so the reciter's row
    /// stands right under them. Hafs only, like the menus' playback.
    private var listenActions: [AyahAction] {
        let actions = playActions
        func short(_ id: String, _ title: String, _ systemImage: String? = nil) -> AyahAction? {
            guard let full = actions.first(where: { $0.id == id }) else { return nil }
            return AyahAction(id: id, title: title, systemImage: systemImage ?? full.systemImage,
                              kind: full.kind, accessibilityLabel: full.title, busy: full.busy, action: full.action)
        }
        let wordsPlaying = wordClips.isPlaying(surah: surah.id, ayah: ayah.id)
        return [
            // "Play This" (Abu, 2026-12-13: "Call play play this"): beside Play From, the one ayah. It says that the
            // press was taken before there is anything to hear (Abu, 2026-12-29: "u gotta make it clear that its
            // loading cause sometimes im like woah did i press it??"), then it is Stop, as Word by Word's is.
            short("play", playTileTitle, recital == .silent ? "play.fill" : "stop.fill"),
            // The menu of how far to carry on (page, surah, juz, on and on).
            short("playFrom", String(localized: "Play From"), "forward.fill"),
            // Whole names, which is what the two lines are for (Abu, 2026-12-21: "Repeat ayah custom range
            // word by word that's why I wanted two lines"); they were Repeat, Range and By Word. Word by Word stands
            // third (Abu, 2026-12-29: "should come after play from before repeat ayah").
            short("wordByWord", wordsPlaying ? String(localized: "Stop") : String(localized: "Word by Word"),
                  wordsPlaying ? "stop.fill" : nil),
            short("repeat", String(localized: "Repeat Ayah")),
            short("customRange", String(localized: "Custom Range")),
        ].compactMap { $0 }
    }

    private var playTileTitle: String {
        switch recital {
        case .silent: return String(localized: "Play This")
        case .loading: return String(localized: "Loading…")
        case .playing: return String(localized: "Stop")
        }
    }

    /// Bookmark, Note, Copy, Share: the four a hold is most often for besides playing.
    private var stripActions: [AyahAction] {
        var list: [AyahAction] = []
        if let bookmark = markActions.first(where: { $0.id == "bookmark" }) {
            list.append(AyahAction(id: bookmark.id,
                                   title: isBookmarked ? String(localized: "Unbookmark") : String(localized: "Bookmark"),
                                   systemImage: bookmark.systemImage, accessibilityLabel: bookmark.title, action: bookmark.action))
        }
        // Add Note, or once there is one the Note menu (Edit Note, Remove Note): the Mark group's last
        // action, which alone under its word made a row of one.
        if let note = markActions.first(where: { $0.id == "note" }) {
            list.append(AyahAction(id: note.id, title: String(localized: "Note"), systemImage: note.systemImage,
                                   kind: note.kind, accessibilityLabel: note.title, action: note.action))
        }
        if let copy = textActions.first(where: { $0.id == "copy" }) {
            list.append(AyahAction(id: copy.id, title: String(localized: "Copy"), systemImage: copy.systemImage,
                                   accessibilityLabel: copy.title, action: copy.action))
        }
        list.append(AyahAction(id: shareAction.id, title: String(localized: "Share"), systemImage: shareAction.systemImage,
                               accessibilityLabel: shareAction.title, action: shareAction.action))
        return list
    }

    private var shareAction: AyahAction {
        AyahAction(id: "share", title: String(localized: "Share Ayah"), systemImage: "square.and.arrow.up", action: {
            settings.hapticFeedback()
            onRequestSheet?(.share)
        })
    }

    /// In the Listen panel or the strip, so not in the panel under them.
    private static let quickIDs: Set<String> = ["bookmark", "note", "copy", "share"]
    /// The highlighter is its own row of dots.
    private static let paletteIDs: Set<String> = ["highlight"]
    /// In the ⋯ alone, the one action here that is about how the ayah is drawn and not the ayah. It was the
    /// ninth in the panel, where eight stand in the strip's four columns as the hadith sheet's do (Abu,
    /// 2026-12-26: "I want consistency between the two").
    private static let menuIDs: Set<String> = ["settings"]

    private var accent: Color { settings.accentColor.accent1 }

    /// The rows' width: measured, and before the first layout what a phone's sheet gives them.
    private var rowWidth: CGFloat {
        contentWidth > 0 ? contentWidth : AyahSheetMetrics.expectedRowWidth
    }

    /// One row of actions, each its symbol over its title, at one text size.
    private func strip(_ items: [AyahAction]) -> some View {
        actionGrid(items, columns: items.count)
    }

    private func actionGrid(_ items: [AyahAction], columns: Int? = nil) -> some View {
        ActionGrid(items: items, title: \.title, rowWidth: rowWidth, columns: columns) { item, size in
            control(for: item) {
                ActionStripLabel(title: item.title, systemImage: item.systemImage, color: accent, titleSize: size, badge: item.badge, busy: item.busy)
            }
            .accessibilityLabel(item.accessibilityLabel ?? item.title)
            .accessibilityHint(item.accessibilityHint ?? "")
        }
    }

    /// Listening, all of it: the ways to play over who recites, which any of them will use.
    private var listenPanel: some View {
        VStack(spacing: 0) {
            strip(listenActions)
            Divider()
                .padding(.horizontal, 14)
            Button {
                settings.hapticFeedback()
                showReciterPicker = true
            } label: {
                ChooseReciterRowLabel(titleColor: accent)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Reciter: \(settings.currentReciterDisplayName)")
            .accessibilityHint("Opens the reciter list")
        }
        .actionStripGlass(accent)
    }

    /// The highlighter's dots: a tap paints the ayah (and bookmarks it), as the Highlight menu does.
    private var highlightPalette: some View {
        ActionHighlightDots(current: currentHighlight, accent: accent) { color in
            settings.toggleBookmarkHighlight(surah: surah.id, ayah: ayah.id, color: color)
        }
    }

    /// Every action the Listen panel, the strip and the highlighter do not hold, in the menus' order.
    private var remainingActions: [AyahAction] {
        let skip = Self.quickIDs.union(Self.paletteIDs).union(Self.menuIDs)
        return (markActions + studyActions + textActions).filter { !skip.contains($0.id) }
    }

    /// The rest of the actions in one panel of the strips' make, each its symbol over its title, a count on
    /// the symbol where it opens a list. They were pills two to a row under STUDY and TEXT: centred, the
    /// symbols stood at a different place in each; at the leading edge, the short names left every pill
    /// empty on one side (Abu, 2026-12-26: "I don't know if I like it where they are all on the left but also
    /// if they are centered they are offf"), and a count beside a title left the title no room.
    private var studyPanel: some View {
        actionGrid(remainingActions)
            .actionStripGlass(accent)
    }

    // MARK: The ⋯ at the top right
    //
    // Abu, 2026-12-13: "Hold down ayah doesn't have the ellipses and play button I think we should add
    // that top right". The reader's row carries the two beside its reference; here they sat in the
    // toolbar, where a sheet keeps its controls. The ⋯ is the row's own menu, row for row, built from
    // this sheet's actions, so a menu row and the button below it are the same action and cannot drift.
    // The sheet's two switches, which had the toolbar's slider menu to themselves, end it. The ▶ went
    // on 2026-12-20, once the Listen panel held all of its rows.

    /// The face of a menu row that opens a submenu (Repeat Ayah, Highlight, Apply Settings, ...).
    private func menuLabel(_ item: AyahAction) -> some View {
        Label(item.title, systemImage: item.systemImage)
    }

    @ViewBuilder
    private func menuRow(_ item: AyahAction?) -> some View {
        if let item {
            if case .button = item.kind {
                // Each Button holds its label view directly, in the one form a menu reads a grey line
                // from (`ReciterCaptionedMenuLabel`): a Label, or an if/else around the label, lost it,
                // and so did the tiles' `.plain` style (2026-12-13). Choose Reciter is the shared row,
                // which follows a new pick.
                if item.id == "reciter" {
                    Button(action: item.action) { ChooseReciterMenuLabel() }
                } else if let subtitle = item.menuSubtitle {
                    Button(action: item.action) {
                        AyahMenuCaptionedLabel(title: item.title, subtitle: subtitle, systemImage: item.systemImage)
                    }
                } else {
                    Button(action: item.action) {
                        Label(item.title, systemImage: item.systemImage)
                    }
                }
            } else {
                control(for: item) { menuLabel(item) }
            }
        }
    }

    // The toolbar's ▶ menu is gone (Abu, 2026-12-20: "I don't know if there's a point for the top right
    // play button"): every row it held (Play This, By Word, Choose Reciter, Repeat, Range, Play From) is
    // the Listen panel's now, right under the ayah.

    private var noteMenuRow: some View {
        NoteMenuRow {
            onRequestSheet?(.note)
        } remove: {
            settings.removeBookmarkNoteWithUndo(surah: surah.id, ayah: ayah.id)
        }
    }

    /// The toolbar's ⋯: mark, study, the text, Share; then this sheet's two switches.
    private var moreMenu: some View {
        let mark = markActions
        let study = studyActions
        let text = textActions
        func item(_ id: String, in list: [AyahAction]) -> AyahAction? { list.first { $0.id == id } }
        let similar = item("similar", in: study)
        let mutashabihat = item("mutashabihat", in: study)
        let compares = item("comparison", in: study) != nil
        let summarize = item("summarize", in: study)
        return Menu {
            // Every ayah menu's first row (`AyahRow.ayahQuickRow`), with this sheet's own actions behind it.
            MenuRow {
                if let bookmark = item("bookmark", in: mark) {
                    Toggle(isOn: Binding(get: { isBookmarked }, set: { _ in bookmark.action() })) {
                        Label("Bookmark", systemImage: bookmark.systemImage)
                    }
                    .toggleStyle(.automatic)
                }
                if let copy = item("copy", in: text) {
                    Button(action: copy.action) { Label("Copy", systemImage: copy.systemImage) }
                }
                Button(action: shareAction.action) { Label("Share", systemImage: shareAction.systemImage) }
            }
            AyahHighlightMenuRow(surah: surah.id, ayah: ayah.id, current: currentHighlight, settings: settings)
            if currentNote.isEmpty {
                menuRow(item("note", in: mark))
            } else {
                noteMenuRow
            }
            Divider()
            menuRow(item("tafsir", in: study))
            menuRow(item("surahInfo", in: study))
            // The menus' Study Ayah submenu, the comparisons as its own two rows.
            if similar != nil || mutashabihat != nil || compares || summarize != nil {
                Menu {
                    menuRow(similar)
                    menuRow(mutashabihat)
                    if (similar != nil || mutashabihat != nil) && compares {
                        Divider()
                    }
                    if compares, settings.showQiraahDetails {
                        Button {
                            settings.hapticFeedback()
                            onRequestSheet?(.qiraah)
                        } label: {
                            Label("Qiraah Comparison", systemImage: "character.book.closed.fill.ar")
                        }
                    }
                    if compares, settings.isHafsDisplay {
                        Button {
                            settings.hapticFeedback()
                            onRequestSheet?(.translations)
                        } label: {
                            Label("Translation Comparison", systemImage: "character.book.closed")
                        }
                    }
                    if let summarize {
                        Divider()
                        menuRow(summarize)
                    }
                } label: {
                    Label("Study Ayah", systemImage: "books.vertical")
                }
            }
            menuRow(item("settings", in: study))
            Divider()
            menuRow(item("selectText", in: text))
            menuRow(item("selectAyahs", in: text))
            Divider()
            ActionSheetSwitches(offersPlaying: settings.isHafsDisplay)
        } label: {
            Image(systemName: "ellipsis")
                .accessibilityLabel(Text("Ayah Actions"))
        }
        // The UI tests' sign that this sheet is up: its one control on every riwayah.
        .accessibilityIdentifier("ayahSheetOptions")
    }

    /// Where "-ayahSheetThemes" scrolls to.
    private static let themesAnchor = "ayahSheetThemes"

    var body: some View {
        SheetNavigationContainer {
            // The reader is for "-ayahSheetThemes" alone (DEBUG, below): it lays nothing out.
            ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: Self.contentSpacing) {
                    // The ayah itself, so the sheet says what you tapped rather than only naming it - the
                    // same card the tafsir sheet shows (word taps, plain-text toggle, translation, note).
                    AyahPreviewCard(surah: surah, ayahs: [ayah], foldsTranslations: foldsTranslations)
                        .ayahSheetFitProbe("card") { width in
                            AyahPreviewCard(surah: surah, ayahs: [ayah], foldsTranslations: foldsTranslations).estimatedHeight(width: width)
                        }

                    if settings.isHafsDisplay {
                        listenPanel
                    }
                    strip(stripActions)
                        .actionStripGlass(accent)
                    highlightPalette
                    studyPanel

                    // What the ayah is about and where it sits: its passage, hizb / ruku / manzil,
                    // and the topics that annotate it.
                    // The passages, topics and divisions number by Hafs.
                    AyahInsightsCard(surah: surah,
                                     ayah: QuranData.shared.ayah(surah: surah.id, ayah: QiraahComparison.hafsSpan(forReader: ayah.id, surahID: surah.id).lowerBound) ?? ayah,
                                     explains: true)
                        .padding(.top, Self.actionGroupSpacing - Self.contentSpacing)
                        .id(Self.themesAnchor)

                    // With qiraah details on, the readings of the Ten at this ayah's variant words, who reads
                    // what and what it means, as the sheet's last section (Abu, 2026-12-29: "put qiraat at the
                    // bottom after themes"). Headed and spaced like the groups above it.
                    if settings.showQiraahDetails, QiraatVariantsStore.isBundled {
                        AyahQiraatVariantsSection(surah: surah, ayah: ayah)
                            .padding(.top, Self.actionGroupSpacing - Self.contentSpacing)
                    }
                }
                .readsWidth(into: $contentWidth)
                .padding(.horizontal, Self.contentHorizontalPadding)
                .padding(.top, Self.contentTopPadding)
                .padding(.bottom, 16)
            }
            .opensOnSkeleton(.ayahs)
            .ayahSheetFitProbe("content")
            .recordAyahSheetMediumRoom()
            .navigationTitle(ayahSheetTitle(surahNumber: surah.id, ayahNumber: ayah.id))
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    moreMenu
                }
            }
            .accentWashedBackground()
            // Here, not on the Choose Reciter row: picking a reciter of another riwayah can switch the
            // display off Hafs, which removes the row, and a sheet whose host vanishes is torn down
            // mid-choice. The sheet's content is always here.
            .reciterPickerSheet(isPresented: $showReciterPicker)
            #if DEBUG
            // "-ayahSheetThemes" brings the sheet's THEMES card to the top a beat after it appears (a sheet
            // cannot be scrolled headlessly); with "-sheetLarge" the whole card shows.
            .onAppear {
                guard ProcessInfo.processInfo.arguments.contains("-ayahSheetThemes") else { return }
                // Twice: on a slow first launch the sheet has not laid its foot out after one second.
                for delay in [1.0, 3.0] {
                    DispatchQueue.main.asyncAfter(deadline: .now() + delay) { proxy.scrollTo(Self.themesAnchor, anchor: .top) }
                }
            }
            #endif
            }
        }
        .ayahSheetFitProbe("sheet")
        // "Keep Screen On": held while this sheet is up, including under a sheet stacked on it, and
        // let go the moment it closes (`KeepScreenAwake` releases on disappear).
        .keepScreenAwake(while: quranDisplay.ayahSheetKeepsScreenOn)
        // "Keep Sheet Open": the reader posts the request here rather than swapping this sheet out,
        // and this sheet - which is on screen, so it CAN present - stacks it on top of itself. The
        // second sheet's dismiss lands back here (Abu, 2026-09-19).
        .sheet(item: $sheetStack.pending) { secondary in
            AyahSecondarySheetContent(
                kind: secondary,
                surah: surah,
                ayah: ayah,
                onDismiss: { sheetStack.pending = nil }
            )
            .modifier(StackedSecondaryPresentation(kind: secondary, startLarge: opensLarge))
        }
        .onChange(of: quranDisplay.displayQiraah) { _ in
            riwayahChanged = true
            closeAfterRiwayahChange()
        }
        .onReceive(quranPlayer.nowPlaying.$snapshot) { player in
            let next = Recital.of(player, surah: surah.id, ayah: ayah.id)
            if next != recital { recital = next }
        }
        .onChange(of: showReciterPicker) { _ in closeAfterRiwayahChange() }
        .onChange(of: sheetStack.pending == nil) { cleared in
            closeAfterRiwayahChange()
            // A custom range wider than this ayah was played from the range sheet stacked here, or
            // the Share Ayah sheet stacked here copied or shared: this sheet goes too, once that one
            // is down (`AyahSheetStack.closeHostWhenCleared`). A beat later, so the two do not fight
            // over one dismissal.
            if cleared, sheetStack.closeHostWhenCleared {
                sheetStack.closeHostWhenCleared = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { dismiss() }
            }
        }
        // By its Hafs number, whatever the riwayah on the page: the page that lists them draws Hafs.
        .countsOpening(.ayah(surah: surah.id, ayah: QiraahComparison.hafsAnchor(
            surahID: surah.id, ayahNumber: ayah.id, tag: settings.displayQiraahForArabic, quranData: .shared)))
    }
}

// MARK: - The sheet's section pieces
//
// Shared with the sections other files draw into the ayah sheet (the other qiraat, the themes), so
// every group under the ayah card is headed, carded and buttoned the same way.

/// A word over a group: small capitals in the secondary colour, a count or note on the far side.
struct AyahSheetSectionHeader: View {
    let title: String
    /// How many the section holds, in words ("2 words read differently").
    var trailing: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(verbatim: title.localizedUppercase)
                .font(.caption.weight(.bold))
                .tracking(AppLanguage.letterSpacing(0.6))
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if let trailing {
                CountPill(count: 1, countText: trailing)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .padding(.horizontal, 4)
    }
}

/// The sizes the ayah and the hadith actions sheets work out from their width.
enum AyahSheetMetrics {
    /// The rows' width before the sheet has been laid out once: the window's, less the sheet's own inset
    /// and the content's padding.
    static var expectedRowWidth: CGFloat {
        (ayahSheetKeyWindow()?.bounds.width ?? 402) - 8 - 2 * AyahActionsSheet.contentHorizontalPadding
    }

    /// The largest size up to `base` at which the widest of some labels still fits. Labels side by side
    /// shrink as one: each shrinking by itself left neighbours at different sizes.
    static func sharedSize(widest: CGFloat, fitting width: CGFloat, base: CGFloat, floor: CGFloat) -> CGFloat {
        guard width > 0, widest > width else { return base }
        return max(floor, (base * width / widest * 4).rounded(.down) / 4)
    }

    static func textWidth(_ text: String, size: CGFloat) -> CGFloat {
        let font = UIFont.systemFont(ofSize: size, weight: .semibold)
        return ceil((text as NSString).size(withAttributes: [.font: font]).width)
    }

    /// A text style's size for the reader, stopping at the default one: the actions' titles never grow
    /// past it, since a row of them has only so much room (the ayah card above still scales).
    static func titleBase(_ style: UIFont.TextStyle) -> CGFloat {
        let standard = UIFont.preferredFont(forTextStyle: style, compatibleWith: UITraitCollection(preferredContentSizeCategory: .large))
        return min(standard.pointSize, UIFont.preferredFont(forTextStyle: style).pointSize)
    }
}

/// One action in a strip: its symbol over a short title, in an equal share of the row. The strip's ground
/// is one glass panel (`actionStripGlass`), so five actions read as one thing rather than five.
struct ActionStripLabel: View {
    let title: String
    let systemImage: String
    let color: Color
    let titleSize: CGFloat
    /// How many the action opens, on the symbol's corner, where it takes no room from the title.
    var badge: Int? = nil
    /// A turning mark in the symbol's place: pressed, and on its way.
    var busy = false

    private static let sidePadding: CGFloat = 3

    /// A title of two or more words on two lines, broken where its longer line is shortest ("Play" over
    /// "This", "Custom" over "Range"); one word stays one line. Abu, 2026-12-20, of the Listen row: "make each
    /// one two lines not one", so five across can carry their whole names.
    static func lines(_ title: String, size: CGFloat = AyahSheetMetrics.titleBase(.caption1)) -> [String] {
        let words = title.split(separator: " ").map(String.init)
        guard words.count > 1 else { return [title] }
        let cut = (1..<words.count).min { a, b in
            func longer(_ cut: Int) -> CGFloat {
                max(AyahSheetMetrics.textWidth(words[..<cut].joined(separator: " "), size: size),
                    AyahSheetMetrics.textWidth(words[cut...].joined(separator: " "), size: size))
            }
            return longer(a) < longer(b)
        } ?? 1
        return [words[..<cut].joined(separator: " "), words[cut...].joined(separator: " ")]
    }

    /// One size for a strip's titles: the caption's, or less where a long word would not fit its share
    /// (German's "Wiederholen" five across). Each title is measured at its break (`lines`).
    /// `columns` where the titles stand in more than one row (`ActionGrid`).
    static func titleSize(for titles: [String], columns: Int? = nil, rowWidth: CGFloat) -> CGFloat {
        let base = AyahSheetMetrics.titleBase(.caption1)
        guard !titles.isEmpty else { return base }
        let needed = titles.map { title -> CGFloat in
            lines(title, size: base).map { AyahSheetMetrics.textWidth($0, size: base) }.max() ?? 0
        }.max() ?? 0
        return AyahSheetMetrics.sharedSize(widest: needed, fitting: rowWidth / CGFloat(columns ?? titles.count) - 2 * sidePadding,
                                           base: base, floor: 8.5)
    }

    @ViewBuilder private var symbol: some View {
        let image = Image(systemName: systemImage)
            .font(.system(size: 20, weight: .semibold))
            .frame(height: 24)
        if busy {
            image.hidden().overlay { ProgressView().tint(color) }
        } else if let badge {
            // The two are one colour, so a thin gap is cut out of the symbol around the number.
            image
                .overlay(alignment: .topTrailing) {
                    onCorner(number(badge).hidden().background(Capsule().padding(-2)).blendMode(.destinationOut))
                }
                .compositingGroup()
                .overlay(alignment: .topTrailing) {
                    onCorner(number(badge).foregroundColor(.white).background(Capsule().fill(color)))
                }
        } else {
            image
        }
    }

    private func number(_ count: Int) -> some View {
        Text(verbatim: count.formatted())
            .font(.system(size: 11, weight: .bold))
            .monospacedDigit()
            .padding(.horizontal, 5)
            .frame(minWidth: 18, minHeight: 18)
    }

    /// Starts over the symbol's corner and grows away from it, however many digits, in either reading
    /// direction. Hung on a point: `alignmentGuide` on an overlay's `if let` content is ignored, and the
    /// number then sat on top of the symbol and hid it (2026-12-26).
    private func onCorner<Content: View>(_ content: Content) -> some View {
        Color.clear
            .frame(width: 0, height: 0)
            .overlay(alignment: .topLeading) {
                content.fixedSize().padding(.leading, -7).padding(.top, -7)
            }
    }

    var body: some View {
        VStack(spacing: 6) {
            symbol
            Text(verbatim: Self.lines(title, size: titleSize).joined(separator: "\n"))
                .font(.system(size: titleSize, weight: .semibold))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(color)
        .padding(.horizontal, Self.sidePadding)
        .padding(.vertical, 12)
        // The whole share of the row answers a tap, down to the tallest title's last line.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .contentShape(Rectangle())
    }
}

/// Actions in columns, each its symbol over its title, for the ayah and the hadith hold sheets alike: a
/// strip is one row of them, the panel under it as many as it takes. The symbols stand under each other and
/// every title is one size; a last row with fewer keeps the columns and leaves its end empty. The ground
/// (`actionStripGlass`) is the caller's.
struct ActionGrid<Item: Identifiable, Cell: View>: View {
    let items: [Item]
    let title: (Item) -> String
    let rowWidth: CGFloat
    /// Nil lets the number of actions decide (`AyahActionLayout.panelColumns`).
    var columns: Int? = nil
    @ViewBuilder let cell: (Item, CGFloat) -> Cell

    var body: some View {
        let columns = max(1, columns ?? AyahActionLayout.panelColumns(count: items.count))
        let size = ActionStripLabel.titleSize(for: items.map(title), columns: columns, rowWidth: rowWidth)
        VStack(spacing: 0) {
            ForEach(Array(stride(from: 0, to: items.count, by: columns)), id: \.self) { first in
                let row = items[first ..< min(first + columns, items.count)]
                HStack(alignment: .top, spacing: 0) {
                    ForEach(row) { cell($0, size) }
                    ForEach(row.count ..< columns, id: \.self) { _ in
                        Color.clear.frame(maxWidth: .infinity, maxHeight: 0)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// The highlighter's six colours as dots in one row, on both hold sheets: `pick` gets the colour tapped, and
/// the caller lifts a highlight that already wears it.
struct ActionHighlightDots: View {
    let current: AyahHighlightColor?
    let accent: Color
    let pick: (AyahHighlightColor) -> Void

    var body: some View {
        HStack(spacing: 0) {
            Image(systemName: "highlighter")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(current?.color ?? accent)
                .frame(width: 36)
                .accessibilityHidden(true)
            ForEach(AyahHighlightColor.allCases) { color in
                let on = current == color
                Button {
                    Settings.shared.hapticFeedback()
                    withAnimation(.easeInOut) { pick(color) }
                } label: {
                    Circle()
                        .fill(color.color)
                        .frame(width: on ? 30 : 24, height: on ? 30 : 24)
                        .overlay(Circle().strokeBorder(Color.white.opacity(on ? 0.95 : 0), lineWidth: 2.5))
                        .overlay {
                            if on {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 12, weight: .heavy))
                                    .foregroundColor(.white)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(color.title))
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            }
        }
        .padding(.horizontal, 8)
        .frame(minHeight: 52)
        // Clear Liquid Glass until it wears a colour, then a tenth of that colour (Abu, 2026-12-13:
        // "make highlight background Liquid Glass clear if not highlighted"): the accent's tint said
        // nothing the dots do not. The hadith sheet kept the tint until the two shared this (2026-12-26).
        .conditionalGlassEffect(clear: current == nil,
                                useColor: current == nil ? nil : AyahActionsSheet.actionTileTint,
                                customTint: current?.color,
                                themeTint: current != nil,
                                inRow: true,
                                cornerRadius: AyahActionsSheet.actionTileCornerRadius)
    }
}

/// The hold sheets' own two switches, which end the ⋯ of both: one choice for ayahs and hadiths. The first
/// only where the sheet can play.
struct ActionSheetSwitches: View {
    let offersPlaying: Bool
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        if offersPlaying {
            Toggle(isOn: $quranDisplay.keepAyahSheetOpenOnPlay) {
                Label("Keep Sheet Open While Playing", systemImage: "rectangle.stack")
            }
            .toggleStyle(.automatic)
        }
        Toggle(isOn: $quranDisplay.ayahSheetKeepsScreenOn) {
            Label("Keep Screen On", systemImage: "sun.max")
        }
        .toggleStyle(.automatic)
    }
}

/// A pill's face, on one line at the actions' height, for the sheets' own actions and for a control drawn
/// outside them (a navigation link). Put `ayahSheetPillGlass()` on the control.
///
/// Its symbol and title stand in the middle: a pill has its row to itself.
struct AyahSheetPillLabel: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    let title: String
    let systemImage: String
    var color: Color? = nil

    var body: some View {
        let color = color ?? Settings.shared.accentColor.accent1
        HStack(spacing: 7) {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .semibold))
            Text(title)
                .font(.system(size: AyahSheetMetrics.titleBase(.subheadline), weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .allowsTightening(true)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity)
        .frame(height: AyahActionsSheet.pillHeight)
        .contentShape(Capsule())
        .dynamicTypeSize(...DynamicTypeSize.large)
    }
}

extension View {
    /// The actions' glass under a pill: a tenth of the accent, the ends round.
    func ayahSheetPillGlass(height: CGFloat = AyahActionsSheet.pillHeight) -> some View {
        conditionalGlassEffect(useColor: AyahActionsSheet.actionTileTint, customTint: Settings.shared.accentColor.accent1,
                               inRow: true, cornerRadius: height / 2)
    }

    /// A strip's one ground: Liquid Glass carrying the accent, at the tiles' corner.
    ///
    /// Not interactive: the ground holds several controls and is not one itself, and interactive glass
    /// kept the touches of a menu that opened over it. Play From and Repeat Ayah open over this panel,
    /// and every row of theirs that lay on it ignored the tap (2026-12-25; the UI test
    /// `testActionsSheetPlayFromClosesSheetEvenWhenSwitchOn`). A pill whose own glass opens the menu is fine.
    func actionStripGlass(_ accent: Color) -> some View {
        conditionalGlassEffect(useColor: AyahActionsSheet.stripTint, customTint: accent, interactive: false,
                               inRow: true, cornerRadius: AyahActionsSheet.actionTileCornerRadius)
    }

    /// Keeps `width` equal to the view's own.
    func readsWidth(into width: Binding<CGFloat>) -> some View {
        background(
            GeometryReader { proxy in
                Color.clear
                    .onAppear { width.wrappedValue = proxy.size.width }
                    .onChange(of: proxy.size.width) { width.wrappedValue = $0 }
            }
        )
    }

    /// A card of content (not a button) in the ayah sheet: the ayah card's own fill and corner.
    func ayahSheetCard() -> some View {
        padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: AyahActionsSheet.cardCornerRadius, style: .continuous)
                    .fill(Color.primary.opacity(0.05))
            )
    }
}

/// The key window, for the sheet geometry the detent decision measures against.
private func ayahSheetKeyWindow() -> UIWindow? {
    UIApplication.shared.connectedScenes
        .compactMap { $0 as? UIWindowScene }
        .flatMap(\.windows)
        .first { $0.isKeyWindow }
}

/// How much of the ayah actions sheet's scrolling content the MEDIUM detent shows above the home
/// indicator, as measured the last time a sheet stood there (`MediumRoomRecorder`), per window size
/// (devices and orientations differ) and kept across launches. `AyahActionsSheet.opensLarge` decides
/// from this and estimates only until the first measurement.
enum AyahSheetMediumRoom {
    private static var cache: [String: CGFloat] = [:]

    private static func key(for window: UIWindow) -> String {
        "ayahSheetMediumRoom.\(Int(window.bounds.width))x\(Int(window.bounds.height))"
    }

    static func recorded(for window: UIWindow) -> CGFloat? {
        let key = key(for: window)
        if let hit = cache[key] { return hit }
        let stored = UserDefaults.standard.double(forKey: key)
        guard stored > 0 else { return nil }
        cache[key] = stored
        return stored
    }

    static func record(_ room: CGFloat, for window: UIWindow) {
        let key = key(for: window)
        guard room > 0, abs((cache[key] ?? 0) - room) > 0.5 else { return }
        cache[key] = room
        UserDefaults.standard.set(Double(room), forKey: key)
    }
}

/// Measures the medium detent's room for `AyahSheetMediumRoom`: the scroll view's own height, once it
/// has held still for half a second. Only a height under 60% of the window's can be the medium detent
/// (the large one shows over 80% on every phone), which keeps a sheet dragged to the large detent, and
/// the frames on the way there, out of the record; so does the Now Playing bar, which shortens the
/// content while a recitation plays.
private struct MediumRoomRecorder: ViewModifier {
    @ObservedObject private var playback = PlaybackVisibility.shared
    @State private var pending: DispatchWorkItem?

    func body(content: Content) -> some View {
        content.background(
            GeometryReader { proxy in
                Color.clear
                    .onAppear { schedule(proxy.size.height) }
                    .onChange(of: proxy.size.height) { schedule($0) }
            }
        )
    }

    private func schedule(_ height: CGFloat) {
        pending?.cancel()
        let barShown = playback.showsNowPlaying
        let work = DispatchWorkItem {
            guard !barShown, height > 0, let window = ayahSheetKeyWindow(),
                  height < window.bounds.height * 0.6 else { return }
            AyahSheetMediumRoom.record(height, for: window)
        }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: work)
    }
}

extension View {
    func recordAyahSheetMediumRoom() -> some View { modifier(MediumRoomRecorder()) }
}

/// The stacked sheet's detents: the range picker opens full height, everything else takes the
/// small/medium pair the swapped copy uses, opening at the detent the actions sheet beneath it
/// opened at, so the stack rises as one.
private struct StackedSecondaryPresentation: ViewModifier {
    let kind: AyahSecondarySheet
    let startLarge: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if kind == .customRange {
            content
        } else {
            // The share editor opens tall when it opens on its card, whatever the sheet beneath did, and
            // About this Surah always (`AyahSecondarySheet.opensLarge`).
            content.smallMediumSheetPresentation(startLarge: startLarge || kind.opensLarge)
        }
    }
}

#if DEBUG
/// `-ayahSheetFitLog`: prints a view's laid-out size and safe-area insets whenever they change, and
/// an estimate made from its width, so the detent decision's constants (`AyahActionsSheet.opensLarge`)
/// can be read against the real layout. Nothing without the flag; nothing at all in Release.
struct AyahSheetFitProbe: ViewModifier {
    static let enabled = ProcessInfo.processInfo.arguments.contains("-ayahSheetFitLog")

    let label: String
    let estimate: ((CGFloat) -> CGFloat)?

    @ViewBuilder
    func body(content: Content) -> some View {
        if Self.enabled {
            content.background(
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { report(proxy) }
                        .onChange(of: proxy.size.height) { _ in report(proxy) }
                }
            )
        } else {
            content
        }
    }

    private func report(_ proxy: GeometryProxy) {
        let estimated = estimate.map { String(format: "%.1f [%@]", $0(proxy.size.width), AyahPreviewCard.lastBreakdown) } ?? "-"
        let global = proxy.frame(in: .global)
        NSLog("AyahSheetFit %@ size=%.1fx%.1f global(x=%.1f-%.1f,y=%.1f-%.1f) safe(top=%.1f,bottom=%.1f) estimate=%@",
              label, proxy.size.width, proxy.size.height,
              global.minX, global.maxX, global.minY, global.maxY,
              proxy.safeAreaInsets.top, proxy.safeAreaInsets.bottom, estimated)
    }
}

extension View {
    func ayahSheetFitProbe(_ label: String, estimate: ((CGFloat) -> CGFloat)? = nil) -> some View {
        modifier(AyahSheetFitProbe(label: label, estimate: estimate))
    }
}
#else
extension View {
    func ayahSheetFitProbe(_ label: String, estimate: ((CGFloat) -> CGFloat)? = nil) -> some View { self }
}
#endif


/// A toolbar menu row with a grey line under its title (Similar Ayahs' count): the two Texts and the
/// Image as bare siblings of their own view, the form `ReciterCaptionedMenuLabel` found a menu reads.
struct AyahMenuCaptionedLabel: View {
    let title: String
    let subtitle: String
    let systemImage: String

    var body: some View {
        Text(title)
        Text(verbatim: subtitle)
        Image(systemName: systemImage)
    }
}

#endif
