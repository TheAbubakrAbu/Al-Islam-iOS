// What's New (Abu, 2026-12-09: "always add what's new when you first open, make it automatic though and
// make sure you deal with it every time").
//
// The first time the app opens after an update, a sheet lists what changed in the new version (and in
// any version the reader skipped, up to three), then never again for that version. A fresh install sees
// the welcome instead and is never told what is "new". The notes live in WhatsNewNotes.swift, together
// with the rule for keeping them current; this file decides when they appear and draws them.
//
// When: the version is compared with the last one this device was shown (`whatsNew.lastSeenVersion`,
// device-local, spared by a keep-content reset through the `whatsNew.` prefix in
// `Settings.deviceOnlyStoragePrefixes`). The sheet waits for the launch, welcome, About You and iCloud
// covers to lift (`AppReveal`), then for the screen to be free (no sheet, dialog or keyboard), like the
// app's other launch prompts. It goes first: the update dialog and the review ask both wait while it is
// up (`ModalPresence`). The version counts as seen only once the sheet has stayed up for a second, so a
// launch that never got to show it, or whose sheet was knocked away at once, tries again at the next
// return to the app.
//
// Again: Settings › Credits › What's New opens it as a sheet, and the settings search lands on it as a
// page; both show every release in the notes.
//
// DEBUG: `-whatsNewShow` shows the newest notes on this launch whatever was seen; `-whatsNewLastSeen
// <version>` stores that version first, so the real rules run against it ("4.6.7" shows 4.6.8's notes).
// Any other scripted launch (a launch argument such as `-launchTabQuran`, a UI or unit test) leaves the
// sheet out and records nothing, so screenshot sweeps and tests never find it over their screen.
#if os(iOS)
import SwiftUI
import UIKit

struct WhatsNewItem: Identifiable {
    /// Stable across languages: "<version>-<feature>".
    let id: String
    /// An SF Symbol that exists on iOS 16.
    let symbol: String
    let tint: Color
    let title: String
    let detail: String
}

struct WhatsNewRelease: Identifiable {
    let version: String
    let items: [WhatsNewItem]
    var id: String { version }
}

// MARK: - The rule (pure, unit-tested in UnitTests/WhatsNewTests.swift)

enum WhatsNewGate {
    /// The most releases the sheet lists after an update. One, so it is short for a reader who skipped several too
    /// (Abu, 2026-12-30: "only do big important things"); the ones before it are in Settings.
    static let maxReleases = 1

    /// The releases to show on this launch, newest first.
    /// - `lastSeen`: the version this device was last shown (nil before this feature, or on a new install).
    /// - `installed`: the running version. Notes for a version newer than it (written ahead) never show.
    /// - `isNewInstall`: a fresh install, which gets the welcome and nothing "new".
    static func releasesToShow(lastSeen: String?, installed: String, isNewInstall: Bool,
                               catalog: [WhatsNewRelease]) -> [WhatsNewRelease] {
        let reached = catalog
            .filter { !AppUpdateChecker.isVersion($0.version, newerThan: installed) }
            .sorted { AppUpdateChecker.isVersion($0.version, newerThan: $1.version) }
        guard let lastSeen, !lastSeen.isEmpty else {
            // No record: a new install, or a reader updating from a version before What's New existed,
            // whose last version is unknown. They get the newest notes only.
            return isNewInstall ? [] : Array(reached.prefix(1))
        }
        return Array(reached.filter { AppUpdateChecker.isVersion($0.version, newerThan: lastSeen) }.prefix(maxReleases))
    }

    /// What to store once `installed` has been dealt with: never lower than what is stored already, so a
    /// TestFlight build older than the store version cannot bring old notes back.
    static func versionToRecord(installed: String, stored: String?) -> String {
        guard let stored, !stored.isEmpty, AppUpdateChecker.isVersion(stored, newerThan: installed) else { return installed }
        return stored
    }
}

// MARK: - When it appears

@MainActor
final class WhatsNewCenter {
    static let shared = WhatsNewCenter()

    enum Key {
        static let lastSeenVersion = "whatsNew.lastSeenVersion"
    }

    /// How long after the cover lifts the sheet waits, so it rises over a settled tab.
    private static let settleDelay: TimeInterval = 0.9
    /// How long it waits for the screen to be free before giving up until the app next comes forward.
    private static let patience = 120
    /// How long the sheet must stay on screen to count as read.
    private static let confirmDelay: TimeInterval = 1.0

    private let defaults = UserDefaults.standard
    /// Shown, or nothing to show: this launch is done with it.
    private var finished = false
    private var waiting: Task<Void, Never>?
    /// The automatic sheet is on screen now.
    private var sheetUp = false
    /// It stayed up long enough and the version is recorded.
    private var confirmed = false

    private init() {
        // Erase Everything is a fresh install, which records its version at the welcome. This launch is
        // already past that, so without this the notes rose over an app just erased, a launch later.
        NotificationCenter.default.addObserver(
            forName: Settings.contentErasedNotification, object: nil, queue: nil
        ) { _ in
            UserDefaults.standard.set(Self.installedVersion, forKey: Key.lastSeenVersion)
        }
    }

    nonisolated static var installedVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    /// Called when the app opens and each time it comes forward. Decides once per launch; when there are
    /// notes, waits for a free screen and hands them to `present`.
    func appOpened(present: @escaping @MainActor ([WhatsNewRelease]) -> Void) {
        guard !finished, waiting == nil else { return }
        // The welcome is up again for everyone: the notes keep for the next time the app opens.
        guard !RootAppearance.shared.welcomesBack else { finished = true; return }
        let installed = Self.installedVersion
        var forced = false
        #if DEBUG
        if let seeded = Self.launchValue("-whatsNewLastSeen") {
            defaults.set(seeded, forKey: Key.lastSeenVersion)
        }
        forced = ProcessInfo.processInfo.arguments.contains("-whatsNewShow")
        if !forced, Self.launchValue("-whatsNewLastSeen") == nil, Self.isScriptedLaunch {
            finished = true
            return
        }
        #endif
        var releases = WhatsNewGate.releasesToShow(
            lastSeen: defaults.string(forKey: Key.lastSeenVersion),
            installed: installed,
            // Read at the first frame, before the welcome's last page clears it.
            isNewInstall: Settings.shared.firstLaunch,
            catalog: WhatsNewCatalog.releases
        )
        if forced, releases.isEmpty { releases = Array(WhatsNewCatalog.releases.prefix(1)) }
        guard !releases.isEmpty else {
            record(installed)
            finished = true
            return
        }
        waiting = Task { @MainActor [weak self] in
            await AppReveal.waitUntilRevealed()
            try? await Task.sleep(nanoseconds: UInt64(Self.settleDelay * 1_000_000_000))
            for _ in 0..<Self.patience {
                guard let self, !Task.isCancelled else { return }
                if self.screenIsFree {
                    // Recorded once the sheet has stayed up (`sheetAppeared`), not here.
                    self.finished = true
                    self.waiting = nil
                    present(releases)
                    return
                }
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
            self?.waiting = nil
        }
    }

    /// The sheet is up. The notes count as seen once it has stayed up for `confirmDelay`: a sheet knocked
    /// away at once (a presentation racing it, the root redrawn under it) is not a read, so the version
    /// stays unrecorded and the next time the app comes forward they rise again.
    func sheetAppeared() {
        sheetUp = true
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(Self.confirmDelay * 1_000_000_000))
            guard let self, self.sheetUp, !self.confirmed else { return }
            self.confirmed = true
            self.record(Self.installedVersion)
        }
    }

    /// The sheet went, by the reader's hand or not. Gone before it counted: try again at the next return.
    func sheetDisappeared() {
        sheetUp = false
        if !confirmed { finished = false }
    }

    private func record(_ installed: String) {
        let stored = defaults.string(forKey: Key.lastSeenVersion)
        defaults.set(WhatsNewGate.versionToRecord(installed: installed, stored: stored), forKey: Key.lastSeenVersion)
    }

    /// On screen, in front, and nothing else asking for the reader: no sheet or dialog, no keyboard
    /// (a half-typed search keeps its focus), no presentation half way through.
    var screenIsFree: Bool {
        guard AppReveal.revealed,
              UIApplication.shared.applicationState == .active,
              !ModalPresence.isPresenting,
              !KeyboardPresence.isUp,
              let top = topmostViewController(),
              top.transitionCoordinator == nil, !top.isBeingPresented, !top.isBeingDismissed
        else { return false }
        return true
    }

    #if DEBUG
    private static func launchValue(_ flag: String) -> String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: flag), arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
    }

    /// A launch made by a script or a test rather than by a person: a test host, or any launch argument
    /// of the app's own (the system's -NS/-Apple/-com.apple ones do not count).
    static var isScriptedLaunch: Bool {
        let environment = ProcessInfo.processInfo.environment
        if environment["XCTestConfigurationFilePath"] != nil || environment["XCTestBundlePath"] != nil { return true }
        return ProcessInfo.processInfo.arguments.dropFirst().contains { argument in
            argument.hasPrefix("-") && !argument.hasPrefix("-NS") && !argument.hasPrefix("-Apple")
                && !argument.hasPrefix("-com.apple") && !argument.hasPrefix("-_")
        }
    }
    #endif
}

// MARK: - The root's hook

private struct WhatsNewSheetItem: Identifiable {
    let id = UUID()
    let releases: [WhatsNewRelease]
}

private struct WhatsNewPromptModifier: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase
    @State private var sheet: WhatsNewSheetItem?

    func body(content: Content) -> some View {
        content
            .onAppear { open() }
            .onChange(of: scenePhase) { phase in
                if phase == .active { open() }
            }
            // Hung off the root, outside the environment the root hands its tabs: the sheet brings its own.
            .sheet(item: $sheet) { item in
                WhatsNewView(releases: item.releases)
                    .onAppear { WhatsNewCenter.shared.sheetAppeared() }
                    .onDisappear { WhatsNewCenter.shared.sheetDisappeared() }
                    .smallMediumSheetPresentation(startLarge: true)
                    .environmentObject(Settings.shared)
                    .appFontDesign()
                    .regularIdiomTypeBoost()
                    .appearanceEnvironment()
            }
    }

    private func open() {
        WhatsNewCenter.shared.appOpened { releases in
            sheet = WhatsNewSheetItem(releases: releases)
        }
    }
}

extension SettingsSearchEntry {
    /// Settings search lands on every release's notes, as a page.
    static let whatsNewEntries: [SettingsSearchEntry] = [
        .init(title: "What's New", path: "Credits",
              keywords: "update updates release notes changes changelog new features version latest",
              destination: .whatsNew),
    ]
}

extension View {
    /// Shows what changed on the first open after an update. See `WhatsNewCenter`.
    func whatsNewPrompt() -> some View {
        modifier(WhatsNewPromptModifier())
    }
}

// MARK: - The screen

/// What's New: the app's icon and version over the notes of one or more releases. As a sheet (after an
/// update, or from Settings) it has the X and a Continue button; pushed from the settings search it is a
/// plain page.
struct WhatsNewView: View {
    private let settings = Settings.shared
    @Environment(\.appearance) private var appearance
    @Environment(\.dismiss) private var dismiss

    let releases: [WhatsNewRelease]
    var isSheet = true
    /// The older releases opened here. The newest is always open.
    @State private var unfolded: Set<String> = []

    var body: some View {
        if isSheet {
            SheetNavigationContainer {
                VStack(spacing: 0) {
                    // The notes fade out over their last few points instead of being cut by a hard
                    // line at the button; the bottom padding lets the last item clear the fade.
                    notes
                        .mask {
                            VStack(spacing: 0) {
                                Color.black
                                LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                                    .frame(height: 28)
                            }
                        }
                    continueBar
                }
                .navigationBarTitleDisplayMode(.inline)
                .sheetDismissToolbar()
            }
        } else {
            notes
                .navigationTitle(String(localized: "What's New"))
                .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var notes: some View {
        ScrollView {
            // Lazy: the pictures are models and skies, and an older release opened here can hold eighty notes.
            LazyVStack(alignment: .leading, spacing: 0) {
                header
                    .padding(.bottom, 28)
                ForEach(releases) { release in
                    let isNewest = release.id == releases.first?.id
                    if !isNewest { olderVersion(release.version) }
                    if isNewest || unfolded.contains(release.id) {
                        ForEach(release.items) { item in
                            WhatsNewItemRow(item: item)
                                .padding(.bottom, 26)
                        }
                    }
                }
            }
            .padding(.horizontal, 26)
            .padding(.top, 8)
            .padding(.bottom, 28)
            // Lines of reading length on an iPad, centered.
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
    }

    private var header: some View {
        VStack(spacing: 12) {
            Image(AppIdentifiers.appName)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 72, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 17, style: .continuous)
                        .strokeBorder(appearance.accent.opacity(0.35), lineWidth: 1)
                )
                .shadow(color: appearance.accent.opacity(0.35), radius: 14, x: 0, y: 6)
                .accessibilityHidden(true)

            Text(String(localized: "What's New"))
                .font(.largeTitle.bold())
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)

            Text(subtitle.localizedDigits)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(appearance.accent)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(ChipShape(.subheadline).fill(appearance.accent.opacity(0.14)))
        }
        .frame(maxWidth: .infinity)
    }

    /// "Al-Islam 4.6.8": the newest release, whose notes are the ones open under it.
    private var subtitle: String {
        guard let release = releases.first else { return AppIdentifiers.displayName }
        return String(localized: "\(AppIdentifiers.displayName) \(release.version)", comment: "What's New: app name and version")
    }

    /// A release before the newest, folded to its number: its notes open under it.
    private func olderVersion(_ version: String) -> some View {
        let isOpen = unfolded.contains(version)
        return Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut) { if isOpen { unfolded.remove(version) } else { unfolded.insert(version) } }
        } label: {
            HStack {
                // The catalog's "Version %@", already in every language.
                Text(String(localized: "Version \(version)").localizedDigits)
                    .font(.headline)
                    .foregroundColor(.primary)
                Spacer(minLength: 8)
                Image(systemName: "chevron.down")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.secondary)
                    .rotationEffect(.degrees(isOpen ? 180 : 0))
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .top) { Divider() }
        .padding(.bottom, isOpen ? 16 : 0)
        .accessibilityAddTraits(.isHeader)
        .accessibilityValue(isOpen ? String(localized: "Expanded") : String(localized: "Collapsed"))
    }

    private var continueBar: some View {
        Button {
            settings.hapticFeedback()
            dismiss()
        } label: {
            Text(String(localized: "Continue"))
                .font(.headline)
        }
        .buttonStyle(.glassAction)
        .frame(maxWidth: 560)
        .padding(.horizontal, 24)
        .padding(.top, 10)
        .padding(.bottom, BottomBarCushion.standard)
    }
}

/// One change: its picture (`FeatureArt.byNote`), the title, and a line or two on it. A note from before the pictures
/// has its symbol on a tinted chip beside them instead.
private struct WhatsNewItemRow: View {
    let item: WhatsNewItem

    var body: some View {
        Group {
            if let art = FeatureArt.byNote[item.id] {
                VStack(alignment: .leading, spacing: 10) {
                    FeaturePicture(art: art, tint: item.tint, height: 104)
                    words
                }
            } else {
                HStack(alignment: .top, spacing: 16) {
                    AccentIconChip(systemImage: NewerSymbol.named(item.symbol), tint: item.tint, size: 42)
                    words
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(item.title)
                .font(.headline)
                .foregroundColor(.primary)
            Text(item.detail.localizedDigits)
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
#endif
