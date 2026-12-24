#if os(iOS) && HAS_ICLOUD_BACKUP
import SwiftUI
import UniformTypeIdentifiers

// MARK: - The welcome offer (a root stage, after About You)

/// "Save your progress to iCloud?": one screen, once, right after the welcome (Docs/Engineering/iCloud
/// Sync Guide.md, section 8). Optional; "Skip" (Not Now until 2026-10-19) is never asked again, the page
/// in Settings takes over from there. A stage and not a sheet for the reason About You is one: every
/// launch prompt waits behind it instead of racing it. On a new install it reads as the last page of the
/// welcome (SplashScreen.swift), which fades onto it.
///
/// Three states, one screen: no iCloud account (explains, offers Continue), an account with no
/// profiles yet (name this device, start), an account with profiles already in it (pick one to
/// restore onto this device, or start a new one).
struct CloudOfferView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var manager = CloudBackupManager.shared
    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.layoutDirection) private var layoutDirection

    /// True when Settings shows it again as a sheet ("Set Up iCloud Backup").
    var presentedAsSheet = false
    /// True right after the welcome (a new install): the welcome's dots carry on, the last one lit.
    var followsWelcome = false
    /// False while the welcome still covers this stage. After the welcome the page drifts in as the
    /// welcome fades off it, the way each of the welcome's pages follows the one before
    /// (WelcomePages.swift, `welcomePage`), instead of lying under the fade already standing.
    var isShowing = true

    @State private var nickname = CloudDevice.suggestedNickname
    @State private var checked = false
    @State private var working = false
    @State private var errorMessage: String?
    @State private var restoreCandidate: CloudBackupManager.ProfileSummary?
    @FocusState private var nameFocused: Bool

    private var isDarkMode: Bool { (settings.colorScheme ?? systemColorScheme) == .dark }
    private var accent: Color { settings.accentColor.color }
    private var contentHeld: Bool { followsWelcome && !isShowing }

    private static let nameCardID = "cloudOfferNameCard"

    var body: some View {
        ZStack {
            backdrop

            VStack(spacing: 0) {
                // The welcome's dots where its bar held them, so the page stands where its pages do
                // (the room is kept without them too: everyone who already had the app meets this alone).
                if !presentedAsSheet {
                    // 19 and 54: where the welcome's navigation bar puts its dots and ends (iPhone 17 Pro).
                    WelcomeProgressDots(count: SplashScreen.dotCount, index: SplashScreen.dotCount - 1)
                        .padding(.top, 19)
                        .frame(height: 54, alignment: .top)
                        .opacity(followsWelcome ? 1 : 0)
                        .accessibilityHidden(!followsWelcome)
                }

                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 22) {
                            header
                            if !checked {
                                LoadingStateView(message: nil, symbol: "icloud", size: .page)
                            } else if manager.accountAvailable == false {
                                noAccountCard
                            } else {
                                if !manager.profiles.isEmpty { existingProfiles }
                                newProfileCard
                            }
                            if let errorMessage {
                                Text(errorMessage)
                                    .font(.footnote)
                                    .foregroundColor(.red)
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            // What the typing scroll lands on: the card and any error above it, with the
                            // stack's own spacing left between them and the Save button.
                            Color.clear
                                .frame(height: 0)
                                .id(Self.nameCardID)
                        }
                        .frame(maxWidth: 560)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 22)
                        .padding(.top, presentedAsSheet ? 24 : 8)
                        .padding(.bottom, 16)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    // The keyboard lifts the Save button with it, and the card it was under stayed put,
                    // half hidden behind the button while the name was being typed: once the keyboard
                    // has taken its room, the whole card is brought up above the button.
                    .onChange(of: nameFocused) { focused in
                        guard focused else { return }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                            withAnimation(.easeOut(duration: 0.25)) {
                                proxy.scrollTo(Self.nameCardID, anchor: .bottom)
                            }
                        }
                    }
                }
                // Clear and a little to the trailing side while the welcome covers it (`isShowing`).
                // The welcome's last page has already drifted off when the welcome starts to fade,
                // so this comes in under the fade at once. The bar does not move: it stands where
                // the welcome's did.
                .opacity(contentHeld ? 0 : 1)
                .offset(x: contentHeld ? welcomePageShift(toward: .trailing, layoutDirection) : 0)
                .animation(.easeOut(duration: 0.4), value: contentHeld)

                actions
                    .frame(maxWidth: 560)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 16)
            }
        }
        .task { await check() }
        .sheet(item: $restoreCandidate) { profile in
            CloudRestoreSheet(source: .profile(profile), claimAfterwards: true) { finish() }
        }
    }

    /// The welcome's header (WelcomePages.swift), so this reads as one more page of it.
    private var header: some View {
        WelcomeHeader(systemImage: "icloud.fill",
                      title: String(localized: "Save your progress to iCloud?"),
                      text: String(localized: "Bookmarks, prayer tracker, khatm, journal and settings, in your own private iCloud. Optional."))
    }

    private var noAccountCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Not signed in to iCloud", systemImage: "person.crop.circle.badge.exclamationmark")
                .font(.headline)
            Text("Sign in to iCloud in the Settings app, then turn on iCloud Backup in \(AppIdentifiers.displayName)'s Settings whenever you like.")
                .font(.footnote)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardSurface(selected: false))
    }

    private var existingProfiles: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ALREADY IN YOUR ICLOUD")
                .font(.caption.weight(.semibold))
                .foregroundColor(.secondary)
                .padding(.leading, 4)
            ForEach(manager.profiles) { profile in
                Button {
                    settings.hapticFeedback()
                    restoreCandidate = profile
                } label: {
                    CloudProfileCard(profile: profile, isOwn: false, selected: false)
                }
                .buttonStyle(.plain)
                .disabled(working)
            }
            Text("Choosing one restores it onto this \(CloudDevice.kind) and carries it on from here.")
                .font(.footnote)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, 4)
        }
    }

    private var newProfileCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !manager.profiles.isEmpty {
                Text("OR START A NEW ONE")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.secondary)
                    .padding(.leading, 4)
            }
            VStack(alignment: .leading, spacing: 10) {
                Text("Name this backup")
                    .font(.headline)
                CloudNameField(text: $nickname, isFocused: $nameFocused) { nameFocused = false }
                    .disabled(working)
                Text(manager.profiles.count >= CloudBackupManager.maxProfiles
                     ? "You already have \(CloudBackupManager.maxProfiles) profiles. Delete one in Settings to add another."
                     : "The name you will see when restoring.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardSurface(selected: true))
        }
    }

    /// The accent card is the one this screen asks about; its edge stays faint, so the field's own
    /// accent ring is the only strong line while a name is being typed.
    private func cardSurface(selected: Bool) -> some View {
        RoundedRectangle(cornerRadius: 20, style: .continuous)
            .fill(selected ? accent.opacity(isDarkMode ? 0.14 : 0.10) : Color(UIColor.secondarySystemBackground))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(selected ? accent.opacity(0.28) : Color.primary.opacity(0.08), lineWidth: 1)
            )
    }

    private var canStart: Bool {
        checked && manager.accountAvailable == true && !working && manager.profiles.count < CloudBackupManager.maxProfiles
    }

    /// The welcome's bar (WelcomePages.swift): Save (or Start a New Backup) with Skip under it, or
    /// Continue and Skip when there is no iCloud account to save to (every welcome page has a Skip).
    @ViewBuilder
    private var actions: some View {
        if manager.accountAvailable == false {
            WelcomeActionBar(primaryTitle: String(localized: "Continue"), primaryAction: finish,
                             secondaryTitle: String(localized: "Skip"), secondaryIdentifier: "welcomeSkip", secondaryAction: finish)
        } else {
            WelcomeActionBar(
                primaryTitle: working ? String(localized: "Saving...") : (manager.profiles.isEmpty ? String(localized: "Save to iCloud") : String(localized: "Start a New Backup")),
                primaryEnabled: canStart || working,
                primaryBusy: working,
                primaryAction: start,
                secondaryTitle: String(localized: "Skip"),
                secondaryIdentifier: "welcomeSkip",
                secondaryAction: finish
            )
        }
    }

    private func check() async {
        guard !checked else { return }
        if await manager.refreshAccountStatus() {
            _ = try? await manager.listProfiles()
        }
        checked = true
    }

    private func start() {
        nameFocused = false
        working = true
        errorMessage = nil
        Task {
            do {
                try await manager.createProfile(nickname: nickname)
                finish()
            } catch {
                errorMessage = error.localizedDescription
            }
            working = false
        }
    }

    /// Ends the stage (or the sheet). Answered or skipped, the offer is not made again.
    private func finish() {
        if presentedAsSheet {
            dismiss()
            return
        }
        withAnimation {
            settings.cloudOfferVersionSeen = Settings.cloudOfferCurrentVersion
        }
    }

    private var backdrop: some View {
        ZStack(alignment: .top) {
            Color(UIColor.systemBackground)
            RadialGradient(
                colors: [accent.opacity(isDarkMode ? 0.22 : 0.14), .clear],
                center: .top, startRadius: 10, endRadius: 380
            )
            .frame(height: 420)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - The name field

/// Where a backup's name is typed: the welcome offer and the Rename sheet. Built like the app's other
/// standalone field (Ask AI's question bar), plain text on the app's glass, which at this height is a
/// capsule; it replaced a `.roundedBorder` field, the old UIKit box that read as a black slot in dark
/// mode (Abu, 2026-10-10: "iCloud backup needs to look prettier especially text field"). The device it
/// names sits at the leading end and Clear at the trailing end, the two ends the HIG gives a field,
/// and the accent rings it while it is being edited. Typing stops at
/// `CloudBackupManager.nicknameLimit`, where the manager would cut the name anyway.
struct CloudNameField: View {
    @Environment(\.appearance) private var appearance

    @Binding var text: String
    var isFocused: FocusState<Bool>.Binding
    var onSubmit: () -> Void = {}

    var body: some View {
        let focused = isFocused.wrappedValue
        HStack(spacing: 10) {
            Image(systemName: CloudDevice.symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(appearance.accent)
                .frame(width: 22)
                .accessibilityHidden(true)

            // The placeholder is what an empty name becomes (`CloudBackupManager.cleanNickname`).
            TextField(CloudDevice.suggestedNickname, text: $text)
                .font(.headline)
                .textFieldStyle(.plain)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused(isFocused)
                .onSubmit(onSubmit)
                .accessibilityLabel("Backup name")

            // While editing, as iOS shows its own Clear button.
            if focused, !text.isEmpty {
                Button {
                    Settings.shared.hapticFeedback()
                    text = ""
                    isFocused.wrappedValue = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.body)
                        .foregroundStyle(.tertiary)
                        .frame(width: 30, height: 30)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear name")
                .transition(.opacity)
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, focused && !text.isEmpty ? 8 : 16)
        .frame(minHeight: 52)
        .contentSurface(clear: true, rectangle: true, interactive: false)
        .overlay(
            RoundedRectangle(cornerRadius: GlassCorner.rectangle, style: .continuous)
                .strokeBorder(focused ? appearance.accent : Color.primary.opacity(0.12), lineWidth: focused ? 1.5 : 1)
                .allowsHitTesting(false)
        )
        .contentShape(RoundedRectangle(cornerRadius: GlassCorner.rectangle, style: .continuous))
        .onTapGesture { isFocused.wrappedValue = true }
        .animation(.easeOut(duration: 0.15), value: focused)
        .animation(.easeOut(duration: 0.15), value: text.isEmpty)
        .onChange(of: text) { newValue in
            if newValue.count > CloudBackupManager.nicknameLimit {
                text = String(newValue.prefix(CloudBackupManager.nicknameLimit))
            }
        }
    }
}

// MARK: - One profile, as a card

struct CloudProfileCard: View {
    @Environment(\.appearance) private var appearance
    let profile: CloudBackupManager.ProfileSummary
    let isOwn: Bool
    let selected: Bool

    private var accent: Color { appearance.accent }

    private var deviceSymbol: String {
        switch profile.deviceKind {
        case "iPad": return "ipad"
        case "Mac": return "desktopcomputer"
        default: return "iphone"
        }
    }

    var body: some View {
        HStack(spacing: 14) {
            AccentIconChip(systemImage: deviceSymbol, size: 40)
            details
            Spacer(minLength: 8)
            trailing
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .background(surface)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(profile.nickname)
                    .font(.headline)
                    .foregroundColor(.primary)
                if isOwn {
                    Text("This \(CloudDevice.kind)")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(ChipShape(.caption2).fill(accent.opacity(0.18)))
                }
            }
            // Leading on purpose: inside a Menu's label a wrapped line centred itself.
            Text(Self.detailLine(profile))
                .font(.footnote)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            if !profile.summary.isEmpty {
                Text(profile.summary)
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private var trailing: some View {
        if selected {
            Image(systemName: "checkmark.circle.fill")
                .font(.title3)
                .foregroundColor(accent)
        } else if profile.isNewerThanThisApp {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(.orange)
                .accessibilityLabel("Made by a newer version of the app")
        }
    }

    private var surface: some View {
        let fill: Color = selected ? accent.opacity(0.16) : Color(UIColor.secondarySystemBackground)
        let stroke: Color = selected ? accent : Color.primary.opacity(0.08)
        return RoundedRectangle(cornerRadius: 20, style: .continuous)
            .fill(fill)
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(stroke, lineWidth: selected ? 2 : 1)
            )
    }

    static func detailLine(_ profile: CloudBackupManager.ProfileSummary) -> String {
        var parts = [profile.deviceKind.isEmpty ? String(localized: "Device") : profile.deviceKind]
        parts.append(String(localized: "saved \(relative(profile.updatedAt))"))
        if profile.payloadBytes > 0 { parts.append(ByteCountFormatter.string(fromByteCount: Int64(profile.payloadBytes), countStyle: .file)) }
        // Joined through the catalog: a middle dot beside Arabic-Indic digits reads as a zero ("٠").
        return parts.dropFirst().reduce(parts[0]) { String(localized: "\($0) · \($1)") }
    }

    static func relative(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}

// MARK: - Restore: what changes, and how?

/// The one question every restore asks (decision 4 of the guide): Replace, or Merge. Since round
/// two it downloads the backup FIRST and shows it against this device category by category
/// (`ContentInventory`), so the choice is made with the numbers in view. `claimAfterwards` makes
/// this device the profile's writer once the restore lands (the welcome's "this is mine" and
/// Settings' "switch to this profile"); a file is never claimed.
struct CloudRestoreSheet: View {
    enum Source {
        case profile(CloudBackupManager.ProfileSummary)
        case file(name: String, snapshot: CloudSnapshot, bytes: Int)
    }

    @ObservedObject private var manager = CloudBackupManager.shared
    @Environment(\.dismiss) private var dismiss
    /// The accent off the environment, so an accent change redraws this view (a bare `Settings` read
    /// in a view that observes nothing kept the old colour).
    @Environment(\.appearance) private var appearance

    let source: Source
    var claimAfterwards: Bool
    var onDone: (() -> Void)? = nil

    @State private var mode: CloudSnapshot.RestoreMode = .replace
    @State private var working = false
    @State private var errorMessage: String?
    @State private var snapshot: CloudSnapshot?
    @State private var backup: ContentInventory?
    @State private var local: ContentInventory?
    @State private var loadError: String?

    init(source: Source, claimAfterwards: Bool, onDone: (() -> Void)? = nil) {
        self.source = source
        self.claimAfterwards = claimAfterwards
        self.onDone = onDone
        if case .file(_, let snapshot, let bytes) = source {
            _snapshot = State(initialValue: snapshot)
            _backup = State(initialValue: ContentInventory(snapshot, bytes: bytes))
        }
    }

    /// The card at the top: the profile, or the file described the same way.
    private var card: CloudBackupManager.ProfileSummary {
        switch source {
        case .profile(let profile):
            // The record's summary is stored in English. Once the backup is downloaded, the line is
            // composed here from what it holds, in this device's language.
            guard let backup else { return profile }
            return CloudBackupManager.ProfileSummary(
                id: profile.id, nickname: profile.nickname, deviceKind: profile.deviceKind, ownerDeviceID: profile.ownerDeviceID,
                updatedAt: profile.updatedAt, schemaVersion: profile.schemaVersion, appVersion: profile.appVersion,
                payloadBytes: profile.payloadBytes, summary: backup.summaryLine)
        case .file(let name, let snapshot, let bytes):
            return CloudBackupManager.ProfileSummary(
                id: "file", nickname: name, deviceKind: snapshot.deviceKind, ownerDeviceID: snapshot.deviceID,
                updatedAt: snapshot.createdAt, schemaVersion: snapshot.schemaVersion, appVersion: snapshot.appVersion,
                payloadBytes: bytes, summary: snapshot.summaryLine)
        }
    }

    private var isFile: Bool {
        if case .file = source { return true }
        return false
    }

    var body: some View {
        SheetNavigationContainer {
            List {
                Section {
                    CloudProfileCard(profile: card, isOwn: !isFile && manager.isOwn(card), selected: false)
                        .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
                        .listRowBackground(Color.clear)
                }

                changesSection

                Section(header: Text("HOW"), footer: Text(footer)) {
                    choice(.replace, title: String(localized: "Replace"), subtitle: String(localized: "This \(CloudDevice.kind) becomes the backup: its content and its settings. What is here now is replaced."), systemImage: "arrow.triangle.2.circlepath")
                    choice(.merge, title: String(localized: "backup.merge", defaultValue: "Merge"), subtitle: String(localized: "The backup's bookmarks, marks and counts are added to what is here. Your settings on this \(CloudDevice.kind) stay as they are."), systemImage: "arrow.triangle.merge")
                }

                if let errorMessage {
                    Section { Text(errorMessage).foregroundColor(.red) }
                }

                Section {
                    Button {
                        Settings.shared.hapticFeedback()
                        restore()
                    } label: {
                        HStack {
                            Spacer()
                            if working { ProgressView().padding(.trailing, 6) }
                            Text(working ? "Restoring..." : (mode == .replace ? "Replace and Restore" : "Merge and Restore"))
                                .font(.headline)
                            Spacer()
                        }
                    }
                    .disabled(working || card.isNewerThanThisApp || snapshot == nil)
                }
            }
            .navigationTitle("Restore")
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
            .interactiveDismissDisabled(working)
            .task { await load() }
        }
    }

    // MARK: The preview

    @ViewBuilder
    private var changesSection: some View {
        Section(header: changesHeader, footer: Text(changesFooter)) {
            if let loadError {
                Text(loadError).font(.footnote).foregroundColor(.red)
            } else if let backup, let local {
                let rows = zip(local.rows, backup.rows).filter { !$0.0.isEmpty || !$0.1.isEmpty }
                if rows.isEmpty {
                    EmptyStateView("Neither side holds any content yet: only settings.", symbol: "tray")
                }
                ForEach(rows, id: \.0.id) { here, there in
                    CloudComparisonRow(title: here.category.title, noun: here.measure.plural, systemImage: here.category.systemImage,
                                       here: here.measure.count, backup: there.measure.count)
                }
                CloudComparisonRow(title: String(localized: "Settings"), noun: String(localized: "changed from the default"), systemImage: "slider.horizontal.3",
                                   here: local.settingsChanged, backup: backup.settingsChanged, dimmed: mode == .merge)
            } else {
                LoadingStateView(message: nil, symbol: isFile ? "doc" : "icloud")
            }
        }
    }

    private var changesHeader: some View {
        HStack(spacing: 0) {
            Text("WHAT CHANGES")
            Spacer(minLength: 8)
            // The two column names are equals: they shrink together, a text size or two, before
            // either shrinks on its own (Abu, 2026-12-10: "it's chopped"). Only where even that
            // won't fit (the accessibility sizes, a long translation) does each fit its own column,
            // as both always did; the columns are fixed, over the counts below.
            ShrinkTogether {
                columnNames(fitEach: false)
            } fallback: {
                columnNames(fitEach: true)
            }
            .frame(width: CloudComparisonRow.columnWidth * 2, alignment: .trailing)
        }
    }

    /// HERE and BACKUP (or FILE), each over its column. Unfitted, each name keeps its own width, so
    /// `ShrinkTogether` sees when one is wider than its column.
    private func columnNames(fitEach: Bool) -> some View {
        HStack(spacing: 0) {
            columnName(Text("HERE"), fitEach: fitEach)
            columnName(Text(isFile ? "FILE" : "BACKUP"), fitEach: fitEach)
        }
    }

    @ViewBuilder
    private func columnName(_ name: Text, fitEach: Bool) -> some View {
        if fitEach {
            name
                .lineLimit(1).minimumScaleFactor(0.6)
                .frame(width: CloudComparisonRow.columnWidth, alignment: .trailing)
        } else {
            name
                .fixedSize()
                .frame(minWidth: CloudComparisonRow.columnWidth, alignment: .trailing)
        }
    }

    private var changesFooter: String {
        guard backup != nil, local != nil else { return "" }
        switch mode {
        case .replace:
            return isFile ? String(localized: "After Replace this \(CloudDevice.kind) holds the file column, settings included.") : String(localized: "After Replace this \(CloudDevice.kind) holds the backup column, settings included.")
        case .merge:
            return isFile ? String(localized: "After Merge each line is at least the larger of the two: the file's things are added to what is here, item by item. The settings here stay as they are.") : String(localized: "After Merge each line is at least the larger of the two: the backup's things are added to what is here, item by item. The settings here stay as they are.")
        }
    }

    private func load() async {
        guard snapshot == nil, case .profile(let profile) = source else {
            if local == nil { local = ContentInventory.current() }
            return
        }
        do {
            let downloaded = try await manager.download(profile)
            snapshot = downloaded
            backup = ContentInventory(downloaded, bytes: profile.payloadBytes)
            local = ContentInventory.current()
        } catch {
            loadError = error.localizedDescription
        }
    }

    private var footer: String {
        if card.isNewerThanThisApp { return String(localized: "This backup was made by a newer version of \(AppIdentifiers.displayName). Update the app, then restore.") }
        var text = String(localized: "A Merge never removes anything from this \(CloudDevice.kind). Something you deleted here that is still in the backup comes back.")
        if claimAfterwards, !isFile { text += " " + String(localized: "Afterwards this \(CloudDevice.kind) keeps this profile up to date.") }
        return text
    }

    private func choice(_ value: CloudSnapshot.RestoreMode, title: String, subtitle: String, systemImage: String) -> some View {
        Button {
            Settings.shared.hapticFeedback()
            mode = value
        } label: {
            HStack(spacing: 12) {
                AccentIconChip(systemImage: systemImage, size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline).foregroundColor(.primary)
                    Text(subtitle).font(.footnote).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Image(systemName: mode == value ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(mode == value ? appearance.accent : Color.secondary.opacity(0.5))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func restore() {
        guard let snapshot else { return }
        working = true
        errorMessage = nil
        Task {
            do {
                switch source {
                case .profile(let profile):
                    try await manager.restore(snapshot, from: profile, mode: mode, claim: claimAfterwards)
                case .file(let name, _, _):
                    manager.restore(file: snapshot, named: name, mode: mode)
                }
                dismiss()
                onDone?()
            } catch {
                errorMessage = error.localizedDescription
                // A restore that failed: no review prompt on its heels (AppReview.swift).
                AppReviewManager.shared.noteSetback(.major)
            }
            working = false
        }
    }
}

/// One line of the restore preview: a category, this device's count, the backup's count.
struct CloudComparisonRow: View {
    static let columnWidth: CGFloat = 70

    let title: String
    let noun: String
    let systemImage: String
    let here: Int
    let backup: Int
    /// Merge leaves the settings alone: the row stays, greyed, so the reader sees it was considered.
    var dimmed = false

    var body: some View {
        HStack(spacing: 12) {
            AccentIconChip(systemImage: systemImage, size: 30)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.subheadline).foregroundColor(.primary)
                // "Bookmarks / bookmarks" says nothing twice; "Tasbih / dhikr" says what is counted.
                if noun.lowercased() != title.lowercased() {
                    Text(noun).font(.caption).foregroundColor(.secondary)
                }
            }
            Spacer(minLength: 4)
            Text(ContentCategory.Measure.formatted(here))
                .font(.subheadline.monospacedDigit())
                .foregroundColor(.secondary)
                .frame(width: Self.columnWidth, alignment: .trailing)
            Text(ContentCategory.Measure.formatted(backup))
                .font(.subheadline.monospacedDigit().weight(backup > here ? .semibold : .regular))
                .foregroundColor(.primary)
                .frame(width: Self.columnWidth, alignment: .trailing)
        }
        .opacity(dimmed ? 0.45 : 1)
    }
}

// MARK: - Settings: iCloud Backup

/// The row under Your Progress and About You.
struct CloudBackupSettingsRow: View {
    @ObservedObject private var manager = CloudBackupManager.shared
    /// The accent off the environment, so an accent change redraws this view (a bare `Settings` read
    /// in a view that observes nothing kept the old colour).
    @Environment(\.appearance) private var appearance
    var tint: Color? = nil
    var secondaryTint: Color? = nil

    var body: some View {
        NavigationLink(destination: LazyDestination { CloudBackupSettingsView() }) {
            SettingsRowLabel(title: String(localized: "iCloud Backup"), systemImage: "icloud.fill",
                             subtitle: String(localized: "Profiles, restore, what's included, backup file"),
                             tint: tint, secondaryTint: secondaryTint,
                             value: manager.isEnabled ? String(localized: "On") : String(localized: "Off"))
        }
        .tint(appearance.accent)
    }
}

struct CloudBackupSettingsView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var manager = CloudBackupManager.shared

    @State private var showOffer = false
    @State private var renaming = false
    @State private var restoreCandidate: CloudBackupManager.ProfileSummary?
    @State private var switchCandidate: CloudBackupManager.ProfileSummary?
    @State private var fileCandidate: FileCandidate?
    @State private var importing = false
    /// Shown beside the file buttons, where the tap was: a refused file must not report at the top
    /// of a page scrolled to its bottom.
    @State private var fileMessage: String?
    @State private var errorMessage: String?
    @State private var listing = false
    @State private var inventory: ContentInventory?

    /// A backup file the user picked, decoded and waiting for the restore sheet.
    struct FileCandidate: Identifiable {
        let name: String
        let snapshot: CloudSnapshot
        let bytes: Int
        var id: String { name + "\(bytes)" }
    }

    var body: some View {
        List {
            Group {
                statusSection
                if manager.isEnabled { profileSection }
                contentsSection
            }
            .themedListRowBackground()
            // Its cards stand on the page itself, each on a ground of its own.
            profilesSection
            Group {
                fileSection
                aboutSection
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("iCloud Backup")
        .navigationBarTitleDisplayMode(.inline)
        .task { await refresh() }
        .refreshable { await refresh() }
        .sheet(isPresented: $showOffer) {
            CloudOfferView(presentedAsSheet: true)
                .onDisappear { Task { await refresh() } }
        }
        .sheet(item: $restoreCandidate) { profile in
            CloudRestoreSheet(source: .profile(profile), claimAfterwards: false) { Task { await refresh() } }
        }
        .sheet(item: $switchCandidate) { profile in
            CloudRestoreSheet(source: .profile(profile), claimAfterwards: true) { Task { await refresh() } }
        }
        .sheet(item: $fileCandidate) { file in
            CloudRestoreSheet(source: .file(name: file.name, snapshot: file.snapshot, bytes: file.bytes), claimAfterwards: false) { Task { await refresh() } }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.item]) { result in
            pickedFile(result)
        }
        .sheet(isPresented: $renaming) {
            CloudRenameSheet(current: manager.nickname)
        }
    }

    // MARK: Sections

    private var statusSection: some View {
        Section(footer: Text(statusFooter)) {
            if manager.isEnabled {
                // The status wears a Settings chip, as What's Included and History do; the action under it
                // is accent text with its symbol, every settings page's action row (`SettingsActionLabel`).
                HStack(spacing: 8) {
                    SettingsRowLabel(title: String(localized: "Backing Up"), systemImage: "icloud.fill",
                                     value: manager.isBusy ? nil : (manager.lastSavedAt.map(CloudProfileCard.relative) ?? String(localized: "Not yet")))
                    if manager.isBusy {
                        Spacer(minLength: 8)
                        ProgressView()
                    }
                }
                let canBackUp = !manager.isBusy && manager.status != .takenOver
                Button {
                    settings.hapticFeedback()
                    backUpNow()
                } label: {
                    SettingsActionLabel(title: String(localized: "Back Up Now"), systemImage: "arrow.clockwise.icloud")
                }
                .disabled(!canBackUp)
            } else {
                Button {
                    settings.hapticFeedback()
                    showOffer = true
                } label: {
                    SettingsActionLabel(title: String(localized: "Set Up iCloud Backup"), systemImage: "icloud.and.arrow.up")
                }
            }
            if let errorMessage {
                Text(errorMessage).font(.footnote).foregroundColor(.red)
            }
        }
    }

    private var statusFooter: String {
        if manager.isEnabled {
            switch manager.status {
            case .idle, .saved, .saving:
                var text = String(localized: "Saved automatically when you leave the app, if something changed.")
                if manager.lastSavedAt != nil, manager.lastSavedBytes > 0 {
                    let size = ByteCountFormatter.string(fromByteCount: Int64(manager.lastSavedBytes), countStyle: .file)
                    text += " " + (manager.lastSavedAutomatically ? String(localized: "Last backup \(size), automatic.") : String(localized: "Last backup \(size), with Back Up Now."))
                }
                return text + " " + String(localized: "Your location is never included.")
            default:
                return manager.status.line
            }
        }
        return String(localized: "Keep your bookmarks, prayer tracker, khatm, tasbih counts, journal and settings in your own iCloud. Your location is never included.")
    }

    /// An action row: the chip, and its title in the accent, the way a button reads in a list.
    private var profileSection: some View {
        Section(header: Text("THIS \(CloudDevice.kind.localizedUppercase)'S PROFILE")) {
            // One row for the name and its rename (the two used to be a Name row and a Rename row).
            Button {
                settings.hapticFeedback()
                renaming = true
            } label: {
                HStack(spacing: 10) {
                    SettingsRowLabel(title: String(localized: "Name"), systemImage: CloudDevice.symbol, value: manager.nickname)
                    Image(systemName: "pencil")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
                // A list button tints its label, and the value and pencil are hierarchical styles that
                // would come out in the accent; read-outs stay grey. `Color.primary`, the label colour:
                // the hierarchical `.primary` would itself resolve to the tint.
                .foregroundStyle(Color.primary)
            }
            .accessibilityHint("Renames this profile")
            Button(role: .destructive) {
                settings.hapticFeedback()
                RemovalConfirmation.present(
                    title: String(localized: "Stop backing up?"),
                    message: String(localized: "This \(CloudDevice.kind) stops saving to iCloud. The profile \u{201C}\(manager.nickname)\u{201D} stays in iCloud and can be restored later."),
                    confirmTitle: String(localized: "Stop Backing Up")
                ) { manager.disable() }
            } label: {
                SettingsActionLabel(title: String(localized: "Stop Backing Up on This \(CloudDevice.kind)"),
                                    systemImage: "icloud.slash", tint: .red)
            }
        }
    }

    /// What a backup of this device holds right now, and what has happened so far.
    private var contentsSection: some View {
        Section(header: Text("WHAT GETS BACKED UP")) {
            NavigationLink(destination: LazyDestination { CloudContentsView() }) {
                // The size leads the caption rather than sitting at the trailing edge: a long
                // summary squeezed "6 KB" down to "6" there.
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

    private var profilesSection: some View {
        Section(header: Text("PROFILES IN YOUR ICLOUD"), footer: Text(profilesFooter)) {
            if listing && manager.profiles.isEmpty {
                LoadingStateView(message: nil, symbol: "icloud")
                    .themedListRowBackground()
            } else if manager.profiles.isEmpty {
                EmptyStateView(message: Text(manager.accountAvailable == false ? "Sign in to iCloud in the Settings app to see your profiles." : "No profiles yet."),
                               symbol: manager.accountAvailable == false ? "icloud.slash" : "icloud")
                    .themedListRowBackground()
            }
            ForEach(manager.profiles) { profile in
                Menu {
                    Button {
                        restoreCandidate = profile
                    } label: {
                        Label("Restore onto This \(CloudDevice.kind)", systemImage: "arrow.down.circle")
                    }
                    if !manager.isOwn(profile) {
                        Button {
                            switchCandidate = profile
                        } label: {
                            Label("Restore and Switch to This Profile", systemImage: "arrow.triangle.swap")
                        }
                    }

                    // The row that cannot be undone stands apart from the restores.
                    Divider()

                    Button(role: .destructive) {
                        confirmDelete(profile)
                    } label: {
                        Label("Delete from iCloud", systemImage: "trash")
                    }
                } label: {
                    CloudProfileCard(profile: profile, isOwn: manager.isOwn(profile), selected: false)
                }
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
        }
    }

    private var profilesFooter: String {
        String(localized: "Up to \(CloudBackupManager.maxProfiles) profiles. Each device backs up to its own; restoring another profile's things onto this \(CloudDevice.kind) never changes that profile. Tap a profile for its options; every restore shows what changes first.")
    }

    /// The same backup as a file the user keeps: for a family member moving to an Apple ID of their
    /// own, or for anyone who does not use iCloud.
    private var fileSection: some View {
        Section(header: Text("BACKUP FILE"), footer: Text("A file you keep yourself, holding the same things as an iCloud backup. AirDrop it to a family member's \(CloudDevice.kind) or save it in Files, then restore it from here: it asks the same Replace or Merge question and shows what changes first.")) {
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

    private var aboutSection: some View {
        Section(footer: Text("Backups live in your private iCloud database. Nobody else can read them, and nothing is sent anywhere else. Downloaded recitations are not included; they can be downloaded again.")) {
            EmptyView()
        }
    }

    // MARK: Actions

    private func refresh() async {
        listing = true
        errorMessage = nil
        inventory = ContentInventory.current()
        if await manager.refreshAccountStatus() {
            do { _ = try await manager.listProfiles() } catch { errorMessage = error.localizedDescription }
        }
        listing = false
    }

    private func backUpNow() {
        errorMessage = nil
        Task {
            // For the review prompt (AppReview.swift): a backup the user asked for and got is a small
            // win, and one that failed is no moment to ask for anything.
            do {
                try await manager.backUpNow()
                AppReviewManager.shared.bank(.small)
            } catch {
                errorMessage = error.localizedDescription
                AppReviewManager.shared.noteSetback(.major)
            }
        }
    }

    private func exportFile() {
        fileMessage = nil
        do {
            let url = try manager.exportFile()
            presentSystemShareSheet(items: [url])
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
                fileCandidate = FileCandidate(name: url.lastPathComponent, snapshot: imported.snapshot, bytes: imported.bytes)
            } catch {
                fileMessage = "\u{201C}\(url.lastPathComponent)\u{201D}: \(error.localizedDescription)"
                manager.noteRefusedFile(url.lastPathComponent, reason: error.localizedDescription)
            }
        }
    }

    private func confirmDelete(_ profile: CloudBackupManager.ProfileSummary) {
        let own = manager.isOwn(profile)
        RemovalConfirmation.present(
            title: String(localized: "Delete \u{201C}\(profile.nickname)\u{201D} from iCloud?"),
            message: [profile.summary.isEmpty ? nil : String(localized: "It holds \(profile.summary)."),
                      own ? String(localized: "This is this \(CloudDevice.kind)'s own profile; backing up here stops too.") : nil,
                      String(localized: "This cannot be undone.")].compactMap { $0 }.joined(separator: " "),
            confirmTitle: String(localized: "Delete Profile")
        ) {
            Task {
                do { try await manager.delete(profile) } catch { errorMessage = error.localizedDescription }
            }
        }
    }
}

// MARK: - Rename

/// Renames this device's profile with the field the welcome offer named it in, in a small sheet with
/// the app's X and checkmark. It was an alert with a text field, the one kind of alert the app kept
/// (a confirmation dialog drops a field); a sheet gives the name its real field back, and a save that
/// fails says so under the name instead of at the top of the page behind it.
struct CloudRenameSheet: View {
    @ObservedObject private var manager = CloudBackupManager.shared
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var saving = false
    @State private var errorMessage: String?
    @FocusState private var focused: Bool

    init(current: String) {
        _name = State(initialValue: current)
    }

    var body: some View {
        SheetNavigationContainer {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    CloudNameField(text: $name, isFocused: $focused) { save() }
                        .disabled(saving)

                    Text("The name shown when choosing a profile to restore, on this \(CloudDevice.kind) and on every device signed in to your iCloud.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 4)

                    if saving {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("Saving to iCloud…")
                                .font(.footnote)
                                .foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 4)
                    } else if let errorMessage {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundColor(.red)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 4)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
            }
            .navigationTitle("Rename Profile")
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar(onConfirm: {
                save()
                return false
            })
        }
        .smallMediumSheetPresentation(dismissDisabled: saving)
        .onAppear { focused = true }
    }

    /// Saves and closes; an unchanged name just closes. The sheet stays up while iCloud answers, and a
    /// failure stays on it, under the name.
    private func save() {
        guard !saving else { return }
        guard CloudBackupManager.cleanNickname(name) != manager.nickname else {
            dismiss()
            return
        }
        focused = false
        saving = true
        errorMessage = nil
        Task {
            do {
                try await manager.rename(name)
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
            saving = false
        }
    }
}

// MARK: - What's Included

/// What a backup of this device holds right now, category by category, and what one never holds.
struct CloudContentsView: View {
    @State private var inventory: ContentInventory?

    var body: some View {
        List {
            Group {
            Section(header: Text("ON THIS \(CloudDevice.kind.localizedUppercase) NOW"), footer: Text(footer)) {
                if let inventory {
                    ForEach(inventory.rows) { row in
                        line(row.category.title, systemImage: row.category.systemImage,
                             value: row.isEmpty ? String(localized: "None yet") : row.measure.phrase, empty: row.isEmpty)
                    }
                    line(String(localized: "Settings"), systemImage: "slider.horizontal.3",
                         value: inventory.settingsChanged == 0 ? String(localized: "All at their defaults") : String(localized: "\(inventory.settingsChanged) changed"),
                         empty: inventory.settingsChanged == 0)
                } else {
                    LoadingStateView(message: nil, symbol: "icloud")
                }
            }

            Section(header: Text("NEVER INCLUDED")) {
                ForEach(ContentCategory.neverIncluded, id: \.title) { item in
                    HStack(alignment: .top, spacing: 12) {
                        AccentIconChip(systemImage: item.systemImage, size: 30)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title).foregroundColor(.primary)
                            Text(item.detail).font(.caption).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("What's Included")
        .navigationBarTitleDisplayMode(.inline)
        .task { inventory = ContentInventory.current() }
    }

    private var footer: String {
        guard let inventory else { return "" }
        var text = String(localized: "Together \(inventory.sizeLine), compressed. Every backup is this whole set, saved again whenever something changed.")
        if inventory.settingsChanged > 0 {
            text += " " + String(localized: "Only settings you changed are included, so a setting still at its default follows the app's default on every device.")
        }
        return text
    }

    private func line(_ title: String, systemImage: String, value: String, empty: Bool) -> some View {
        HStack(spacing: 12) {
            AccentIconChip(systemImage: systemImage, size: 30)
            Text(title).foregroundColor(.primary)
            Spacer(minLength: 8)
            Text(value)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.trailing)
                .opacity(empty ? 0.7 : 1)
        }
    }
}

// MARK: - History

/// Every save, skipped save, restore, export, failure and change of claim: the last 30, on this device.
struct CloudHistoryView: View {
    @ObservedObject private var manager = CloudBackupManager.shared
    /// The accent off the environment, so an accent change redraws this view (a bare `Settings` read
    /// in a view that observes nothing kept the old colour).
    @Environment(\.appearance) private var appearance

    var body: some View {
        List {
            Section(footer: Text("Kept on this \(CloudDevice.kind) only, the last \(CloudBackupManager.historyLimit) events. Nothing here is sent anywhere.")) {
                if manager.history.isEmpty {
                    EmptyStateView("Nothing yet.", symbol: "clock.arrow.circlepath", size: .page)
                }
                ForEach(manager.history) { event in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: event.systemImage)
                            .font(.body)
                            .foregroundColor(event.isProblem ? .orange : appearance.accent)
                            .frame(width: 26, alignment: .center)
                            .padding(.top, 1)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(event.line).foregroundColor(.primary).fixedSize(horizontal: false, vertical: true)
                            Text(Self.stamp(event.at)).font(.caption).foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("History")
        .navigationBarTitleDisplayMode(.inline)
    }

    static func stamp(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened, locale: ClockFormat.locale))
    }
}

extension SettingsSearchEntry {
    static let cloudBackupEntries: [SettingsSearchEntry] = [
        .init(title: "iCloud Backup", path: "Settings", keywords: "icloud backup sync save restore transfer new phone device profile family cloud export import progress data", destination: .cloudBackup),
        .init(title: "Back Up Now", path: "Settings → iCloud Backup", keywords: "icloud backup now save upload manual", destination: .cloudBackup),
        .init(title: "Restore from a Profile", path: "Settings → iCloud Backup", keywords: "icloud restore replace merge profile new phone transfer bookmarks tracker preview what changes", destination: .cloudBackup),
        .init(title: "What's Included in a Backup", path: "Settings → iCloud Backup", keywords: "icloud backup included contents what size categories never location privacy", destination: .cloudBackup),
        .init(title: "Backup History", path: "Settings → iCloud Backup", keywords: "icloud backup history log when last saved failed events", destination: .cloudBackup),
        .init(title: "Export a Backup File", path: "Settings → iCloud Backup", keywords: "backup file export share airdrop save files transfer without icloud", destination: .cloudBackup),
        .init(title: "Restore from a Backup File", path: "Settings → iCloud Backup", keywords: "backup file import restore open files airdrop transfer without icloud", destination: .cloudBackup),
        .init(title: "Stop Backing Up on This Device", path: "Settings → iCloud Backup", keywords: "icloud backup off stop disable turn off", destination: .cloudBackup),
    ]
}
#endif
