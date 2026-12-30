#if os(iOS) && HAS_ICLOUD_BACKUP
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Settings: iCloud

/// One switch, how it stands, and Sync Now; the one question worth asking when another device has a backup of its own;
/// everything else a door down (Abu, 2026-12-29: "easy and simple and following the motto"; guide, section 14).
struct CloudBackupSettingsView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var manager = CloudBackupManager.shared

    @State private var errorMessage: String?
    /// Turned on with other devices' backups in the account: which one is asked before anything is saved.
    @State private var choosing = false
    @State private var working = false

    var body: some View {
        List {
            Group {
                switchSection
                if manager.isEnabled { statusSection }
                if let offer = manager.offeredProfile, manager.isEnabled || choosing { offerSection(offer) }
                MoreOptionsSection(caption: String(localized: "What's included, other backups, earlier copies"), tint: SettingsTint.hadith) {
                    CloudMoreOptionsView()
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .animation(.easeInOut(duration: 0.25), value: manager.isEnabled)
        .animation(.easeInOut(duration: 0.25), value: manager.offeredProfile?.id)
        .animation(.easeInOut(duration: 0.25), value: choosing)
        .navigationTitle("iCloud")
        .navigationBarTitleDisplayMode(.inline)
        .task { await refresh() }
        .refreshable { await refresh() }
    }

    // MARK: The switch

    private var switchSection: some View {
        Section {
            SettingsToggle(String(localized: "Sync with iCloud"), systemImage: "icloud.fill", chipTint: SettingsTint.hadith,
                           isOn: Binding(get: { manager.isEnabled || choosing || working }, set: { $0 ? turnOn() : turnOff() }))
                .disabled(working)
            if let errorMessage, !manager.isEnabled {
                Text(errorMessage).font(.footnote).foregroundColor(.red)
            }
        } footer: {
            if !manager.isEnabled {
                Text(manager.accountAvailable == false
                     ? "Sign in to iCloud in the Settings app first."
                     : "Keep your bookmarks, prayers, khatm, journal and settings in your own iCloud, and the same on every device you use. Your location is never included.")
            }
        }
    }

    private func turnOn() {
        errorMessage = nil
        working = true
        Task {
            defer { working = false }
            guard await manager.refreshAccountStatus() else {
                errorMessage = CloudBackupManager.Failure.noAccount.localizedDescription
                return
            }
            _ = try? await manager.listProfiles()
            if manager.offeredProfile != nil { choosing = true } else { await start() }
        }
    }

    /// A backup of its own, named after the device; the name is under More Options.
    private func start() async {
        do {
            try await manager.createProfile(nickname: "")
            choosing = false
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func turnOff() {
        guard manager.isEnabled else { choosing = false; return }
        RemovalConfirmation.present(
            title: String(localized: "Stop syncing this \(CloudDevice.kind)?"),
            message: manager.isShared
                ? String(localized: "Everything stays on this \(CloudDevice.kind) and on your other devices, but what changes on one no longer reaches the other.")
                : String(localized: "Everything stays on this \(CloudDevice.kind), and the backup stays in iCloud as it is now."),
            confirmTitle: String(localized: "Stop Syncing")
        ) { manager.disable() }
    }

    // MARK: How it stands

    private var statusSection: some View {
        Section {
            HStack(spacing: 8) {
                SettingsRowLabel(title: statusTitle, systemImage: statusSymbol, tint: hasTrouble ? .orange : .green,
                                 value: manager.isBusy ? nil : manager.lastSavedAt.map(CloudProfileCard.relative))
                if manager.isBusy {
                    Spacer(minLength: 8)
                    ProgressView()
                }
            }
            .accessibilityElement(children: .combine)
            Button {
                settings.hapticFeedback()
                syncNow()
            } label: {
                SettingsActionLabel(title: String(localized: "Sync Now"), systemImage: "arrow.triangle.2.circlepath")
            }
            .disabled(manager.isBusy)
            if let errorMessage {
                Text(errorMessage).font(.footnote).foregroundColor(.red)
            }
        } footer: {
            Text(statusFooter)
        }
    }

    private var hasTrouble: Bool {
        switch manager.status {
        case .idle, .saving, .saved: return false
        default: return true
        }
    }

    private var statusTitle: String {
        if manager.isBusy { return String(localized: "Syncing...") }
        if hasTrouble { return manager.isShared ? String(localized: "Not in Sync") : String(localized: "Not Backed Up") }
        if manager.changesAreWaiting { return String(localized: "Changes Waiting") }
        return manager.isShared ? String(localized: "In Sync") : String(localized: "Backed Up")
    }

    private var statusSymbol: String { hasTrouble ? "exclamationmark" : "checkmark" }

    /// Two plain lines at most: who shares it, and when it happens.
    private var statusFooter: String {
        if hasTrouble { return manager.status.line }
        if manager.changesAreWaiting { return String(localized: "Something new came from another device. It shows up here once you close what you are reading.") }
        guard manager.isShared else {
            return String(localized: "Saved when you leave the app. Any other device signed in to your iCloud can share this backup.")
        }
        return String(localized: "This \(CloudDevice.kind) and \(Self.others(manager.otherDeviceKinds)) share one backup, so what you do on one shows up on the other. They catch up when you open or leave the app.")
    }

    /// "your iPhone", "your iPhone and your iPad".
    static func others(_ kinds: [String]) -> String {
        let names = kinds.map { $0 == CloudDevice.kind ? String(localized: "your other \($0)") : String(localized: "your \($0)") }
        guard let first = names.first else { return String(localized: "your other devices") }
        return names.dropFirst().reduce(first) { String(localized: "\($0) and \($1)") }
    }

    private func syncNow() {
        errorMessage = nil
        Task {
            // For the review prompt (AppReview.swift): a sync the user asked for and got is a small win, and one that
            // failed is no moment to ask for anything.
            do {
                try await manager.syncNow()
                AppReviewManager.shared.bank(.small)
            } catch {
                // The status under the row says why.
                if !hasTrouble { errorMessage = error.localizedDescription }
                AppReviewManager.shared.noteSetback(.major)
            }
        }
    }

    // MARK: The one question

    private func offerSection(_ offer: CloudBackupManager.ProfileSummary) -> some View {
        CloudShareOfferSection(offer: offer, isStarting: choosing, working: working, share: {
            working = true
            errorMessage = nil
            Task {
                do {
                    try await manager.join(offer)
                    choosing = false
                } catch {
                    errorMessage = error.localizedDescription
                }
                working = false
            }
        }, keepApart: {
            manager.keepApart(offer)
            guard choosing else { return }
            working = true
            Task { await start(); working = false }
        })
    }

    private func refresh() async {
        guard await manager.refreshAccountStatus() else { return }
        do { _ = try await manager.listProfiles() } catch { errorMessage = error.localizedDescription }
    }
}

/// "Your iPhone has its own backup": the picture of the two devices, what the other holds, and one tap.
struct CloudShareOfferSection: View {
    let offer: CloudBackupManager.ProfileSummary
    /// This device has no backup yet: the other answer is one of its own.
    let isStarting: Bool
    let working: Bool
    let share: () -> Void
    let keepApart: () -> Void

    @Environment(\.appearance) private var appearance

    private var kind: String { offer.deviceKind.isEmpty ? String(localized: "other device") : offer.deviceKind }
    /// Two iPhones: which of them is meant.
    private var isSameKind: Bool { offer.deviceKind == CloudDevice.kind }

    var body: some View {
        Section {
            VStack(spacing: 14) {
                HStack(spacing: 14) {
                    Image(systemName: CloudProfileCard.symbol(for: offer.deviceKind))
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(appearance.accent)
                    Image(systemName: CloudDevice.symbol)
                }
                .font(.system(size: 34))
                .foregroundStyle(.primary)
                .accessibilityHidden(true)

                VStack(spacing: 4) {
                    Text(isSameKind ? "Your other \(kind) has its own backup" : "Your \(kind) has its own backup")
                        .font(.headline)
                    Text(offer.summary.isEmpty ? String(localized: "Saved \(CloudProfileCard.relative(offer.updatedAt))")
                                               : String(localized: "Saved \(CloudProfileCard.relative(offer.updatedAt)): \(offer.summary)"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

                VStack(spacing: 6) {
                    Button {
                        Settings.shared.hapticFeedback()
                        share()
                    } label: {
                        HStack(spacing: 8) {
                            if working { ProgressView().tint(appearance.accent) }
                            Text(isSameKind ? "Use the Same as My Other \(kind)" : "Use the Same as My \(kind)").font(.headline)
                        }
                    }
                    .buttonStyle(.glassAction)
                    Button(isStarting ? String(localized: "Start a Separate Backup") : String(localized: "Keep Them Separate")) {
                        Settings.shared.hapticFeedback()
                        keepApart()
                    }
                    .buttonStyle(.plain)
                    .font(.subheadline)
                    .foregroundStyle(appearance.accent)
                    .frame(minHeight: 44)
                }
                .disabled(working)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 10)
        } footer: {
            Text(footer)
        }
    }

    /// Why there were two, what sharing one does, and whose settings stand: the answer in two lines.
    private var footer: String {
        let settings = isSameKind ? String(localized: "Everything on both is kept, and this \(kind) takes the settings of the other.")
            : CloudDevice.kind == "iPhone" ? String(localized: "Everything on both is kept, and your \(kind) takes this iPhone's settings.")
            : String(localized: "Everything on both is kept, and this \(CloudDevice.kind) takes your \(kind)'s settings.")
        return isStarting ? settings : String(localized: "Until now each device kept a backup of its own.") + " " + settings
    }
}

// MARK: - More Options

/// Everything the first page leaves out: what a backup holds and what has happened, the other backups in the account,
/// and copies to go back to.
struct CloudMoreOptionsView: View {
    private let settings = Settings.shared
    @ObservedObject private var manager = CloudBackupManager.shared

    @State private var renaming = false
    @State private var restoreCandidate: CloudBackupManager.ProfileSummary?
    @State private var fileCandidate: CloudFileCandidate?
    @State private var importing = false
    /// Shown beside the file buttons, where the tap was: a refused file must not report at the top of a page scrolled
    /// to its bottom.
    @State private var fileMessage: String?
    @State private var errorMessage: String?
    @State private var inventory: ContentInventory?
    @State private var copies = 0

    var body: some View {
        List {
            Group {
                thisBackupSection
                copiesSection
            }
            .themedListRowBackground()
            // Its cards stand on the page itself, each on a ground of its own.
            if !manager.profiles.isEmpty { profilesSection }
        }
        .applyConditionalListStyle()
        .navigationTitle("More Options")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            copies = manager.earlierCopies().count
            inventory = await ContentInventory.measured()
            // Come straight here from search: the page before this one, which reads the list, was never open.
            guard manager.profiles.isEmpty, await manager.refreshAccountStatus() else { return }
            _ = try? await manager.listProfiles()
        }
        .sheet(item: $restoreCandidate) { CloudRestoreSheet(source: .profile($0)) }
        .sheet(item: $fileCandidate) { CloudRestoreSheet(source: .file(name: $0.name, snapshot: $0.snapshot, bytes: $0.bytes)) }
        .sheet(isPresented: $renaming) { CloudRenameSheet(current: manager.nickname) }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.item], onCompletion: pickedFile)
    }

    private var thisBackupSection: some View {
        Section(header: Text("THIS BACKUP"), footer: Text("Backups live in your private iCloud. Nobody else can read them, and nothing is sent anywhere else.")) {
            if manager.isEnabled {
                Button {
                    settings.hapticFeedback()
                    renaming = true
                } label: {
                    HStack(spacing: 10) {
                        SettingsRowLabel(title: String(localized: "Name"), systemImage: "tag.fill", value: manager.nickname)
                        Image(systemName: "pencil")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                            .accessibilityHidden(true)
                    }
                    // A list button tints its label, and the value and pencil are hierarchical styles that would come
                    // out in the accent; read-outs stay grey. `Color.primary`, the label colour: the hierarchical
                    // `.primary` would itself resolve to the tint.
                    .foregroundStyle(Color.primary)
                }
                .accessibilityHint("Renames this backup")
            }
            NavigationLink(destination: LazyDestination { CloudContentsView() }) {
                SettingsRowLabel(title: String(localized: "What's Included"), systemImage: "list.bullet.rectangle.fill",
                                 subtitle: inventory.map { String(localized: "\($0.sizeLine) · \($0.summaryLine)") } ?? String(localized: "Everything you made, category by category"))
            }
            if manager.isEnabled || !manager.history.isEmpty {
                NavigationLink(destination: LazyDestination { CloudHistoryView() }) {
                    SettingsRowLabel(title: String(localized: "History"), systemImage: "clock.arrow.circlepath",
                                     subtitle: manager.latestEventLine ?? String(localized: "Nothing yet"))
                }
            }
        }
    }

    /// Copies to go back to: the ones the app keeps before another device's changes come in, and a file the person keeps.
    private var copiesSection: some View {
        Section(header: Text("COPIES"), footer: Text("A backup file holds the same things as iCloud, for someone with another Apple Account or without iCloud.")) {
            if copies > 0 {
                NavigationLink(destination: LazyDestination { CloudEarlierCopiesView() }) {
                    SettingsRowLabel(title: String(localized: "Earlier Copies"), systemImage: "clock.fill",
                                     subtitle: String(localized: "This \(CloudDevice.kind) before other devices' changes came in"))
                }
            }
            Button {
                settings.hapticFeedback()
                exportFile()
            } label: {
                SettingsActionLabel(title: String(localized: "Export a Backup File"), systemImage: "square.and.arrow.up")
            }
            Button {
                settings.hapticFeedback()
                fileMessage = nil
                importing = true
            } label: {
                SettingsActionLabel(title: String(localized: "Restore from a File"), systemImage: "doc.badge.arrow.up")
            }
            if let fileMessage {
                Text(fileMessage).font(.footnote).foregroundColor(.red)
            }
        }
    }

    private var profilesSection: some View {
        Section(header: Text("BACKUPS IN YOUR ICLOUD"), footer: Text(profilesFooter)) {
            ForEach(manager.profiles) { profile in
                Menu {
                    if !manager.isOwn(profile) {
                        Button { share(profile) } label: { Label("Share This Backup", systemImage: "arrow.clockwise.icloud") }
                        Button { restoreCandidate = profile } label: { Label("Copy Its Things Here", systemImage: "arrow.down.circle") }
                        Divider()
                    }
                    Button(role: .destructive) { confirmDelete(profile) } label: { Label("Delete from iCloud", systemImage: "trash") }
                } label: {
                    CloudProfileCard(profile: profile, isOwn: manager.isOwn(profile), selected: false)
                }
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
            if let errorMessage {
                Text(errorMessage).font(.footnote).foregroundColor(.red).themedListRowBackground()
            }
        }
    }

    private var profilesFooter: String {
        String(localized: "Up to \(CloudBackupManager.maxProfiles), so a family on one Apple Account can each have their own. A backup you stopped using stays until you delete it.")
    }

    // MARK: Actions

    private func share(_ profile: CloudBackupManager.ProfileSummary) {
        errorMessage = nil
        Task {
            do { try await manager.join(profile) } catch { errorMessage = error.localizedDescription }
            copies = manager.earlierCopies().count
        }
    }

    private func exportFile() {
        fileMessage = nil
        do {
            presentSystemShareSheet(items: [try manager.exportFile()])
        } catch {
            fileMessage = error.localizedDescription
        }
    }

    private func pickedFile(_ result: Result<URL, Error>) {
        switch result {
        case .failure(let error):
            fileMessage = error.localizedDescription
        case .success(let url):
            do {
                let imported = try CloudBackupManager.importFile(url)
                fileCandidate = CloudFileCandidate(name: url.lastPathComponent, snapshot: imported.snapshot, bytes: imported.bytes)
            } catch {
                fileMessage = "\u{201C}\(url.lastPathComponent)\u{201D}: \(error.localizedDescription)"
                manager.noteRefusedFile(url.lastPathComponent, reason: error.localizedDescription)
            }
        }
    }

    private func confirmDelete(_ profile: CloudBackupManager.ProfileSummary) {
        let own = manager.isOwn(profile)
        let consequence = !own ? nil : manager.isShared
            ? String(localized: "This \(CloudDevice.kind) stops syncing. Your other devices start the backup again the next time they sync; turn iCloud off there first if you want it gone.")
            : String(localized: "This \(CloudDevice.kind) uses it, and stops syncing.")
        RemovalConfirmation.present(
            title: String(localized: "Delete \u{201C}\(profile.nickname)\u{201D} from iCloud?"),
            message: [profile.summary.isEmpty ? nil : String(localized: "It holds \(profile.summary)."), consequence,
                      String(localized: "This cannot be undone.")].compactMap { $0 }.joined(separator: " "),
            confirmTitle: String(localized: "Delete Backup")
        ) {
            errorMessage = nil
            Task {
                do { try await manager.delete(profile) } catch { errorMessage = error.localizedDescription }
            }
        }
    }
}

/// A backup file or an earlier copy, read and waiting for the restore sheet.
struct CloudFileCandidate: Identifiable {
    let name: String
    let snapshot: CloudSnapshot
    let bytes: Int
    var id: String { name + "\(bytes)" }
}

// MARK: - Earlier Copies

/// This device as it was before another one's changes came in: one a day for a week, and the one from before it first
/// shared a backup. Tapped, one is compared with what is here and brought back the way a backup file is.
struct CloudEarlierCopiesView: View {
    @State private var copies: [CloudSyncFiles.Copy] = []
    @State private var candidate: CloudFileCandidate?
    @State private var message: String?

    var body: some View {
        List {
            Section(footer: Text("Kept on this \(CloudDevice.kind) only: one a day for a week, and the one from before it first shared a backup.")) {
                if copies.isEmpty { EmptyStateView("Nothing yet.", symbol: "clock", size: .page) }
                ForEach(copies) { copy in
                    Button {
                        Settings.shared.hapticFeedback()
                        open(copy)
                    } label: {
                        SettingsRowLabel(title: ClockFormat.dayAndTime(copy.date), systemImage: copy.isFromJoining ? "flag.fill" : "clock.fill",
                                         subtitle: copy.isFromJoining ? String(localized: "Before sharing a backup") : ByteCountFormatter.string(fromByteCount: Int64(copy.bytes), countStyle: .file),
                                         showsChevron: true)
                            .foregroundStyle(Color.primary)
                    }
                    .swipeActions {
                        Button(role: .destructive) {
                            CloudBackupManager.shared.remove(copy)
                            withAnimation { copies.removeAll { $0 == copy } }
                        } label: { Label("Delete", systemImage: "trash") }
                    }
                }
                if let message { Text(message).font(.footnote).foregroundColor(.red) }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Earlier Copies")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { copies = CloudBackupManager.shared.earlierCopies() }
        .sheet(item: $candidate) { CloudRestoreSheet(source: .file(name: $0.name, snapshot: $0.snapshot, bytes: $0.bytes), isEarlierCopy: true) }
    }

    private func open(_ copy: CloudSyncFiles.Copy) {
        do {
            candidate = CloudFileCandidate(name: ClockFormat.dayAndTime(copy.date), snapshot: try CloudSnapshot.decode(Data(contentsOf: copy.url)), bytes: copy.bytes)
        } catch {
            message = error.localizedDescription
        }
    }
}
#endif
