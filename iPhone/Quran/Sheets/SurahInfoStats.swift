#if os(iOS) && HAS_QURAN
import SwiftUI
import Charts

// The two pages of numbers behind About this Surah (Abu, 2026-12-28: "a lot of the stats for surah info is
// very long so instead of showing it all there maybe have that also as a separate thing like qiraah stats
// surah stats within surah info"). The sheet keeps the surah's row, the two doors and the reading; what is
// counted about the surah is here.

/// The two doors on the surah's card. Qiraah Stats goes with Show Riwayah / Qiraah.
struct SurahStatsDoors: View {
    let surah: Surah
    let accent: Color
    let showsQiraat: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            door(String(localized: "Surah Stats"), caption: surahCaption, systemImage: "chart.bar.fill") {
                SurahStatsView(surah: surah)
            }
            if showsQiraat {
                Divider()
                door(String(localized: "Qiraah Stats"),
                     caption: String(localized: "How the twenty riwayat recite this surah").localizedDigits,
                     systemImage: "chart.bar.xaxis") {
                    SurahQiraahStatsView(surah: surah)
                }
            }
        }
    }

    /// "6,117 words · Juz 1-3 · Revealed 87th" in the interface's language.
    private var surahCaption: String {
        guard let stats = SurahStatsStore.stats(for: surah.id) else { return "" }
        return [String(localized: "\(stats.words) words"), stats.juzLabel,
                surah.revelationOrder.map { String(localized: "Revelation order: #\(String($0).localizedDigits)") }]
            .compactMap { $0 }.joined(separator: JoinSeparator.dot)
    }

    private func door<Page: View>(_ title: String, caption: String, systemImage: String,
                                  @ViewBuilder page: @escaping () -> Page) -> some View {
        NavigationLink(destination: LazyDestination { page() }) {
            HStack(spacing: 8) {
                SettingsRowLabel(title: title, systemImage: systemImage, subtitle: caption, tint: accent, subtitleLineLimit: 3)
                Spacer(minLength: 4)
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .simultaneousGesture(TapGesture().onEnded { Settings.shared.hapticFeedback() })
    }
}

// MARK: - Surah Stats

/// The surah counted: its size, where it stands in the mushaf and in the revelation, how long its ayahs are,
/// and how often the reader has opened it.
struct SurahStatsView: View {
    let surah: Surah

    @Environment(\.appearance) private var appearance
    @ObservedObject private var quranData = QuranData.shared
    /// The opened and played counts.
    @ObservedObject private var quranCounts = QuranCounts.shared
    private let settings = Settings.shared

    var body: some View {
        List {
            Group {
                if let stats = SurahStatsStore.stats(for: surah.id) {
                    sizeSection(stats)
                }
                Section {
                    SurahPlaceStrips(surah: surah, quran: quranData.quran, accent: appearance.accent)
                } header: {
                    Text("WHERE IT STANDS")
                }
                AyahLengthsSection(surah: surah)
                yoursSection
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle(String(localized: "Surah Stats"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func sizeSection(_ stats: SurahStats) -> some View {
        let ranked = SurahStatsStore.all.sorted { $0.value.words > $1.value.words }.map(\.key)
        let rank = (ranked.firstIndex(of: surah.id) ?? 0) + 1
        return Section {
            ArticleStatGrid([
                ArticleStat(stats.ayahs.formatted(), String(localized: "ayahs")),
                ArticleStat(stats.words.formatted(), String(localized: "words")),
                ArticleStat(stats.letters.formatted(), String(localized: "letters")),
            ])
            DataChartBlock(title: String(localized: "Beside the other 113").localizedDigits,
                           note: String(localized: "Words in each surah, in the order of the mushaf. This one is number \(rank) of 114 by length.").localizedDigits) {
                SurahWordsChart(surah: surah.id, accent: appearance.accent)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("Revelation: \(stats.revelationLabel)")
                    .font(.subheadline.weight(.semibold))
                // The mushaf's heading, where the essays on the sheet hold the other view.
                if [13, 55, 76, 99].contains(surah.id) {
                    Text("The mushaf heads it Madinan; many scholars hold that it is Makkan.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let exceptions = surah.revelationExceptions?.trimmingCharacters(in: .whitespacesAndNewlines), !exceptions.isEmpty {
                    Text("Exceptions: \(exceptions)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        } header: {
            Text("ITS SIZE")
        }
    }

    private var yoursSection: some View {
        let opened = settings.surahOpenCount(surah.id), played = settings.surahPlayCount(surah.id)
        return Section {
            Text(opened == 1 ? String(localized: "Opened: \(opened) time") : String(localized: "Opened: \(opened) times"))
            Text(played == 1 ? String(localized: "Played: \(played) time") : String(localized: "Played: \(played) times"))
        } header: {
            Text("YOUR STATS")
        }
    }
}

/// All 114 surahs by their words, this one in full ink.
private struct SurahWordsChart: View {
    let surah: Int
    let accent: Color
    /// Grows with the text size, or the axis's numbers leave the columns no room.
    @ScaledMetric(relativeTo: .caption) private var height: CGFloat = 110

    var body: some View {
        let lengths = (1...114).map { (id: $0, words: SurahStatsStore.stats(for: $0)?.words ?? 0) }
        Chart(lengths, id: \.id) { item in
            RectangleMark(xStart: .value("From", Double(item.id) - 0.4), xEnd: .value("To", Double(item.id) + 0.4),
                          yStart: .value("Words", 0.0), yEnd: .value("Words", Double(item.words)))
                .foregroundStyle(item.id == surah ? accent : accent.opacity(0.3))
                .accessibilityLabel(QiraatPrintNumbers.surahName(item.id))
                .accessibilityValue(String(localized: "\(item.words) words"))
        }
        .chartXScale(domain: 0.5...114.5)
        // Up to the longest surah, not to the next round number: that left the top third of the chart empty.
        .chartYScale(domain: 0...Double(lengths.map(\.words).max() ?? 1))
        .chartXAxis {
            AxisMarks(values: [1, 25, 50, 75, 100]) { value in
                AxisValueLabel(anchor: .top) {
                    if let number = value.as(Int.self) { Text(number.formatted()) }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: [0, 2_000, 4_000, 6_000]) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                AxisValueLabel(anchor: .trailing) {
                    if let number = value.as(Int.self) { Text(number.formatted()) }
                }
            }
        }
        .dataChartScrub { proxy, location in
            guard let near = proxy.dataNearest(lengths, toX: location.x, at: { Double($0.id) }) else { return nil }
            return DataScrubPoint(id: near.item.id, x: near.x,
                                  callout: DataCallout(QiraatPrintNumbers.surahName(near.item.id),
                                                       value: String(localized: "\(near.item.words) words")))
        }
        .frame(height: height)
    }
}

/// Every ayah's length in words as a column, in order (Abu, 2026-12-07: "theres gotta be even more places"),
/// the longest in full ink and named. The words as read (`Ayah.spokenWordCount`: the Hafs text split at its
/// spaces, without the ۞ the pack's own count took for a word). Not for a surah of under five ayahs, where the
/// numbers alone say it.
///
/// Each column runs from zero (2026-12-14): `BarMark(xStart:xEnd:y:)` drew only a dash at the ayah's height,
/// so the chart read as floating blocks. A `RectangleMark` names all four edges.
private struct AyahLengthsSection: View {
    let surah: Surah

    @Environment(\.appearance) private var appearance
    @ScaledMetric(relativeTo: .caption) private var height: CGFloat = 130

    private func wordsText(_ count: Int) -> String {
        count == 1 ? String(localized: "1 word") : String(localized: "\(count) words")
    }

    var body: some View {
        // Hafs's own ayahs: the list also holds the places another riwayah numbers an ayah Hafs does
        // not (al-Baqarah's 287th), which carry no Hafs text and no words.
        let lengths = surah.ayahs.filter { $0.existsInQiraah(nil) }.map { (id: $0.id, words: $0.spokenWordCount) }
        if lengths.count >= 5, let longest = lengths.max(by: { $0.words < $1.words }),
           let shortest = lengths.min(by: { $0.words < $1.words }) {
            let accent = appearance.accent
            Section {
                DataChartBlock(title: String(localized: "Words in each ayah, in order"),
                               note: String(localized: "The longest is ayah \(longest.id), with \(longest.words) words; the shortest is ayah \(shortest.id), with \(shortest.words).").localizedDigits) {
                    Chart(lengths, id: \.id) { ayah in
                        RectangleMark(xStart: .value("From", Double(ayah.id) - 0.42), xEnd: .value("To", Double(ayah.id) + 0.42),
                                      yStart: .value("Words", 0.0), yEnd: .value("Words", Double(ayah.words)))
                            .foregroundStyle(ayah.id == longest.id ? accent : accent.opacity(0.5))
                            .accessibilityLabel(String(localized: "Ayah \(ayah.id)"))
                            .accessibilityValue(wordsText(ayah.words))
                    }
                    .chartXScale(domain: 0.5...(Double(lengths.count) + 0.5))
                    .chartXAxis {
                        AxisMarks(values: .automatic(desiredCount: 5)) { value in
                            AxisValueLabel(anchor: .top) {
                                if let number = value.as(Double.self), number >= 1 { Text(Int(number).formatted()) }
                            }
                        }
                    }
                    .chartYAxis {
                        AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                            AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                            AxisValueLabel(anchor: .trailing) {
                                if let number = value.as(Int.self) { Text(number.formatted()) }
                            }
                        }
                    }
                    .dataChartScrub { proxy, location in
                        guard let near = proxy.dataNearest(lengths, toX: location.x, at: { Double($0.id) }) else { return nil }
                        return DataScrubPoint(id: near.item.id, x: near.x,
                                              callout: DataCallout(String(localized: "Ayah \(near.item.id)"), value: wordsText(near.item.words)))
                    }
                    .frame(height: height)
                }
            } header: {
                Text("AYAH LENGTHS")
            }
        }
    }
}

// MARK: - Qiraah Stats

/// One surah in the twenty riwayat (Abu, 2026-12-28: "for surah info have a qiraah info with stats and
/// diagrams and charts ... showing the difference in lengths and number of changes"): how many ayahs each
/// counts, how many of its words each says otherwise and by what kind of change, the places the ten part, and
/// the letters without their marks. Only while Show Riwayah / Qiraah is on.
struct SurahQiraahStatsView: View {
    let surah: Surah

    @Environment(\.appearance) private var appearance
    @Environment(\.openScreens) private var openScreens
    @Environment(\.openScreenInstances) private var openScreenInstances
    private let settings = Settings.shared

    /// How many ayahs a text counts, and the riwayat that count so.
    private struct AyahCount: Identifiable {
        let ayahs: Int
        let tags: [String]
        var id: Int { ayahs }
    }

    @State private var words: QiraatWordCounts?
    @State private var places: [QiraatWordNumbers.Place]?
    @State private var counts: [AyahCount]?
    @State private var chosen = ""
    @State private var door: QiraatNumbersDoor?

    private var name: String { surah.displayName }

    var body: some View {
        List {
            Group {
                if let places {
                    placesSection(places)
                    if !places.isEmpty { furthestSection(places) }
                }
                if let counts { ayahsSection(counts) }
                if let words {
                    saidSection(words)
                    kindsSection(words)
                    lettersSection(words)
                }
                Section {
                    doorRow(String(localized: "Qiraat Explorer"),
                            caption: String(localized: "This surah in all twenty, ayah by ayah").localizedDigits,
                            systemImage: "arrow.left.and.right.text.vertical") { .place(surah: surah.id, ayah: places?.first?.ayah ?? 1) }
                    QiraatNumbersDoorRow()
                } header: {
                    Text("GO FURTHER")
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle(String(localized: "Qiraah Stats"))
        .navigationBarTitleDisplayMode(.inline)
        .pushDestination(item: $door) {
            QiraatNumbersDestination(door: $0)
                .carryingOpenScreens(openScreens, openScreenInstances)
        }
        .task {
            guard words == nil else { return }
            let id = surah.id
            let pack = await Task.detached(priority: .userInitiated) { QiraatWordCounts.shared }.value
            let shown = settings.displayQiraahForArabic.map(Settings.Riwayah.canonicalTag)
            chosen = shown.flatMap { pack?.riwayah($0)?.tag } ?? pack?.riwayat.first?.tag ?? ""
            words = pack
            places = await Task.detached(priority: .userInitiated) { QiraatWordNumbers.make().places.filter { $0.surah == id } }.value
            counts = await Task.detached(priority: .userInitiated) { Self.ayahCounts(id) }.value
        }
    }

    /// The counts of the surah's ayahs among the twenty texts, Hafs's first and then the most ayahs first.
    nonisolated private static func ayahCounts(_ surah: Int) -> [AyahCount] {
        let lines = QiraatCountNumbers.make().lines
        var groups: [Int: [String]] = [:]
        for line in lines where line.perSurah.indices.contains(surah - 1) {
            groups[line.perSurah[surah - 1], default: []] += line.voices.map { QiraatRoster.voices[$0].tag }
        }
        return groups.map { AyahCount(ayahs: $0.key, tags: $0.value) }
            .sorted { a, b in
                let hafs = (a.tags.contains(Settings.Riwayah.hafsTag), b.tags.contains(Settings.Riwayah.hafsTag))
                return hafs.0 == hafs.1 ? a.ayahs > b.ayahs : hafs.0
            }
    }

    // MARK: The places

    private func placesSection(_ places: [QiraatWordNumbers.Place]) -> some View {
        let ayahs = Set(places.map(\.ayah)).count
        let kinds = QiraatChangeKind.allCases.map { kind in (kind, places.filter { $0.kind == kind }.count) }.filter { $0.1 > 0 }
        return Section {
            if places.isEmpty {
                Text("The ten read every word of this surah alike, apart from each reader's own rules of recitation.")
                    .font(.subheadline)
            } else {
                ArticleStatGrid([
                    ArticleStat(places.count.formatted(), String(localized: "places read more than one way")),
                    ArticleStat(ayahs.formatted(), String(localized: "ayahs that hold them")),
                    ArticleStat((places.map(\.readings.count).max() ?? 0).formatted(), String(localized: "ways at most")),
                ])
                DataChartBlock(title: String(localized: "What changes, place by place"),
                               note: String(localized: "Every way is recited as the Quran, and the meanings stand together.")) {
                    DataRowChart(bars: kinds.map { kind, count in
                        DataBar(id: kind.title, label: kind.title, value: Double(count),
                                spoken: count == 1 ? String(localized: "1 place") : String(localized: "\(count) places"))
                    }, rowHeight: 28)
                }
                QiraatSenseBlock(places: places, open: { door = $0 }) { .surah(surah.id, sense: $0) }
                doorRow(String(localized: "Every Place in This Surah"), caption: String(localized: "Who reads each word how, with its English"),
                        systemImage: "list.bullet") { .places(.surah(surah.id)) }
            }
        } header: {
            Text("WHERE THE TEN PART")
        }
    }

    /// Who stands furthest from the reader's riwayah in this surah (Abu, 2026-12-29: "when I'm looking at one
    /// qiraah Tell me which one is the most different").
    private func furthestSection(_ places: [QiraatWordNumbers.Place]) -> some View {
        let tag = Settings.Riwayah.canonicalTag(settings.displayQiraahForArabic ?? "")
        return Section {
            DataChartBlock(title: String(localized: "How far each stands from \(fullName(tag)) here")) {
                QiraatFurthestBlock(tag: tag, places: places)
            }
            QiraatFurthestDoorRow()
        } header: {
            Text("MOST DIFFERENT")
        }
    }

    // MARK: The ayahs

    private func ayahsSection(_ counts: [AyahCount]) -> some View {
        let hafs = counts.first?.ayahs ?? surah.numberOfAyahs
        return Section {
            if counts.count == 1 {
                Text(String(localized: "All twenty count \(hafs) ayahs here, ended at the same number of places.").localizedDigits)
                    .font(.subheadline)
            } else {
                ForEach(counts) { count in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("\(count.ayahs) ayahs")
                                .font(.subheadline.weight(.semibold))
                            Spacer(minLength: 8)
                            Text(verbatim: count.ayahs == hafs ? String(localized: "Hafs's count")
                                 : (count.ayahs - hafs).formatted(.number.sign(strategy: .always())))
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(count.ayahs == hafs ? Color.secondary : appearance.accent)
                        }
                        QiraatReadersFlow(tags: count.tags, accent: appearance.accent, compact: true, showsBeta: false)
                    }
                    .padding(.vertical, 2)
                }
            }
        } header: {
            Text("HOW MANY AYAHS")
        } footer: {
            if counts.count > 1 {
                Text("The same words, with the ayahs ended at other places. No count adds or leaves out anything.")
            }
        }
    }

    // MARK: The words

    private func saidSection(_ words: QiraatWordCounts) -> some View {
        let total = words.hafsSurahs.indices.contains(surah.id - 1) ? words.hafsSurahs[surah.id - 1] : 0
        return Section {
            DataChartBlock(title: String(localized: "Words said differently from Hafs"),
                           note: String(localized: "Out of the surah's \(total.formatted()) words. By rule: the reader says every such word so, a hamzah eased or a vowel leaned.")) {
                DataStackedRowChart(
                    rows: words.riwayat.map { riwayah in
                        let count = riwayah.surahs[surah.id - 1]
                        return DataStackRow(id: riwayah.tag, label: fullName(riwayah.tag),
                                            parts: [Double(count.rules), Double(count.word)],
                                            spoken: String(localized: "\(count.rules) by rule, \(count.word) another form or word"))
                    },
                    partNames: [String(localized: "By rule"), String(localized: "Another form or word")], rowHeight: 26,
                    figure: { Int($0.parts.reduce(0, +)).formatted() }
                )
            }
        } header: {
            Text("HOW MANY WORDS CHANGE")
        }
    }

    private func fullName(_ tag: String) -> String { QiraatRoster.voice(tag)?.fullName ?? tag }

    /// One riwayah's changes in this surah, kind by kind.
    private func kindsSection(_ words: QiraatWordCounts) -> some View {
        let count = words.riwayah(chosen)?.surahs[surah.id - 1] ?? .init()
        let kinds: [(String, Int)] = [
            (String(localized: "Another form or word"), count.word),
            (String(localized: "A vowel leaned"), count.lean),
            (String(localized: "A hamzah eased"), count.hamzah),
            (String(localized: "Joined to the next word"), count.joining),
            (String(localized: "A pronoun's ending"), count.ending),
            (String(localized: "A longer or shorter vowel"), count.length),
        ].filter { $0.1 > 0 }
        return Section {
            QiraahChoiceRow(title: String(localized: "Riwayah"), tag: $chosen, includeHafs: false)
            if kinds.isEmpty {
                Text("\(fullName(chosen)) says every word of this surah as Hafs does.")
                    .font(.subheadline)
            } else {
                DataChartBlock(title: String(localized: "\(fullName(chosen)) beside Hafs"),
                               note: String(localized: "Each word is counted once, under its largest change.")) {
                    DataRowChart(bars: kinds.map { name, count in
                        DataBar(label: name, value: Double(count),
                                spoken: count == 1 ? String(localized: "1 word") : String(localized: "\(count) words"))
                    }, rowHeight: 28)
                }
            }
        } header: {
            Text("ONE RIWAYAH, KIND BY KIND")
        }
    }

    // MARK: The letters

    private func lettersSection(_ words: QiraatWordCounts) -> some View {
        let places = words.places.filter { $0.surah == surah.id }
        return Section {
            Text(places.isEmpty
                 ? String(localized: "Without dots and marks, every riwayah has the same letters here, apart from the spelling of a long vowel.")
                 : String(localized: "Without dots and marks, a riwayah has other letters than Hafs at these places, spelling aside."))
                .font(.subheadline)
            ForEach(places) { place in
                Button {
                    settings.hapticFeedback()
                    door = .place(surah: place.surah, ayah: place.ayah)
                } label: {
                    QiraatLetterPlaceRow(place: place, accent: appearance.accent, fontName: settings.quranArabicFontName(for: nil))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            QiraatBareLettersDoorRow()
        } header: {
            Text("THE BARE LETTERS")
        }
    }

    private func doorRow(_ title: String, caption: String, systemImage: String, to target: @escaping () -> QiraatNumbersDoor) -> some View {
        Button {
            settings.hapticFeedback()
            door = target()
        } label: {
            HStack(spacing: 8) {
                SettingsRowLabel(title: title, systemImage: systemImage, subtitle: caption, tint: appearance.accent, subtitleLineLimit: 2)
                Spacer(minLength: 4)
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#if DEBUG
/// "-pageScroll 900" moves the List on screen that far down once it has laid out, for pictures of a page that
/// cannot be scrolled headlessly.
enum DebugPageScroll {
    static func value(_ name: String) -> String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: name), arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
    }

    @MainActor static func run() {
        guard let offset = value("-pageScroll").flatMap(Double.init) else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
            func lists(in view: UIView) -> [UICollectionView] {
                (view as? UICollectionView).map { [$0] } ?? view.subviews.flatMap(lists)
            }
            let window = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
            guard let list = window.map(lists)?.last(where: { $0.window != nil && $0.bounds.height > 300 }) else { return }
            // In steps, so the rows on the way are measured and the place is the real one.
            Task { @MainActor in
                var y = 0.0
                while y < offset {
                    y = min(y + 300, offset)
                    list.setContentOffset(CGPoint(x: 0, y: y - list.adjustedContentInset.top), animated: false)
                    try? await Task.sleep(nanoseconds: 60_000_000)
                }
            }
        }
    }
}
#endif
#endif
