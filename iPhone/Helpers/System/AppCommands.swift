#if os(iOS)
import SwiftUI
import UIKit
import Combine

// The menu bar and the keyboard, on an iPad with a keyboard and on the Mac (Design Grammar section 13).
// None of it exists on an iPhone.
//
// The menus follow Apple's own order and keys (the-menu-bar.md, keyboards.md): the tabs and the text
// size are in View, Search is in Edit under the key every app finds things with, and the recitation has
// a menu of its own with the keys Music uses. Nothing here is the only way to anything: each item does
// what a button on screen already does.

/// What a menu item asks of the window in front. Sheets go through here because a `Commands` body has
/// no view to present from.
@MainActor
enum AppCommandCenter {
    enum Sheet: String, Identifiable {
        case help, whatsNew
        var id: String { rawValue }
    }

    static let sheets = PassthroughSubject<Sheet, Never>()

    /// The tab in front, by `AppTab` raw value, written by `MainTabView`.
    static var frontTab = "adhan"

    static func open(tab: String) {
        AppNavigation.shared.pendingTab = tab
    }

    // MARK: Search

    /// Puts the cursor in the screen's search field, as a tap on it would. A tab with two columns has
    /// two: the page being read answers first ("Search this surah"), and asked again with the cursor
    /// already there, the sidebar ("Search the whole Quran").
    static func focusSearchField() {
        guard let window = keyWindow, let top = topController(in: window) else { return }
        // A Quran page's field is not on the screen until it is asked for.
        if top === window.rootViewController, let readerSearch, readerSearch.open() { return }
        var fields: [UITextField] = []
        collectSearchFields(in: top.view, window: window, into: &fields)
        // The page is the trailing column, whichever side that is in the reader's language.
        let leadingFirst = window.effectiveUserInterfaceLayoutDirection == .leftToRight
        fields.sort {
            let a = $0.convert($0.bounds, to: nil).midX, b = $1.convert($1.bounds, to: nil).midX
            return leadingFirst ? a > b : a < b
        }
        guard !fields.isEmpty else { return }
        let next = fields.firstIndex { $0.isFirstResponder }.map { ($0 + 1) % fields.count } ?? 0
        fields[next].becomeFirstResponder()
    }

    /// The Quran reader on the screen, which brings up a page's search; false in the list, or when it is up
    /// already, so the fields are looked for as on any other page.
    static var readerSearch: (id: UUID, open: () -> Bool)?

    private static var keyWindow: UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .filter { $0.activationState == .foregroundActive }
            .flatMap(\.windows)
            .first { $0.isKeyWindow }
    }

    /// The sheet or page in front: a field under a sheet is not the one being asked for.
    private static func topController(in window: UIWindow) -> UIViewController? {
        var top = window.rootViewController
        while let presented = top?.presentedViewController, !presented.isBeingDismissed { top = presented }
        return top
    }

    private static func collectSearchFields(in view: UIView, window: UIWindow, into fields: inout [UITextField]) {
        guard !view.isHidden, view.alpha > 0.01 else { return }
        // The app's own bar (SearchBar.swift) is a bare UISearchTextField; a system one holds the same view.
        if let field = view as? UISearchTextField {
            let frame = field.convert(field.bounds, to: nil)
            if field.window === window, field.isEnabled, frame.intersects(window.bounds) { fields.append(field) }
            return
        }
        for child in view.subviews { collectSearchFields(in: child, window: window, into: &fields) }
    }

    // MARK: Text size

    /// One step of the size the reader in front is set in: the hadith's own two sizes on the Hadith
    /// tab, the Quran's anywhere else, inside the same limits as the sliders in Settings.
    static func stepTextSize(by step: Double, tab: String) {
        let settings = Settings.shared
        func moved(_ value: Double, in range: ClosedRange<Double>) -> Double {
            Settings.steppedTextSize(value, by: step, in: range)
        }
        if tab == "hadith" {
            settings.hadithArabicFontSize = moved(settings.hadithArabicFontSize, in: Settings.hadithArabicSizeRange)
            settings.hadithEnglishFontSize = moved(settings.hadithEnglishFontSize, in: Settings.hadithEnglishSizeRange)
        } else {
            settings.fontArabicSize = moved(settings.fontArabicSize, in: 15...75)
            settings.englishFontSize = moved(settings.englishFontSize, in: Settings.quranEnglishSizeRange)
        }
    }

    // MARK: Recitation

    static func toggleRecitation() {
        let player = QuranPlayer.shared
        if player.isPlaying {
            player.pause()
        } else if player.isPaused {
            player.resume()
        } else {
            // Nothing loaded: the surah listened to last, as Control Center's switch does, or, before
            // anything has been, the one being read.
            Task {
                guard Settings.shared.lastListenedSurah == nil else {
                    // What the intent itself calls, which iOS 16 has too (2026-12-26).
                    _ = await QuranPlaybackRouter.playLast()
                    return
                }
                await QuranData.shared.waitUntilCoreLoaded()
                let reading = ReadingState.shared.lastReadSurah
                guard let surah = QuranData.shared.surah(max(reading, 1)) else { return }
                player.playSurahAsking(surahNumber: surah.id, surahName: surah.nameTransliteration)
            }
        }
    }
}

/// Where the Help menu's two items open: over whatever is on screen, so nobody loses their place.
private struct AppCommandSheets: ViewModifier {
    @State private var sheet: AppCommandCenter.Sheet?

    func body(content: Content) -> some View {
        if WideLayout.isWideIdiom {
            content
                .onReceive(AppCommandCenter.sheets) { asked in
                    // One sheet at a time, and none over the launch cover or the welcome.
                    guard AppReveal.revealed, !ModalPresence.isPresenting else { return }
                    sheet = asked
                }
                .sheet(item: $sheet) { sheet in
                    switch sheet {
                    case .help:
                        SheetNavigationContainer { TipsHubView() }
                            .smallMediumSheetPresentation()
                    case .whatsNew:
                        WhatsNewView(releases: WhatsNewCatalog.releases)
                    }
                }
        } else {
            content
        }
    }
}

extension View {
    /// The sheets the menu bar opens, once, on the root.
    func appCommandSheets() -> some View {
        modifier(AppCommandSheets())
    }
}

extension UIApplication {
    /// Edit > Search (⌘F), built in `AppDelegate.buildMenu`. It lives on the application because that is
    /// the end of the responder chain that answers whatever has the focus, and when nothing has it;
    /// SwiftUI's own delegate sits after it and does not hand an unknown action on to ours.
    @objc func searchThisPage(_ sender: Any?) {
        AppCommandCenter.focusSearchField()
    }
}

struct AppCommands: Commands {
    /// Only whether there is a recitation to act on, never its progress.
    @ObservedObject private var playback = PlaybackVisibility.shared

    var body: some Commands {
        SidebarCommands()

        CommandGroup(after: .sidebar) {
            Divider()

            tab("\(AppLanguage.adhanTab)", "adhan", key: "1")
            tab("Quran", "quran", key: "2")
            tab("Hadith", "hadith", key: "3")
            tab("Islam", "islam", key: "4")
            tab("Settings", "settings", key: "5")

            Divider()

            Menu("Text Size") {
                Button("Larger") { stepTextSize(by: 1) }
                    .keyboardShortcut("+", modifiers: .command)
                Button("Smaller") { stepTextSize(by: -1) }
                    .keyboardShortcut("-", modifiers: .command)
            }

            Divider()
        }

        CommandMenu("Recitation") {
            Button("Play or Pause") { AppCommandCenter.toggleRecitation() }
                .keyboardShortcut(.space, modifiers: [])

            Button("Stop") { QuranPlayer.shared.stop() }
                .keyboardShortcut(".", modifiers: .command)
                .disabled(!playback.showsNowPlaying)

            Divider()

            Button("Next") { QuranPlayer.shared.skipForward() }
                .keyboardShortcut(.rightArrow, modifiers: .command)
                .disabled(!playback.showsNowPlaying)

            Button("Previous") { QuranPlayer.shared.skipBackward() }
                .keyboardShortcut(.leftArrow, modifiers: .command)
                .disabled(!playback.showsNowPlaying)
        }

        // The system's own item opened "Help isn't available for Al-Islam". No key of its own: ⌘? is the
        // system's, and opens this menu.
        CommandGroup(replacing: .help) {
            Button("Help & Tips") { AppCommandCenter.sheets.send(.help) }
            Button("What's New") { AppCommandCenter.sheets.send(.whatsNew) }
        }
    }

    private func tab(_ title: LocalizedStringKey, _ name: String, key: KeyEquivalent) -> some View {
        Button(title) { AppCommandCenter.open(tab: name) }
            .keyboardShortcut(key, modifiers: .command)
    }

    private func stepTextSize(by step: Double) {
        AppCommandCenter.stepTextSize(by: step, tab: AppCommandCenter.frontTab)
    }
}
#endif
