#if os(iOS)
import SwiftUI

/// An ayah listed anywhere outside the reader, drawn by the reader's OWN row (Abu, 2026-12-08: "for
/// whenever there is an arabic verse or hadith why do we use a bunch of different ones ... always use
/// ayahrow ... i want to click the 3 dots or hold it down and share ayah").
///
/// The surah's name sits above `AyahRow`, since the row carries the ayah's number but not its surah
/// and these lists cross all 114. Everything else is the reader's: the ▶ and ⋯ in the header, the hold
/// that opens the actions sheet (Share, Copy, Tafsir, Bookmark, Note...), tapping a word for its
/// meaning, and every Arabic and translation setting the reader honours. A list that used to draw its
/// own rows (a play button and the text) quietly ignored those settings and offered none of the
/// actions.
///
/// The list hosts the sheets once, with `listedAyahSheets(_:)` on the List, and hands every row the
/// same binding: a presenter per row was the reader's old cost (`AyahRowSheetKind`).
struct ListedAyahRow<Detail: View>: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared

    let surah: Surah
    let ayah: Ayah
    /// The list counts the reader's own ayahs (what was opened most), not a Hafs corpus's: the row draws and
    /// opens the ayah as it stands.
    var readerNumbered = false
    /// A short note beside the surah's name: "First appearance", "This ayah", "2 times in this ayah".
    var caption: String? = nil
    /// The words the list is about, painted in the accent (`AyahRow.markedWords`).
    var markedWords: [Int] = []
    /// Words in colours of their own: where a repeated phrase's ayah goes its own way (`AyahRow.contrastWords`).
    var contrastWords: [PaintedWords] = []
    /// The reader's Compact switch, where the list has one.
    var compact: Bool = false
    /// What tapping the row does: open the ayah in the reader. Nil leaves the tap to the row.
    var onOpen: ((Int, Int) -> Void)? = nil
    @Binding var sheet: AyahRowSheetRequest?
    /// What a list adds under the name: Similar Ayahs' reason chips.
    @ViewBuilder var detail: () -> Detail

    var body: some View {
        // A compact row takes back 5 points of the List's inset above it (`AyahRow.compactRowTrim`):
        // the gap gives them back, so the surah's name never touches the pill.
        VStack(alignment: .leading, spacing: compact ? 9 : 6) {
            HStack(spacing: 8) {
                // The name alone: the pill under it already says "2:22" (Abu, 2026-12-01: "be careful
                // not to repeat things twice like saying 6:22 twice").
                Text(surah.displayName)
                    .font((compact ? Font.footnote : .subheadline).weight(.semibold))
                    .foregroundColor(settings.accentColor.color)
                    .lineLimit(1)
                if let caption {
                    Text(caption)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            detail()

            AyahRow(
                surah: surah,
                ayah: ayah,
                // These lists number their ayahs as Hafs does (the corpus, QUL, the topic packs), and
                // another riwayah counts some surahs differently: under Warsh "2:164" is Hafs's 2:165.
                // Reading another riwayah, the row draws Hafs, so the words match the reference.
                comparisonQiraahOverride: settings.isHafsDisplay || readerNumbered ? nil : "Hafs",
                renderSettingsSignature: settings.ayahRenderSettingsSignature,
                compact: compact,
                scrollDown: .constant(nil),
                searchText: .constant(""),
                markedWords: markedWords,
                contrastWords: contrastWords,
                onToggleHighlight: onOpen.map { open in
                    { [surahID = surah.id, ayahID = ayah.id, readerNumbered] in
                        settings.hapticFeedback()
                        // By the reader's number for it: under Warsh the tap opened the verse after.
                        open(surahID, readerNumbered ? ayahID : QiraahComparison.readerNumber(forHafs: ayahID, surahID: surahID))
                    }
                },
                onRequestSheet: { kind in
                    sheet = AyahRowSheetRequest(surah: surah, ayah: readerNumbered ? ayah : ReaderNumbering.ayah(forHafs: ayah, in: surah, opening: kind),
                                                kind: kind)
                },
                openSheet: opensSheetHere ? sheet?.kind : nil
            )
            .equatable()
        }
        .padding(.vertical, 2)
    }

    /// Whether the open sheet is this row's: its own ayah, or the riwayah's number for it
    /// (`ReaderNumbering`).
    private var opensSheetHere: Bool {
        guard let open = sheet, open.surah.id == surah.id else { return false }
        return open.ayah.id == ayah.id || open.ayah.id == ReaderNumbering.ayah(forHafs: ayah, in: surah).id
    }
}

/// A Hafs-numbered ayah as the reader numbers it. The ayah sheets (Share, Tafsir, the actions) read
/// the reader's riwayah and take the ayah by ITS number, so an ayah from a Hafs-numbered list (the
/// corpus, QUL, the topic packs, an article's quote) goes to them as that riwayah's number for it:
/// Warsh's 2:163 for Hafs's 2:164, the same verse in the riwayah's words. Under Hafs, the ayah itself.
/// Called on a tap, never per row: a cold alignment of a long surah is not free.
enum ReaderNumbering {
    /// The ayah a sheet of `kind` should get. The sheets that read the Hafs text by Hafs number (the
    /// tafsir, Similar Ayahs, Repeated Phrases, the summary, the translations, the word card) keep the
    /// list's own ayah: the reader offers them under Hafs only, and the listed row draws Hafs, so
    /// handing them Warsh's 2:253 for Ayat al-Kursi would open the tafsir of another verse.
    static func ayah(forHafs ayah: Ayah, in surah: Surah, opening kind: AyahRowSheetKind) -> Ayah {
        switch kind {
        case .secondary(.tafsir), .secondary(.similarAyahs), .secondary(.mutashabihat),
             .secondary(.summarize), .secondary(.translations), .word:
            return ayah
        default:
            return self.ayah(forHafs: ayah, in: surah)
        }
    }

    static func ayah(forHafs ayah: Ayah, in surah: Surah) -> Ayah {
        let number = QiraahComparison.readerNumber(forHafs: ayah.id, surahID: surah.id)
        guard number != ayah.id,
              let mapped = QuranData.shared.ayah(surah: surah.id, ayah: number) else { return ayah }
        return mapped
    }
}

extension ListedAyahRow where Detail == EmptyView {
    init(surah: Surah, ayah: Ayah, readerNumbered: Bool = false, caption: String? = nil, markedWords: [Int] = [], contrastWords: [PaintedWords] = [],
         compact: Bool = false, onOpen: ((Int, Int) -> Void)? = nil, sheet: Binding<AyahRowSheetRequest?>) {
        self.init(surah: surah, ayah: ayah, readerNumbered: readerNumbered, caption: caption, markedWords: markedWords, contrastWords: contrastWords,
                  compact: compact, onOpen: onOpen, sheet: sheet, detail: { EmptyView() })
    }
}

extension View {
    /// Presents the sheets `ListedAyahRow`s ask for: one presenter for the whole list. A sheet that
    /// asks for another (the actions sheet's Share, Tafsir...) closes first and the next opens after.
    func listedAyahSheets(_ sheet: Binding<AyahRowSheetRequest?>) -> some View {
        self.sheet(item: sheet) { request in
            AyahRowSheetContent(
                request: request,
                onRequestSecondary: { kind in
                    // "Keep Sheet Open": on top of the actions, as in the readers (`SurahView.presentRowSheet`,
                    // 2026-12-26).
                    if Settings.shared.keepAyahSheetOpen, case .actions = request.kind {
                        AyahSheetStack.shared.present(kind)
                        return
                    }
                    sheet.wrappedValue = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        sheet.wrappedValue = AyahRowSheetRequest(surah: request.surah, ayah: request.ayah, kind: .secondary(kind))
                    }
                },
                onDismiss: { sheet.wrappedValue = nil }
            )
        }
    }
}
#endif
