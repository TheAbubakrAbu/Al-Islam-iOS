#if os(iOS)
import SwiftUI

// The variant readings of an ayah, annotated: from `Resources/Data/Quran/QiraatVariants.json.xz`
// (Scripts/build_qiraat_variants.py), the Quran.com qiraat matrix - for each of the 1,411 ayahs
// that carry a difference between the Ten, the word read differently (the JUNCTURE), each READING
// of it with who reads it, a transliteration, an English rendering and, often, why it matters.
//
// This is the layer the app's own texts cannot give: the comparison sheet shows exactly WHAT each
// riwayah reads (every word, from the printed mushafs); this says WHO among the Ten reads which
// form and WHAT it means. Shown under the ayah in its actions sheet while qiraah details are on.
//
// Segment ranges are 0-based inclusive token indices of this app's raw Hafs text (-1 when the
// builder could not place the word; the row then simply shows the word without tinting).

final class QiraatVariantsStore: @unchecked Sendable {
    static let shared = QiraatVariantsStore()
    private init() {}

    struct Reader: Identifiable {
        let id: Int
        let name: String
        let abbreviation: String
        let city: String
        let position: Int
    }

    struct Transmitter: Identifiable {
        let id: Int
        let name: String
        let readerID: Int
        /// This app's riwayah tag (Settings.Riwayah); "" is Hafs.
        let tag: String
    }

    struct Reading: Identifiable {
        let id: Int
        let text: String
        let transliteration: String
        let english: String
        let explanation: String
        let grammaticalForm: String
        let rootLetters: String
        /// Imams reading this form (both their transmitters follow it).
        let readers: [Int]
        /// Transmitters reading this form where the two of one imam differ.
        let transmitters: [Int]
    }

    struct Segment {
        let key: String
        let range: ClosedRange<Int>?
    }

    struct Juncture: Identifiable {
        let id: Int
        let text: String
        let category: String
        let segments: [Segment]
        let readings: [Reading]
        let note: String

        /// What the reference's category code says about the readings, or nil when it says nothing.
        /// The legend is inferred from the matrix itself (the source publishes the codes without
        /// one): every "A" juncture's readings render differently in English; "B" junctures render
        /// alike, the difference being form or pronunciation; an "M" suffix marks a word the early
        /// codices (the Uthmanic masahif) themselves spell differently.
        var senseNote: String? {
            switch category.first {
            case "A": return String(localized: "Differs in sense")
            case "B": return String(localized: "Same sense, another form")
            default: return nil
            }
        }

        var codicesDiffer: Bool { category.hasSuffix("M") }

        /// One sense ("B") rendered in different English, each form word for word: the meaning is
        /// said once, as the first reading's (see `QiraatSite.oneMeaning`).
        var oneMeaning: String? {
            guard category.first == "B", Set(readings.map(\.english)).count > 1 else { return nil }
            let first = readings.first(where: { !$0.english.isEmpty })?.english ?? ""
            return first.isEmpty ? nil : first
        }

        /// "Differs in sense · The early codices spell it differently", or nil.
        var categoryCaption: String? {
            var parts: [String] = []
            if let senseNote { parts.append(senseNote) }
            if codicesDiffer { parts.append(String(localized: "The early codices spell it differently")) }
            return parts.isEmpty ? nil : parts.joined(separator: " · ")
        }
    }

    private struct Table {
        let readers: [Int: Reader]
        let transmitters: [Int: Transmitter]
        let transmittersByReader: [Int: [Int]]
        let ayahs: [String: [Juncture]]
    }

    private let lock = NSLock()
    private var table: Table?
    private var loadFailed = false

    static let isBundled: Bool = ThemesPack.url("QiraatVariants") != nil

    /// Whether the table is parsed, so a caller can read it on the spot without a stall.
    var isLoaded: Bool {
        lock.lock(); defer { lock.unlock() }
        return table != nil
    }

    /// Parses the table off the calling thread (the explorer's detached task), once. Without it
    /// the first `junctures` call inflated 949 KB on the main thread from a row build.
    func prewarm() {
        _ = loadedTable()
    }

    func junctures(surah: Int, ayah: Int) -> [Juncture] {
        loadedTable()?.ayahs["\(surah):\(ayah)"] ?? []
    }

    /// The reference's form note as a reader should see it: its one slip ("This is an passive form
    /// IV verb.") put right.
    static func cleanedExplanation(_ text: String) -> String {
        text.replacingOccurrences(of: "an passive", with: "a passive")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// "Every reading here comes to one meaning: “…”." The full stop is left off a meaning that ends
    /// in its own question or exclamation mark (43:19's “Did they witness their creation?”), which
    /// read `?”.` with it.
    static func oneMeaningLine(_ meaning: String) -> String {
        let bare = meaning.trimmingCharacters(in: CharacterSet(charactersIn: "”\"’' "))
        if let last = bare.last, "?!".contains(last) {
            return String(localized: "Every reading here comes to one meaning: \(meaning)")
        }
        return String(localized: "Every reading here comes to one meaning: \(meaning).")
    }

    func hasVariants(surah: Int, ayah: Int) -> Bool {
        !junctures(surah: surah, ayah: ayah).isEmpty
    }

    /// The Hafs ayah(s) a READER row stands for. The pack is keyed by Hafs numbers, while a row's
    /// `ayah.id` is the displayed riwayah's OWN number, which names another verse wherever the two
    /// counts have drifted apart (Warsh 1:4 is Hafs 1:5, and the block showed 1:4's مَٰلِكِ under
    /// it). Hafs, or a riwayah with no alignment for the surah, keeps the number; a riwayah ayah
    /// the alignment maps to no Hafs ayah has no span, so it shows nothing rather than a neighbor.
    static func hafsSpan(surah: Int, readerAyah: Int) -> ClosedRange<Int>? {
        let tag = Settings.Riwayah.canonicalTag(Settings.shared.displayQiraahForArabic ?? "")
        guard !tag.isEmpty,
              let alignment = QiraahComparison.alignment(surahID: surah, tag: tag, quranData: QuranData.shared)
        else { return readerAyah...readerAyah }
        return alignment.hafsRangeForRiwayah[readerAyah]
    }

    /// The junctures of every Hafs ayah in `span`, in order. A riwayah ayah that joins two Hafs
    /// ayahs carries both ayahs' junctures; they are renumbered so their ids stay unique in one list.
    func junctures(surah: Int, hafsAyahs span: ClosedRange<Int>) -> [Juncture] {
        guard span.count > 1 else { return junctures(surah: surah, ayah: span.lowerBound) }
        var out: [Juncture] = []
        for ayah in span {
            for juncture in junctures(surah: surah, ayah: ayah) {
                out.append(Juncture(id: out.count, text: juncture.text, category: juncture.category,
                                    segments: juncture.segments, readings: juncture.readings, note: juncture.note))
            }
        }
        return out
    }

    func reader(id: Int) -> Reader? { loadedTable()?.readers[id] }

    func transmitter(id: Int) -> Transmitter? { loadedTable()?.transmitters[id] }

    /// Every transmitter that follows a reading: the transmitter cells, plus both transmitters of each
    /// reader cell - in the classical order of the Ten.
    func transmitters(following reading: Reading) -> [Transmitter] {
        guard let table = loadedTable() else { return [] }
        var ids: [Int] = reading.transmitters
        for readerID in reading.readers {
            ids.append(contentsOf: table.transmittersByReader[readerID] ?? [])
        }
        var seen = Set<Int>()
        let unique = ids.filter { seen.insert($0).inserted }.compactMap { table.transmitters[$0] }
        return unique.sorted { a, b in
            let pa = table.readers[a.readerID]?.position ?? 99
            let pb = table.readers[b.readerID]?.position ?? 99
            return pa != pb ? pa < pb : a.id < b.id
        }
    }

    /// The reading the riwayah with this tag follows at the juncture, if the matrix names it.
    /// A reading names an imam when BOTH his transmitters follow it, and names a transmitter when
    /// the two part company, so a transmitter named on one reading overrides his imam's listing on
    /// a sibling. He has to be looked for across the whole juncture before falling back to the
    /// imams: at 12:109 Asim is named on نوحي while Shubah is named on يوحى, and Shubah recites
    /// يوحى. Scanning reading by reading would show him his imam's form instead of his own.
    func reading(in juncture: Juncture, followedBy tag: String) -> Reading? {
        let canonical = Settings.Riwayah.canonicalTag(tag)
        let named = juncture.readings.first { reading in
            reading.transmitters.contains { transmitter(id: $0)?.tag == canonical }
        }
        if let named { return named }
        guard let table = loadedTable() else { return nil }
        return juncture.readings.first { reading in
            reading.readers.contains { readerID in
                (table.transmittersByReader[readerID] ?? []).contains { id in
                    table.transmitters[id]?.tag == canonical
                }
            }
        }
    }

    /// The words of one Hafs ayah (indices into `hafs`, its own tokens) the table lists `tag` as reading
    /// otherwise than Hafs. A juncture the table's builder could not place is found by its words.
    /// `writtenAlike`: only where it writes the two readings the same, so what it lists is a sound the letters
    /// do not show (Abu Amr's lean on the first أَعۡمَىٰ of 17:72, which changes the meaning).
    func listedWords(surah: Int, ayah: Int, tag: String, hafs: [QiraatWordDiff.Token], writtenAlike: Bool = false) -> Set<Int> {
        let key = "\(surah):\(ayah)"
        var words = Set<Int>()
        for juncture in junctures(surah: surah, ayah: ayah) {
            guard let own = reading(in: juncture, followedBy: tag),
                  let standard = reading(in: juncture, followedBy: Settings.Riwayah.hafsTag),
                  own.id != standard.id, !writtenAlike || own.text == standard.text else { continue }
            let named = Set(juncture.readings.flatMap { QiraatWordDiff.tokens(of: $0.text) }.map(\.folded).filter { $0.count > 1 })
            let placed = juncture.segments.filter { $0.key == key }.compactMap(\.range)
                .flatMap { range in range.filter { hafs.indices.contains($0) } }
            words.formUnion(placed)
            if !placed.contains(where: { named.contains(hafs[$0].folded) }) {
                words.formUnion(hafs.indices.filter { named.contains(hafs[$0].folded) })
            }
        }
        // The matrix gives some words once, at the first ayah they come in (القُرح at 3:140, not again at 3:172).
        #if os(iOS)
        if !writtenAlike {
            let canonical = Settings.Riwayah.canonicalTag(tag)
            for word in QiraatWordCounts.shared?.alike(surah: surah, ayah: ayah) ?? []
            where word.tags.contains(canonical) && hafs.indices.contains(word.token) {
                words.insert(word.token)
            }
        }
        #endif
        return words
    }

    /// Every juncture of the Quran in order, each with the readings every riwayah (by tag) is given: a
    /// bit for each reading, by its place in `readings`. Two bits where the matrix names a transmitter on
    /// two of them; a transmitter named on one overrides his imam's listing, as in `reading(in:followedBy:)`.
    /// For the pictures that count across the whole table (`QiraatWordNumbers`), off the main thread.
    func walk(_ visit: (_ surah: Int, _ ayah: Int, _ juncture: Juncture, _ readings: [String: UInt16]) -> Void) {
        guard let table = loadedTable() else { return }
        let keys = table.ayahs.keys.compactMap { key -> (surah: Int, ayah: Int, key: String)? in
            let parts = key.split(separator: ":").compactMap { Int($0) }
            return parts.count == 2 ? (parts[0], parts[1], key) : nil
        }
        .sorted { ($0.surah, $0.ayah) < ($1.surah, $1.ayah) }
        for place in keys {
            for juncture in table.ayahs[place.key] ?? [] {
                var named: [String: UInt16] = [:]
                for reading in juncture.readings {
                    for id in reading.transmitters {
                        guard let tag = table.transmitters[id]?.tag else { continue }
                        named[tag, default: 0] |= 1 << UInt16(reading.id)
                    }
                }
                var all = named
                for reading in juncture.readings {
                    for id in reading.readers.flatMap({ table.transmittersByReader[$0] ?? [] }) {
                        guard let tag = table.transmitters[id]?.tag, named[tag] == nil else { continue }
                        all[tag, default: 0] |= 1 << UInt16(reading.id)
                    }
                }
                visit(place.surah, place.ayah, juncture, all)
            }
        }
    }

    /// "Nāfiʿ, Ibn Kathīr, Abū ʿAmr · Hishām" - imams whose both transmitters read it, then the
    /// single transmitters. Short names throughout.
    func attribution(for reading: Reading) -> String {
        guard let table = loadedTable() else { return "" }
        let readers = reading.readers.compactMap { table.readers[$0] }
            .sorted { $0.position < $1.position }
            .map(\.abbreviation)
        let transmitters = reading.transmitters.compactMap { table.transmitters[$0] }
            .sorted { a, b in
                let pa = table.readers[a.readerID]?.position ?? 99
                let pb = table.readers[b.readerID]?.position ?? 99
                return pa != pb ? pa < pb : a.id < b.id
            }
            .map { transmitter -> String in
                let reader = table.readers[transmitter.readerID]?.abbreviation ?? ""
                return reader.isEmpty ? transmitter.name : "\(transmitter.name) (\(reader))"
            }
        var parts: [String] = []
        if !readers.isEmpty { parts.append(readers.joined(separator: ", ")) }
        if !transmitters.isEmpty { parts.append(transmitters.joined(separator: ", ")) }
        return parts.joined(separator: " · ")
    }

    func unload() {
        lock.lock(); defer { lock.unlock() }
        table = nil
        loadFailed = false
    }

    private func loadedTable() -> Table? {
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

    private static func load() -> Table? {
        guard let root = ThemesPack.json("QiraatVariants") as? [String: Any],
              let rawReaders = root["readers"] as? [String: [String: Any]],
              let rawTransmitters = root["transmitters"] as? [String: [String: Any]],
              let rawAyahs = root["ayahs"] as? [String: [[String: Any]]] else { return nil }

        var readers: [Int: Reader] = [:]
        for (key, row) in rawReaders {
            guard let id = Int(key), let name = row["n"] as? String else { continue }
            readers[id] = Reader(id: id, name: name, abbreviation: row["a"] as? String ?? name,
                                 city: row["c"] as? String ?? "", position: row["p"] as? Int ?? 99)
        }
        var transmitters: [Int: Transmitter] = [:]
        var byReader: [Int: [Int]] = [:]
        for (key, row) in rawTransmitters {
            guard let id = Int(key), let name = row["n"] as? String, let readerID = row["r"] as? Int else { continue }
            transmitters[id] = Transmitter(id: id, name: name, readerID: readerID, tag: row["tag"] as? String ?? "")
            byReader[readerID, default: []].append(id)
        }
        for key in byReader.keys { byReader[key]?.sort() }

        var ayahs: [String: [Juncture]] = [:]
        ayahs.reserveCapacity(rawAyahs.count)
        for (key, rows) in rawAyahs {
            var junctures: [Juncture] = []
            for (index, row) in rows.enumerated() {
                let segments = (row["seg"] as? [[Any]] ?? []).compactMap { seg -> Segment? in
                    guard seg.count == 3, let segKey = seg[0] as? String,
                          let start = seg[1] as? Int, let end = seg[2] as? Int else { return nil }
                    return Segment(key: segKey, range: start >= 0 && end >= start ? start...end : nil)
                }
                let readings = (row["readings"] as? [[String: Any]] ?? []).enumerated().compactMap { offset, reading -> Reading? in
                    guard let text = reading["t"] as? String, !text.isEmpty else { return nil }
                    return Reading(
                        id: offset,
                        text: text,
                        transliteration: reading["tr"] as? String ?? "",
                        english: reading["en"] as? String ?? "",
                        explanation: reading["ex"] as? String ?? "",
                        grammaticalForm: reading["gf"] as? String ?? "",
                        rootLetters: reading["rt"] as? String ?? "",
                        readers: reading["rd"] as? [Int] ?? [],
                        transmitters: reading["tm"] as? [Int] ?? []
                    )
                }
                guard !readings.isEmpty else { continue }
                junctures.append(Juncture(
                    id: index,
                    text: row["t"] as? String ?? "",
                    category: row["c"] as? String ?? "",
                    segments: segments,
                    readings: readings,
                    note: row["note"] as? String ?? ""
                ))
            }
            if !junctures.isEmpty { ayahs[key] = junctures }
        }
        return ayahs.isEmpty ? nil : Table(readers: readers, transmitters: transmitters, transmittersByReader: byReader, ayahs: ayahs)
    }
}

// MARK: - Under the ayah: the other readings

/// The OTHER QIRAAT block of an ayah's actions sheet: each juncture with its readings, who reads
/// them and what they mean, the reader's own riwayah marked. Compact by design; the full page
/// (explanations, notes, transliterations) is one push away.
struct AyahQiraatVariantsSection: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    let surah: Surah
    /// The reader's row: its id is the DISPLAYED riwayah's own ayah number.
    let ayah: Ayah

    /// The Hafs ayah(s) this row spans: the pack's key (see `QiraatVariantsStore.hafsSpan`).
    private var hafsAyahs: ClosedRange<Int>? {
        QiraatVariantsStore.hafsSpan(surah: surah.id, readerAyah: ayah.id)
    }

    private var junctures: [QiraatVariantsStore.Juncture] {
        guard let span = hafsAyahs else { return [] }
        return QiraatVariantsStore.shared.junctures(surah: surah.id, hafsAyahs: span)
    }

    private var currentTag: String { Settings.Riwayah.canonicalTag(settings.displayQiraah) }

    /// Headed, carded and buttoned like the sheet's action groups above it (Abu, 2026-12-09, of this
    /// block under the new pills: "why isn't it [applied] there? Looks so ugly right now"): the word
    /// over the group, a card per word read differently, the full page behind a pill.
    var body: some View {
        let junctures = junctures
        if !junctures.isEmpty {
            VStack(alignment: .leading, spacing: AyahActionsSheet.sectionHeaderSpacing) {
                AyahSheetSectionHeader(
                    title: String(localized: "OTHER QIRAAT"),
                    trailing: junctures.count == 1
                        ? String(localized: "1 word read differently")
                        : String(localized: "\(junctures.count) words read differently")
                )

                VStack(spacing: AyahActionsSheet.actionTileSpacing) {
                    ForEach(junctures) { juncture in
                        junctureCard(juncture)
                    }

                    NavigationLink {
                        LazyDestination {
                            AyahQiraatVariantsView(surah: surah, ayah: ayah, hafsAyahs: hafsAyahs)
                        }
                    } label: {
                        AyahSheetPillLabel(title: String(localized: "All Readings and Notes"), systemImage: "text.book.closed")
                    }
                    .buttonStyle(.plain)
                    .ayahSheetPillGlass()
                }
            }
        }
    }

    /// One word read differently, drawn as the word card's Qiraat tab draws a word (Abu, 2026-12-13: "Hold
    /// down ayah qiraat looks chopped I thought we said all qiraat should look like qiraat
    /// explorer/double tap word with the pills"): one card, a row per reading, who reads it as the
    /// Explorer's qiraah pills with how many riwayat that is, the word across from them, and the row
    /// holding the reader's own riwayah tinted. What a reading means runs the card's full width under
    /// its row; beside the Arabic it had wrapped every two or three words. The kind of difference heads
    /// the card, and a meaning the readings share closes it.
    private func junctureCard(_ juncture: QiraatVariantsStore.Juncture) -> some View {
        let mine = QiraatVariantsStore.shared.reading(in: juncture, followedBy: currentTag)
        let hafs = QiraatVariantsStore.shared.reading(in: juncture, followedBy: "")
        let oneMeaning = juncture.oneMeaning

        return VStack(alignment: .leading, spacing: 0) {
            if let caption = juncture.categoryCaption {
                Text(caption)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.top, 12)
                    .padding(.bottom, 4)
            }

            ForEach(Array(juncture.readings.enumerated()), id: \.element.id) { index, reading in
                if index > 0 {
                    Divider()
                        .padding(.leading, 14)
                }
                readingRow(reading, isMine: mine?.id == reading.id,
                           differsFromHafs: hafs.map { $0.id != reading.id } ?? false,
                           saysMeaning: oneMeaning == nil)
            }

            if let oneMeaning {
                Divider()
                    .padding(.leading, 14)
                Text(QiraatVariantsStore.oneMeaningLine(oneMeaning))
                    .font(.footnote)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .leftToRightContent()
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: AyahActionsSheet.cardCornerRadius, style: .continuous))
        .background(
            RoundedRectangle(cornerRadius: AyahActionsSheet.cardCornerRadius, style: .continuous)
                .fill(Color.primary.opacity(0.05))
        )
    }

    /// One reading, as `WordAcrossRiwayatSection.readingRow` lays one out: the qiraah pills and the count
    /// of riwayat, the word across from them in the accent when it is not Hafs's, then what it means.
    /// The pills leave off the BETA badge: these words are the Quran.com reference's, not the app's
    /// machine-read text the badge speaks of.
    private func readingRow(_ reading: QiraatVariantsStore.Reading, isMine: Bool, differsFromHafs: Bool,
                            saysMeaning: Bool) -> some View {
        let accent = settings.accentColor.color
        let tags = QiraatVariantsStore.shared.transmitters(following: reading).map(\.tag)
        let note: String = {
            if saysMeaning { return reading.english }
            return QiraatVariantsStore.cleanedExplanation(reading.explanation)
        }()
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 5) {
                    if tags.isEmpty {
                        Text(QiraatVariantsStore.shared.attribution(for: reading))
                            .font(.subheadline.weight(.semibold))
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        QiraatReadersFlow(tags: tags, accent: accent, showsBeta: false)
                        Text(QiraatReaderNames.count(tags))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Text(reading.text)
                    .font(.custom(settings.quranArabicFontName(for: nil), size: 24))
                    .arabicFontDesign(custom: true)
                    .foregroundColor(differsFromHafs ? accent : .primary)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 150, alignment: .trailing)
                    // Wrapped lines keep the right edge (`.trailing` is the left in Arabic).
                    .environment(\.layoutDirection, .leftToRight)
            }

            if !note.isEmpty {
                Text(note)
                    .font(saysMeaning ? .subheadline : .footnote)
                    .foregroundStyle(saysMeaning ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // English content keeps its own direction in the Arabic interface.
                    .leftToRightContent()
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(accent.opacity(isMine ? 0.10 : 0))
        .accessibilityElement(children: .contain)
        .accessibilityValue(isMine ? Text("Your riwayah") : Text(""))
    }
}

// MARK: - The full page

/// Every juncture of the ayah with its readings in full: the form, who reads it, how it is said, what
/// it means, and the source's explanation and note. Pushed from the actions sheet.
struct AyahQiraatVariantsView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    let surah: Surah
    /// The ayah as the READER numbers it (the preview card draws it in the displayed riwayah).
    let ayah: Ayah
    /// The Hafs ayah(s) the readings are keyed under, from the caller, which knows which numbering
    /// it holds: the pack is Hafs-numbered and `ayah.id` is not once another riwayah is displayed.
    /// Nil when the displayed riwayah's ayah answers to no Hafs ayah.
    let hafsAyahs: ClosedRange<Int>?

    private var junctures: [QiraatVariantsStore.Juncture] {
        guard let span = hafsAyahs else { return [] }
        return QiraatVariantsStore.shared.junctures(surah: surah.id, hafsAyahs: span)
    }

    private var currentTag: String { Settings.Riwayah.canonicalTag(settings.displayQiraah) }

    /// The riwayah's name without the picker's "(default)" suffix, in the reader's language (`displayLabel`).
    private var currentLabel: String {
        if AppLanguage.isArabicScript { return Settings.Riwayah.option(for: currentTag).displayLabel(omitsDefaultSuffix: true) }
        return Settings.Riwayah.option(for: currentTag).label
            .replacingOccurrences(of: #"\s*\([^)]*\)"#, with: "", options: .regularExpression)
    }

    var body: some View {
        List {
            Section {
                AyahPreviewCard(surah: surah, ayahs: [ayah])
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            ForEach(junctures) { juncture in
                Section(header: Text(junctures.count == 1 ? "THE WORD" : "WORD \(juncture.id + 1) OF \(junctures.count)")) {
                    Text(juncture.text)
                        .font(.custom(settings.quranArabicFontName(for: nil), size: CGFloat(settings.fontArabicSize)))
                        .arabicFontDesign(custom: true)
                        .foregroundColor(settings.accentColor.color)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
                        .environment(\.layoutDirection, .leftToRight)
                        .padding(.vertical, 4)

                    if let caption = juncture.categoryCaption {
                        Text(caption)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    ForEach(juncture.readings) { reading in
                        readingRow(reading, mine: QiraatVariantsStore.shared.reading(in: juncture, followedBy: currentTag)?.id == reading.id,
                                   showsEnglish: juncture.oneMeaning == nil)
                    }

                    if let one = juncture.oneMeaning {
                        Text(QiraatVariantsStore.oneMeaningLine(one))
                            .font(.footnote)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .leftToRightContent()
                    }

                    if !juncture.note.isEmpty {
                        QuotedArabicText(juncture.note, .footnote)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            // English content: the left edge in the Arabic interface too (and the
                            // reading's rendering and explanation below).
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .leftToRightContent()
                    }
                }
            }

            Section(footer:
                Text("Readings of the Ten and their meanings from the Quran.com qiraat reference (Quran Foundation). The app's Qiraah Comparison shows the full text of every riwayah from its printed mushaf.")
            ) { EmptyView() }
        }
        .applyConditionalListStyle()
        .navigationTitle("Readings of \(ayahSheetTitle(surahNumber: surah.id, ayahNumber: ayah.id))")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func readingRow(_ reading: QiraatVariantsStore.Reading, mine: Bool, showsEnglish: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    if mine {
                        Text("YOUR RIWAYAH · \(currentLabel.localizedUppercase)")
                            .font(.caption2.weight(.bold))
                            .foregroundColor(settings.accentColor.color)
                    }
                    Text(QiraatVariantsStore.shared.attribution(for: reading))
                        .font(.subheadline.weight(.medium))
                        .fixedSize(horizontal: false, vertical: true)
                    if !reading.transliteration.isEmpty {
                        Text(marked: reading.transliteration)
                            .font(.caption.italic())
                            .foregroundStyle(.secondary)
                            .leftToRightContent()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Text(reading.text)
                    .font(.custom(settings.quranArabicFontName(for: nil), size: 22))
                    .arabicFontDesign(custom: true)
                    .foregroundColor(mine ? settings.accentColor.color : .primary)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
                    // Wrapped lines keep the right edge (`.trailing` is the left in Arabic).
                    .environment(\.layoutDirection, .leftToRight)
            }

            if showsEnglish, !reading.english.isEmpty {
                Text(reading.english)
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .leftToRightContent()
            }

            if !reading.explanation.isEmpty {
                QuotedArabicText(QiraatVariantsStore.cleanedExplanation(reading.explanation), .caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .leftToRightContent()
            }

            if !reading.grammaticalForm.isEmpty || !reading.rootLetters.isEmpty {
                QuotedArabicText([reading.grammaticalForm, reading.rootLetters].filter { !$0.isEmpty }.joined(separator: " · "), .caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 4)
        .textSelection(.enabled)
    }
}
#endif
