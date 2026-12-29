#if os(iOS)
import SwiftUI

// `ActionMode`, `ShareAyahRender` and the Allah ink (`ShareAllahInk`) are in
// iPhone/Helpers/UI/ShareSupport.swift, shared with the hadith and Name of Allah sheets.

/// The share sheet's Smart Ayah Matching switch (`smartAyahMatching` below), and what the static Copy
/// Image path reads for the same answer: one key, so the two can never drift apart.
private let qiraahSmartComparisonKey = "qiraahSmartComparison"

/// One ayah of a share, resolved on the main actor for the render queue (`ShareAyahSheet.shareEntries`):
/// the sheet shares one from the ayah menus and the actions sheet, several from the reader's Select
/// Ayahs bar (Abu, 2026-11-08: "support sharing multiple ayahs in one screen").
struct ShareAyahEntry {
    let surah: Surah
    /// The ayah whose ARABIC is shared, numbered as `arabicQiraah` numbers it.
    let ayah: Ayah
    /// The Hafs ayahs whose transliteration and translations are shared (the sheet's smart matching): one, or every
    /// one a riwayah reads as a single ayah (Warsh's al-Baqarah 1 is Hafs 1 and 2). Never empty.
    let hafsAyahs: [Ayah]
    /// The rest of a split ayah, joined after `ayah` (`ShareAyahSheet.arabicSplitTail`).
    let tail: [Ayah]
    /// The riwayah the Arabic is read in: the sheet's, or Hafs where that riwayah does not number these words.
    let arabicQiraah: String
}

/// One ayah of a share resolved for the riwayah it is shared in: smart matching, the split tail and
/// the translation's Hafs anchor. The share sheet's own (`ShareAyahSheet.resolver`, its picker's
/// riwayah) and Copy from the Select Ayahs bar's (`copyAyahsToPasteboard`, the reader's riwayah, so
/// it copies what Share would have shared without its sheet).
struct ShareAyahResolver {
    /// The riwayah the share is read in.
    let shareQiraah: String
    /// The reader's riwayah: the numbering the refs were picked under.
    let originQiraah: String
    /// The share sheet's Smart Ayah Matching switch.
    let smartMatching: Bool
    let quranData: QuranData

    /// The ayah's Hafs anchor (identity when the reader was on Hafs or a Kufi-counted riwayah).
    func anchorHafsAyah(for ref: HighlightedAyahRef) -> Int {
        QiraahComparison.hafsAnchor(surahID: ref.surahID, ayahNumber: ref.ayahID, tag: originQiraah, quranData: quranData)
    }

    /// The ayah number whose ARABIC the sheet serves. Smart matching resolves the share riwayah's own
    /// number for the tapped words via the Hafs anchor; off, it is the tapped number as-is (the old
    /// direct read, which for merged/shifted numbering shows whatever verse sits at that number).
    func resolvedAyahNumber(for ref: HighlightedAyahRef) -> Int {
        guard smartMatching else { return ref.ayahID }
        let anchor = anchorHafsAyah(for: ref)
        let tag = Settings.Riwayah.canonicalTag(shareQiraah)
        if tag.isEmpty { return anchor }
        guard let alignment = QiraahComparison.alignment(surahID: ref.surahID, tag: tag, quranData: quranData) else {
            return ref.ayahID
        }
        // Unnumbered there (`anchorUnnumberedInShareQiraah`): the Hafs ayah, read as Hafs.
        return alignment.riwayahNumberForHafs[anchor] ?? anchor
    }

    /// Smart matching finds the tapped words unnumbered in the share riwayah: its alignment maps their
    /// Hafs ayah to nothing (the basmalah in the Madani count of al-Fatiha), which `QiraahAyahResolver`
    /// calls unavailable. The sheet then shares the Hafs words, its fallback for any ayah a riwayah
    /// does not have, rather than that riwayah's unrelated ayah under the same number (Warsh 1:1's
    /// al-hamd under the basmalah's translation).
    func anchorUnnumberedInShareQiraah(for ref: HighlightedAyahRef) -> Bool {
        guard smartMatching else { return false }
        let tag = Settings.Riwayah.canonicalTag(shareQiraah)
        guard !tag.isEmpty,
              let alignment = QiraahComparison.alignment(surahID: ref.surahID, tag: tag, quranData: quranData) else { return false }
        return alignment.riwayahNumberForHafs[anchorHafsAyah(for: ref)] == nil
    }

    /// The riwayah the shared Arabic (and its riwayah line) is read in: the sheet's, or Hafs for the
    /// case above.
    func arabicQiraah(for ref: HighlightedAyahRef) -> String {
        anchorUnnumberedInShareQiraah(for: ref) ? Settings.Riwayah.hafsTag : shareQiraah
    }

    /// The rest of a split ayah: the share riwayah's ayahs after `ayah` that carry the same ONE Hafs
    /// ayah (al-Fatiha's last ayah is two in the Madani count), shared after it as
    /// `QiraahAyahResolver` joins them, so the Arabic covers the whole translation. Empty elsewhere.
    func arabicSplitTail(for ref: HighlightedAyahRef) -> [Ayah] {
        guard smartMatching, let surah = quranData.surah(ref.surahID), let first = ayah(for: ref) else { return [] }
        let tag = Settings.Riwayah.canonicalTag(arabicQiraah(for: ref))
        guard !tag.isEmpty,
              let alignment = QiraahComparison.alignment(surahID: ref.surahID, tag: tag, quranData: quranData) else { return [] }
        let anchor = anchorHafsAyah(for: ref)
        var tail: [Ayah] = []
        var last = first.id
        while alignment.hafsRangeForRiwayah[last + 1] == anchor...anchor,
              let piece = surah.ayahs.first(where: { $0.id == last + 1 }),
              piece.existsInQiraah(tag, surahID: ref.surahID) {
            tail.append(piece)
            last += 1
        }
        return tail
    }

    func ayah(for ref: HighlightedAyahRef) -> Ayah? {
        let number = resolvedAyahNumber(for: ref)
        return quranData.surah(ref.surahID)?.ayahs.first(where: { $0.id == number })
    }

    /// The Hafs-keyed companions (transliteration, both translations) of the ayah `ref` is shared as: every Hafs ayah
    /// its words cover in the share riwayah, so the English says what the Arabic does even where that riwayah counts
    /// differently. An ayah Warsh reads out of two went out with the first one's English alone (2026-12-25).
    private func hafsAyahs(for ref: HighlightedAyahRef, ayah: Ayah, in surah: Surah) -> [Ayah] {
        guard smartMatching else { return [ayah] }
        let anchor = anchorHafsAyah(for: ref)
        let tag = Settings.Riwayah.canonicalTag(arabicQiraah(for: ref))
        let span = tag.isEmpty ? nil
            : QiraahComparison.alignment(surahID: ref.surahID, tag: tag, quranData: quranData)?.hafsRangeForRiwayah[ayah.id]
        let found = (span ?? anchor...anchor).compactMap { number in surah.ayahs.first { $0.id == number } }
        return found.isEmpty ? [ayah] : found
    }

    /// The refs the share is made of: each as it is, and one that joins several Hafs ayahs in the reader's riwayah as
    /// each of those when the share is read in another. Named by their Hafs numbers, so they resolve through
    /// `counting: hafsTag`. Sharing Warsh's al-Baqarah 1 as Hafs gave "Alif Lam Meem" and lost the ayah after it.
    private func parts(of ref: HighlightedAyahRef) -> (resolver: ShareAyahResolver, refs: [HighlightedAyahRef]) {
        let origin = Settings.Riwayah.canonicalTag(originQiraah)
        guard smartMatching, !origin.isEmpty, origin != Settings.Riwayah.canonicalTag(shareQiraah),
              let span = QiraahComparison.alignment(surahID: ref.surahID, tag: origin, quranData: quranData)?.hafsRangeForRiwayah[ref.ayahID],
              span.count > 1 else { return (self, [ref]) }
        let byHafs = ShareAyahResolver(shareQiraah: shareQiraah, originQiraah: Settings.Riwayah.hafsTag,
                                       smartMatching: true, quranData: quranData)
        return (byHafs, span.map { HighlightedAyahRef(surahID: ref.surahID, ayahID: $0) })
    }

    /// Every ref resolved, in the refs' order; a ref the data cannot serve is left out.
    /// Two refs can be one ayah's two halves (al-Fatiha's last ayah is two in the Madani count): the first
    /// already carries the whole of it (`arabicSplitTail`), so the second is left out.
    func entries(_ refs: [HighlightedAyahRef]) -> [ShareAyahEntry] {
        var shared: Set<String> = []
        return refs.flatMap { ref -> [ShareAyahEntry] in
            let (resolver, shown) = parts(of: ref)
            return shown.compactMap { part in
                guard let surah = quranData.surah(part.surahID), let ayah = resolver.ayah(for: part) else { return nil }
                let qiraah = resolver.arabicQiraah(for: part)
                if smartMatching, !shared.insert("\(part.surahID):\(ayah.id):\(qiraah)").inserted { return nil }
                return ShareAyahEntry(surah: surah, ayah: ayah, hafsAyahs: resolver.hafsAyahs(for: part, ayah: ayah, in: surah),
                                      tail: resolver.arabicSplitTail(for: part), arabicQiraah: qiraah)
            }
        }
    }
}

struct ShareAyahSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var quranData = QuranData.shared

    @Environment(\.presentationMode) private var presentationMode

    /// The ayahs this sheet shares, in reading order: one from the ayah menus and the actions sheet,
    /// several from the reader's Select Ayahs bar. Never empty.
    let refs: [HighlightedAyahRef]
    /// The first ayah: the single-ayah paths (the note, the smart-matching anchor) and the title's start.
    var surahNumber: Int { refs[0].surahID }
    var ayahNumber: Int { refs[0].ayahID }
    /// Called as the sheet closes itself after a copy or a completed share, never on a cancel or the X.
    /// The ayah actions sheet this one may be stacked on closes too (`AyahSecondarySheetContent`).
    var onShared: (() -> Void)? = nil

    /// The most ayahs one image card draws. A longer selection shares as text: a card of thirty ayahs
    /// of al-Baqarah with one translation is already some 5,000 pt tall.
    static let imageAyahLimit = 30

    init(surahNumber: Int, ayahNumber: Int, onShared: (() -> Void)? = nil) {
        self.init(refs: [HighlightedAyahRef(surahID: surahNumber, ayahID: ayahNumber)], onShared: onShared)
    }

    /// Several ayahs on one card. Sorted into reading order whatever order they were picked in.
    init(refs: [HighlightedAyahRef], onShared: (() -> Void)? = nil) {
        precondition(!refs.isEmpty, "ShareAyahSheet needs at least one ayah")
        self.refs = refs.sorted { ($0.surahID, $0.ayahID) < ($1.surahID, $1.ayahID) }
        self.onShared = onShared
    }

    @State private var shareSettings = ShareSettings()

    @AppStorage("shareIncludeRiwayah") private var shareIncludeRiwayah = false
    @AppStorage("shareArabicFont") private var storedShareArabicFont = ""
    @AppStorage("shareAyahLastActionMode") private var storedActionModeRaw: String = ActionMode.image.rawValue
    @AppStorage("copyAyahArabic") private var storedCopyArabic = true
    @AppStorage("copyAyahTransliteration") private var storedCopyTransliteration = false
    @AppStorage("copyAyahEnglishSaheeh") private var storedCopyEnglishSaheeh = false
    @AppStorage("copyAyahEnglishMustafa") private var storedCopyEnglishMustafa = false
    @AppStorage("copyAyahOtherTranslation") private var storedCopyOther = true
    /// The image card's design (see `ShareBackdrop`); Copy Image from the actions sheet follows it.
    @AppStorage(ShareBackdrop.storageKey) private var storedBackdrop = ShareBackdrop.classic.rawValue
    @State private var actionMode: ActionMode = .image

    // The sheet's own riwayah, seeded from the reading view's, so switching here never disturbs the reader.
    @State private var shareQiraah: String = Settings.normalizeLegacyRiwayahTag(Settings.shared.displayQiraah)
    /// The shared riwayah's qiraah card, raised from the options menu at its button.
    @State private var showsRiwayahCard = false

    // The reader's riwayah at open time - the numbering `ayahNumber` was tapped under. Smart matching
    // anchors through Hafs from this origin; `shareQiraah` moves with the picker, this never does.
    private let originQiraah: String = Settings.normalizeLegacyRiwayahTag(Settings.shared.displayQiraah)

    // Same preference the comparison sheet stores: follow the WORDS across riwayat (numbering differs),
    // not the raw number.
    @AppStorage(qiraahSmartComparisonKey) private var smartAyahMatching = true

    @State private var didInit = false
    @State private var didFinishInitialSetup = false

    @State private var generatedImage: UIImage?
    @State private var activityItems: [Any] = []
    @State private var showingActivityView = false
    /// Whether the last system share actually completed (vs. cancelled) - see the activity sheet below.
    @State private var didCompleteShare = false
    @State private var includeNote: Bool = false
    @State private var isGeneratingImage = false
    @State private var isSharing = false
    @State private var imageGenerationID = 0
    private static let shareImageQueue = DispatchQueue(label: "app.shareAyah.imageGeneration", qos: .userInitiated)

    private func fetchNote() -> String? {
        // A note belongs to one ayah; a card of several draws none.
        guard !isMultiple else { return nil }
        if let idx = settings.bookmarkedAyahs.firstIndex(where: {
            $0.surah == surahNumber && $0.ayah == ayahNumber
        }) {
            let trimmed = settings.bookmarkedAyahs[idx].note?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return (trimmed?.isEmpty == true) ? nil : trimmed
        }
        return nil
    }

    private var noteText: String? {
        guard let n = fetchNote()?.trimmingCharacters(in: .whitespacesAndNewlines),
              !n.isEmpty else { return nil }
        return n
    }

    private var surah: Surah? { quranData.surah(surahNumber) }

    /// The Link mode's link (AppLink.swift), by the Hafs numbers every build opens: a run of ayahs in
    /// one surah links the whole run (the reader it opens selects it), anything else its first ayah.
    private var shareLink: AppLink {
        if let last = linkedRunEnd { return AppLink.ayahs(surah: surahNumber, from: linkedAyah, to: last) }
        return .ayah(surah: surahNumber, ayah: linkedAyah)
    }

    /// The first ayah's Hafs number: the reader's own, under Warsh, opened the verse beside it elsewhere.
    private var linkedAyah: Int { QiraahComparison.hafsSpan(forReader: ayahNumber, surahID: surahNumber).lowerBound }

    /// The last ayah of the run the link names: several ayahs, one surah, none skipped.
    private var linkedRunEnd: Int? {
        guard isMultiple, refs.allSatisfy({ $0.surahID == surahNumber }),
              zip(refs, refs.dropFirst()).allSatisfy({ $1.ayahID == $0.ayahID + 1 }) else { return nil }
        return refs.last.map { QiraahComparison.hafsSpan(forReader: $0.ayahID, surahID: $0.surahID).upperBound }
    }

    /// The link's own title: the run it opens ("Al-Baqarah 2:255-257"), or the first ayah.
    private var linkTitle: String {
        ayahSheetTitle(surahNumber: surahNumber, ayahNumber: linkedAyah, endAyah: linkedRunEnd)
    }

    /// Whether this sheet shares more than one ayah (the reader's Select Ayahs bar).
    private var isMultiple: Bool { refs.count > 1 }
    private var imageAllowed: Bool { refs.count <= Self.imageAyahLimit }

    // MARK: Resolving one ayah
    //
    // Smart matching, the split tail and the translation's Hafs anchor, each for the ref it is asked
    // about (`ShareAyahResolver`, below the sheet, which Copy from the Select Ayahs bar shares): the
    // single-ayah paths read `refs[0]` through the wrappers below, the card of several resolves every
    // ref in `shareEntries`.

    private var resolver: ShareAyahResolver {
        ShareAyahResolver(shareQiraah: shareQiraah, originQiraah: originQiraah,
                          smartMatching: smartAyahMatching, quranData: quranData)
    }

    private func anchorHafsAyah(for ref: HighlightedAyahRef) -> Int { resolver.anchorHafsAyah(for: ref) }
    private func resolvedAyahNumber(for ref: HighlightedAyahRef) -> Int { resolver.resolvedAyahNumber(for: ref) }
    private func anchorUnnumberedInShareQiraah(for ref: HighlightedAyahRef) -> Bool { resolver.anchorUnnumberedInShareQiraah(for: ref) }
    private func arabicQiraah(for ref: HighlightedAyahRef) -> String { resolver.arabicQiraah(for: ref) }
    private func arabicSplitTail(for ref: HighlightedAyahRef) -> [Ayah] { resolver.arabicSplitTail(for: ref) }
    private func ayah(for ref: HighlightedAyahRef) -> Ayah? { resolver.ayah(for: ref) }

    private func ayahExistsInShareQiraah(for ref: HighlightedAyahRef) -> Bool {
        ayah(for: ref)?.existsInQiraah(shareQiraah, surahID: ref.surahID) ?? true
    }

    /// Every ayah of the share, resolved here on the main actor (the alignment cache is main-actor
    /// state the render queue must never touch), in reading order; a ref the data cannot serve is
    /// left out.
    private var shareEntries: [ShareAyahEntry] { resolver.entries(refs) }

    // The single-ayah forms, over the first ref: what the sheet's single-ayah paths read.
    private var firstRef: HighlightedAyahRef { refs[0] }
    private var anchorHafsAyah: Int { anchorHafsAyah(for: firstRef) }
    private var resolvedAyahNumber: Int { resolvedAyahNumber(for: firstRef) }
    private var anchorUnnumberedInShareQiraah: Bool { anchorUnnumberedInShareQiraah(for: firstRef) }
    /// The riwayah the share names. One ayah: its own (Hafs, where the sheet's riwayah does not
    /// number it). Several: the sheet's, as long as any of them is read in it. It was the first
    /// ayah's alone, so al-Fatiha shared in Warsh from its first ayah, the basmalah Warsh does not
    /// number, said "Hafs" over Warsh's words for the other six (2026-12-25).
    private var arabicQiraah: String {
        refs.count > 1 && shareEntries.contains { $0.arabicQiraah == shareQiraah } ? shareQiraah : arabicQiraah(for: firstRef)
    }
    private var arabicSplitTail: [Ayah] { arabicSplitTail(for: firstRef) }
    private var ayah: Ayah? { ayah(for: firstRef) }

    // Tajweed data is Hafs-only, so it keys off the sheet's riwayah, not the reader's.
    private var isHafsShare: Bool { shareQiraah.isEmpty }

    /// Smart Ayah Matching only matters once the sheet's riwayah has moved away from the one the ayah
    /// was tapped under - on the same riwayah the resolution is the identity, so the toggle is noise.
    private var shareQiraahDiffersFromOrigin: Bool {
        Settings.Riwayah.canonicalTag(shareQiraah) != Settings.Riwayah.canonicalTag(originQiraah)
    }
    private var ayahExistsInShareQiraah: Bool { ayah?.existsInQiraah(shareQiraah, surahID: surahNumber) ?? true }
    private var effectiveCleanArabic: Bool { shareSettings.cleanArabic }
    private var effectiveHideArabicDots: Bool { shareSettings.hideArabicDots }
    private var canShowHideArabicDotsToggle: Bool {
        shareSettings.cleanArabic || settings.cleanArabicText || settings.removeArabicDots || shareSettings.hideArabicDots
    }

    private func updatedShareSettings(
        arabic: Bool? = nil,
        transliteration: Bool? = nil,
        englishSaheeh: Bool? = nil,
        englishMustafa: Bool? = nil,
        other: Bool? = nil,
        includeQiraah: Bool? = nil,
        shareArabicFont: String? = nil,
        cleanArabic: Bool? = nil,
        hideArabicDots: Bool? = nil,
        showTajweed: Bool? = nil,
        includeChain: Bool? = nil
    ) -> ShareSettings {
        ShareSettings(
            arabic: arabic ?? shareSettings.arabic,
            transliteration: transliteration ?? shareSettings.transliteration,
            englishSaheeh: englishSaheeh ?? shareSettings.englishSaheeh,
            englishMustafa: englishMustafa ?? shareSettings.englishMustafa,
            other: other ?? shareSettings.other,
            includeQiraah: includeQiraah ?? shareSettings.includeQiraah,
            shareArabicFont: shareArabicFont ?? shareSettings.shareArabicFont,
            cleanArabic: cleanArabic ?? shareSettings.cleanArabic,
            hideArabicDots: hideArabicDots ?? shareSettings.hideArabicDots,
            showTajweed: showTajweed ?? shareSettings.showTajweed,
            includeChain: includeChain ?? shareSettings.includeChain
        )
    }

    private static func shareArabicText(
        surah: Surah,
        ayah: Ayah,
        cleanArabic: Bool,
        hideArabicDots: Bool,
        qiraahOverride: String? = nil,
        tail: [Ayah] = []
    ) -> String {
        // The full dotted text (`removeDots: false`), then this card's own switches: the reader's
        // global Hide Dots must not decide for the share sheet's. `tail` is the rest of a split ayah
        // (`arabicSplitTail`), joined after it.
        var base = ([ayah] + tail)
            .map { $0.displayArabicText(surahId: surah.id, clean: false, removeDots: false, qiraahOverride: qiraahOverride) }
            .joined(separator: " ")
        if cleanArabic {
            if surah.id == 1 && ayah.id == 1 && Ayah.opensWithTaawwudh(base) {
                base = Ayah.bismillahCleanArabic
            } else {
                base = base.removingArabicDiacriticsAndSigns
            }
        }
        return hideArabicDots ? base.removingArabicDots : base
    }

    private static func shareRawArabicText(surah: Surah, ayah: Ayah) -> String {
        ayah.rawArabicText(surahId: surah.id)
    }

    // Internal (not private): HadithShareSheet applies the SAME Allah-name reddening to its share card
    // and text preview, so the two share surfaces render the names identically.
    /// `color`: the share card passes its backdrop's own Allah ink (`ShareBackdrop.Palette.allah`).
    static func applyAllahHighlight(to attributed: NSMutableAttributedString, source: String, enabled: Bool,
                                    color: UIColor = .red, plainColor: UIColor? = nil) {
        ShareAllahInk.apply(to: attributed, source: source, enabled: enabled, color: color, plainColor: plainColor)
    }

    private static func allahHighlightedAttributedString(
        _ string: String,
        attributes: [NSAttributedString.Key: Any],
        enabled: Bool,
        color: UIColor = .red
    ) -> NSAttributedString {
        let attributed = NSMutableAttributedString(string: string, attributes: attributes)
        applyAllahHighlight(to: attributed, source: string, enabled: enabled, color: color)
        return attributed
    }

    static func allahHighlightedSwiftUIText(_ string: String, baseColor: Color, enabled: Bool) -> AttributedString {
        ShareAllahInk.swiftUIText(string, baseColor: baseColor, enabled: enabled)
    }

    private static func shareArabicImageAttributedText(
        surah: Surah,
        ayah: Ayah,
        shareSettings: ShareSettings,
        settings: Settings,
        qiraah: String,
        font: UIFont,
        paragraphStyle: NSParagraphStyle,
        textColor: UIColor,
        allahColor: UIColor = .red
    ) -> NSAttributedString? {
        guard shareSettings.showTajweed,
              qiraah.isEmpty else {
            return nil
        }

        let rawText = ayah.rawArabicText(surahId: surah.id, qiraahOverride: qiraah)
        let displayText = Self.shareArabicText(
            surah: surah,
            ayah: ayah,
            cleanArabic: shareSettings.cleanArabic,
            hideArabicDots: shareSettings.hideArabicDots,
            qiraahOverride: qiraah
        )
        guard let tajweed = TajweedStore.shared.attributedText(
            surah: surah.id,
            ayah: ayah.id,
            text: rawText,
            displayText: displayText,
            cleanDisplayText: shareSettings.cleanArabic,
            // The card's own switch only, the one `displayText` was built with: mixing in the
            // reader's global flag projected a dotless string onto a dotted card.
            removeArabicDots: shareSettings.hideArabicDots
        ) else {
            return nil
        }

        let nsTajweed = NSAttributedString(tajweed)
        let attributed = NSMutableAttributedString(attributedString: nsTajweed)
        attributed.addAttributes(
            [.font: font, .paragraphStyle: paragraphStyle] as [NSAttributedString.Key: Any],
            range: NSRange(location: 0, length: attributed.length)
        )
        // A FIXED trait, not `.current`: this runs on the share-image queue, where `UITraitCollection.current`
        // is thread-local and unspecified (it read as default/light regardless of the app's appearance). The
        // comparison only needs both sides resolved under the SAME traits to identify "label-colored" runs,
        // so any deterministic choice is correct - and it no longer reads main-thread-only UIKit state.
        let comparisonTraits = UITraitCollection(userInterfaceStyle: .light)
        let labelColor = UIColor.label.resolvedColor(with: comparisonTraits)
        attributed.enumerateAttribute(NSAttributedString.Key.foregroundColor, in: NSRange(location: 0, length: attributed.length)) { value, range, _ in
            guard let color = value as? UIColor else {
                attributed.addAttribute(NSAttributedString.Key.foregroundColor, value: textColor, range: range)
                return
            }
            let resolved = color.resolvedColor(with: comparisonTraits)
            if resolved.isVisuallyEqual(to: labelColor) {
                attributed.addAttribute(NSAttributedString.Key.foregroundColor, value: textColor, range: range)
            }
        }
        // Every plain run is `textColor` by now, so any other color on the name is a tajweed rule's.
        Self.applyAllahHighlight(to: attributed, source: displayText, enabled: settings.highlightAllahNames,
                                 color: allahColor, plainColor: textColor)
        return attributed
    }

    private var shareText: String {
        let entries = shareEntries
        guard let entry = entries.first else { return "" }
        // One ayah that is two or more by the Hafs count is written as several are: each with its number.
        if isMultiple || entries.count > 1 || entry.hafsAyahs.count > 1 {
            return Self.multiShareText(entries: entries, shareSettings: shareSettings, settings: settings,
                                       includeRiwayah: settings.showQiraahDetails && shareSettings.includeQiraah,
                                       riwayahTag: arabicQiraah, note: includeNote ? noteText : nil)
        }
        let surah = entry.surah, ayah = entry.ayah, hafsAyah = entry.hafsAyahs[0]

        var s = ""

        @inline(__always) func sepIfNeeded() {
            if !s.isEmpty { s += "\n\n" }
        }

        @inline(__always) func appendBlock(label: String?, text: String?) {
            guard let text = text, !text.isEmpty else { return }
            sepIfNeeded()
            if let label = label, !label.isEmpty {
                s += "\(label)\n"
            }
            s += text
        }

        // Arabic
        if shareSettings.arabic {
            let header: String? = settings.showAyahInformation
                ? "[\(Settings.shared.cleanedQuranArabic(surah.nameArabic)) \(surah.idArabic):\(ayah.idArabic)]"
                : nil

            let arabicText = Self.shareArabicText(
                surah: surah,
                ayah: ayah,
                cleanArabic: effectiveCleanArabic,
                hideArabicDots: effectiveHideArabicDots,
                qiraahOverride: arabicQiraah,
                tail: arabicSplitTail
            )
            appendBlock(
                label: header,
                text: (settings.showAyahInformation ? arabicText : "\(arabicText) \(AyahNumberGlue.number(ayah.id))")
            )
        }

        // Transliteration (always offered; the text itself follows Hafs numbering)
        if shareSettings.transliteration {
            let trLabelName = !shareSettings.anyTranslation
                ? combinedName(translit: surah.nameTransliteration, english: surah.nameEnglish)
                : surah.nameTransliteration

            let header: String? = settings.showAyahInformation
                ? "[\(trLabelName) \(surah.id):\(hafsAyah.id)]"
                : nil

            appendBlock(
                label: header,
                text: settings.showAyahInformation ? hafsAyah.textTransliteration : "\(hafsAyah.textTransliteration) (\(hafsAyah.id))"
            )
        }

        // English
        if shareSettings.anyTranslation {
            let headerName = (!shareSettings.transliteration)
                ? combinedName(translit: surah.nameTransliteration, english: surah.nameEnglish)
                : surah.nameEnglish

            sepIfNeeded()

            if settings.showAyahInformation {
                s += "[\(headerName) \(surah.id):\(hafsAyah.id)]\n"
            }

            s += Self.translationBlocks(of: hafsAyah, surah: surah.id, shareSettings: shareSettings, settings: settings)
        }

        // Note
        if includeNote, let note = noteText {
            appendBlock(label: String(localized: "Note"), text: note)
        }

        // Qiraah type (optional) - one line: Riwayah: English - Arabic; a beta text's warning under it,
        // and the chain when the Chain chip is on.
        if settings.showQiraahDetails && shareSettings.includeQiraah {
            let lines = Self.riwayahLines(arabicQiraah)
            appendBlock(label: nil, text: lines.riwayah + (lines.beta.map { "\n" + $0 } ?? ""))
        }
        if settings.showQiraahDetails && shareSettings.includeChain {
            appendBlock(label: nil, text: Self.chainLine(arabicQiraah))
        }

        if settings.showSurahInformation {
            if settings.showQiraahDetails && shareSettings.includeQiraah, !s.isEmpty { s += "\n" } else { sepIfNeeded() }
            s += "\(surah.ayahCountLabel(for: shareSettings.arabic ? arabicQiraah : nil)) · \(surah.pageCountLabel) · \(surah.type.capitalized.localizedDisplay)"
        }

        return s
    }

    /// The text preview's words: the surface's own ink (the Text's foreground style), the name of
    /// Allah in red where the reader highlights it.
    private var shareAttributedText: AttributedString {
        let source = shareText
        var text = AttributedString(source)
        guard settings.highlightAllahNames else { return text }
        for range in ShareAllahInk.nsRanges(in: source) {
            if let found = Range(range, in: text) { text[found].foregroundColor = Color.red }
        }
        return text
    }

    private func combinedName(translit: String, english: String) -> String {
        if translit.isEmpty { return english }
        if english.isEmpty { return translit }
        return "\(translit) | \(english)"
    }

    /// One ayah by name and number; a run of them as a range ("Al-Baqarah 2:1-5"); anything else by count.
    private var sheetTitle: String {
        guard isMultiple else { return ayahSheetTitle(surahNumber: surahNumber, ayahNumber: ayahNumber) }
        let oneSurah = refs.allSatisfy { $0.surahID == surahNumber }
        let contiguous = zip(refs, refs.dropFirst()).allSatisfy { $1.ayahID == $0.ayahID + 1 }
        if oneSurah, contiguous, let last = refs.last {
            return ayahSheetTitle(surahNumber: surahNumber, ayahNumber: ayahNumber, endAyah: last.ayahID)
        }
        return String(localized: "\(refs.count) Ayahs")
    }

    /// Returns (English, Arabic) display names for the given displayQiraah tag.
    /// Whether Show Riwayah should be on for `qiraah`: any non-Hafs riwayah always shows it (the riwayah
    /// is the point of the share then); Hafs follows the user's saved preference (off by default).
    private func resolvedIncludeRiwayah(for qiraah: String) -> Bool {
        Settings.isNonHafsQiraah(qiraah) ? true : shareIncludeRiwayah
    }

    /// The riwayah's line, as the card and the text both write it, and under it, for a riwayah whose
    /// text is still in beta, the warning that it may be wrong (Abu, 2026-12-01: "if the riwayah is in
    /// beta mode please make it clear that this is beta and can be wrong").
    static func riwayahLines(_ tag: String) -> (riwayah: String, beta: String?) {
        let labels = qiraahLabels(displayQiraah: tag)
        let riwayah = String(localized: "Riwayah: \(labels.english) (\(labels.arabic))")
        guard Settings.Riwayah.option(for: tag).beta else { return (riwayah, nil) }
        return (riwayah, String(localized: "Beta text: read from its printed mushaf by machine, and it may contain errors."))
    }

    /// The riwayah's chain to the Prophet ﷺ in words, for the shared text.
    static func chainLine(_ tag: String) -> String {
        let teacher = Settings.Riwayah.option(for: tag).teacher
        return String(localized: "Chain to the Prophet ﷺ") + ": " + QiraatTree(masters: [teacher], highlighting: tag).middleLine
    }

    private static func qiraahLabels(displayQiraah: String) -> (english: String, arabic: String) {
        let option = Settings.Riwayah.option(for: displayQiraah)
        return (option.label.markedName, option.arabic)
    }

    /// The card's appearance and its information lines, as the toolbar options menu (Design Grammar
    /// 6, the Qiraah Comparison sheet's layout; Abu, 2026-10-27): the face, tajweed and the two
    /// cleanup switches for the Arabic, the ayah and surah information, and which riwayah the Arabic
    /// is taken from. What to INCLUDE (Arabic, transliteration, the translations, the note) stays in
    /// the list under the preview, since those are flipped while watching it. Before, twelve rows
    /// scrolled in a 200 pt box between the preview and the buttons.
    private var optionsMenu: some View {
        Menu {
            if shareSettings.arabic {
                if actionMode == .image {
                    // The face is a property of the drawn card, not of the text.
                    ArabicFaceMenuRows(faces: [
                        (Settings.hafsUthmaniFontName, String(localized: "Uthmani"), Settings.hafsUthmaniFontName),
                        (Settings.indopakFontName, String(localized: "Indopak"), Settings.indopakFontName),
                        (Settings.hijaziFontName, String(localized: "Hijazi"), Settings.hijaziFontName),
                        (Settings.kufiFontName, String(localized: "Kufi"), Settings.kufiFontName),
                        (Settings.systemArabicFontName, String(localized: "Basic"), Settings.systemArabicFontName),
                    ], selection: shareArabicFontBinding.wrappedValue) { shareArabicFontBinding.wrappedValue = $0 }
                }
                // `.automatic`, not the app's padded switch: inside a menu that style draws
                // double-height rows with stray checkmarks (see the memory note on menu toggles).
                if actionMode == .image && isHafsShare {
                    Toggle(isOn: Binding(
                        get: { shareSettings.showTajweed },
                        set: { shareSettings = updatedShareSettings(showTajweed: $0) }
                    )) {
                        Label("Show Tajweed", systemImage: "paintpalette")
                    }
                    .toggleStyle(.automatic)
                }
                Toggle(isOn: $shareSettings.cleanArabic) {
                    Label("Hide Tashkeel and Signs", systemImage: "textformat")
                }
                .toggleStyle(.automatic)
                if canShowHideArabicDotsToggle {
                    Toggle(isOn: Binding(
                        get: { shareSettings.hideArabicDots },
                        set: { shareSettings = updatedShareSettings(hideArabicDots: $0) }
                    )) {
                        Label("Hide Arabic Dots", systemImage: "circle.dotted")
                    }
                    .toggleStyle(.automatic)
                }
                Divider()
            }
            Toggle(isOn: $quranDisplay.showAyahInformation) {
                Label("Show Ayah Information", systemImage: "number")
            }
            .toggleStyle(.automatic)
            Toggle(isOn: $quranDisplay.showSurahInformation) {
                Label("Show Surah Information", systemImage: "text.book.closed")
            }
            .toggleStyle(.automatic)
            if settings.showQiraahDetails {
                Divider()
                Toggle(isOn: includeQiraahBinding) {
                    Label("Show Riwayah/Qiraah", systemImage: "character.book.closed.fill.ar")
                }
                .toggleStyle(.automatic)
                // Any riwayah but Hafs always names itself (Abu, 2026-12-01: "if the qiraah isn't hafs
                // an assim HAS to show qiraah"): the switch stays on, greyed.
                .disabled(!isHafsShare)
                // Which riwayah the shared Arabic is taken from.
                Picker("Riwayah", selection: $shareQiraah) {
                    ForEach(Settings.Riwayah.textOptions, id: \.tag) { option in
                        Text(AppLanguage.isArabicScript ? option.displayLabel(omitsDefaultSuffix: true) : option.label.markedName)
                            .tag(option.tag)
                    }
                }
                .pickerStyle(.menu)
                // Who the shared riwayah is: its imam and its two narrators, in a card at this menu's button.
                Button {
                    settings.hapticFeedback()
                    showsRiwayahCard = true
                } label: {
                    Label(String(localized: "About \(Settings.Riwayah.option(for: shareQiraah).displayLabel(omitsDefaultSuffix: true))"),
                          systemImage: "info.circle")
                }
                // The same words across riwayat (anchored through Hafs, like the comparison sheet)
                // vs. whatever verse sits at the raw tapped number. Only shown once the picker has
                // moved off the riwayah the ayah was tapped under: on the same riwayah the resolution
                // is the identity.
                if shareQiraahDiffersFromOrigin {
                    Toggle(isOn: $smartAyahMatching) {
                        Label("Smart Ayah Matching", systemImage: "wand.and.stars")
                        Text("Follow the same words where the numbering differs")
                    }
                    .toggleStyle(.automatic)
                }
            }
        } label: {
            Image(systemName: "slider.horizontal.3")
        }
        .fixedMenuOrder()
        .tint(settings.accentColor.color)
        .accessibilityLabel("Share options")
        .riwayahCard(isPresented: $showsRiwayahCard, tag: shareQiraah, accent: settings.accentColor.color, shared: true)
    }

    /// The face of the shared card; every Hijazi mark style reads as "Hijazi", and picking "Hijazi"
    /// means the mark style the reader is on (or the default one).
    private var shareArabicFontBinding: Binding<String> {
        Binding(
            get: {
                Settings.pickerFaceName(for: Settings.normalizedArabicFontName(
                    shareSettings.shareArabicFont.isEmpty ? settings.fontArabic : shareSettings.shareArabicFont
                ))
            },
            set: { val in
                let chosen = val == Settings.hijaziFontName ? Settings.currentHijaziFontName : val
                let normalizedFont = Settings.normalizedArabicFontName(chosen)
                storedShareArabicFont = normalizedFont
                shareSettings = ShareSettings(
                    arabic: shareSettings.arabic,
                    transliteration: shareSettings.transliteration,
                    englishSaheeh: shareSettings.englishSaheeh,
                    englishMustafa: shareSettings.englishMustafa,
                    other: shareSettings.other,
                    includeQiraah: shareSettings.includeQiraah,
                    shareArabicFont: normalizedFont,
                    cleanArabic: shareSettings.cleanArabic,
                    hideArabicDots: shareSettings.hideArabicDots,
                    showTajweed: shareSettings.showTajweed,
                    includeChain: shareSettings.includeChain
                )
            }
        )
    }

    /// Show Riwayah/Qiraah. On Hafs the flip IS the saved preference. On any other riwayah the flip
    /// is session-only: the next riwayah change re-resolves it, and the Hafs preference stays untouched.
    private var includeQiraahBinding: Binding<Bool> {
        Binding(
            get: { shareSettings.includeQiraah || Settings.isNonHafsQiraah(shareQiraah) },
            set: { newValue in
                // Another riwayah's line is never turned off.
                guard !Settings.isNonHafsQiraah(shareQiraah) else { return }
                shareIncludeRiwayah = newValue
                shareSettings = updatedShareSettings(includeQiraah: newValue)
            }
        )
    }

    /// The caption under the preview while the shared Arabic is Hafs's text standing in for the share
    /// riwayah's. The riwayah picker's footer said so until the options moved into the toolbar menu
    /// (2026-10-27); after that a card could read "Riwayah: Warsh" over Hafs words with nothing on
    /// screen saying why. Two ways in: smart matching finds the tapped words unnumbered in that
    /// riwayah (`anchorUnnumberedInShareQiraah`, the basmalah in the Madani count of al-Fatiha: the
    /// card's riwayah line then names Hafs, so the caption names the riwayah that was picked), or the
    /// ayah served has no text of its own there, merged into a neighbor, and `textArabic` falls back
    /// to Hafs (Smart Ayah Matching off on a number that riwayah lacks). Nil while no Arabic is shared.
    private var hafsFallbackNotice: String? {
        guard shareSettings.arabic, Settings.isNonHafsQiraah(shareQiraah) else { return nil }
        if refs.contains(where: anchorUnnumberedInShareQiraah(for:)) {
            let riwayah = Settings.Riwayah.option(for: shareQiraah).displayLabel(omitsDefaultSuffix: true)
            return String(localized: "\(riwayah) does not count these words as an ayah, so the Hafs text is shown.")
        }
        if refs.contains(where: { !ayahExistsInShareQiraah(for: $0) }) {
            return String(localized: "This ayah is not separate in this riwayah; its words are part of a neighboring ayah, so the Hafs text is shown.")
        }
        return nil
    }

    var body: some View {
        SheetNavigationContainer {
            VStack(spacing: 0) {
                // What is being made comes first, the picture, the words or a link; the preview and
                // the choices under it follow. It sat between the switches and the buttons before.
                Picker("Action Mode", selection: $actionMode) {
                    if imageAllowed { Text("Image").tag(ActionMode.image) }
                    Text("Text").tag(ActionMode.text)
                    Text("Link").tag(ActionMode.link)
                }
                .pickerStyle(SegmentedPickerStyle())
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 6)

                // The preview takes every point the controls leave it.
                GeometryReader { slot in
                    ZStack {
                        switch actionMode {
                        case .link:
                            // A run of ayahs links the run; a scattered selection its first ayah.
                            ShareLinkPreview(title: linkTitle, link: shareLink)
                        case .image:
                            if let img = generatedImage {
                                // The PREVIOUS image stays on screen while a regeneration runs (it is never
                                // nilled mid-flight), dimmed slightly so the swap reads as an update, not a
                                // teardown: this is what stopped the sheet's jump-and-reflow on every toggle.
                                cardPreview(img, in: slot.size)
                            } else {
                                // First render only.
                                LoadingStateView(message: nil, symbol: "photo", size: .page)
                            }
                        case .text:
                            // Long text scrolls rather than shrinking to fit; short text rests in the middle.
                            ScrollView {
                                textPreview
                                    .padding(.vertical, 12)
                                    .frame(maxWidth: .infinity, minHeight: slot.size.height)
                            }
                        }
                    }
                    .frame(width: slot.size.width, height: slot.size.height)
                }
                .scaleEffect(isSharing ? 0.98 : 1)
                .animation(.easeInOut(duration: 0.2), value: actionMode)
                .animation(.easeInOut, value: isSharing)

                // Hafs's words standing in for the share riwayah's (`hafsFallbackNotice`), under the
                // preview in both modes: the copied text carries the same Arabic as the card.
                if actionMode != .link, let notice = hafsFallbackNotice {
                    Text(notice)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 24)
                        .padding(.top, 4)
                        .transition(.opacity)
                }

                if !imageAllowed {
                    // Past `imageAyahLimit` there is no card, and the sheet says why instead of greying a segment.
                    Text("Image cards are for up to \(Self.imageAyahLimit) ayahs; a longer selection shares as text.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 24)
                        .padding(.top, 4)
                }

                // The card's design and what goes on it (or into the text); a link carries neither.
                // Everything that shapes the card rather than choosing what goes on it (the face,
                // tajweed, the cleanup switches, the information lines, the riwayah) is in the
                // toolbar menu: `optionsMenu`.
                if actionMode != .link {
                    VStack(spacing: 12) {
                        if actionMode == .image { styleRow }
                        includeRow
                    }
                    .padding(.top, 10)
                }

                HStack(spacing: 12) {
                    Button {
                        performCopyOrGenerate()
                    } label: {
                        Label("Copy", systemImage: "doc.on.doc")
                            .font(.headline)
                    }
                    .buttonStyle(.glassAction(tinted: false))

                    Button {
                        settings.hapticFeedback()
                        performShareOrGenerate()
                    } label: {
                        Label("Share", systemImage: "square.and.arrow.up")
                            .font(.headline)
                            .scaleEffect(isSharing ? 0.96 : 1)
                    }
                    .buttonStyle(.glassAction)
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 12)
                .sheet(isPresented: $showingActivityView) {
                    // didCompleteShare gates the auto-dismiss below: cancelling the share sheet used to
                    // dismiss ShareAyahSheet too, throwing away the user's configured preview ("it reset").
                    if #available(iOS 16.0, *) {
                        ActivityView(activityItems: activityItems, onComplete: { didCompleteShare = $0 })
                            .presentationDetents([.medium])
                    } else {
                        ActivityView(activityItems: activityItems, onComplete: { didCompleteShare = $0 })
                    }
                }
            }
            .navigationTitle(sheetTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    if actionMode != .link { optionsMenu }
                }
            }
            // This sheet had no dismiss control at all - you could only swipe it away or complete a share.
            .sheetDismissToolbar()
            // Full-size before the wash so the background always covers the whole sheet.
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accentWashedBackground()
        }
        // Switched to the card in a sheet that opened at the medium detent (on Text): the card is
        // drawn at its real size, so the sheet rises to show it.
        .sheetPrefersLarge(didFinishInitialSetup && actionMode == .image && imageAllowed)
        .accentColor(settings.accentColor.color)
        .onAppear {
            guard !didInit else { return }
            didInit = true

            withAnimation {
                let font = Settings.normalizedArabicFontName(storedShareArabicFont.isEmpty ? settings.fontArabic : storedShareArabicFont)
                if !storedShareArabicFont.isEmpty {
                    storedShareArabicFont = font
                }
                shareSettings = ShareSettings(
                    arabic: storedCopyArabic,
                    transliteration: storedCopyTransliteration,
                    englishSaheeh: storedCopyEnglishSaheeh,
                    englishMustafa: storedCopyEnglishMustafa,
                    other: storedCopyOther && settings.otherTranslation != nil,
                    includeQiraah: settings.showQiraahDetails ? resolvedIncludeRiwayah(for: shareQiraah) : false,
                    shareArabicFont: font,
                    cleanArabic: settings.cleanArabicText,
                    hideArabicDots: settings.removeArabicDots,
                    showTajweed: settings.showTajweedColors
                ).carryingWords

                actionMode = imageAllowed ? ActionMode.restored(storedActionModeRaw) : .text
                if imageAllowed { generatePreviewImage() }
            }

            DispatchQueue.main.async {
                didFinishInitialSetup = true
            }
        }

        .onChange(of: actionMode) { newValue in
            if didFinishInitialSetup { settings.hapticFeedback() }
            // The forced text mode of a long selection is not a preference the user expressed.
            // Nor is a link: it is a one-off, and Copy Ayah's "as image / as text" reads this key.
            if imageAllowed, newValue != .link { storedActionModeRaw = newValue.rawValue }
            if newValue == .image && generatedImage == nil {
                generatePreviewImage()
            }
        }
        // Every generation trigger below is gated on didFinishInitialSetup: onAppear already renders once
        // explicitly, and its own state seeding used to echo through these observers as a SECOND, immediately
        // discarded render (drawn in full on the serial queue - a wasted tajweed pass on every open).
        .onChange(of: shareSettings) { _ in
            guard didFinishInitialSetup else { return }
            settings.hapticFeedback()
            generatePreviewImage()
        }
        .onChange(of: storedBackdrop) { _ in
            guard didFinishInitialSetup else { return }
            generatePreviewImage()
        }
        .onChange(of: settings.showSurahInformation) { _ in
            guard didFinishInitialSetup else { return }
            settings.hapticFeedback()
            generatePreviewImage()
        }
        .onChange(of: settings.showAyahInformation) { _ in
            guard didFinishInitialSetup else { return }
            settings.hapticFeedback()
            generatePreviewImage()
        }
        .onChange(of: includeNote) { _ in
            guard didFinishInitialSetup else { return }
            settings.hapticFeedback()
            generatePreviewImage()
        }
        .onChange(of: smartAyahMatching) { _ in
            guard didFinishInitialSetup else { return }
            settings.hapticFeedback()
            generatePreviewImage()
        }
        // No .onChange(of: shareIncludeRiwayah): every write to it also updates shareSettings.includeQiraah,
        // so the shareSettings observer above already regenerates - a second observer meant every riwayah
        // toggle rendered the image twice.
        .onChange(of: shareQiraah) { newQiraah in
            guard didFinishInitialSetup else { return }
            settings.hapticFeedback()
            // Show Riwayah follows the riwayah: a non-Hafs choice turns it on (the riwayah is the whole
            // point of the share then); back on Hafs it returns to the saved Hafs preference.
            let resolved = settings.showQiraahDetails ? resolvedIncludeRiwayah(for: newQiraah) : false
            if resolved != shareSettings.includeQiraah {
                shareSettings = updatedShareSettings(includeQiraah: resolved)
                // shareSettings' own observer regenerates; skip the duplicate below.
                return
            }
            generatePreviewImage()
        }
        .onChange(of: settings.showQiraahDetails) { show in
            if !show, shareSettings.includeQiraah {
                shareIncludeRiwayah = false
                // The shareSettings observer regenerates from this write; no explicit call needed.
                shareSettings = updatedShareSettings(includeQiraah: false)
            }
        }
        .onChange(of: showingActivityView) { open in
            // Close the whole sheet only after a COMPLETED share. On cancel, stay put with the configured
            // preview intact.
            if !open && didCompleteShare {
                closeAfterSharing()
            }
        }
    }

    /// The image card's design: one small picture per backdrop (`ShareStyleRow`). The choice is
    /// remembered and Copy Image from the actions sheet follows it.
    private var styleRow: some View {
        ShareStyleRow(selection: $storedBackdrop)
    }

    /// How many of the parts (Arabic, transliteration, each translation) are on. The last
    /// one on stays on: a card or a text of nothing is not a share.
    private var includedPartCount: Int {
        [shareSettings.arabic, shareSettings.transliteration, shareSettings.englishSaheeh, shareSettings.englishMustafa, shareSettings.other]
            .filter { $0 }.count
    }

    /// What goes on the card or into the text, one chip each: on is the filled chip. The two
    /// translations share a chip that opens their two switches, so the row stays three chips wide
    /// on a phone. They were four full-width switches in a 200 pt scroller that cut the fourth in
    /// half and left the card a thumbnail above them (Abu, 2026-11-30: "prettier and simpler").
    private var includeRow: some View {
        // Wrapped and centered: an ayah with a note has a fourth chip, which takes a second row
        // rather than running off the edge of a phone.
        CenteredChipFlow(spacing: 8) {
            includeChip("Arabic", isOn: shareSettings.arabic) { on in
                storedCopyArabic = on
                shareSettings = updatedShareSettings(arabic: on)
            }
            includeChip("Transliteration", isOn: shareSettings.transliteration) { on in
                storedCopyTransliteration = on
                shareSettings = updatedShareSettings(transliteration: on)
            }
            translationChip
            // The riwayah's chain to the Prophet ﷺ, drawn as its branch of the tree of the ten: off
            // every time the sheet opens (`ShareSettings.includeChain`).
            if settings.showQiraahDetails {
                Button {
                    withAnimation(.easeInOut) { shareSettings = updatedShareSettings(includeChain: !shareSettings.includeChain) }
                } label: {
                    ShareIncludeChipLabel(title: "Chain", isOn: shareSettings.includeChain)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(shareSettings.includeChain ? .isSelected : [])
            }
            if noteText != nil {
                Button {
                    withAnimation(.easeInOut) { includeNote.toggle() }
                } label: {
                    ShareIncludeChipLabel(title: "Note", isOn: includeNote)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(includeNote ? .isSelected : [])
            }
        }
        .padding(.horizontal, 16)
    }

    private func includeChip(_ title: LocalizedStringKey, isOn: Bool, set: @escaping (Bool) -> Void) -> some View {
        Button {
            // The last part on stays on.
            guard !isOn || includedPartCount > 1 else { return }
            withAnimation(.easeInOut) { set(!isOn) }
        } label: {
            ShareIncludeChipLabel(title: title, isOn: isOn)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    /// The translations' chip: filled while either is included, and a menu of the two switches,
    /// which stays open so both can be flipped in one visit.
    private var translationChip: some View {
        Menu {
            // `.automatic`, not the app's padded switch: inside a menu that style draws double-height
            // rows with stray checkmarks.
            Toggle("Saheeh International", isOn: Binding(
                get: { shareSettings.englishSaheeh },
                set: { on in
                    storedCopyEnglishSaheeh = on
                    withAnimation(.easeInOut) { shareSettings = updatedShareSettings(englishSaheeh: on) }
                }
            ))
            .toggleStyle(.automatic)
            .disabled(shareSettings.englishSaheeh && includedPartCount == 1)
            Toggle("Clear Quran (Mustafa Khattab)", isOn: Binding(
                get: { shareSettings.englishMustafa },
                set: { on in
                    storedCopyEnglishMustafa = on
                    withAnimation(.easeInOut) { shareSettings = updatedShareSettings(englishMustafa: on) }
                }
            ))
            .toggleStyle(.automatic)
            .disabled(shareSettings.englishMustafa && includedPartCount == 1)
            // The one in another language, once its reader has chosen it (Quran Settings, Other Languages).
            if let chosen = settings.otherTranslation?.info {
                Toggle(chosen.displayName, isOn: Binding(
                    get: { shareSettings.other },
                    set: { on in
                        storedCopyOther = on
                        withAnimation(.easeInOut) { shareSettings = updatedShareSettings(other: on) }
                    }
                ))
                .toggleStyle(.automatic)
                .disabled(shareSettings.other && includedPartCount == 1)
            }
        } label: {
            ShareIncludeChipLabel(title: "Translation", isOn: shareSettings.anyTranslation, isMenu: true)
        }
        .fixedMenuOrder()
        .modifier(ShareMenuStaysOpen())
    }

    /// The card in the preview slot (`ShareCardPreview`): at its own size where the slot has the
    /// room, scaled to fit where it does not, scrolling where that would leave it unreadable.
    private func cardPreview(_ img: UIImage, in slot: CGSize) -> some View {
        ShareCardPreview(image: img, slot: slot, dimmed: isGeneratingImage) { copyMenu(image: img) }
    }

    /// The text as it will be pasted, on a surface of the sheet's own (it was white on a black
    /// slab, shrunk until it fit).
    private var textPreview: some View {
        Text(shareAttributedText)
            .font(.body)
            .foregroundStyle(.primary)
            .textSelection(.enabled)
            // With a transliteration or a translation in it the preview reads left to
            // right in the Arabic interface too, as the shared text does; Arabic alone
            // follows the interface.
            .leftToRightContent(shareSettings.transliteration || shareSettings.anyTranslation)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .contentSurface(cornerRadius: 22)
            .padding(.horizontal, 16)
            .contextMenu { copyMenu(image: generatedImage) }
            .transition(.opacity)
    }

    private func copyMenu(image: UIImage?) -> some View {
        Group {
            Text("Copy")
                .foregroundStyle(.secondary)

            Button {
                settings.hapticFeedback()
                AppClipboard.copy(shareText)
            } label: { Label("Copy Text", systemImage: "doc.on.doc") }
            if let image {
                Button {
                    settings.hapticFeedback()
                    AppClipboard.copy(image)
                } label: { Label("Copy Image", systemImage: "doc.on.doc.fill") }
            }
        }
    }

    private func animateShare(completion: @escaping () -> Void) {
        withAnimation(.spring(response: 0.2, dampingFraction: 0.7)) {
            isSharing = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            completion()

            withAnimation(.easeOut(duration: 0.18)) {
                isSharing = false
            }
        }
    }

    private func presentShareSheet(with items: [Any]) {
        animateShare {
            didCompleteShare = false
            activityItems = items
            showingActivityView = true
        }
    }



    /// The copy is made or the share went through: the sheet is done, and says so before it closes.
    private func closeAfterSharing() {
        onShared?()
        // A finished action with the sheet on its way out: a natural break for the review prompt
        // (AppReview.swift). The win itself is counted where it happened: a share by `ActivityView`,
        // a copy in `performCopyOrGenerate`.
        AppReviewManager.shared.notePause()
        presentationMode.wrappedValue.dismiss()
    }

    private func performCopyOrGenerate() {
        settings.hapticFeedback()
        // Copying an ayah to take somewhere else is a small win for the review prompt.
        AppReviewManager.shared.bank(.small)

        switch actionMode {
        case .link:
            AppClipboard.copy(shareLink.url.absoluteString)
            closeAfterSharing()
        case .text:
            AppClipboard.copy(shareText)
            closeAfterSharing()
        case .image:
            // Not while a render is in flight: the image on screen then predates the last toggle, and
            // the fresh render below supersedes the one running.
            if !isGeneratingImage, let img = generatedImage {
                AppClipboard.copy(img)
                closeAfterSharing()
            } else {
                generatePreviewImage { img in
                    AppClipboard.copy(img)
                    closeAfterSharing()
                }
            }
        }
    }

    private func performShareOrGenerate() {
        switch actionMode {
        case .link:
            presentShareSheet(with: [AppLinkShareItem(link: shareLink, title: linkTitle)])
        case .text:
            presentShareSheet(with: [shareText])
        case .image:
            // Same rule as Copy: never the dimmed image of a render still running.
            if !isGeneratingImage, let img = generatedImage {
                presentShareSheet(with: [img])
            } else {
                generatePreviewImage { img in
                    presentShareSheet(with: [img])
                }
            }
        }
    }

    private func generatePreviewImage(completion: @escaping (UIImage) -> Void = { _ in }) {
        // A selection past the image limit is text only (see `imageAllowed`); nothing to draw.
        guard imageAllowed else { return }
        // Snapshot EVERY main-actor input on main, before hopping to the render queue: the queue must never
        // read view state (shareSettings, shareQiraah, the note) that a later toggle could be rewriting.
        let snapshot = shareSettings
        // The riwayah the Arabic is READ in (Hafs where the share riwayah does not number the words).
        let qiraahSnapshot = arabicQiraah
        let includeNoteSnapshot = includeNote
        let noteSnapshot = noteText
        let backdropSnapshot = ShareBackdrop(rawValue: storedBackdrop) ?? .classic
        // The RESOLVED ayahs too: resolving them (smart ayah matching) walks QiraahComparison's
        // main-actor alignment cache - an unsynchronized static dictionary the render queue must
        // never touch while the main thread (this sheet's own footer) is reading/populating it.
        let entriesSnapshot = shareEntries
        let generationID = imageGenerationID + 1
        imageGenerationID = generationID
        // The previous image deliberately STAYS visible (dimmed via isGeneratingImage) while this render
        // runs. Nilling it here collapsed the preview to zero height and made the whole sheet jump on
        // every toggle - the "screen jumps back" bug.
        isGeneratingImage = true
        // UIScreen.main is main-thread-only; capture the width here (still on main) for the queue below.
        // Clamped to a phone-like measure: on iPad/Mac the SCREEN is 800-1400pt wide even when the app's
        // window is narrow (Split View, Stage Manager), and an image laid out that wide reads terribly.
        // Every iPhone stays under the clamp, so phone output is unchanged.
        let screenWidth = min(UIScreen.main.bounds.width, ShareAyahRender.maxImageWidth)
        Self.shareImageQueue.async { [self] in
            // Superseded before we even started drawing? Skip the (expensive, tajweed-attributed) render
            // entirely instead of drawing an image only to discard it. main.sync is deadlock-free here:
            // nothing on the main thread ever blocks on this queue. (@State reads are live through SwiftUI's
            // storage, so this sees the CURRENT generation, not a stale copy.)
            let stillCurrent = DispatchQueue.main.sync { self.imageGenerationID == generationID }
            guard stillCurrent else { return }

            let img: UIImage = autoreleasepool {
                self.drawImage(
                    entries: entriesSnapshot,
                    shareSettings: snapshot,
                    qiraah: qiraahSnapshot,
                    includeNote: includeNoteSnapshot,
                    noteText: noteSnapshot,
                    screenWidth: screenWidth,
                    backdrop: backdropSnapshot
                )
            }
            DispatchQueue.main.async {
                guard self.imageGenerationID == generationID else { return }
                // Scoped to the image swap only - an unscoped withAnimation here animated the entire
                // sheet's layout, amplifying the jump.
                withAnimation(.easeInOut(duration: 0.15)) {
                    self.generatedImage = img
                    self.isGeneratingImage = false
                }
                if self.actionMode == .image {
                    self.activityItems = [img]
                }
                completion(img)
            }
        }
    }

    /// Runs on the render queue - the entries are passed in as main-thread snapshots, never resolved
    /// here (resolution touches the main-actor alignment cache).
    private func drawImage(entries: [ShareAyahEntry], shareSettings: ShareSettings, qiraah shareQiraah: String, includeNote: Bool, noteText: String?, screenWidth: CGFloat, backdrop: ShareBackdrop) -> UIImage {
        guard !entries.isEmpty else { return UIImage() }
        return Self.composeCard(entries: entries, shareSettings: shareSettings,
                                settings: settings, qiraah: shareQiraah, includeNote: includeNote, noteText: noteText,
                                screenWidth: screenWidth, backdrop: backdrop)
    }

    /// The editorial backdrop's watermark: the shared Arabic, marks stripped, in the chosen face,
    /// sized down for long ayahs. Nil for every other design.
    static func backdropWatermark(backdrop: ShareBackdrop, surah: Surah, ayah: Ayah, tail: [Ayah] = [], shareSettings: ShareSettings,
                                  qiraah: String?, fontName: String, width: CGFloat, color: UIColor) -> NSAttributedString? {
        guard backdrop == .editorial, shareSettings.arabic else { return nil }
        let plain = shareArabicText(surah: surah, ayah: ayah, cleanArabic: true, hideArabicDots: false, qiraahOverride: qiraah, tail: tail)
        let words = max(1, plain.split(whereSeparator: { $0.isWhitespace }).count)
        let scale = min(1, max(0.46, 30 / CGFloat(words)))
        let size = max(26, (width * 0.18 * scale).rounded())
        let font = UIFont(name: fontName, size: size) ?? UIFont.systemFont(ofSize: size)
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        style.lineHeightMultiple = 1.2
        return NSAttributedString(string: plain, attributes: [.font: font, .foregroundColor: color, .paragraphStyle: style])
    }
}

// MARK: - Copy Ayah (matches Share sheet: image or text per stored preference)
extension ShareAyahSheet {
    private static let copyActionModeKey = "shareAyahLastActionMode"

    private static let shareIncludeRiwayahKey = "shareIncludeRiwayah"

    /// Whether the sheet opens at full height. It does when it opens on the card, which is drawn at
    /// its real size and needs the room (at the medium detent it was a thumbnail a third of its
    /// size), and for a selection long enough that its preview scrolls. Text and Link fit the
    /// medium detent, and the full height is a drag away either way.
    static func opensLarge(ayahCount: Int = 1) -> Bool {
        if ayahCount > 3 { return true }
        let raw = UserDefaults.standard.string(forKey: copyActionModeKey) ?? ActionMode.image.rawValue
        return ActionMode.restored(raw) == .image
    }

    /// What "Copy Ayah" copies right now ("as image" / "as text"). The actions sheet showed it as a
    /// caption under a half-width row until 2026-09-22; that row is a grid tile now, and the tile
    /// keeps the canonical title ("Copy Ayah", see `ayah-menu-parity-and-search-paint`) with no room
    /// for a caption, so nothing reads this at the moment. Kept because the mode itself still exists
    /// and the share sheet's own copy of this label is the only other place that says which it is.
    static var copyModeLabel: String {
        let raw = UserDefaults.standard.string(forKey: copyActionModeKey) ?? ActionMode.image.rawValue
        return (ActionMode(rawValue: raw) ?? .image) == .image ? String(localized: "as image") : String(localized: "as text")
    }

    /// - Parameter mode: what to put on the pasteboard. Nil follows the share sheet's remembered
    ///   choice, which is what a single "Copy" action wants. The mushaf's actions sheet offers Copy
    ///   Text and Copy Image as separate tiles and passes the mode outright, so what you tap is what
    ///   you get rather than whatever you last shared as.
    ///
    /// Never the reader's own note (Abu, 2026-12-25): a note is private, and it went out with every copy of a
    /// noted ayah, unasked. The share sheet's Note chip adds it where it is wanted.
    static func copyAyahToPasteboard(surahNumber: Int, ayahNumber: Int, settings: Settings,
                                     quranData: QuranData, mode: ActionMode? = nil) {
        // Resolved as the sheet and Copy from Select Ayahs resolve it, so a copy is what Share would have shared: the
        // whole of an ayah the riwayah splits, and the English of every Hafs ayah it joins.
        let qiraah = Settings.normalizeLegacyRiwayahTag(settings.displayQiraah)
        let smartMatching = UserDefaults.standard.object(forKey: qiraahSmartComparisonKey) as? Bool ?? true
        let entries = ShareAyahResolver(shareQiraah: qiraah, originQiraah: qiraah, smartMatching: smartMatching, quranData: quranData)
            .entries([HighlightedAyahRef(surahID: surahNumber, ayahID: ayahNumber)])
        guard let entry = entries.first else { return }
        // Same rule as the sheet: a non-Hafs reading riwayah always names itself; Hafs follows the saved
        // preference (off by default).
        let includeRiwayah = settings.showQiraahDetails
            && (Settings.isNonHafsQiraah(settings.displayQiraah) || UserDefaults.standard.bool(forKey: shareIncludeRiwayahKey))
        let shareFont = UserDefaults.standard.string(forKey: "shareArabicFont") ?? ""
        let shareSettings = ShareSettings(
            arabic: settings.copyAyahArabic,
            transliteration: settings.copyAyahTransliteration,
            englishSaheeh: settings.copyAyahEnglishSaheeh,
            englishMustafa: settings.copyAyahEnglishMustafa,
            other: settings.copyAyahOtherTranslation && settings.otherTranslation != nil,
            includeQiraah: includeRiwayah,
            shareArabicFont: Settings.normalizedArabicFontName(shareFont.isEmpty ? settings.fontArabic : shareFont),
            cleanArabic: settings.cleanArabicText,
            hideArabicDots: settings.removeArabicDots,
            showTajweed: settings.showTajweedColors
        ).carryingWords
        let actionMode: ActionMode = mode ?? {
            let raw = UserDefaults.standard.string(forKey: copyActionModeKey) ?? ActionMode.image.rawValue
            return ActionMode.restored(raw)
        }()

        switch actionMode {
        case .link:
            let linked = QiraahComparison.hafsSpan(forReader: ayahNumber, surahID: surahNumber).lowerBound
            AppClipboard.copy(AppLink.ayah(surah: surahNumber, ayah: linked).url.absoluteString, countsForReview: true)
        case .text:
            let text = entry.hafsAyahs.count > 1
                ? multiShareText(entries: entries, shareSettings: shareSettings, settings: settings,
                                 includeRiwayah: includeRiwayah, riwayahTag: qiraah)
                : buildShareText(entry: entry, shareSettings: shareSettings, settings: settings)
            AppClipboard.copy(text, countsForReview: true)
        case .image:
            // UIScreen.main is main-thread-only; capture the width here (still on main) for the queue below.
            // Same phone-like clamp as the share-sheet render - see `ShareAyahRender.maxImageWidth`.
            let screenWidth = min(UIScreen.main.bounds.width, ShareAyahRender.maxImageWidth)
            DispatchQueue.global(qos: .userInitiated).async {
                // The remembered backdrop (the share sheet's chips), so Copy Image matches the last share.
                let img = composeCard(entries: entries, shareSettings: shareSettings, settings: settings, qiraah: qiraah,
                                      includeNote: false, noteText: nil, screenWidth: screenWidth,
                                      backdrop: .stored)
                DispatchQueue.main.async {
                    AppClipboard.copy(img, countsForReview: true)
                }
            }
        }
    }

    /// Copy from the Select Ayahs bar: what the bar's Share would have shared, straight to the
    /// pasteboard, as Copy Ayah does for one (Abu, 2026-11-29: "Copy button for select should do
    /// something similar that select ayahs and share does"). One card of every selected ayah or their
    /// text, by the share sheet's remembered choice and its copy switches (which parts, the face, the
    /// riwayah line); over `imageAyahLimit` ayahs, text, as the sheet forces. It copied a fixed plain
    /// text of its own until then, whatever the share sheet had been set to.
    static func copyAyahsToPasteboard(refs: [HighlightedAyahRef], settings: Settings, quranData: QuranData) {
        let sorted = refs.sorted { ($0.surahID, $0.ayahID) < ($1.surahID, $1.ayahID) }
        guard let first = sorted.first else { return }
        if sorted.count == 1 {
            copyAyahToPasteboard(surahNumber: first.surahID, ayahNumber: first.ayahID, settings: settings, quranData: quranData)
            return
        }
        let qiraah = Settings.normalizeLegacyRiwayahTag(settings.displayQiraah)
        let smartMatching = UserDefaults.standard.object(forKey: qiraahSmartComparisonKey) as? Bool ?? true
        let entries = ShareAyahResolver(shareQiraah: qiraah, originQiraah: qiraah, smartMatching: smartMatching,
                                        quranData: quranData).entries(sorted)
        guard !entries.isEmpty else { return }
        // The sheet's rule for the riwayah line: a non-Hafs riwayah names itself, Hafs follows the
        // saved preference (off by default).
        let includeRiwayah = settings.showQiraahDetails
            && (Settings.isNonHafsQiraah(settings.displayQiraah) || UserDefaults.standard.bool(forKey: shareIncludeRiwayahKey))
        let shareFont = UserDefaults.standard.string(forKey: "shareArabicFont") ?? ""
        let shareSettings = ShareSettings(
            arabic: settings.copyAyahArabic,
            transliteration: settings.copyAyahTransliteration,
            englishSaheeh: settings.copyAyahEnglishSaheeh,
            englishMustafa: settings.copyAyahEnglishMustafa,
            other: settings.copyAyahOtherTranslation && settings.otherTranslation != nil,
            includeQiraah: includeRiwayah,
            shareArabicFont: Settings.normalizedArabicFontName(shareFont.isEmpty ? settings.fontArabic : shareFont),
            cleanArabic: settings.cleanArabicText,
            hideArabicDots: settings.removeArabicDots,
            showTajweed: settings.showTajweedColors
        ).carryingWords
        let remembered = ActionMode.restored(UserDefaults.standard.string(forKey: copyActionModeKey) ?? ActionMode.image.rawValue)
        let asImage = remembered == .image && sorted.count <= imageAyahLimit
        guard asImage else {
            AppClipboard.copy(multiShareText(entries: entries, shareSettings: shareSettings, settings: settings,
                                                         includeRiwayah: includeRiwayah, riwayahTag: entries[0].arabicQiraah), countsForReview: true)
            return
        }
        let screenWidth = min(UIScreen.main.bounds.width, ShareAyahRender.maxImageWidth)
        DispatchQueue.global(qos: .userInitiated).async {
            let image = composeCard(entries: entries, shareSettings: shareSettings, settings: settings, qiraah: qiraah,
                                    includeNote: false, noteText: nil, screenWidth: screenWidth, backdrop: .stored)
            DispatchQueue.main.async {
                AppClipboard.copy(image, countsForReview: true)
            }
        }
    }

    private static func combinedName(translit: String, english: String) -> String {
        if translit.isEmpty { return english }
        if english.isEmpty { return translit }
        return "\(translit) | \(english)"
    }

    private static func effectiveCleanArabic(_ shareSettings: ShareSettings) -> Bool {
        shareSettings.cleanArabic
    }

    private static func effectiveHideArabicDots(_ shareSettings: ShareSettings) -> Bool {
        shareSettings.hideArabicDots
    }

    /// The text of one ayah that is one ayah by the Hafs count too, whose English it carries.
    private static func buildShareText(entry: ShareAyahEntry, shareSettings: ShareSettings, settings: Settings) -> String {
        let surah = entry.surah, ayah = entry.ayah, hafsAyah = entry.hafsAyahs[0]
        var s = ""
        func sepIfNeeded() { if !s.isEmpty { s += "\n\n" } }
        func appendBlock(label: String?, text: String?) {
            guard let text = text, !text.isEmpty else { return }
            sepIfNeeded()
            if let label = label, !label.isEmpty { s += "\(label)\n" }
            s += text
        }
        if shareSettings.arabic {
            let header: String? = settings.showAyahInformation ? "[\(Settings.shared.cleanedQuranArabic(surah.nameArabic)) \(surah.idArabic):\(ayah.idArabic)]" : nil
            let arabicText = Self.shareArabicText(
                surah: surah,
                ayah: ayah,
                cleanArabic: effectiveCleanArabic(shareSettings),
                hideArabicDots: effectiveHideArabicDots(shareSettings),
                qiraahOverride: entry.arabicQiraah,
                tail: entry.tail
            )
            appendBlock(label: header, text: settings.showAyahInformation ? arabicText : "\(arabicText) \(AyahNumberGlue.number(ayah.id))")
        }
        if shareSettings.transliteration {
            let trLabelName = !shareSettings.anyTranslation ? combinedName(translit: surah.nameTransliteration, english: surah.nameEnglish) : surah.nameTransliteration
            let header: String? = settings.showAyahInformation ? "[\(trLabelName) \(surah.id):\(hafsAyah.id)]" : nil
            appendBlock(label: header, text: settings.showAyahInformation ? hafsAyah.textTransliteration : "\(hafsAyah.textTransliteration) (\(hafsAyah.id))")
        }
        if shareSettings.anyTranslation {
            let headerName = (!shareSettings.transliteration) ? combinedName(translit: surah.nameTransliteration, english: surah.nameEnglish) : surah.nameEnglish
            sepIfNeeded()
            if settings.showAyahInformation { s += "[\(headerName) \(surah.id):\(hafsAyah.id)]\n" }
            s += translationBlocks(of: hafsAyah, surah: surah.id, shareSettings: shareSettings, settings: settings)
        }
        if shareSettings.includeQiraah {
            let lines = riwayahLines(settings.displayQiraah)
            appendBlock(label: nil, text: lines.riwayah + (lines.beta.map { "\n" + $0 } ?? ""))
        }
        if settings.showSurahInformation {
            if shareSettings.includeQiraah, !s.isEmpty { s += "\n" } else { sepIfNeeded() }
            s += "\(surah.ayahCountLabel(for: shareSettings.arabic ? entry.arabicQiraah : nil)) · \(surah.pageCountLabel) · \(surah.type.capitalized.localizedDisplay)"
        }
        return s
    }

    /// THE share card: the share sheet's preview and share, and Copy Image from the actions sheet.
    /// One composer, so the two can never disagree about a header, an ink or the tajweed base color
    /// (the copy path was a second, drifting copy until 2026-09-29: tajweed's plain letters took the
    /// translation's white on the Nature card and its Arabic header lost the accent).
    /// `hafsAyah` carries the transliteration and translations (the sheet's smart matching); `qiraah`
    /// is the riwayah the Arabic, its face and the riwayah line follow; `arabicTail` the rest of a split
    /// ayah (the sheet's `arabicSplitTail`, resolved on main). Safe off the main thread.
    static func composeCard(surah: Surah, ayah: Ayah, hafsAyah: Ayah, arabicTail: [Ayah] = [], shareSettings: ShareSettings, settings: Settings,
                            qiraah: String, includeNote: Bool, noteText: String?, screenWidth: CGFloat,
                            backdrop: ShareBackdrop) -> UIImage {
        composeCard(entries: [ShareAyahEntry(surah: surah, ayah: ayah, hafsAyahs: [hafsAyah], tail: arabicTail, arabicQiraah: qiraah)],
                    shareSettings: shareSettings, settings: settings, qiraah: qiraah, includeNote: includeNote,
                    noteText: noteText, screenWidth: screenWidth, backdrop: backdrop)
    }

    /// The card of one ayah or of several (the reader's Select Ayahs bar), laid out as a quote
    /// rather than a transcript (2026-11-30): the Arabic is the headline, centered and sized by its
    /// length; a small Arabic reference crowns it; a diamond rule parts it from the translation;
    /// and ONE citation under the translation carries what three bracketed headers and the
    /// "- Translator" lines used to repeat. Several ayahs are drawn per surah as one Arabic passage
    /// with the ayah numbers inline, the way a mushaf line reads, then the transliteration and the
    /// translations as numbered lines. `qiraah` is the riwayah the face and the riwayah line
    /// follow; each entry carries the riwayah its own Arabic is read in.
    ///
    /// The card is a column of pieces (`ShareCardPiece`), each measured and drawn on its own by the
    /// composer the hadith and Name cards share (`ShareCardComposer`), so a rule or an ornament can
    /// sit between two runs of words; it was one attributed string until then.
    static func composeCard(entries: [ShareAyahEntry], shareSettings: ShareSettings, settings: Settings,
                            qiraah: String, includeNote: Bool, noteText: String?, screenWidth: CGFloat,
                            backdrop: ShareBackdrop) -> UIImage {
        let first = entries[0]
        let groups = Self.surahGroups(entries)
        let single = entries.count == 1
        // Its English is one ayah's too: a riwayah can read as one what is two or more by the Hafs count, and then the
        // English is numbered lines, as several ayahs' is.
        let singleLatin = single && first.hafsAyahs.count == 1
        let showsInfo = settings.showAyahInformation
        let translations = shareSettings.translations(settings)
        let anyLatin = shareSettings.transliteration || !translations.isEmpty

        // --- The column
        let iPhoneCanvasCap: CGFloat = 500
        let maxWidth = min(screenWidth - 50, iPhoneCanvasCap)

        // --- The backdrop's inks: the classic card keeps the reader's accent, the designs carry
        // their own. The accent is dynamic (4.5:1 in each appearance), so it is resolved for the
        // card's ground, not the phone's: the light variant is the dark one, made for white.
        let palette = backdrop.palette
        let accent = ShareInk.readable(palette.accent ?? settings.accentColor.color.uiColor,
                                       on: palette.ground, dark: palette.isDark, minimum: 4.5)

        // --- The Arabic, resolved first: how much of it there is sets how large it is drawn.
        let arabicTexts: [String] = shareSettings.arabic ? entries.map { entry in
            Self.shareArabicText(
                surah: entry.surah,
                ayah: entry.ayah,
                cleanArabic: effectiveCleanArabic(shareSettings),
                hideArabicDots: effectiveHideArabicDots(shareSettings),
                qiraahOverride: entry.arabicQiraah,
                tail: entry.tail
            )
        } : []
        let arabicWords = arabicTexts.reduce(0) { $0 + $1.split(whereSeparator: { $0.isWhitespace }).count }

        // --- Faces. Rounded, to match the app's system-font design (the `fontDesign` environment
        // does not reach this UIKit-drawn image, so the design is asked for explicitly).
        let base = UIFont.preferredFont(forTextStyle: .body).pointSize
        let bodyFont = UIFont.roundedSystemFont(ofSize: base)
        let selectedArabicFontName = shareSettings.shareArabicFont.isEmpty ? settings.fontArabic : shareSettings.shareArabicFont
        let arabicFontName = Settings.quranArabicFontName(selectedFontName: selectedArabicFontName, qiraah: qiraah, style: settings.arabicScriptStyle)
        // Dots-hidden text renders in the chosen face too (the ttfs carry real dotless glyphs now).
        // The "Basic" sentinel has no real UIFont: it falls back to the ROUNDED system face at the
        // same Arabic scale.
        let arabicSize = (base * arabicCardScale(words: arabicWords)).rounded()
        let arabicFont = UIFont(name: arabicFontName, size: arabicSize) ?? UIFont.roundedSystemFont(ofSize: arabicSize)
        // The ayah number's ring is the Uthmani face's, whatever face the words are in.
        let arabicNumberFont = UIFont(name: Settings.hafsUthmaniFontName, size: arabicSize) ?? arabicFont
        let headingSize = (base * 1.12).rounded()
        let headingFont = UIFont(name: arabicFontName, size: headingSize) ?? UIFont.roundedSystemFont(ofSize: headingSize, weight: .semibold)
        // Digits in the Uthmani face are ayah rings, so the reference's numbers take the system's.
        let headingNumberFont = UIFont.roundedSystemFont(ofSize: (base * 0.82).rounded(), weight: .semibold)
        let transliterationFont = UIFont.roundedSystemFont(ofSize: (base * 0.94).rounded())
        let citationFont = UIFont.roundedSystemFont(ofSize: (base * 0.94).rounded(), weight: .semibold)
        let kickerFont = UIFont.roundedSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .caption2).pointSize, weight: .semibold)
        let captionFont = UIFont.roundedSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .caption1).pointSize)

        // --- Paragraphs
        func paragraph(_ alignment: NSTextAlignment, _ direction: NSWritingDirection = .natural,
                       lineSpacing: CGFloat = 0, paragraphSpacing: CGFloat = 0) -> NSParagraphStyle {
            let style = NSMutableParagraphStyle()
            style.alignment = alignment
            style.baseWritingDirection = direction
            style.lineSpacing = lineSpacing
            style.paragraphSpacing = paragraphSpacing
            return style
        }
        // One ayah's translation reads as a quote, centered under the Arabic, until it is long
        // enough to be a paragraph (about seven lines): then, and for the numbered lines of
        // several ayahs, it is set left, where the eye can find the next line.
        let longestLatin = entries.map { entry in
            entry.hafsAyahs.map { hafsAyah in
                max(shareSettings.transliteration ? hafsAyah.textTransliteration.count : 0,
                    translations.map { $0.text(entry.surah.id, hafsAyah).count }.max() ?? 0)
            }.max() ?? 0
        }.max() ?? 0
        let centersLatin = singleLatin && longestLatin <= 280 && (noteText.map { !includeNote || $0.count <= 280 } ?? true)
        let latinAlignment: NSTextAlignment = centersLatin ? .center : .left
        let arabicParagraph = paragraph(.center, .rightToLeft, lineSpacing: (arabicSize * 0.1).rounded())
        // An explicit left-to-right paragraph: the natural one resolves to the right edge when the
        // interface is Arabic.
        let latinParagraph = paragraph(latinAlignment, .leftToRight, lineSpacing: 3, paragraphSpacing: singleLatin ? 0 : 6)
        let labelParagraph = paragraph(latinAlignment, .leftToRight)
        let centerParagraph = paragraph(.center)

        // --- Attributes
        var bodyAttr: [NSAttributedString.Key: Any] = [.font: bodyFont, .foregroundColor: palette.text, .paragraphStyle: latinParagraph]
        var transliterationAttr: [NSAttributedString.Key: Any] = [.font: transliterationFont, .foregroundColor: palette.text.withAlphaComponent(0.8), .paragraphStyle: latinParagraph]
        if palette.textShadow {
            // Lines over scenery carry a soft shadow so they read on the sea.
            let shadow = NSShadow()
            shadow.shadowOffset = CGSize(width: 0, height: 1)
            shadow.shadowBlurRadius = 8
            shadow.shadowColor = UIColor(white: 0, alpha: 0.55)
            bodyAttr[.shadow] = shadow
            transliterationAttr[.shadow] = shadow
        }
        let arAttr: [NSAttributedString.Key: Any] = [.font: arabicFont, .foregroundColor: palette.arabic, .paragraphStyle: arabicParagraph]
        let arNumberAttr: [NSAttributedString.Key: Any] = [.font: arabicNumberFont, .foregroundColor: palette.arabic, .paragraphStyle: arabicParagraph]
        let headingParagraph = paragraph(.center, .rightToLeft)
        let headingNameAttr: [NSAttributedString.Key: Any] = [.font: headingFont, .foregroundColor: accent, .paragraphStyle: headingParagraph]
        let headingNumberAttr: [NSAttributedString.Key: Any] = [.font: headingNumberFont, .foregroundColor: accent, .paragraphStyle: headingParagraph]
        let labelAttr: [NSAttributedString.Key: Any] = [.font: citationFont, .foregroundColor: accent, .paragraphStyle: labelParagraph]
        let citationAttr: [NSAttributedString.Key: Any] = [.font: citationFont, .foregroundColor: accent, .paragraphStyle: centerParagraph]
        let captionAttr: [NSAttributedString.Key: Any] = [.font: captionFont, .foregroundColor: palette.caption, .paragraphStyle: centerParagraph]

        // --- The pieces, top to bottom
        var pieces: [ShareCardPiece] = []
        func add(_ kind: ShareCardPiece.Kind, gap: CGFloat) {
            pieces.append(ShareCardPiece(kind: kind, gapAbove: pieces.isEmpty ? 0 : gap))
        }
        /// Words on the card, every run on the card's ground at 3:1 or better: the tajweed colors
        /// (made for the reader's white or black page) and any custom ones, which the designs' own
        /// inks already clear.
        func addText(_ text: NSAttributedString, gap: CGFloat) {
            let inked = NSMutableAttributedString(attributedString: text)
            ShareInk.enforce(inked, palette: palette, minimum: 3)
            add(.text(inked), gap: gap)
        }
        func words(_ string: String, _ attributes: [NSAttributedString.Key: Any], highlightAllah: Bool = true) -> NSAttributedString {
            Self.allahHighlightedAttributedString(string, attributes: attributes,
                                                  enabled: highlightAllah && settings.highlightAllahNames, color: palette.allah)
        }
        /// A small label over what it names (a translator, the note). Spaced capitals in the Latin
        /// script only: tracking pulls joined Arabic letters apart.
        func kicker(_ string: String) -> NSAttributedString {
            let latin = string.unicodeScalars.allSatisfy { $0.value < 0x250 }
            var attributes: [NSAttributedString.Key: Any] = [.font: kickerFont, .foregroundColor: palette.caption, .paragraphStyle: labelParagraph]
            if latin { attributes[.kern] = 0.9 }
            return NSAttributedString(string: latin ? string.uppercased() : string, attributes: attributes)
        }
        /// "2:255" for one ayah, "2:1-5" for a run.
        func reference(_ group: (surah: Surah, entries: [ShareAyahEntry])) -> String {
            "\(group.surah.id):\(Self.referenceLabel(ayahIDs: group.entries.flatMap(\.hafsAyahs).map(\.id)))"
        }
        func latinName(_ surah: Surah) -> String {
            surah.nameTransliteration.isEmpty ? surah.nameEnglish : surah.nameTransliteration
        }

        // The Arabic: per surah, its reference between two flanks, then the words. One ayah under
        // its reference needs no number of its own; otherwise each ayah ends in its ring.
        if shareSettings.arabic {
            var index = 0
            for group in groups {
                if showsInfo {
                    let heading = NSMutableAttributedString(
                        string: "\(Settings.shared.cleanedQuranArabic(group.surah.nameArabic)) ", attributes: headingNameAttr)
                    heading.append(NSAttributedString(
                        string: "\(group.surah.idArabic):\(Self.referenceLabel(ayahIDs: group.entries.map { $0.ayah.id }, arabicDigits: true))",
                        attributes: headingNumberAttr))
                    add(.heading(heading), gap: 28)
                }
                let passage = NSMutableAttributedString()
                for entry in group.entries {
                    if passage.length > 0 { passage.append(NSAttributedString(string: " ", attributes: arAttr)) }
                    if let tajweedText = Self.shareArabicImageAttributedText(
                        surah: group.surah,
                        ayah: entry.ayah,
                        shareSettings: shareSettings,
                        settings: settings,
                        qiraah: entry.arabicQiraah,
                        font: arabicFont,
                        paragraphStyle: arabicParagraph,
                        textColor: palette.arabic,
                        allahColor: palette.allah
                    ) {
                        passage.append(tajweedText)
                    } else {
                        passage.append(words(arabicTexts[index], arAttr))
                    }
                    if !(single && showsInfo) {
                        // Glued to the ayah's last word: the card never opens a line with a number.
                        passage.append(NSAttributedString(string: AyahNumberGlue.suffix(AyahNumberGlue.number(entry.ayah.id)), attributes: arNumberAttr))
                    }
                    index += 1
                }
                addText(passage, gap: showsInfo ? 10 : 28)
            }
        }

        // The transliteration (always offered; the text itself follows Hafs numbering).
        if shareSettings.transliteration {
            for group in groups {
                var gap: CGFloat = 16
                if showsInfo, groups.count > 1 {
                    addText(NSAttributedString(string: "\(latinName(group.surah)) \(reference(group))", attributes: labelAttr), gap: 20)
                    gap = 5
                }
                let alone = first.hafsAyahs[0]
                let lines: String = singleLatin
                    ? (showsInfo ? alone.textTransliteration : "\(alone.textTransliteration) (\(alone.id))")
                    : group.entries.flatMap(\.hafsAyahs).map { "\($0.id). \($0.textTransliteration)" }.joined(separator: "\n")
                addText(words(lines, transliterationAttr), gap: gap)
            }
        }

        // The translations, parted from what is recited by the rule. A translator is named over
        // its lines only where the citation cannot name it: two translations, or several surahs.
        if !translations.isEmpty {
            if !pieces.isEmpty { add(.rule, gap: 18) }
            // Urdu, Persian and their kin: set from the right, like the Arabic over them.
            let rightToLeftParagraph = paragraph(centersLatin ? .center : .right, .rightToLeft, lineSpacing: 3,
                                                 paragraphSpacing: singleLatin ? 0 : 6)
            for group in groups {
                var gap: CGFloat = 18
                if showsInfo, groups.count > 1 {
                    addText(NSAttributedString(string: "\(latinName(group.surah)) \(reference(group))", attributes: labelAttr), gap: gap)
                    gap = 6
                }
                for translation in translations {
                    if showsInfo, translations.count > 1 || groups.count > 1 {
                        addText(kicker(translation.name), gap: gap)
                        gap = 5
                    }
                    let lines: String = singleLatin
                        ? translation.alone(surah: first.surah.id, ayah: first.hafsAyahs[0], numbered: !showsInfo)
                        : group.entries.flatMap(\.hafsAyahs).map { translation.numbered(surah: group.surah.id, ayah: $0) }.joined(separator: "\n")
                    var attributes = bodyAttr
                    if translation.isRightToLeft { attributes[.paragraphStyle] = rightToLeftParagraph }
                    addText(words(lines, attributes), gap: gap)
                    gap = 18
                }
            }
        }

        // A note belongs to one ayah: a card of several is given none.
        if includeNote, let note = noteText {
            addText(kicker(String(localized: "Note")), gap: 18)
            addText(words(note, bodyAttr), gap: 5)
        }

        // The citation: where the words are from, once, under them. Several surahs name
        // themselves over their own lines instead.
        var hasCitation = false
        if showsInfo, anyLatin, groups.count == 1 {
            let group = groups[0]
            addText(NSAttributedString(string: "\(latinName(group.surah)) \(reference(group))", attributes: citationAttr), gap: 20)
            var details: [String] = []
            if !group.surah.nameEnglish.isEmpty, group.surah.nameEnglish != latinName(group.surah) { details.append(group.surah.nameEnglish) }
            if translations.count == 1 { details.append(translations[0].name) }
            if !details.isEmpty {
                addText(NSAttributedString(string: details.joined(separator: "  ·  "), attributes: captionAttr), gap: 3)
            }
            hasCitation = true
        }
        if shareSettings.includeQiraah {
            let lines = Self.riwayahLines(qiraah)
            addText(NSAttributedString(string: lines.riwayah, attributes: captionAttr), gap: hasCitation ? 8 : 20)
            if let beta = lines.beta {
                // In the accent, so it reads as a warning and not as another line of the citation.
                var betaAttr = captionAttr
                betaAttr[.foregroundColor] = accent
                addText(NSAttributedString(string: "⚠︎ " + beta, attributes: betaAttr), gap: 3)
            }
            hasCitation = true
        }
        // The surah line names ONE surah; a selection that crossed into the next says nothing here.
        if settings.showSurahInformation, groups.count == 1 {
            let only = groups[0].surah
            addText(NSAttributedString(
                string: "\(only.ayahCountLabel(for: shareSettings.arabic ? entries[0].arabicQiraah : nil)) · \(only.pageCountLabel) · \(only.type.capitalized.localizedDisplay)",
                attributes: captionAttr), gap: hasCitation ? 4 : 20)
        }

        // The riwayah's chain to the Prophet ﷺ: its imam's branch of the tree of the ten, the riwayah
        // straight down the middle and its twin beside it (Abu, 2026-12-01: "would be fire if I could
        // also share qiraah chains").
        if settings.showQiraahDetails, shareSettings.includeChain {
            let teacher = Settings.Riwayah.option(for: qiraah).teacher
            let layout = QiraatTreeLayout(tree: QiraatTree(masters: [teacher], highlighting: qiraah))
            let type = ShareChainType(arabicFontName: settings.islamArabicFace.fontName)
            let drawing = ShareChainDrawing.qiraat(layout)
            if !drawing.isEmpty {
                addText(ShareCardComposer.kicker(String(localized: "Chain to the Prophet ﷺ"), color: palette.caption, paragraph: centerParagraph), gap: 26)
                add(.diagram(drawing.diagram(inks: ShareCardInks(palette: palette, accent: accent), type: type, minimumScale: 0.8)), gap: 14)
            }
        }

        // The editorial card's watermark: the ayah itself, faint and large, behind the words.
        let watermark = Self.backdropWatermark(backdrop: backdrop, surah: first.surah, ayah: first.ayah, tail: first.tail, shareSettings: shareSettings,
                                               qiraah: qiraah, fontName: arabicFontName, width: maxWidth, color: palette.arabic)
        // Measured, painted and signed by the composer every share card shares (ShareCard.swift).
        return ShareCardComposer.render(pieces: pieces, backdrop: backdrop, inks: ShareCardInks(palette: palette, accent: accent),
                                        width: maxWidth, watermark: watermark)
    }

    /// How large the card's Arabic is drawn, as a multiple of the body size: a short ayah is the
    /// card's headline, a long passage settles toward reading size.
    static func arabicCardScale(words: Int) -> CGFloat {
        switch words {
        case ..<10: return 1.8
        case ..<22: return 1.6
        case ..<46: return 1.42
        default: return 1.26
        }
    }

    // MARK: Several ayahs

    /// The entries grouped by surah, in order: a selection that crossed a surah boundary (page mode)
    /// gets one passage and one set of headers per surah.
    static func surahGroups(_ entries: [ShareAyahEntry]) -> [(surah: Surah, entries: [ShareAyahEntry])] {
        var groups: [(surah: Surah, entries: [ShareAyahEntry])] = []
        for entry in entries {
            if let last = groups.indices.last, groups[last].surah.id == entry.surah.id {
                groups[last].entries.append(entry)
            } else {
                groups.append((surah: entry.surah, entries: [entry]))
            }
        }
        return groups
    }

    /// "1-5" for a run of ayahs, "1, 3, 7-9" otherwise; Arabic-Indic digits (and the Arabic comma)
    /// for the Arabic header. Duplicates fold, order is numeric.
    static func referenceLabel(ayahIDs: [Int], arabicDigits: Bool = false) -> String {
        let ids = Array(Set(ayahIDs)).sorted()
        var runs: [String] = []
        var index = 0
        while index < ids.count {
            var end = index
            while end + 1 < ids.count, ids[end + 1] == ids[end] + 1 { end += 1 }
            let from = arabicDigits ? arabicNumberString(from: ids[index]) : String(ids[index])
            let to = arabicDigits ? arabicNumberString(from: ids[end]) : String(ids[end])
            runs.append(end > index ? "\(from)-\(to)" : from)
            index = end + 1
        }
        return runs.joined(separator: arabicDigits ? "، " : ", ")
    }

    /// The text of several ayahs (the Select Ayahs bar's share in text mode): the card's sections in
    /// plain text. `includeRiwayah` is already gated on `showQiraahDetails`, as the single text is.
    static func multiShareText(entries: [ShareAyahEntry], shareSettings: ShareSettings, settings: Settings,
                               includeRiwayah: Bool, riwayahTag: String, note: String? = nil) -> String {
        var s = ""
        func sepIfNeeded() { if !s.isEmpty { s += "\n\n" } }
        let groups = surahGroups(entries)

        if shareSettings.arabic {
            for group in groups {
                sepIfNeeded()
                if settings.showAyahInformation {
                    s += "[\(Settings.shared.cleanedQuranArabic(group.surah.nameArabic)) \(group.surah.idArabic):\(referenceLabel(ayahIDs: group.entries.map { $0.ayah.id }, arabicDigits: true))]\n"
                }
                s += group.entries.map { entry in
                    shareArabicText(surah: group.surah, ayah: entry.ayah,
                                    cleanArabic: effectiveCleanArabic(shareSettings),
                                    hideArabicDots: effectiveHideArabicDots(shareSettings),
                                    qiraahOverride: entry.arabicQiraah, tail: entry.tail) + " \(AyahNumberGlue.number(entry.ayah.id))"
                }.joined(separator: " ")
            }
        }

        if shareSettings.transliteration {
            for group in groups {
                sepIfNeeded()
                let name = !shareSettings.anyTranslation
                    ? combinedName(translit: group.surah.nameTransliteration, english: group.surah.nameEnglish)
                    : group.surah.nameTransliteration
                if settings.showAyahInformation {
                    s += "[\(name) \(group.surah.id):\(referenceLabel(ayahIDs: group.entries.flatMap(\.hafsAyahs).map(\.id)))]\n"
                }
                s += group.entries.flatMap(\.hafsAyahs).map { "\($0.id). \($0.textTransliteration)" }.joined(separator: "\n")
            }
        }

        if shareSettings.anyTranslation {
            for group in groups {
                sepIfNeeded()
                let name = (!shareSettings.transliteration)
                    ? combinedName(translit: group.surah.nameTransliteration, english: group.surah.nameEnglish)
                    : group.surah.nameEnglish
                if settings.showAyahInformation {
                    s += "[\(name) \(group.surah.id):\(referenceLabel(ayahIDs: group.entries.flatMap(\.hafsAyahs).map(\.id)))]\n"
                }
                s += shareSettings.translations(settings).map { translation in
                    (settings.showAyahInformation ? "- \(translation.label)\n" : "")
                        + group.entries.flatMap(\.hafsAyahs).map { translation.numbered(surah: group.surah.id, ayah: $0) }.joined(separator: "\n")
                }.joined(separator: "\n\n")
            }
        }

        if let note {
            sepIfNeeded()
            s += String(localized: "Note") + "\n" + note
        }

        if includeRiwayah {
            sepIfNeeded()
            let lines = riwayahLines(riwayahTag)
            s += lines.riwayah + (lines.beta.map { "\n" + $0 } ?? "")
        }
        if settings.showQiraahDetails && shareSettings.includeChain {
            sepIfNeeded()
            s += chainLine(riwayahTag)
        }
        if settings.showSurahInformation, groups.count == 1 {
            let only = groups[0].surah
            if includeRiwayah, !s.isEmpty { s += "\n" } else { sepIfNeeded() }
            s += "\(only.ayahCountLabel(for: shareSettings.arabic ? entries[0].arabicQiraah : nil)) · \(only.pageCountLabel) · \(only.type.capitalized.localizedDisplay)"
        }
        return s
    }

}

// The include chip (`ShareIncludeChipLabel`), the style row and the card preview are in
// iPhone/Helpers/UI/ShareSupport.swift; the card's pieces and its composer in ShareCard.swift.

/// One translation a share includes: the text, the card and the range all read this one list, so a
/// translation is added in one place.
struct ShareTranslation {
    /// On the card, and over its lines in the text.
    let name: String
    let label: String
    var isRightToLeft = false
    /// Its text already says which ayah it is.
    var carriesNumber = false
    let text: (_ surah: Int, _ ayah: Ayah) -> String

    /// Its line among several ayahs: "255. Allah, there is no deity except Him".
    func numbered(surah: Int, ayah: Ayah) -> String {
        carriesNumber ? text(surah, ayah) : "\(ayah.id). \(text(surah, ayah))"
    }

    /// The ayah by itself, its number after it where nothing else on the share gives the reference.
    func alone(surah: Int, ayah: Ayah, numbered: Bool) -> String {
        numbered && !carriesNumber ? "\(text(surah, ayah)) (\(ayah.id))" : text(surah, ayah)
    }
}

extension ShareSettings {
    var anyTranslation: Bool { englishSaheeh || englishMustafa || other }

    /// The included translations in the order they are written.
    func translations(_ settings: Settings) -> [ShareTranslation] {
        var list: [ShareTranslation] = []
        if englishSaheeh {
            list.append(ShareTranslation(name: "Saheeh International", label: "Saheeh International") { $1.textEnglishSaheeh })
        }
        if englishMustafa {
            list.append(ShareTranslation(name: "Clear Quran (Mustafa Khattab)", label: "Mustafa Khattab") { $1.textEnglishMustafa })
        }
        if other, let (info, text) = settings.otherTranslation {
            // With its source: QuranEnc asks to be named wherever its text goes.
            list.append(ShareTranslation(name: info.creditLine, label: info.creditLine, isRightToLeft: info.isRightToLeft,
                                         carriesNumber: info.carriesAyahNumbers) { text.text(surah: $0, ayah: $1.id) ?? "" })
        }
        return list
    }
}

extension ShareAyahSheet {
    /// One ayah's translations in the shared text, each under its translator's name.
    static func translationBlocks(of ayah: Ayah, surah: Int, shareSettings: ShareSettings, settings: Settings) -> String {
        let informs = settings.showAyahInformation
        return shareSettings.translations(settings).map { translation in
            (informs ? "- \(translation.label)\n" : "") + translation.alone(surah: surah, ayah: ayah, numbered: !informs)
        }.joined(separator: "\n\n")
    }
}

#if DEBUG
extension ShareAyahSheet {
    /// "-shareCardGallery [tag]": every backdrop for four sample cards, one PNG each in
    /// Documents/sharecards/<tag>/ (read them with `simctl get_app_container <udid> <bid> data`),
    /// then "SHARE GALLERY <folder>" in the log. Samples: 1:1 with tajweed and the Saheeh line; 2:255
    /// (long) with transliteration; 112:1 without tajweed and both translations (the Allah highlight
    /// in two scripts); 2:1 with tajweed alone, so the madd and ghunnah inks show on every ground.
    static func debugRenderGallery(tag: String) {
        let settings = Settings.shared
        let quranData = QuranData.shared
        let samples: [(name: String, surah: Int, ayah: Int, share: ShareSettings)] = [
            ("fatihah", 1, 1, ShareSettings(arabic: true, englishSaheeh: true, showTajweed: true)),
            ("kursi", 2, 255, ShareSettings(arabic: true, transliteration: true, englishSaheeh: true, showTajweed: true)),
            ("ikhlas", 112, 1, ShareSettings(arabic: true, englishSaheeh: true, englishMustafa: true)),
            ("tajweed", 2, 5, ShareSettings(arabic: true, showTajweed: true)),
            // A middling ayah as most are shared (the Arabic and one translation), and the two
            // shapes with no Arabic on them: the translation alone, and with the transliteration.
            ("raad", 13, 28, ShareSettings(arabic: true, englishSaheeh: true, showTajweed: true)),
            ("meaning", 94, 5, ShareSettings(arabic: false, englishSaheeh: true)),
            ("latin", 2, 152, ShareSettings(arabic: false, transliteration: true, englishMustafa: true)),
        ]
        let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("sharecards/\(tag)", isDirectory: true)
        try? FileManager.default.removeItem(at: folder)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for sample in samples {
            guard let surah = quranData.surah(sample.surah),
                  let ayah = surah.ayahs.first(where: { $0.id == sample.ayah }) else { continue }
            for backdrop in ShareBackdrop.allCases {
                let image = composeCard(surah: surah, ayah: ayah, hafsAyah: ayah, shareSettings: sample.share, settings: settings,
                                        qiraah: "", includeNote: false, noteText: nil, screenWidth: 402, backdrop: backdrop)
                try? image.pngData()?.write(to: folder.appendingPathComponent("\(sample.name)-\(backdrop.rawValue).png"))
            }
        }
        // The style row's swatches, as the sheet draws them.
        for backdrop in ShareBackdrop.allCases {
            try? backdrop.swatch(accent: settings.accentColor.color.uiColor).pngData()?
                .write(to: folder.appendingPathComponent("swatch-\(backdrop.rawValue).png"))
        }
        // Several ayahs on one card (the Select Ayahs bar): al-Baqarah 2:1-5 with tajweed and the
        // Saheeh line, on every backdrop.
        if let baqarah = quranData.surah(2) {
            let entries = baqarah.ayahs.filter { (1...5).contains($0.id) }.map {
                ShareAyahEntry(surah: baqarah, ayah: $0, hafsAyahs: [$0], tail: [], arabicQiraah: "")
            }
            for backdrop in ShareBackdrop.allCases {
                let image = composeCard(entries: entries, shareSettings: ShareSettings(arabic: true, englishSaheeh: true, showTajweed: true),
                                        settings: settings, qiraah: "", includeNote: false, noteText: nil, screenWidth: 402, backdrop: backdrop)
                try? image.pngData()?.write(to: folder.appendingPathComponent("multi-\(backdrop.rawValue).png"))
            }
        }
        // The classic card takes the reader's accent: every preset's contrast on its black ground,
        // as the phone's appearance would have resolved it and as the card now draws it.
        let classic = ShareBackdrop.classic.palette
        for accent in AccentColor.allCases where accent != .custom {
            let raw = UIColor(accent.color)
            let lightResolved = raw.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
            let drawn = ShareInk.readable(raw, on: classic.ground, dark: classic.isDark, minimum: 4.5)
            NSLog("SHARE GALLERY accent %@: light-mode ink %.1f:1, drawn %.1f:1", accent.rawValue,
                  ShareInk.contrast(lightResolved, on: classic.ground), ShareInk.contrast(drawn, on: classic.ground))
        }
        NSLog("SHARE GALLERY %@", folder.path)
    }
}
#endif

// `Color.uiColor` is in iPhone/Helpers/UI/ShareSupport.swift (ShareName.swift draws with it too).

extension UIColor {
    func isVisuallyEqual(to other: UIColor) -> Bool {
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        guard getRed(&r1, green: &g1, blue: &b1, alpha: &a1),
              other.getRed(&r2, green: &g2, blue: &b2, alpha: &a2) else {
            return false
        }
        return abs(r1 - r2) < 0.01
            && abs(g1 - g2) < 0.01
            && abs(b1 - b2) < 0.01
            && abs(a1 - a2) < 0.01
    }
}

#Preview {
    AlIslamPreviewContainer(embedInNavigation: false) {
        ShareAyahSheet(surahNumber: 2, ayahNumber: 5)
    }
}
#endif
