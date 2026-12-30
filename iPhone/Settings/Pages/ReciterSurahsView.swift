#if os(iOS) && HAS_QURAN
import SwiftUI

// One reciter's surahs, to download one by one (App Store suggestion: not only a whole reciter at a time).
// The reciter list and Storage open it as a sheet, from the same question that offers the whole reciter.
// The symbols are the reciter list's own: the cloud fetches, the cross stops, the minus removes.

struct ReciterSurahsView: View {
    let reciter: Reciter

    @Environment(\.appearance) private var appearance
    @ObservedObject private var downloads = ReciterDownloadManager.shared
    /// The surahs here and their sizes, read from the folder when the page opens and when their number changes.
    @State private var sizes: [Int: Int64] = [:]
    @State private var searchText = ""

    var body: some View {
        let state = downloads.stateSnapshot(for: reciter)
        let whole = downloads.isDownloadingAll(reciter)
        NavigationView {
            List {
                Group {
                    if let error = state.errorMessage, !error.isEmpty {
                        Section {
                            Label(error, systemImage: "exclamationmark.triangle.fill")
                                .font(.subheadline)
                                .foregroundStyle(.red)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Section {
                        ForEach(found) { surah in
                            ReciterSurahRow(
                                surah: surah, status: status(of: surah.id, in: state, whole: whole), accent: appearance.accent,
                                fetch: { downloads.beginDownload(surah: surah.id, for: reciter) },
                                stop: { downloads.cancelDownload(surah: surah.id, for: reciter) },
                                remove: { downloads.deleteDownload(surah: surah.id, for: reciter) }
                            )
                            .equatable()
                        }
                    } header: {
                        SectionPillHeader(title: String(localized: "SURAHS"), count: sizes.count, icon: "arrow.down.circle",
                                          countText: String(localized: "\(sizes.count) of \(reciter.carriedSurahCount)").localizedDigits)
                    } footer: {
                        Text(state.totalBytes > 0
                            ? String(localized: "Storage used: \(downloads.storageText(bytes: state.totalBytes))")
                            : String(localized: "A downloaded surah plays without a connection."))
                    }
                }
                .themedListRowBackground()
            }
            .applyConditionalListStyle()
            .dismissKeyboardOnScroll()
            .adaptiveSafeArea(edge: .bottom) {
                SearchBar(text: $searchText, placeholder: String(localized: "Search surahs"))
                    .padding(.horizontal, 24)
                    .padding(.bottom, BottomBarCushion.standard)
                    .background(Color.white.opacity(0.00001))
            }
            .navigationTitle("Download Surahs")
            .navigationBarTitleDisplayMode(.inline)
            .currentReciterSubtitle(reciter.displayName, under: String(localized: "Download Surahs"))
            .sheetDismissToolbar()
        }
        .navigationViewStyle(.stack)
        .smallMediumSheetPresentation(startLarge: true)
        .onAppear {
            downloads.ensureStateLoaded(for: reciter)
            sizes = downloads.downloadedSurahs(for: reciter)
        }
        .onChange(of: state.completedSurahs) { _ in sizes = downloads.downloadedSurahs(for: reciter) }
    }

    /// The surahs this reciter recorded, or those the search names: by number, or by any of their names.
    private var found: [Surah] {
        let recorded = QuranData.shared.quran.filter { reciter.carriesSurah($0.id) }
        let query = searchText.normalizedForSurahQuery
        guard !query.isEmpty else { return recorded }
        if let number = Int(query) { return recorded.filter { $0.id == number } }
        let named = recorded.filter { surah in surah.normalizedSearchNames.contains { $0.contains(query) } }
        return named.isEmpty ? SurahSpelling.matches(searchText, in: recorded) : named
    }

    private func status(of surah: Int, in state: ReciterDownloadManager.DownloadState, whole: Bool) -> ReciterSurahRow.Status {
        if let bytes = sizes[surah] { return .here(bytes: bytes, removable: !whole) }
        if state.singleSurahs.contains(surah) { return .coming(state.progressBySurah[surah]) }
        return whole ? .comingWithTheRest : .away
    }
}

/// One surah: its number and name, what there is to say about its download, and the one thing to do with it.
private struct ReciterSurahRow: View, Equatable {
    enum Status: Equatable {
        case away
        /// Picked: how far along, or nil while it waits for its turn.
        case coming(Double?)
        /// The whole reciter is downloading, and this surah's turn has not come.
        case comingWithTheRest
        case here(bytes: Int64, removable: Bool)
    }

    let surah: Surah
    let status: Status
    let accent: Color
    let fetch: () -> Void
    let stop: () -> Void
    let remove: () -> Void
    @State private var asks = false
    /// The badge's width follows the text size (see `BadgeWidthCache`).
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.surah.id == rhs.surah.id && lhs.status == rhs.status && lhs.accent == rhs.accent
    }

    var body: some View {
        switch status {
        case .away:
            // The whole row: there is only one thing to do with a surah that is not here.
            Button {
                Settings.shared.hapticFeedback()
                fetch()
            } label: {
                line(caption: surah.displayMeaning ?? "") {
                    symbol("icloud.and.arrow.down", color: .secondary)
                }
                .contentShape(Rectangle())
            }
            .foregroundStyle(.primary)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(Text("Download \(surah.displayName)"))
        case .coming(let progress):
            line(caption: progress.map { String(localized: "Downloading (\(Int($0 * 100))%)").localizedDigits } ?? String(localized: "Waiting to download"),
                 progress: progress ?? 0) {
                Button {
                    Settings.shared.hapticFeedback()
                    stop()
                } label: {
                    symbol("xmark.circle.fill", color: .red)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(Text("Stop"))
            }
        case .comingWithTheRest:
            line(caption: String(localized: "Downloads with the rest")) { EmptyView() }
        case .here(let bytes, let removable):
            let size = StorageUse.text(bytes)
            line(caption: String(localized: "Downloaded") + JoinSeparator.dot + size) {
                if removable {
                    Button {
                        Settings.shared.hapticFeedback()
                        asks = true
                    } label: {
                        symbol("minus.circle", color: .red)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(Text("Remove \(surah.displayName)"))
                    .confirmationDialog("Remove \(surah.displayName)?", isPresented: $asks, titleVisibility: .visible) {
                        Button("Remove Download", role: .destructive) {
                            Settings.shared.hapticFeedback()
                            remove()
                        }
                    } message: {
                        Text("This frees \(size). You can still stream the surah, or download it again at any time.")
                    }
                }
            }
        }
    }

    private func symbol(_ name: String, color: Color) -> some View {
        Image(systemName: name)
            .font(.body)
            .foregroundStyle(color)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }

    private func line<Control: View>(caption: String, progress: Double? = nil, @ViewBuilder control: () -> Control) -> some View {
        HStack(spacing: 12) {
            Text(verbatim: "\(surah.id)".localizedDigits)
                .font(.caption.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(accent)
                .frame(width: badgeWidth)
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: surah.displayName)
                    .font(.subheadline.weight(.semibold))
                if !caption.isEmpty {
                    Text(verbatim: caption)
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                if let progress {
                    ProgressView(value: progress)
                        .tint(accent)
                        .accessibilityHidden(true)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .accessibilityElement(children: .combine)
            control()
                .padding(.trailing, -10)
        }
    }

    private var badgeWidth: CGFloat {
        _ = dynamicTypeSize
        return BadgeWidthCache.width(template: "100", style: .caption1)
    }
}
#endif
