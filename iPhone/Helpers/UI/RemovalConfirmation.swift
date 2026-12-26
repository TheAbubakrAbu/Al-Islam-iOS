// The dialog is iOS-only: the file compiles in the Watch target too (registered like FocusOverlay.swift),
// where the hadith stores it extends don't exist and the shared Quran call sites get the plain toggles
// (the watch fallback at the bottom of the file).
#if os(iOS)
import SwiftUI
import UIKit

// MARK: - The topmost view controller

/// Where a UIKit presentation from SwiftUI lands: the key window's root, then down through whatever it
/// is presenting (a sheet, a share sheet, another alert), so the new controller sits on top of what
/// the user is looking at instead of failing underneath it.
///
/// The active scene first, then a visible inactive one: a Mac window behind another app's, or the
/// other side of an iPad split, is still on screen and can take a menu's click. With only the active
/// scene, such a click found no controller and `RemovalConfirmation` removed WITHOUT asking (Mac
/// audit, 2026-09-29).
@MainActor
func topmostViewController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let scene = scenes.first { $0.activationState == .foregroundActive }
        ?? scenes.first { $0.activationState == .foregroundInactive }

    guard let window = scene?.windows.first(where: \.isKeyWindow) ?? scene?.windows.first,
          var top = window.rootViewController else { return nil }

    while let presented = top.presentedViewController { top = presented }
    return top
}

// MARK: - Removing a saved mark always asks first

/// The one question every unbookmark and unfavorite asks before it happens (Abu, 2026-09-07: "if you
/// ever want to unbookmark or unfavorite anything have it be a confirmation dialog"). Presented
/// UIKit-side on the topmost view controller, the `presentSystemShareSheet` route, so a context menu
/// item, a swipe action, a sheet's tile and a grid corner all reach the same dialog without each row
/// carrying its own `.confirmationDialog` state. Adding a mark never asks.
@MainActor
enum RemovalConfirmation {
    static func present(title: String, message: String, confirmTitle: String, onConfirm: @escaping () -> Void) {
        guard let top = topmostViewController() else {
            withAnimation(.easeInOut) { onConfirm() }
            return
        }

        Settings.shared.hapticWarning()
        let alert = UIAlertController(title: title, message: message, preferredStyle: .actionSheet)
        alert.addAction(UIAlertAction(title: confirmTitle, style: .destructive) { _ in
            Settings.shared.hapticFeedback()
            withAnimation(.easeInOut) { onConfirm() }
        })
        alert.addAction(UIAlertAction(title: String(localized: "Cancel"), style: .cancel))
        // The app's accent on the sheet's buttons, the way SwiftUI's own confirmation dialogs get it.
        alert.view.tintColor = UIColor(Settings.shared.accentColor.color)
        // iPad requires an anchor or the popover asserts on presentation. iPhone gets none: the sheet
        // slides up from the bottom with its Cancel button, whereas an anchor made iOS 26 float it
        // mid-screen as a popover (verified on the iPhone 17 Pro simulator).
        if UIDevice.current.userInterfaceIdiom != .phone, let popover = alert.popoverPresentationController {
            popover.sourceView = top.view
            popover.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.midY, width: 0, height: 0)
            popover.permittedArrowDirections = []
        }
        top.present(alert, animated: true)
    }
}

// MARK: - Saving

/// Adding a bookmark or a favorite is felt and seen (`SaveMoment`: the success haptic, and a pulse from
/// the icon that shows it), and is a small win for the review prompt (AppReview.swift): the reader found
/// something worth keeping. Only remembered, never asked about on the spot, because whoever just saved an
/// ayah or a hadith is in the middle of reading it. Removing one is not a moment at all.
@MainActor
private func noteSaved(_ mark: SavedMark?) {
    if let mark { SaveMoment.note(mark) } else { Settings.shared.hapticSuccess() }
    AppReviewManager.shared.bank(.small)
}

// MARK: - Ayah bookmarks and surah favorites

extension Settings {
    #if HAS_QURAN
    /// Bookmarks the ayah, or asks before removing an existing bookmark. The note, when there is one,
    /// goes with the bookmark, and the dialog says so.
    @MainActor
    func toggleBookmarkOrConfirm(surah: Int, ayah: Int) {
        guard isBookmarked(surah: surah, ayah: ayah) else {
            noteSaved(.ayah(surah: surah, ayah: ayah))
            toggleBookmark(surah: surah, ayah: ayah)
            return
        }

        let name = QuranData.shared.surah(surah)?.displayName ?? String(localized: "Surah \(surah)")
        let hasNote = bookmarkHasNote(surah: surah, ayah: ayah)
        RemovalConfirmation.present(
            title: hasNote ? String(localized: "Remove bookmark and delete note?") : String(localized: "Remove bookmark?"),
            message: hasNote
                ? String(localized: "\(name) \(surah):\(ayah) will be removed from your bookmarks, and its note will be deleted.")
                : String(localized: "\(name) \(surah):\(ayah) will be removed from your bookmarks."),
            confirmTitle: String(localized: "Remove Bookmark")
        ) { [weak self] in
            self?.toggleBookmark(surah: surah, ayah: ayah)
        }
    }

    /// Deletes the ayah's note, and offers it back for a few seconds: a note is the reader's own words, and
    /// one tap in a menu used to lose them for good (2026-12-16).
    @MainActor
    func removeBookmarkNoteWithUndo(surah: Int, ayah: Int) {
        guard let note = bookmarkedAyah(surah: surah, ayah: ayah)?.note, !note.isEmpty else { return }
        removeBookmarkNote(surah: surah, ayah: ayah)
        AppNotice.shared.removed(String(localized: "Note removed")) { [weak self] in
            self?.restoreBookmarkNote(note, surah: surah, ayah: ayah)
        }
    }

    /// The Undo. Not over a note written since, and not onto an ayah whose bookmark has gone since.
    func restoreBookmarkNote(_ note: String, surah: Int, ayah: Int) {
        guard isBookmarked(surah: surah, ayah: ayah), !bookmarkHasNote(surah: surah, ayah: ayah) else { return }
        setBookmarkNote(surah: surah, ayah: ayah, note: note)
    }

    /// Favorites the surah, or asks before removing it from the favorites.
    @MainActor
    func toggleSurahFavoriteOrConfirm(surah: Int) {
        guard isSurahFavorite(surah: surah) else {
            noteSaved(.surah(surah))
            toggleSurahFavorite(surah: surah)
            return
        }

        let name = QuranData.shared.surah(surah)?.displayName ?? String(localized: "Surah \(surah)")
        RemovalConfirmation.present(
            title: String(localized: "Remove from favorites?"),
            message: String(localized: "\(name) will be removed from your favorite surahs."),
            confirmTitle: String(localized: "Remove from Favorites")
        ) { [weak self] in
            self?.toggleSurahFavorite(surah: surah)
        }
    }
    #endif

    /// Favorites the letter, or asks before removing it from the favorites.
    @MainActor
    func toggleLetterFavoriteOrConfirm(letterData: LetterData) {
        guard isLetterFavorite(letterData: letterData) else {
            noteSaved(.letter(letterData.letter))
            toggleLetterFavorite(letterData: letterData)
            return
        }

        RemovalConfirmation.present(
            title: String(localized: "Remove from favorites?"),
            message: String(localized: "\(letterData.transliteration) (\(letterData.letter)) will be removed from your favorite letters."),
            confirmTitle: String(localized: "Remove from Favorites")
        ) { [weak self] in
            self?.toggleLetterFavorite(letterData: letterData)
        }
    }

    /// Favorites the Name of Allah, or asks before removing it from the favorites.
    @MainActor
    func toggleNameFavoriteOrConfirm(number: Int, transliteration: String) {
        guard isNameFavorite(number: number) else {
            noteSaved(.name(number))
            toggleNameFavorite(number: number)
            return
        }

        RemovalConfirmation.present(
            title: String(localized: "Remove from favorites?"),
            message: String(localized: "\(transliteration) will be removed from your favorite Names."),
            confirmTitle: String(localized: "Remove from Favorites")
        ) { [weak self] in
            self?.toggleNameFavorite(number: number)
        }
    }
}

// MARK: - Hadith bookmarks and favorites

#if HAS_HADITH
extension HadithUserData {
    /// Bookmarks the hadith, or asks before removing an existing bookmark (with its note, when it has
    /// one). `reference` is the citation the dialog names; the saved bookmark's own when not given, so
    /// the placeholder hadiths the bookmark rows build (identity fields only) still read correctly.
    func toggleBookmarkOrConfirm(book: HadithCatalogBook, hadith: HadithBookData.Hadith, reference: String? = nil) {
        guard isBookmarked(slug: book.slug, idInBook: hadith.idInBook) else {
            noteSaved(.hadith(slug: book.slug, idInBook: hadith.idInBook))
            toggleBookmark(book: book, hadith: hadith)
            return
        }

        let saved = bookmarks.first { $0.slug == book.slug && $0.idInBook == hadith.idInBook }
        let name = reference.map { HadithCatalogBook.displayReference(stored: $0, slug: book.slug) }
            ?? saved?.displayReference ?? book.displayReference(hadith.displayNumber)
        let hasNote = note(slug: book.slug, idInBook: hadith.idInBook) != nil
        RemovalConfirmation.present(
            title: hasNote ? String(localized: "Remove bookmark and delete note?") : String(localized: "Remove bookmark?"),
            message: hasNote
                ? String(localized: "\(name) will be removed from your bookmarks, and its note will be deleted.")
                : String(localized: "\(name) will be removed from your bookmarks."),
            confirmTitle: String(localized: "Remove Bookmark")
        ) { [weak self] in
            self?.toggleBookmark(book: book, hadith: hadith)
        }
    }

    /// Deletes the hadith's note, and offers it back for a few seconds
    /// (`Settings.removeBookmarkNoteWithUndo`).
    func removeNoteWithUndo(slug: String, idInBook: Int) {
        guard let note = note(slug: slug, idInBook: idInBook), !note.isEmpty else { return }
        removeNote(slug: slug, idInBook: idInBook)
        AppNotice.shared.removed(String(localized: "Note removed")) { [weak self] in
            self?.restoreNote(note, slug: slug, idInBook: idInBook)
        }
    }

    /// Favorites the book, or asks before removing it from the favorites.
    func toggleFavoriteOrConfirm(_ book: HadithCatalogBook) {
        guard isFavorite(book.slug) else {
            noteSaved(nil)
            toggleFavorite(book.slug)
            return
        }

        RemovalConfirmation.present(
            title: String(localized: "Remove from favorites?"),
            message: String(localized: "\(book.displayTitle) will be removed from your favorite books."),
            confirmTitle: String(localized: "Remove from Favorites")
        ) { [weak self] in
            self?.toggleFavorite(book.slug)
        }
    }

    /// Favorites the chapter, or asks before removing it from the favorites.
    func toggleChapterFavoriteOrConfirm(book: HadithCatalogBook, chapter: HadithBookData.Chapter) {
        guard isChapterFavorite(slug: book.slug, chapterId: chapter.id) else {
            noteSaved(nil)
            toggleChapterFavorite(slug: book.slug, chapterId: chapter.id)
            return
        }

        // Isolated, so an Arabic name opening an English sentence does not turn the sentence around.
        let name = chapter.displayTitle.isEmpty ? String(localized: "This chapter of \(book.displayTitle)")
            : "\u{2068}\(chapter.displayTitle)\u{2069}"
        RemovalConfirmation.present(
            title: String(localized: "Remove from favorites?"),
            message: String(localized: "\(name) will be removed from your favorite chapters."),
            confirmTitle: String(localized: "Remove from Favorites")
        ) { [weak self] in
            self?.toggleChapterFavorite(slug: book.slug, chapterId: chapter.id)
        }
    }
}

extension HadithStore {
    /// The store's forwards for the asking toggles, so call sites that hold the store keep their shape.
    func toggleBookmarkOrConfirm(book: HadithCatalogBook, hadith: HadithBookData.Hadith, reference: String? = nil) {
        HadithUserData.shared.toggleBookmarkOrConfirm(book: book, hadith: hadith, reference: reference)
    }

    func toggleFavoriteOrConfirm(_ book: HadithCatalogBook) {
        HadithUserData.shared.toggleFavoriteOrConfirm(book)
    }

    func toggleChapterFavoriteOrConfirm(book: HadithCatalogBook, chapter: HadithBookData.Chapter) {
        HadithUserData.shared.toggleChapterFavoriteOrConfirm(book: book, chapter: chapter)
    }
}
#endif
#else
import SwiftUI

// MARK: - watchOS: the same entry points, no dialog

/// The watch's surah header star and the shared Quran rows call these names too; there the toggle is
/// immediate - the confirmation is an iPhone rule (its bookmark and favorite screens), and the watch
/// only ever offers the header star.
extension Settings {
    #if HAS_QURAN
    func toggleBookmarkOrConfirm(surah: Int, ayah: Int) {
        toggleBookmark(surah: surah, ayah: ayah)
    }

    func toggleSurahFavoriteOrConfirm(surah: Int) {
        toggleSurahFavorite(surah: surah)
    }

    func removeBookmarkNoteWithUndo(surah: Int, ayah: Int) {
        removeBookmarkNote(surah: surah, ayah: ayah)
    }
    #endif

    func toggleLetterFavoriteOrConfirm(letterData: LetterData) {
        toggleLetterFavorite(letterData: letterData)
    }

    func toggleNameFavoriteOrConfirm(number: Int, transliteration: String) {
        toggleNameFavorite(number: number)
    }
}
#endif
