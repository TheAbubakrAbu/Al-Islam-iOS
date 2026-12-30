#if os(iOS)
import SwiftUI

// Settings › Storage (Abu, 2026-12-22: "have a storage section too"): what the app takes on this phone, drawn,
// and the two things a reader can take back: the recitations they downloaded, reciter by reciter, and the
// audio kept from streaming.

/// What the app keeps on the phone, measured off the main thread.
struct StorageUse: Equatable {
    enum Part: String, CaseIterable, Identifiable {
        case app, recitations, streamed, translations, working, yours
        var id: String { rawValue }

        var title: String {
            switch self {
            case .app: return String(localized: "The app and its books")
            case .recitations: return String(localized: "Downloaded recitations")
            case .streamed: return String(localized: "Audio kept from streaming")
            case .translations: return String(localized: "Quran translations")
            case .working: return String(localized: "Search and page files")
            case .yours: return String(localized: "What you have saved")
            }
        }

        var detail: String {
            switch self {
            case .app: return String(localized: "The Quran, the hadith books, the fonts and the pages, all here without a connection")
            case .recitations: return String(localized: "The surahs you chose to keep")
            case .streamed: return String(localized: "So an ayah you repeat does not download again")
            case .translations: return String(localized: "The translation in your language")
            case .working: return String(localized: "Made on this device to search and open pages quickly. iOS clears them when it needs the room.").namingThisDevice
            case .yours: return String(localized: "Bookmarks, notes, your journal and your progress")
            }
        }

        var color: Color {
            switch self {
            case .app: return DataPalette.categorical(0)
            case .recitations: return DataPalette.categorical(2)
            case .streamed: return DataPalette.categorical(3)
            case .translations: return DataPalette.categorical(4)
            case .working: return Color(.systemGray)
            case .yours: return DataPalette.categorical(6)
            }
        }
    }

    var bytes: [Part: Int64] = [:]
    var total: Int64 { bytes.values.reduce(0, +) }
    /// The parts there are, in the order the bar and the list keep.
    var shown: [Part] { Part.allCases.filter { (bytes[$0] ?? 0) > 0 } }

    static func text(_ bytes: Int64) -> String { ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file) }

    static func measure() async -> StorageUse {
        await Task.detached(priority: .userInitiated) {
            let files = FileManager.default
            func folder(_ kind: FileManager.SearchPathDirectory) -> URL? { files.urls(for: kind, in: .userDomainMask).first }
            var use = StorageUse()
            use.bytes[.app] = size(Bundle.main.bundleURL)
            let support = folder(.applicationSupportDirectory), caches = folder(.cachesDirectory)
            let downloads = support?.appendingPathComponent("ReciterDownloads", isDirectory: true)
            let recitations = recitationBytes()
            let timings = downloads.map { size($0) { $0.pathExtension == "json" } } ?? 0
            let translations = support.map { size($0.appendingPathComponent("QuranTranslations", isDirectory: true)) } ?? 0
            let streamed = caches.map { size($0.appendingPathComponent("PlaybackAudio", isDirectory: true)) } ?? 0
            use.bytes[.recitations] = recitations
            use.bytes[.translations] = translations
            use.bytes[.streamed] = streamed
            use.bytes[.working] = max(0, (caches.map { size($0) } ?? 0) - streamed) + size(files.temporaryDirectory) + timings
            use.bytes[.yours] = (folder(.documentDirectory).map { size($0) } ?? 0) + max(0, (support.map { size($0) } ?? 0) - recitations - timings - translations)
            return use
        }.value
    }

    /// The downloaded recitations alone. The timings of a surah that was only streamed sit in its reciter's
    /// folder too: nobody downloaded those, and they stood here as a downloaded recitation over "Nothing is
    /// downloaded".
    private static func recitationBytes() -> Int64 {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            .map { size($0.appendingPathComponent("ReciterDownloads", isDirectory: true)) { $0.pathExtension != "json" } } ?? 0
    }

    /// The same number for a page that needs no other (Reset All Settings).
    static func downloadedRecitations() async -> Int64 {
        await Task.detached(priority: .userInitiated) { recitationBytes() }.value
    }

    /// Every file under a folder, by the room it takes on the disk. A file in two folders at once is counted
    /// once: a downloaded surah is a single file linked into `SharedAudio` and into its reciter's folder, and
    /// until 2026-12-23 every recitation was given twice its size here.
    private static func size(_ folder: URL, where counts: (URL) -> Bool = { _ in true }) -> Int64 {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .linkCountKey, .fileResourceIdentifierKey]
        var linked: Set<AnyHashable> = []
        guard let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: Array(keys)) else { return 0 }
        var total: Int64 = 0
        for case let file as URL in files {
            guard let values = try? file.resourceValues(forKeys: keys), values.isRegularFile == true, counts(file) else { continue }
            if (values.linkCount ?? 1) > 1, let identity = values.fileResourceIdentifier as? NSObject,
               !linked.insert(AnyHashable(identity)).inserted { continue }
            total += Int64(values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? 0)
        }
        return total
    }
}

struct StorageView: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var systemSettings = SystemSettings.shared
    @State private var use: StorageUse?
    #if HAS_QURAN
    @ObservedObject private var downloads = ReciterDownloadManager.shared
    /// The reciter whose surahs are looked at one by one (ReciterSurahsView.swift).
    @State private var surahsOf: Reciter?
    #endif

    var body: some View {
        List {
            Group {
                Section {
                    if let use {
                        DataChartBlock(title: String(localized: "What Takes the Space")) {
                            VStack(alignment: .leading, spacing: 12) {
                                Text(verbatim: StorageUse.text(use.total))
                                    .font(.system(.largeTitle, design: .rounded).weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(appearance.accent)
                                    .accessibilityLabel(Text("In all, \(StorageUse.text(use.total))"))
                                DataSplitBar(parts: use.shown.map { part in
                                    DataSplitBar.Part(id: part.id, value: Double(use.bytes[part] ?? 0), color: part.color,
                                                      spoken: "\(part.title), \(StorageUse.text(use.bytes[part] ?? 0))")
                                }, height: 26)
                                ForEach(use.shown) { part in row(part, use.bytes[part] ?? 0) }
                            }
                        }
                    } else {
                        LoadingRows(symbol: "internaldrive")
                    }
                }

                #if HAS_QURAN
                recitationsSection
                streamedSection
                #endif
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle(StorageDoor.title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await measure() }
        #if HAS_QURAN
        .onAppear { downloads.ensureStatesLoaded(for: reciters) }
        .sheet(item: $surahsOf, onDismiss: { Task { await measure() } }) { ReciterSurahsView(reciter: $0) }
        #endif
    }

    private func measure() async {
        let measured = await StorageUse.measure()
        withAnimation(.easeInOut) { use = measured }
    }

    private func row(_ part: StorageUse.Part, _ bytes: Int64) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            RoundedRectangle(cornerRadius: 3, style: .continuous).fill(part.color).frame(width: 11, height: 11)
            VStack(alignment: .leading, spacing: 2) {
                BesideOrBelow(spacing: 12) {
                    Text(verbatim: part.title).font(.subheadline.weight(.semibold))
                } value: {
                    Text(verbatim: StorageUse.text(bytes)).font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
                }
                Text(verbatim: part.detail).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 2)
        .accessibilityElement(children: .combine)
    }

    #if HAS_QURAN
    private var kept: [(reciter: Reciter, state: ReciterDownloadManager.DownloadState)] {
        reciters.compactMap { reciter in
            guard let state = downloads.statesByReciterID[reciter.id], state.completedSurahs > 0 else { return nil }
            return (reciter, state)
        }
        .sorted { $0.state.totalBytes > $1.state.totalBytes }
    }

    private var recitationsSection: some View {
        let kept = kept, most = max(kept.first?.state.totalBytes ?? 1, 1)
        return Section {
            ForEach(kept, id: \.reciter.id) { entry in
                KeptRecitationRow(reciter: entry.reciter, state: entry.state, most: most, chooseSurahs: { surahsOf = entry.reciter }) {
                    withAnimation(.easeInOut) { downloads.deleteDownloads(for: entry.reciter) }
                    Task { await measure() }
                }
            }
            NavigationLink(destination: LazyDestination { ReciterListView().environmentObject(Settings.shared) }) {
                Label(kept.isEmpty ? String(localized: "Download a Recitation") : String(localized: "Download More"), systemImage: "arrow.down.circle")
                    .foregroundStyle(appearance.accent)
            }
        } header: {
            Text("DOWNLOADED RECITATIONS")
        } footer: {
            if kept.isEmpty { Text("Nothing is downloaded. A whole Quran by one reciter often takes a gigabyte or more.") }
        }
    }

    @ViewBuilder
    private var streamedSection: some View {
        if let bytes = use?.bytes[.streamed], bytes > 0 {
            Section {
                Button {
                    Settings.shared.hapticFeedback()
                    PlaybackAudioCache.shared.empty()
                    Task { await measure() }
                } label: {
                    Label("Clear Streamed Audio (\(StorageUse.text(bytes)))", systemImage: "xmark.bin")
                        .foregroundStyle(appearance.accent)
                }
            } footer: {
                Text("Nothing you downloaded is touched. What you play next is streamed again.")
            }
        }
    }
    #endif
}

#if HAS_QURAN
/// One reciter's downloads: the name, the room they take against the largest, and the button that gives it
/// back, which asks first and out of itself.
private struct KeptRecitationRow: View {
    let reciter: Reciter
    let state: ReciterDownloadManager.DownloadState
    let most: Int64
    let chooseSurahs: () -> Void
    let remove: () -> Void
    @State private var asks = false

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                BesideOrBelow(spacing: 12) {
                    Text(verbatim: reciter.displayName).font(.subheadline.weight(.semibold))
                } value: {
                    Text(verbatim: StorageUse.text(state.totalBytes)).font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
                }
                GeometryReader { geometry in
                    Capsule().fill(StorageUse.Part.recitations.color)
                        .frame(width: max(4, geometry.size.width * CGFloat(Double(state.totalBytes) / Double(most))))
                }
                .frame(height: 5)
                .accessibilityHidden(true)
                Text(state.completedSurahs == 1 ? String(localized: "\(state.completedSurahs) surah") : String(localized: "\(state.completedSurahs) surahs"))
                    .font(.caption).foregroundStyle(.secondary)
                if let error = state.errorMessage, !error.isEmpty {
                    Text(verbatim: error).font(.caption).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
            Button {
                Settings.shared.hapticFeedback()
                asks = true
            } label: {
                Image(systemName: "minus.circle").font(.body).foregroundStyle(.red).frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .padding(.trailing, -10)
            .accessibilityLabel(Text("Remove \(reciter.displayName)"))
            .confirmationDialog("Remove \(reciter.displayName)?", isPresented: $asks, titleVisibility: .visible) {
                Button("Remove Downloads", role: .destructive, action: remove)
                Button("Choose Surahs", action: chooseSurahs)
            } message: {
                Text("This frees \(StorageUse.text(state.totalBytes)). You can still stream the reciter, or download again at any time.")
            }
        }
    }
}
#endif

/// The Storage row on the Settings home's last card, THE APP.
enum StorageDoor {
    static let title = String(localized: "Storage")
    static let systemImage = "internaldrive"
    static var subtitle: String { String(localized: "See what takes space, and free some") }
}

extension SettingsSearchEntry {
    static let storageEntries: [SettingsSearchEntry] = [
        .init(title: "Storage", path: "Settings", keywords: "storage space size gigabytes megabytes disk full free up delete remove downloads recitations cache clear how big", destination: .storage),
        .init(title: "Clear Streamed Audio", path: "Settings → Storage", keywords: "clear cache audio streamed free space delete temporary", destination: .storage),
    ]
}
#endif
