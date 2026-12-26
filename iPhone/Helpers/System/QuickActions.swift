#if os(iOS)
import CarPlay
import SwiftUI
import UIKit

// The menu the app's icon opens under a long press (Abu, 2026-12-16). Four at most, the system's own
// limit, each the plain name of a place in the app and each landing where a shared link to that place
// does (`AppLinkRouter`), so a sheet left open closes first. Apple's page asks that they never change in
// a way people would not expect: only Continue Reading's second line moves, with the reader's place.

enum QuickAction: String, CaseIterable {
    case continueReading, qiblah, tasbih, search

    /// The ones this app has the tab for: Al-Quran has no compass, Al-Adhan no Quran.
    static var available: [QuickAction] {
        allCases.filter { action in
            switch action {
            case .continueReading, .search:
                #if HAS_QURAN
                return true
                #else
                return false
                #endif
            case .qiblah:
                #if HAS_ADHAN
                return true
                #else
                return false
                #endif
            case .tasbih:
                return true
            }
        }
    }

    private static let prefix = AppIdentifiers.bundleIdentifier + ".quick."

    var type: String { Self.prefix + rawValue }

    init?(type: String) {
        guard type.hasPrefix(Self.prefix) else { return nil }
        self.init(rawValue: String(type.dropFirst(Self.prefix.count)))
    }

    private var title: String {
        switch self {
        case .continueReading: return String(localized: "Continue Reading")
        case .qiblah:          return String(localized: "Qiblah")
        case .tasbih:          return String(localized: "Tasbih Counter")
        case .search:          return String(localized: "Search")
        }
    }

    private var symbol: String {
        switch self {
        case .continueReading: return "book"
        case .qiblah:          return "location.north.line"
        case .tasbih:          return "circle.hexagonpath"
        case .search:          return "magnifyingglass"
        }
    }

    @MainActor
    private var subtitle: String? {
        switch self {
        case .continueReading:
            #if HAS_QURAN
            let settings = Settings.shared
            guard let surah = QuranData.shared.surah(settings.lastReadSurah) else { return nil }
            return surah.displayName + " " + "\(surah.id):\(max(1, settings.lastReadAyah))".localizedDigits
            #else
            return nil
            #endif
        case .search:
            return String(localized: "Quran")
        case .qiblah, .tasbih:
            return nil
        }
    }

    /// Writes the menu, on the way to the background: the last moment before anyone can open it, and the
    /// one where the reader's place is settled.
    @MainActor
    static func refresh() {
        UIApplication.shared.shortcutItems = available.map { action in
            UIApplicationShortcutItem(
                type: action.type,
                localizedTitle: action.title,
                localizedSubtitle: action.subtitle,
                icon: UIApplicationShortcutIcon(systemImageName: action.symbol)
            )
        }
    }

    @MainActor
    func open() {
        switch self {
        case .continueReading:
            #if HAS_QURAN
            let settings = Settings.shared
            if settings.lastReadSurah > 0 {
                // The reader's own number for it, not a link's Hafs number.
                AppLinkRouter.closeWhatIsOpen()
                AppNavigation.shared.open(.ayah(settings.lastReadSurah, max(1, settings.lastReadAyah)))
            } else {
                AppLinkRouter.open(.tab("quran"))
            }
            #endif
        case .qiblah:
            AppLinkRouter.open(.tab("qibla"))
        case .tasbih:
            AppLinkRouter.open(.resource("tasbihCounter"))
        case .search:
            #if HAS_QURAN
            Task { @MainActor in
                // A cold launch first: the field cannot take the keyboard under the launch cover, and the
                // tab opens its own page (the mushaf, in page mode) before it can be asked for anything.
                await AppReveal.waitUntilRevealed()
                AppLinkRouter.open(.tab("quran"))
                try? await Task.sleep(nanoseconds: 500_000_000)
                QuranSearchHandoff.shared.request()
            }
            #endif
        }
    }
}

// MARK: - Hearing about one

/// SwiftUI has no word for a quick action, so the app's windows get this delegate beside SwiftUI's own
/// (`AppDelegate.application(_:configurationForConnecting:options:)`). It only listens.
final class QuickActionSceneDelegate: NSObject, UIWindowSceneDelegate {
    /// The app was not running: the action arrives with the window.
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        if let item = connectionOptions.shortcutItem { _ = Self.open(item) }
    }

    /// It was.
    func windowScene(
        _ windowScene: UIWindowScene,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) {
        completionHandler(Self.open(shortcutItem))
    }

    private static func open(_ item: UIApplicationShortcutItem) -> Bool {
        guard let action = QuickAction(type: item.type) else { return false }
        DispatchQueue.main.async { action.open() }
        return true
    }
}

extension AppDelegate {
    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        Self.sceneConfiguration(for: connectingSceneSession.role) ?? connectingSceneSession.configuration
    }

    /// The app's windows hear quick actions. CarPlay keeps the configuration Info.plist names for it,
    /// which is what it got while this method did not exist; nil is any other scene, left as it comes.
    static func sceneConfiguration(for role: UISceneSession.Role) -> UISceneConfiguration? {
        switch role {
        case .windowApplication:
            let configuration = UISceneConfiguration(name: nil, sessionRole: role)
            configuration.delegateClass = QuickActionSceneDelegate.self
            return configuration
        case .carTemplateApplication:
            return UISceneConfiguration(name: "CarPlay", sessionRole: role)
        default:
            return nil
        }
    }
}
#endif
