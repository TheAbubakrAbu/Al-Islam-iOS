#if os(iOS)
import SwiftUI
import Compression

// Similar Ayahs: pick an ayah, see the other places the Quran says something like it.
//
// The data is `Resources/Data/Quran/SimilarAyahs.json.xz`, built by
// Scripts/build_similar_ayahs.py and gated by Scripts/verify_similar_ayahs.py. Three sources,
// merged and RANKED AT BUILD TIME so nothing here scores or sorts:
//   * verified - qurani.ai's similar-ayah corpus (the classical mutashabihat), shown first;
//   * generated - phrase-overlap matches from the Tilawa app's generator, with reason labels;
//   * QUL - the Quranic Universal Library's similar-ayah table, which adds the SPANS of the shared
//     words in the matched ayah (tinted in the rows) and the pairs the other two lack.
// The pack stores NO Quran text: the shared wording every source records is located in the
// matched ayah at build time and kept as token spans into this app's own text, so the rows tint
// the words the reader has, never a copy that can drift from them (version 2, 2026-09-16).
// The sheet's second tab is the repeated PHRASES of the ayah (`MutashabihatStore`).
//
// Ported from Tilawa (by Jamil Hammoudeh), with permission - see CreditsView.

// MARK: - Store

/// One match row, in display order. `spans` is the shared wording, as token ranges into the
/// matched ayah; `labels` the generated matcher's reasons (empty for verified rows).
struct SimilarAyahMatch: Identifiable {
    let surah: Int
    let ayah: Int
    let verified: Bool
    let labels: [String]
    /// 0-based inclusive token ranges of the shared words in the TARGET ayah's raw Hafs text:
    /// QUL's own placement where it lists the pair, else the corpus's recorded phrase located in
    /// the ayah at build time. Empty when no source records shared wording for the pair.
    var spans: [ClosedRange<Int>] = []
    /// QUL's 0-100 similarity score, when it listed the pair.
    var score: Int? = nil

    /// One of the ayahs the two curated tables list (verified, or a pair QUL's table scores): the
    /// count beside the ayah's number and in the menus counts these, every one. The rest are the
    /// matcher's related ayahs, after them in the list and never counted.
    var isClose: Bool { verified || score != nil }

    var id: String { "\(surah):\(ayah)" }
}

/// Same load pattern as `WordByWordStore`: lazy, lock-guarded, ~3.6 MB of JSON parsed off the
/// hot path on first use, dropped wholesale on `unload()`.
final class SimilarAyahsStore: @unchecked Sendable {
    static let shared = SimilarAyahsStore()
    private init() {}

    private let lock = NSLock()
    private var table: [String: [SimilarAyahMatch]]?
    private var loadFailed = false

    static let isBundled: Bool = packURL() != nil

    /// Matches for one ayah in display order, or [] when it has none (most short ayahs).
    func matches(surah: Int, ayah: Int) -> [SimilarAyahMatch] {
        loadedTable()?["\(surah):\(ayah)"] ?? []
    }

    /// Whether the sheet is worth offering for this ayah - a dictionary hit, no text decode.
    func hasMatches(surah: Int, ayah: Int) -> Bool {
        !matches(surah: surah, ayah: ayah).isEmpty
    }

    func unload() {
        lock.lock(); defer { lock.unlock() }
        table = nil
        loadFailed = false
    }

    private func loadedTable() -> [String: [SimilarAyahMatch]]? {
        lock.lock()
        if let table { lock.unlock(); return table }
        if loadFailed { lock.unlock(); return nil }
        lock.unlock()

        guard let parsed = Self.load() else {
            lock.lock(); loadFailed = true; lock.unlock()
            return nil
        }
        lock.lock(); defer { lock.unlock() }
        if let table { return table }
        table = parsed
        return parsed
    }

    private static func packURL() -> URL? {
        Bundle.main.url(forResource: "SimilarAyahs", withExtension: "json.xz", subdirectory: "Data/Quran")
            ?? Bundle.main.url(forResource: "SimilarAyahs", withExtension: "json.xz", subdirectory: "Quran")
            ?? Bundle.main.url(forResource: "SimilarAyahs", withExtension: "json.xz")
    }

    private static func load() -> [String: [SimilarAyahMatch]]? {
        guard let url = packURL(),
              let blob = try? Data(contentsOf: url),
              let json = inflate(blob),
              let pack = try? JSONSerialization.jsonObject(with: json) as? [String: Any],
              // Version 2 only: a version-1 pack carried the shared wording as text, which the
              // sheet no longer reads, so an old pack is treated as no pack rather than half a one.
              pack["v"] as? Int == 2,
              let raw = pack["ayahs"] as? [String: [[Any]]] else { return nil }

        var out: [String: [SimilarAyahMatch]] = [:]
        out.reserveCapacity(raw.count)
        for (key, rows) in raw {
            var matches: [SimilarAyahMatch] = []
            matches.reserveCapacity(rows.count)
            for row in rows {
                // row = [surah, ayah, verifiedFlag, spans, labels, score] - see the build script.
                guard row.count == 6,
                      let surah = row[0] as? Int,
                      let ayah = row[1] as? Int,
                      let flag = row[2] as? Int else { continue }
                let spans = (row[3] as? [[Int]] ?? []).compactMap { span -> ClosedRange<Int>? in
                    guard span.count == 2, span[1] >= span[0] else { return nil }
                    return span[0]...span[1]
                }
                let labels = row[4] as? [String] ?? []
                let score = row[5] as? Int
                matches.append(SimilarAyahMatch(
                    surah: surah, ayah: ayah, verified: flag == 1, labels: labels,
                    spans: spans, score: score
                ))
            }
            if !matches.isEmpty { out[key] = matches }
        }
        return out.isEmpty ? nil : out
    }

    /// The payload is an xz stream; `COMPRESSION_LZMA` reads that container directly.
    private static func inflate(_ data: Data) -> Data? {
        SolidPack.xzDecompress(data)
    }
}

// MARK: - Index

/// What a row of the list and the hold menus say about an ayah's similar ayahs, without the sheet's
/// pack: SimilarAyahIndex.bin (Scripts/build_similar_ayah_index.py) holds, for every ayah, its
/// CLOSE matches (`SimilarAyahMatch.isClose`) in the sheet's order, every one, mapped and read in
/// place (Abu, 2026-11-28: "in list view for Quran you should mention how many similar ayahs in how
/// many surahs"; 2026-11-29, of the old cap of 12: "Huh why only 12?"). The sheet's pack is 3.6 MB
/// of JSON, parsed when the sheet first opens; this is 45 KB, and a row reads two numbers of it.
final class SimilarAyahIndex: @unchecked Sendable {
    static let shared = SimilarAyahIndex()

    struct Match: Hashable {
        let surah: Int
        let ayah: Int
        /// The classical mutashabihat, which the sheet shows first.
        let verified: Bool
    }

    private let data: Data?
    private static let header = 4 + 115 * 2
    private static let ayahCount = 6236

    private init() {
        let url = Bundle.main.url(forResource: "SimilarAyahIndex", withExtension: "bin", subdirectory: "Data/Quran")
            ?? Bundle.main.url(forResource: "SimilarAyahIndex", withExtension: "bin", subdirectory: "Quran")
            ?? Bundle.main.url(forResource: "SimilarAyahIndex", withExtension: "bin")
        guard let url, let mapped = try? Data(contentsOf: url, options: .alwaysMapped),
              mapped.count >= Self.header + (Self.ayahCount + 1) * 4,
              mapped.prefix(4) == Data("SAI1".utf8) else {
            data = nil
            return
        }
        data = mapped
    }

    var isBundled: Bool { data != nil }

    private func u16(_ at: Int) -> Int {
        guard let data else { return 0 }
        return data.withUnsafeBytes { Int($0.loadUnaligned(fromByteOffset: at, as: UInt16.self).littleEndian) }
    }

    private func u32(_ at: Int) -> Int {
        guard let data else { return 0 }
        return data.withUnsafeBytes { Int($0.loadUnaligned(fromByteOffset: at, as: UInt32.self).littleEndian) }
    }

    /// Where the ayah's matches lie, counted in matches; nil for an ayah the Quran does not have.
    private func range(surah: Int, ayah: Int) -> Range<Int>? {
        guard data != nil, (1...114).contains(surah), ayah >= 1 else { return nil }
        let first = u16(4 + (surah - 1) * 2)
        let next = u16(4 + surah * 2)
        guard first + ayah - 1 < next else { return nil }
        let index = first + ayah - 1
        let base = Self.header + index * 4
        let start = u32(base), end = u32(base + 4)
        guard start <= end else { return nil }
        return start..<end
    }

    /// How many ayahs are close to this one, and in how many surahs.
    func count(surah: Int, ayah: Int) -> (ayahs: Int, surahs: Int) {
        let found = matches(surah: surah, ayah: ayah)
        return (found.count, Set(found.map(\.surah)).count)
    }

    /// The close matches Similar Ayahs lists first for this one, in the sheet's order; empty for none.
    func matches(surah: Int, ayah: Int) -> [Match] {
        guard let data, let range = range(surah: surah, ayah: ayah), !range.isEmpty else { return [] }
        let base = Self.header + (Self.ayahCount + 1) * 4
        guard base + range.upperBound * 4 <= data.count else { return [] }
        return data.withUnsafeBytes { raw in
            range.map { n in
                let at = base + n * 4
                return Match(surah: Int(raw[at]),
                             ayah: Int(raw.loadUnaligned(fromByteOffset: at + 1, as: UInt16.self).littleEndian),
                             verified: raw[at + 3] & 1 != 0)
            }
        }
    }
}

/// How many ayahs are like this one, and in how many surahs: "5 similar ayahs in 3 surahs", or the
/// shorter forms where the room runs out.
/// The source language has no plural forms in the catalog, so one ayah and one surah are their own keys.
enum SimilarAyahCountText {
    static func full(_ count: (ayahs: Int, surahs: Int)) -> String {
        if count.ayahs == 1 { return String(localized: "1 similar ayah in 1 surah") }
        return count.surahs == 1
            ? String(localized: "\(count.ayahs) similar ayahs in 1 surah")
            : String(localized: "\(count.ayahs) similar ayahs in \(count.surahs) surahs")
    }

    static func short(_ count: (ayahs: Int, surahs: Int)) -> String {
        String(localized: "\(count.ayahs) similar") + JoinSeparator.dot
            + (count.surahs == 1 ? String(localized: "1 surah") : String(localized: "\(count.surahs) surahs"))
    }

    static func shortest(_ count: (ayahs: Int, surahs: Int)) -> String {
        String(localized: "\(count.ayahs) similar")
    }
}

/// The count beside an ayah's number in the list (Abu, 2026-11-28: "in list view for Quran you should
/// mention how many similar ayahs in how many surahs"): one capsule, the longest wording that fits,
/// a tap opening Similar Ayahs. Behind Show Similar Ayah Counts (Quran Settings, Reading View).
struct SimilarAyahCountChip: View {
    let count: (ayahs: Int, surahs: Int)
    let accent: Color
    let open: () -> Void

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            open()
        } label: {
            ViewThatFits(in: .horizontal) {
                label(SimilarAyahCountText.full(count))
                label(SimilarAyahCountText.short(count))
                label(SimilarAyahCountText.shortest(count))
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(SimilarAyahCountText.full(count)))
        .accessibilityHint(Text("Opens Similar Ayahs"))
    }

    private func label(_ text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "doc.text.magnifyingglass")
                .font(.caption2.weight(.semibold))
            Text(verbatim: text)
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
        }
        .foregroundColor(accent)
        .padding(.horizontal, 8)
        .frame(height: 24)
        .background(Capsule().fill(accent.opacity(0.12)))
        .fixedSize()
    }
}

// MARK: - Sheet

/// The related verses for one ayah, readable in place: reference, why it matched (verified
/// badge or the matcher's reasons), the shared wording, then the full Arabic and English.
/// Why a match is a match, from its reason labels: the generator names a shared phrase, shared
/// roots ("Root ktb", Buckwalter letters) and shared themes. The chips above the list filter on them.
enum SimilarAyahFilter: String, CaseIterable, Identifiable {
    case all, verified, phrase, root, theme

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return String(localized: "All")
        case .verified: return String(localized: "Verified")
        case .phrase: return String(localized: "Phrase")
        case .root: return String(localized: "Roots")
        case .theme: return String(localized: "Themes")
        }
    }

    func matches(_ match: SimilarAyahMatch) -> Bool {
        switch self {
        case .all: return true
        case .verified: return match.verified
        case .phrase: return !match.spans.isEmpty || match.labels.contains("Shared phrase")
        case .root: return match.labels.contains { $0.hasPrefix("Root ") }
        case .theme: return match.labels.contains { $0 != "Shared phrase" && !$0.hasPrefix("Root ") }
        }
    }

    /// The Buckwalter transliteration the labels carry roots in, back to Arabic letters.
    private static let buckwalter: [Character: String] = [
        "'": "ء", "|": "آ", ">": "أ", "&": "ؤ", "<": "إ", "}": "ئ", "A": "ا", "b": "ب", "p": "ة",
        "t": "ت", "v": "ث", "j": "ج", "H": "ح", "x": "خ", "d": "د", "*": "ذ", "r": "ر", "z": "ز",
        "s": "س", "$": "ش", "S": "ص", "D": "ض", "T": "ط", "Z": "ظ", "E": "ع", "g": "غ", "f": "ف",
        "q": "ق", "k": "ك", "l": "ل", "m": "م", "n": "ن", "h": "ه", "w": "و", "Y": "ى", "y": "ي",
        "{": "ٱ",
    ]

    /// "Root ktb" -> "Root ك ت ب": the shared root spelled out in Arabic, letters spaced.
    static func displayLabel(_ label: String) -> String {
        guard label.hasPrefix("Root ") else { return label.localizedDisplay }
        let root = label.dropFirst(5).filter { $0 != " " && $0 != "-" }
        let letters = root.compactMap { buckwalter[$0] }
        return letters.isEmpty ? label : String(localized: "Root \(letters.joined(separator: " "))")
    }
}

struct SimilarAyahsSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var quranData = QuranData.shared

    /// The sheet's two lists: ayahs that say something like this one, and the phrases this one
    /// repeats word for word elsewhere (mutashabihat).
    enum Tab: String, CaseIterable, Identifiable {
        case similar, phrases
        var id: String { rawValue }
        var title: String { self == .similar ? String(localized: "Similar Ayahs") : String(localized: "Repeated Phrases") }
    }

    let surahNumber: Int
    let ayahNumber: Int

    init(surahNumber: Int, ayahNumber: Int, initialTab: Tab = .similar) {
        self.surahNumber = surahNumber
        self.ayahNumber = ayahNumber
        _tab = State(initialValue: MutashabihatStore.isBundled ? initialTab : .similar)
    }

    @State private var tab: Tab

    /// nil while the pack is still parsing. The first open pays a ~3.6 MB JSON parse, so it
    /// happens off the main thread behind a spinner instead of freezing the sheet's slide-up;
    /// every later open is a dictionary hit and resolves before the spinner can appear.
    @State private var matches: [SimilarAyahMatch]?
    /// The repeated phrases, loaded alongside (a much smaller pack).
    @State private var phrases: [MutashabihatStore.Phrase]?
    /// Which reasons the similar list is narrowed to (the chips above it).
    @State private var filter: SimilarAyahFilter = .all

    private var sheetTitle: String {
        let name = quranData.surah(surahNumber)?.displayName ?? String(localized: "Surah \(surahNumber)")
        return tab == .similar ? String(localized: "Similar to \(name) \(surahNumber):\(ayahNumber)") : String(localized: "Phrases in \(name) \(surahNumber):\(ayahNumber)")
    }

    var body: some View {
        SheetNavigationContainer {
            Group {
                if let matches {
                    List {
                        if tab == .phrases {
                            let list = phrases ?? []
                            if list.isEmpty {
                                Text("No repeated phrases are recorded for this ayah.")
                                    .font(.body)
                                    .foregroundColor(.secondary)
                            } else {
                                Section(footer:
                                    Text("Phrases this ayah shares word for word with others, longest first, from the Quranic Universal Library's Mutashabihat ul Quran. Open one to read every occurrence side by side.")
                                ) {
                                    MutashabihatRows(surahNumber: surahNumber, ayahNumber: ayahNumber, phrases: list)
                                }
                            }
                        } else if matches.isEmpty {
                            Text("No similar ayahs are recorded for this ayah.")
                                .font(.body)
                                .foregroundColor(.secondary)
                        } else {
                            let shown = matches.filter { filter.matches($0) }
                            let close = shown.filter(\.isClose)
                            let related = shown.filter { !$0.isClose }
                            if shown.isEmpty {
                                Text("No \(filter.title.lowercased()) matches for this ayah. Try another filter.")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            // Two parts (2026-11-29): the close matches, every one, which are what
                            // the count beside the ayah's number says; then the matcher's related
                            // ayahs, shown and never counted.
                            if !close.isEmpty {
                                Section {
                                    matchRows(close)
                                } header: {
                                    Text(verbatim: SimilarAyahCountText.full((close.count, Set(close.map(\.surah)).count)))
                                } footer: {
                                    Text("Every ayah qurani.ai's similar-ayah corpus (the verified mutashabihat) and the Quranic Universal Library's similar-ayah table list for this one, with the shared words tinted. This is the count beside the ayah's number.")
                                        .font(.caption2)
                                }
                            }
                            if !related.isEmpty {
                                Section {
                                    matchRows(related)
                                } header: {
                                    Text("Related Ayahs")
                                } footer: {
                                    Text("Ayahs that share a phrase, a root or a theme with this one, the closest a phrase-overlap matcher finds. Shown here, not counted.")
                                        .font(.caption2)
                                }
                            }
                        }
                    }
                    .applyConditionalListStyle()
                    // The Similar / Phrases switch is pinned under the bar rather than being the
                    // list's first row: both lists run long, and switching between them should
                    // never mean scrolling back up (the tafsir sheet's rule, Abu 2026-09-28).
                    .safeAreaInset(edge: .top, spacing: 0) {
                        let showsChips = tab == .similar && !matches.isEmpty
                        if MutashabihatStore.isBundled || showsChips {
                            VStack(spacing: 6) {
                                if MutashabihatStore.isBundled {
                                    Picker("List", selection: $tab) {
                                        ForEach(Tab.allCases) { item in
                                            Text(item.title).tag(item)
                                        }
                                    }
                                    .pickerStyle(.segmented)
                                    .onChange(of: tab) { _ in settings.hapticFeedback() }
                                }
                                // The reason filter rides in the same band: the match rows below are
                                // full Arabic plus English, so narrowing them must not need a scroll up.
                                if showsChips {
                                    filterChips(matches)
                                }
                            }
                            .padding(.horizontal)
                            .padding(.vertical, 8)
                            .background(.ultraThinMaterial)
                            .overlay(Divider(), alignment: .bottom)
                        }
                    }
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .navigationTitle(sheetTitle)
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
        }
        .smallMediumSheetPresentation()
        .task {
            let surah = surahNumber, ayah = ayahNumber
            // The stores are lock-guarded, so the parses are safe off the main actor.
            let loaded = await Task.detached(priority: .userInitiated) {
                (SimilarAyahsStore.shared.matches(surah: surah, ayah: ayah),
                 MutashabihatStore.isBundled ? MutashabihatStore.shared.phrases(surah: surah, ayah: ayah) : [])
            }.value
            phrases = loaded.1
            matches = loaded.0
        }
    }

    /// One chip per reason kind that has matches, with its count; a chip only appears when it would
    /// show something, so short lists carry two chips and long ones five.
    private func filterChips(_ matches: [SimilarAyahMatch]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(SimilarAyahFilter.allCases) { kind in
                    let count = matches.filter { kind.matches($0) }.count
                    if count > 0, kind == .all || count < matches.count || kind == .verified {
                        let selected = filter == kind
                        Button {
                            settings.hapticFeedback()
                            withAnimation(.easeInOut) { filter = kind }
                        } label: {
                            HStack(spacing: 5) {
                                Text(kind.title)
                                Text("\(count)")
                                    .foregroundColor(selected ? .white.opacity(0.85) : .secondary)
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundColor(selected ? .white : .primary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(selected ? settings.accentColor.color : Color.primary.opacity(0.08)))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
        }
    }

    /// The reasons as chips: the shared phrase in the accent, roots spelled in Arabic, themes plain.
    private func reasonChips(_ labels: [String]) -> some View {
        FlowLayoutView(spacing: 6) {
            ForEach(Array(labels.enumerated()), id: \.offset) { _, label in
                let isPhrase = label == "Shared phrase"
                let isRoot = label.hasPrefix("Root ")
                Text(SimilarAyahFilter.displayLabel(label))
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(isPhrase ? settings.accentColor.color : .secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        Capsule().fill(isPhrase ? settings.accentColor.color.opacity(0.14)
                                       : (isRoot ? Color.primary.opacity(0.10) : Color.primary.opacity(0.06)))
                    )
            }
        }
    }

    /// Rows of matches. The surah and ayah are found before the ForEach, so a row is never an
    /// `if let` (see `OneRow`).
    private func matchRows(_ list: [SimilarAyahMatch]) -> some View {
        ForEach(list.paired { match in
            quranData.surah(match.surah).flatMap { surah in
                surah.ayahs.first(where: { $0.id == match.ayah }).map { (surah: surah, ayah: $0) }
            }
        }, id: \.item.id) { pair in
            matchRow(pair.item, surah: pair.found.surah, ayah: pair.found.ayah)
        }
    }

    /// The tinted spans of a match, mapped from raw-text token indices onto the text on screen
    /// (Hide Tashkeel deletes the standalone ۞ token, so the display can be one token shorter).
    private func displayRanges(for match: SimilarAyahMatch, surah: Surah, ayah: Ayah, display: String) -> [NSRange] {
        guard !match.spans.isEmpty else { return [] }
        let raw = ayah.rawArabicText(surahId: surah.id, qiraahOverride: "")
        let rawTokens = WordTokens.tokens(in: raw)
        let displayRanges = WordTokens.ranges(in: display)
        // Raw token index → display token index: identity when the counts agree, else the raw
        // tokens that survive sign-stripping, in order.
        var displayIndex: [Int] = []
        if rawTokens.count == displayRanges.count {
            displayIndex = Array(rawTokens.indices)
        } else {
            var next = 0
            for token in rawTokens {
                let survives = !token.removingArabicDiacriticsAndSigns.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                displayIndex.append(survives ? next : -1)
                if survives { next += 1 }
            }
            guard next == displayRanges.count else { return [] }
        }
        var out: [NSRange] = []
        for span in match.spans {
            for token in span where displayIndex.indices.contains(token) {
                let mapped = displayIndex[token]
                if mapped >= 0, displayRanges.indices.contains(mapped) { out.append(displayRanges[mapped]) }
            }
        }
        return out
    }

    @ViewBuilder
    private func matchRow(_ match: SimilarAyahMatch, surah: Surah, ayah: Ayah) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("\(surah.displayName) \(match.surah):\(match.ayah)")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(settings.accentColor.color)

                if match.verified {
                    Text("Verified")
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(settings.accentColor.color.opacity(0.15)))
                        .foregroundColor(settings.accentColor.color)
                }

                Spacer()

                // The one action a row needs: hear this ayah where it lives.
                Button {
                    settings.hapticFeedback()
                    QuranPlayer.shared.playAyah(surahNumber: match.surah, ayahNumber: match.ayah)
                } label: {
                    Image(systemName: "play.circle")
                        .font(.body)
                        .foregroundColor(settings.accentColor.color)
                }
                .buttonStyle(.plain)
            }

            if !match.labels.isEmpty {
                reasonChips(match.labels)
            }

            // The shared words tinted, from the pack's spans into this ayah's own tokens (QUL's
            // placement where it lists the pair, else the corpus's phrase located at build time).
            let display = ayah.displayArabicText(surahId: surah.id, clean: settings.cleanArabicText, qiraahOverride: "")
            let spans = displayRanges(for: match, surah: surah, ayah: ayah, display: display)
            HighlightedSnippet(
                source: display,
                term: "",
                font: .custom(settings.quranArabicFontName(for: nil), size: CGFloat(settings.fontArabicSize) - 4),
                accent: settings.accentColor.color,
                fg: .primary,
                extraHighlightRanges: spans
            )
                .arabicFontDesign(custom: true)
                .multilineTextAlignment(.trailing)
                // Same fix as the theme topic rows: without an explicit "take the height you need",
                // a long ayah in the bundled Uthmani face stops at two lines and ellipsizes mid-word.
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .trailing)
                // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
                .environment(\.layoutDirection, .leftToRight)

            if settings.showEnglishSaheeh || !settings.showEnglishMustafa {
                Text(ayah.textEnglishSaheeh)
                    .font(.system(size: CGFloat(settings.englishFontSize)))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .leftToRightContent()
            } else {
                Text(ayah.textEnglishMustafa)
                    .font(.system(size: CGFloat(settings.englishFontSize)))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .leftToRightContent()
            }
        }
        .padding(.vertical, 6)
        // Brings these rows in line with `AyahRow`, which has had selection all along - the same
        // ayah shouldn't be copyable in the reader and inert in the similar-ayahs list.
        .textSelection(.enabled)
    }
}
#endif
