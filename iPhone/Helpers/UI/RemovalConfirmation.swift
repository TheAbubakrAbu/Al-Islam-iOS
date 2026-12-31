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

// MARK: - Where the finger was

/// Where the reader last touched the app. iOS 26 draws a question as a card at the control that asked, and
/// one that names no control as an ALERT in the middle of the screen, whatever style it was given (Abu,
/// 2026-12-30: "when I remove a bookmark it seems like there is an alert"). A question raised from a menu, a
/// swipe or a tile has no control of its own to name, so it names the place that was touched.
@MainActor
enum LastTouch {
    private static var point = CGPoint.zero
    private static var date = Date.distantPast
    private static weak var window: UIWindow?
    private static var observer: NSObjectProtocol?

    /// Once, at launch: every window the app opens is watched, and no gesture waits on it.
    static func install() {
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(forName: UIWindow.didBecomeVisibleNotification, object: nil, queue: .main) { note in
            guard let window = note.object as? UIWindow else { return }
            MainActor.assumeIsolated { watch(window) }
        }
    }

    private static func watch(_ window: UIWindow) {
        guard window.windowLevel == .normal,
              !(window.gestureRecognizers ?? []).contains(where: { $0.name == "LastTouch" }) else { return }
        let watcher = CardTouchWatcher(target: nil, action: nil)
        watcher.name = "LastTouch"
        watcher.began = { [weak window] touch in
            guard let window, !isOnMenu(touch) else { return }
            note(touch.location(in: window), in: window)
        }
        window.addGestureRecognizer(watcher)
    }

    static func note(_ point: CGPoint, in window: UIWindow?) {
        self.point = point
        self.window = window
        date = Date()
    }

    /// A choice in an open menu: the menu is gone when the question comes, so the row it was held on stays
    /// the place. Only the class's name is read, and a name that changes costs no more than an arrow that
    /// points where the menu was.
    private static func isOnMenu(_ touch: UITouch) -> Bool {
        var view = touch.view
        while let current = view {
            if String(describing: type(of: current)).contains("ContextMenu") { return true }
            view = current.superview
        }
        return false
    }

    /// The touched place in the window, a finger wide, unless it was too long ago to be what asked.
    static var rect: CGRect? {
        guard Date().timeIntervalSince(date) < 60 else { return nil }
        return CGRect(x: point.x - 18, y: point.y - 18, width: 36, height: 36)
    }

    static func rect(in view: UIView) -> CGRect? {
        guard let rect, let window, view.window === window else { return nil }
        return view.convert(rect, from: window).intersection(view.bounds).nonEmpty
    }
}

private extension CGRect {
    var nonEmpty: CGRect? { isNull || isEmpty ? nil : self }
}

// MARK: - One shape for every question

extension UIAlertController {
    /// A question raised here rather than by a SwiftUI view: a card at the place that was touched, and for one
    /// nobody `asked` for (Did you pray?, Update Available) a card at the foot of the iPhone's screen or in the
    /// middle of the iPad's and the Mac's. Never an alert, and never drawn like one: since iOS 26 a sheet
    /// without a place to point at is (`LastTouch`). Before iOS 26 the iPhone's sheet slides up from the bottom.
    @MainActor
    static func question(title: String, message: String, over presenter: UIViewController, asked: Bool = false) -> UIAlertController {
        let sheet = UIAlertController(title: title, message: message, preferredStyle: .actionSheet)
        // The app's accent on the sheet's buttons, the way SwiftUI's own confirmation dialogs get it.
        sheet.view.tintColor = UIColor(Settings.shared.accentColor.color)
        guard let popover = sheet.popoverPresentationController, let view = presenter.view else { return sheet }
        popover.sourceView = view
        if asked, let touched = LastTouch.rect(in: view) {
            popover.sourceRect = touched
        } else {
            let isPhone = UIDevice.current.userInterfaceIdiom == .phone
            popover.sourceRect = CGRect(x: view.bounds.midX, y: isPhone ? view.bounds.maxY - view.safeAreaInsets.bottom - 24 : view.bounds.midY,
                                        width: 0, height: 0)
            popover.permittedArrowDirections = []
        }
        return sheet
    }

    /// The button that answers nothing ("Dismiss", "Later"), for a question nobody asked for. A card drops a
    /// button in the Cancel style, so there it is an ordinary one.
    func addWayOut(_ title: String, handler: (() -> Void)? = nil) {
        let slidesUp: Bool
        if #available(iOS 26.0, *) { slidesUp = false } else { slidesUp = UIDevice.current.userInterfaceIdiom == .phone }
        addAction(UIAlertAction(title: title, style: slidesUp ? .cancel : .default) { _ in handler?() })
    }
}

// MARK: - A page's own question

/// `confirmationDialog` for a question held by a whole page (its trash button, its X, a menu's item). The
/// system's card points at whatever the dialog hangs on, and on a page that is the middle of nothing, so it
/// hangs on the place that was touched instead. A dialog on the one button that asks needs none of this.
extension View {
    func questionDialog<A: View, M: View>(_ title: LocalizedStringKey, isPresented: Binding<Bool>, titleVisibility: Visibility = .visible,
                                          @ViewBuilder actions: @escaping () -> A, @ViewBuilder message: @escaping () -> M) -> some View {
        modifier(QuestionAtTouch(title: Text(title), isPresented: isPresented, actions: actions, message: message))
    }

    @_disfavoredOverload
    func questionDialog<S: StringProtocol, A: View, M: View>(_ title: S, isPresented: Binding<Bool>, titleVisibility: Visibility = .visible,
                                                            @ViewBuilder actions: @escaping () -> A, @ViewBuilder message: @escaping () -> M) -> some View {
        modifier(QuestionAtTouch(title: Text(title), isPresented: isPresented, actions: actions, message: message))
    }

    func questionDialog<A: View>(_ title: LocalizedStringKey, isPresented: Binding<Bool>, titleVisibility: Visibility = .visible,
                                 @ViewBuilder actions: @escaping () -> A) -> some View {
        modifier(QuestionAtTouch(title: Text(title), isPresented: isPresented, actions: actions, message: { EmptyView() }))
    }
}

private struct QuestionAtTouch<A: View, M: View>: ViewModifier {
    let title: Text
    @Binding var isPresented: Bool
    @ViewBuilder let actions: () -> A
    @ViewBuilder let message: () -> M

    func body(content: Content) -> some View {
        content.overlay {
            GeometryReader { page in
                let frame = page.frame(in: .global)
                let touched = LastTouch.rect ?? CGRect(x: frame.midX, y: frame.midY, width: 0, height: 0)
                Color.clear
                    .frame(width: max(touched.width, 1), height: max(touched.height, 1))
                    .confirmationDialog(title, isPresented: $isPresented, titleVisibility: .visible, actions: actions, message: message)
                    .position(x: min(max(touched.midX - frame.minX, 0), page.size.width),
                              y: min(max(touched.midY - frame.minY, 0), page.size.height))
            }
            // Places are counted from the left here, in Arabic too.
            .environment(\.layoutDirection, .leftToRight)
            .allowsHitTesting(false)
            .accessibilityHidden(!isPresented)
        }
    }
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
        let alert = UIAlertController.question(title: title, message: message, over: top, asked: true)
        alert.addAction(UIAlertAction(title: confirmTitle, style: .destructive) { _ in
            Settings.shared.hapticFeedback()
            withAnimation(.easeInOut) { onConfirm() }
        })
        alert.addAction(UIAlertAction(title: String(localized: "Cancel"), style: .cancel))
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

extension View {
    /// The watch's dialogs fill its screen, so there is no place to point at.
    func questionDialog<A: View, M: View>(_ title: LocalizedStringKey, isPresented: Binding<Bool>, titleVisibility: Visibility = .visible,
                                          @ViewBuilder actions: @escaping () -> A, @ViewBuilder message: @escaping () -> M) -> some View {
        confirmationDialog(title, isPresented: isPresented, titleVisibility: titleVisibility, actions: actions, message: message)
    }

    @_disfavoredOverload
    func questionDialog<S: StringProtocol, A: View, M: View>(_ title: S, isPresented: Binding<Bool>, titleVisibility: Visibility = .visible,
                                                            @ViewBuilder actions: @escaping () -> A, @ViewBuilder message: @escaping () -> M) -> some View {
        confirmationDialog(title, isPresented: isPresented, titleVisibility: titleVisibility, actions: actions, message: message)
    }
}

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

#if os(iOS)
extension View {
    /// Swipe to delete, on a row that may ask first. The list drops a row the moment a destructive button is
    /// tapped, `.onDelete`'s own included: with a question up the row had gone and come back a line lower,
    /// and the question pointed at its neighbour (2026-12-30). A row that asks gets the same red button
    /// without the role, so it stays where it is until the answer. `.onDelete` stays beside it, for the
    /// minus signs of editing.
    func swipeToDelete(asks: Bool, perform: @escaping () -> Void) -> some View {
        swipeActions(edge: .trailing) {
            Button(role: asks ? nil : .destructive, action: perform) { Label("Delete", systemImage: "trash") }
                .tint(.red)
        }
    }
}
#endif
