import SwiftUI

#if os(iOS)
import Charts

// A machine comparison of the twenty riwayaat against Hafs an Asim, reached from the last section
// of the Qiraat guide ("Riwayah Statistics").
//
// WHY IT LEADS WITH THE CAVEAT. Everything else in the Qiraat guide is the settled biographical and
// historical record. This page is not: it is the output of a program that read the printed mushafs
// and compared them, and while the method is sound the numbers carry the reading's own errors. A
// reader who meets a table of "how much each riwayah differs" without that context can badly misread
// it, so the page opens with the caveat rather than the data. (Until 2026-09-04 it also hid behind
// seven taps on the guide's closing line; Abu could not find it, so it is a plain row now.)
//
// WHAT IS COUNTED. How a word is SAID, and apart from that what its letters are. The first version of
// this page (to 2026-12-28) compared the prints sign by sign, so a print's own way of marking counted
// as a difference: Ibn Wardan stood at 63.86 percent "identical" and 1,561 "different words", most of
// them the Maghribi spelling of a long vowel. `Scripts/build_qiraat_word_counts.py` counts now, and
// `QiraatWordCountsTests` holds these tables to its pack.
//
// SOURCING. The figures are this app's own measurements, described in "How these numbers were
// produced" below. The framing around them (why the counting traditions differ, what a printed
// mushaf can and cannot record) follows the standard works named in the further-reading section.

struct QiraahComparisonRow: Identifiable {
    let id = UUID()
    let narrator: String
    let imam: String
    /// Ayahs in this riwayah's own counting tradition.
    let ayahs: Int
    /// Words in the whole Quran, pause marks and ayah numbers excluded.
    let words: Int
    /// Words said exactly as Hafs says them, out of his 77,430.
    let alike: Int
    /// Words said otherwise only by one of the reader's own rules (a hamzah eased, a vowel leaned, a meem joined).
    let byRule: Int
    /// Another form of the word, or another word.
    let otherForm: Int
    /// Words whose bare letters, without dots or marks, are not Hafs's.
    let letters: Int

    var alikePercent: Double { 100.0 * Double(alike) / 77_430.0 }
}

struct QiraahPairRow: Identifiable {
    let id = UUID()
    let imam: String
    let narrators: String
    /// Words the two say exactly alike.
    let alike: Int
    let percent: Double
    let otherForm: Int
}

enum QiraatTextAnalysis {
    /// Hafs's own word total, the denominator for every percentage on the page.
    static let hafsWords = 77_430
    static let hafsAyahs = 6_236

    /// In mushaf order, imam by imam, each imam's two narrators together.
    static let rows: [QiraahComparisonRow] = [
        .init(narrator: String(localized: "Qaaloon"), imam: String(localized: "Naafi al-Madani"), ayahs: 6214, words: 77435,
              alike: 72066, byRule: 4401, otherForm: 963, letters: 248),
        .init(narrator: String(localized: "Warsh"), imam: String(localized: "Naafi al-Madani"), ayahs: 6214, words: 77432,
              alike: 67500, byRule: 9186, otherForm: 744, letters: 249),
        .init(narrator: String(localized: "al-Bazzi"), imam: String(localized: "Ibn Kathir al-Makki"), ayahs: 6220, words: 77431,
              alike: 65078, byRule: 11536, otherForm: 816, letters: 38),
        .init(narrator: String(localized: "Qunbul"), imam: String(localized: "Ibn Kathir al-Makki"), ayahs: 6220, words: 77432,
              alike: 65125, byRule: 11490, otherForm: 815, letters: 38),
        .init(narrator: String(localized: "ad-Doori"), imam: String(localized: "Abu Amr al-BaSri"), ayahs: 6217, words: 77430,
              alike: 74357, byRule: 2082, otherForm: 991, letters: 20),
        .init(narrator: String(localized: "as-Soosi"), imam: String(localized: "Abu Amr al-BaSri"), ayahs: 6217, words: 77432,
              alike: 68163, byRule: 8240, otherForm: 1027, letters: 19),
        .init(narrator: String(localized: "Hishaam"), imam: String(localized: "Ibn Aamir ash-Shaami"), ayahs: 6226, words: 77432,
              alike: 76271, byRule: 419, otherForm: 740, letters: 38),
        .init(narrator: String(localized: "Ibn Dhakwaan"), imam: String(localized: "Ibn Aamir ash-Shaami"), ayahs: 6226, words: 77432,
              alike: 76182, byRule: 555, otherForm: 693, letters: 36),
        .init(narrator: String(localized: "Shu‘bah"), imam: String(localized: "Aasim al-Koofi"), ayahs: 6236, words: 77431,
              alike: 76800, byRule: 161, otherForm: 469, letters: 7),
        .init(narrator: String(localized: "Hafs"), imam: String(localized: "Aasim al-Koofi"), ayahs: 6236, words: 77430,
              alike: 77430, byRule: 0, otherForm: 0, letters: 0),
        .init(narrator: String(localized: "Khalaf"), imam: String(localized: "Hamzah az-Zayyaat"), ayahs: 6236, words: 77431,
              alike: 71174, byRule: 5663, otherForm: 593, letters: 7),
        .init(narrator: String(localized: "Khallaad"), imam: String(localized: "Hamzah az-Zayyaat"), ayahs: 6236, words: 77431,
              alike: 74347, byRule: 2490, otherForm: 593, letters: 7),
        .init(narrator: String(localized: "Abu al-Haarith"), imam: String(localized: "al-Kisaa’i"), ayahs: 6236, words: 77431,
              alike: 74420, byRule: 2072, otherForm: 938, letters: 8),
        .init(narrator: String(localized: "ad-Doori an al-Kisaa’i"), imam: String(localized: "al-Kisaa’i"), ayahs: 6236, words: 77431,
              alike: 74082, byRule: 2410, otherForm: 938, letters: 8),
        .init(narrator: String(localized: "Ibn Wardaan"), imam: String(localized: "Abu Ja‘far al-Madani"), ayahs: 6214, words: 77433,
              alike: 64195, byRule: 12230, otherForm: 1005, letters: 244),
        .init(narrator: String(localized: "Ibn Jammaaz"), imam: String(localized: "Abu Ja‘far al-Madani"), ayahs: 6214, words: 77433,
              alike: 64197, byRule: 12231, otherForm: 1002, letters: 244),
        .init(narrator: String(localized: "Ruways"), imam: String(localized: "Ya‘qub al-HaDrami"), ayahs: 6204, words: 77431,
              alike: 72410, byRule: 4277, otherForm: 743, letters: 10),
        .init(narrator: String(localized: "RawH"), imam: String(localized: "Ya‘qub al-HaDrami"), ayahs: 6206, words: 77431,
              alike: 72793, byRule: 3942, otherForm: 695, letters: 10),
        .init(narrator: String(localized: "Ishaq"), imam: String(localized: "Khalaf al-Aashir"), ayahs: 6236, words: 77431,
              alike: 74709, byRule: 2142, otherForm: 579, letters: 5),
        .init(narrator: String(localized: "Idris"), imam: String(localized: "Khalaf al-Aashir"), ayahs: 6236, words: 77431,
              alike: 74709, byRule: 2142, otherForm: 579, letters: 5),
    ]

    /// Each imam's two narrators measured against each other rather than against Hafs.
    static let pairs: [QiraahPairRow] = [
        .init(imam: String(localized: "Naafi"), narrators: String(localized: "Qaaloon and Warsh"),
              alike: 66072, percent: 85.33, otherForm: 370),
        .init(imam: String(localized: "Ibn Kathir"), narrators: String(localized: "al-Bazzi and Qunbul"),
              alike: 77240, percent: 99.75, otherForm: 27),
        .init(imam: String(localized: "Abu Amr"), narrators: String(localized: "ad-Doori and as-Soosi"),
              alike: 70529, percent: 91.09, otherForm: 48),
        .init(imam: String(localized: "Ibn Aamir"), narrators: String(localized: "Hishaam and Ibn Dhakwaan"),
              alike: 76752, percent: 99.12, otherForm: 128),
        .init(imam: String(localized: "Aasim"), narrators: String(localized: "Shu‘bah and Hafs"),
              alike: 76800, percent: 99.19, otherForm: 469),
        .init(imam: String(localized: "Hamzah"), narrators: String(localized: "Khalaf and Khallaad"),
              alike: 74094, percent: 95.69, otherForm: 0),
        .init(imam: String(localized: "al-Kisaa’i"), narrators: String(localized: "Abu al-Haarith and ad-Doori"),
              alike: 77077, percent: 99.54, otherForm: 0),
        .init(imam: String(localized: "Abu Ja‘far"), narrators: String(localized: "Ibn Wardaan and Ibn Jammaaz"),
              alike: 77414, percent: 99.98, otherForm: 7),
        .init(imam: String(localized: "Ya‘qub"), narrators: String(localized: "Ruways and RawH"),
              alike: 76930, percent: 99.35, otherForm: 132),
        .init(imam: String(localized: "Khalaf al-Aashir"), narrators: String(localized: "Ishaq and Idris"),
              alike: 77430, percent: 100.00, otherForm: 0),
    ]

    /// The counting traditions, in the order the table above uses them.
    static let countingTraditions: [(String, Int, String)] = [
        ("Koofi", 6236, String(localized: "Aasim, Hamzah, al-Kisaa’i and Khalaf al-Aashir")),
        ("Shaami", 6226, String(localized: "Ibn Aamir")),
        ("Makki", 6220, String(localized: "Ibn Kathir")),
        // The counts as al-Dani gives them: the earlier Madinan 6,217, the later 6,214 (the Maghribi
        // prints' own "al-Madani al-Akhir"), the Basran 6,204. Abu Amr's prints count al-Baqarah 285,
        // the Madinan figure (Basran 287), so their 6,217 is the earlier Madinan count.
        // Abu Ja‘far's two prints total 6,214 by the earlier count, not the later one: they have the
        // earlier count's total in all twelve surahs where al-Dani gives the two different totals, and
        // are one ayah short in as-Saffat, ‘Abasa and at-Takwir, the three ayahs that reading alone
        // does not count (6,217 less 3). So Abu Ja‘far sits under the earlier count, Naafi alone under the later.
        ("Madani al-Awwal", 6217, String(localized: "Abu Amr al-BaSri; Abu Ja‘far counts 6214")),
        ("Madanī al-Ākhir", 6214, String(localized: "Naafi")),
        ("BaSri", 6204, String(localized: "Ruways; RawH counts 6206")),
    ]

    /// A counting tradition's name as shown, on keys of its own: the catalog's "Makki" and "Kufi" are the
    /// Meccan surah filter (مكية) and the Kufic script.
    static func countingTitle(_ name: String) -> String {
        switch name {
        case "Koofi": return String(localized: "count.kufi", defaultValue: "Koofi")
        case "Shaami": return String(localized: "count.shami", defaultValue: "Shaami")
        case "Makki": return String(localized: "count.makki", defaultValue: "Makki")
        case "BaSri": return String(localized: "count.basri", defaultValue: "BaSri")
        case "Madani al-Awwal": return String(localized: "count.madaniAwwal", defaultValue: "Madani al-Awwal")
        case "Madanī al-Ākhir": return String(localized: "count.madaniAkhir", defaultValue: "Madanī al-Ākhir")
        case "BaSri (Ya‘qub)": return String(localized: "count.basriYaqub", defaultValue: "BaSri (Ya‘qub)")
        default: return name.localizedDisplay
        }
    }
}

/// Each surah's ayahs where at least one riwayah differs from Hafs, counted from the Qiraat Explorer's
/// place index (QiraatPlaces.json.xz): by the words read differently, and by every difference down to
/// a vowel. The index is the explorer's own, so a surah's count here is the explorer's count there.
struct QiraatSurahShares {
    struct Surah: Identifiable {
        let id: Int
        let ayahs: Int
        let words: Int
        let every: Int
        /// With what the prints only write differently.
        let marks: Int

        func ayahs(_ tier: QiraatTier) -> Int {
            switch tier {
            case .real: return words
            case .sounds: return every
            case .marks: return marks
            }
        }
    }

    let surahs: [Surah]

    static func make(store: QiraatPlacesStore, tags: [String]) -> QiraatSurahShares? {
        guard QiraatPlacesStore.isBundled else { return nil }
        var surahs: [Surah] = []
        for surah in 1...114 {
            var words = Set<Int>(), every = Set<Int>(), marks = Set<Int>()
            for tag in tags {
                for (ayah, list) in store.placesOffMain(surah: surah, tag: tag) {
                    marks.insert(ayah)
                    if QiraatPlacesStore.counts(list, tier: .sounds) { every.insert(ayah) }
                    if QiraatPlacesStore.counts(list, tier: .real) { words.insert(ayah) }
                }
            }
            let ayahs = ScriptureCitations.ayahCounts.indices.contains(surah - 1) ? ScriptureCitations.ayahCounts[surah - 1] : 1
            surahs.append(Surah(id: surah, ayahs: ayahs, words: words.count, every: every.count, marks: marks.count))
        }
        return QiraatSurahShares(surahs: surahs)
    }
}

struct QiraatTextAnalysisView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @State private var shares: QiraatSurahShares?
    /// The one choice every qiraat page shares (`QiraatTierPicker`).
    @AppStorage(QiraatTier.key) private var tier = QiraatTier.real
    @State private var chosenSurah: Int?

    var body: some View {
        ScrollViewReader { scroll in
            List {
                disclaimerSection
                againstHafsSection
                furthestSection
                lettersSection
                withinPairSection
                surahSection
                englishSection
                ayahCountSection
                sharedSection
                methodSection
                caveatSection
                readingSection
            }
            .applyConditionalListStyle()
            .themedListRowBackground()
            .islamPageBar(resource: "qiraatExplorer")
            .navigationTitle("Riwayah Statistics")
            .navigationBarTitleDisplayMode(.inline)
            .task {
                guard shares == nil else { return }
                let store = QiraatPlacesStore.shared
                let tags = Settings.Riwayah.allOptions.map(\.tag).filter { !$0.isEmpty }
                shares = await Task.detached(priority: .userInitiated) { QiraatSurahShares.make(store: store, tags: tags) }.value
            }
            #if DEBUG
            // "-qiraatAnalysisScrollTo ayahCounts": the page opened on the counting traditions.
            // Headless screenshots only.
            .onAppear {
                let args = ProcessInfo.processInfo.arguments
                guard let index = args.firstIndex(of: "-qiraatAnalysisScrollTo"), args.indices.contains(index + 1) else { return }
                let anchor = "qiraatAnalysis.\(args[index + 1])"
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { scroll.scrollTo(anchor, anchor: .bottom) }
            }
            #endif
        }
    }

    // MARK: - Sections

    /// The caveat as a callout card titled with the old header's words, and its "Above all" line as the
    /// sealed card under it, which keeps that line's weight (2026-10-03).
    private var disclaimerSection: some View {
        Section {
            ArticleCallout(paragraphs: [
                String(localized: "This page is not a work of scholarship. It is the output of a program that read the printed mushaf of each riwayah, letter by letter, and compared it against Hafs an Aasim. It may not be one hundred percent accurate."),
                String(localized: "Nothing here is a ruling, and none of it replaces a qualified teacher or the classical works. Where a scholar disagrees with a number on this page, the scholar is right and the number is wrong."),
            ], title: String(localized: "Read This First"), systemImage: "exclamationmark.triangle.fill")
            .articleCardRow()

            ArticleClosing(String(localized: "Above all: not one of these figures suggests any disagreement about what the Quran is. Every one of the twenty is the Quran, complete, and every difference between them was received by transmission, never invented."))
                .articleCardRow()
        }
    }

    private var methodSection: some View {
        Section(header: Text("HOW THESE NUMBERS WERE PRODUCED")) {
            Text("Ayah numbering is itself one of the things that differs, so nothing was compared ayah against ayah. Each riwayah's whole text was flattened into one ordered list of words, and that list was aligned against Hafs's 77,430 words. The alignment does not care where anyone puts an ayah boundary.")
                .font(.prose)

            Text("Every word then falls into one of three groups:")
                .font(.prose)

            bullet("Said alike", "the same word with the same sounds, however the print happens to write them.")
            bullet("By the reader's own rule", "the same word, said the way this reader says such words everywhere: a hamzah eased or dropped, a fathah leaned, a meem joined, two letters merged, a vowel held longer.")
            bullet("Another form or word", "a change in this word alone: another vowel, another letter, another build. This is the narrow group, and it is the one a listener would hear as a different word.")

            Text("A print's own habits count for nothing: the Madani prints' اَ۬ where Hafs has ٱ is the same sound, and so is a long vowel written small in one and as a letter in another.")
                .font(.prose)

            Text("Pause marks, ayah numbers and the sajdah signs were excluded throughout: they are editorial furniture of a particular print, not the reading.")
                .font(.prose)

            #if os(iOS)
            // The articles' figures are in English, and this page is in every language.
            if !AppLanguage.pinsArticlesEnglish { ArticleFigureCard("wordBuckets") }
            #endif
        }
    }

    private var ayahCountSection: some View {
        Section(header: Text("HOW MANY AYAHS")) {
            Text("Six counting traditions are represented among the twenty. They disagree about where one ayah ends and the next begins, not about how much text there is.")
                .font(.prose)

            #if os(iOS) && HAS_QURAN
            QiraatCountDriftBlock()
            #endif

            ForEach(QiraatTextAnalysis.countingTraditions, id: \.0) { name, count, who in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(QiraatTextAnalysis.countingTitle(name))
                            .font(.subheadline.weight(.semibold))
                        Spacer(minLength: 8)
                        Text("\(count)")
                            .font(.subheadline.monospacedDigit())
                            .foregroundColor(settings.accentColor.color)
                    }
                    #if HAS_QURAN
                    QiraatCountersRow(count: count, accent: settings.accentColor.color)
                    #else
                    Text(who)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    #endif
                }
            }

            Text("The two Madinan counts are named as ad-Daani names them, the earlier 6,217 and the later 6,214; some books give the names the other way round. Abu Amr's printed mushafs follow the earlier Madinan count, not the Basran one.")
                .font(.footnote)
                .foregroundColor(.secondary)
                .id("qiraatAnalysis.ayahCounts")

            Text("The proof that this is boundary-drawing and not more or less Quran is the word count. Across all twenty the whole text runs between 77,430 and 77,435 words, and those five are words one print joins and another writes apart, against an ayah-count spread of 32.")
                .font(.prose)
        }
    }

    private var againstHafsSection: some View {
        Section(header: Text("EACH RIWAAYAH AGAINST HAFS")) {
            // The rows below as two charts (Abu, 2026-12-06: "diagrams and histograms ... qiraat and
            // analysis of that"): everything said differently, then the narrow group alone, on its
            // own scale, because beside the rules it is too thin to read.
            let others = QiraatTextAnalysis.rows.filter { $0.alike < QiraatTextAnalysis.hafsWords }
            DataChartBlock(title: String(localized: "Words said differently from Hafs"),
                           note: String(localized: "Out of Hafs's 77,430 words, imam by imam. Most of it is each reader's own rules: a hamzah eased, a vowel leaned, a meem joined, a length held.")) {
                DataStackedRowChart(
                    rows: others.map { row in
                        DataStackRow(id: row.narrator, label: row.narrator,
                                     parts: [Double(row.byRule), Double(row.otherForm)],
                                     spoken: String(localized: "\(row.byRule) by rule, \(row.otherForm) another form or word"))
                    },
                    partNames: [String(localized: "By rule"), String(localized: "Another form or word")],
                    figure: { Int($0.parts.reduce(0, +)).formatted() }
                )
            }

            DataChartBlock(title: String(localized: "Another form or word only"),
                           note: String(localized: "What a listener would hear as a different word: from 469 words in Shu‘bah to 1,027 in as-Susi, never more than 1.4 percent of the text.")) {
                DataRowChart(bars: others.map { row in
                    DataBar(id: row.narrator, label: row.narrator, value: Double(row.otherForm),
                            spoken: String(localized: "\(row.otherForm) words"))
                }, rowHeight: 28)
            }

            ForEach(Array(QiraatTextAnalysis.rows.enumerated()), id: \.element.id) { index, row in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        #if HAS_QURAN
                        QiraatReadersFlow(tags: [QiraatCountNumbers.rowTags[index]], accent: settings.accentColor.color, compact: true, showsBeta: false)
                        #else
                        Text(row.narrator)
                            .font(.subheadline.weight(.semibold))
                        #endif
                        Spacer(minLength: 8)
                        Text((row.alikePercent / 100).formatted(.percent.precision(.fractionLength(2))))
                            .font(.subheadline.monospacedDigit())
                            .foregroundColor(settings.accentColor.color)
                    }
                    Text("\(row.imam.shownMarks) · \(row.ayahs) ayahs · \(row.words) words")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("alike \(row.alike) · by rule \(row.byRule) · another form \(row.otherForm)")
                        .font(.caption.monospacedDigit())
                        .foregroundColor(.secondary)
                }
                .padding(.vertical, 2)
            }

            Text("The percentage is how many of Hafs's words this riwayah says exactly as he does. It is not how much of the Quran they share: that is all of it.")
                .font(.footnote)
                .foregroundColor(.secondary)
        }
    }

    /// Who is furthest from Hafs by each way of counting, and how many places change the meaning.
    @ViewBuilder
    private var furthestSection: some View {
        #if HAS_QURAN && os(iOS)
        QiraatFurthestStatsSection()
        #endif
    }

    /// What is left of the differences without the dots and the marks, and the page about it.
    @ViewBuilder
    private var lettersSection: some View {
        #if HAS_QURAN
        Section(header: Text("THE LETTERS THEMSELVES")) {
            Text("Take off every dot and mark, and from 5 to 249 of the 77,430 words are left with other letters than Hafs's. Nearly all of that is spelling: a long vowel written as a letter in one print and small in another. In 49 places it is more, and 44 of those stand in the copies Uthman sent to the cities, a letter in one copy and not in another.")
                .font(.prose)
            QiraatBareLettersDoorRow()
        }
        #endif
    }

    /// How many of the words read differently have their English, and where it is.
    @ViewBuilder
    private var englishSection: some View {
        #if HAS_QURAN
        if let meanings = QiraatWordCounts.shared?.meanings {
            Section {
                DataChartBlock(title: String(localized: "\(meanings.words.formatted()) words read as another form or word"),
                               note: String(localized: "Every one of them has its English: in its own row of the readings, at another ayah that explains the same two readings, or in Hafs's own word where the meaning is the same.")) {
                    DataRowChart(bars: [
                        DataBar(label: String(localized: "Its own row"), value: Double(meanings.row),
                                spoken: String(localized: "\(meanings.row) words")),
                        DataBar(label: String(localized: "Another ayah's row"), value: Double(meanings.elsewhere),
                                spoken: String(localized: "\(meanings.elsewhere) words")),
                        DataBar(label: String(localized: "The same meaning"), value: Double(meanings.same),
                                spoken: String(localized: "\(meanings.same) words")),
                    ], rowHeight: 30)
                }
                Text("This count, made in December 2026, found what was missing: four of the Quran's 77,430 words had no English of their own, and three readings had none, at 19:35, 26:137 and 41:44. All seven have it now, each from a named source.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            } header: {
                Text("ENGLISH FOR EVERY WORD")
            }
        }
        #endif
    }

    private var withinPairSection: some View {
        Section(header: Text("THE TWO NARRATORS OF EACH IMAM")) {
            Text("Each qiraah reaches us through two narrators. Measured against each other rather than against Hafs, this is how far apart the two transmissions of one imam are.")
                .font(.footnote)
                .foregroundColor(.secondary)

            DataChartBlock(title: String(localized: "Words the two narrators say differently")) {
                DataRowChart(bars: QiraatTextAnalysis.pairs.map { pair in
                    let apart = max(0, QiraatTextAnalysis.hafsWords - pair.alike)
                    return DataBar(id: pair.imam, label: pair.imam, value: Double(apart),
                                   spoken: String(localized: "\(apart) words said differently"))
                }, rowHeight: 28)
            }

            ForEach(Array(QiraatTextAnalysis.pairs.enumerated()), id: \.element.id) { index, pair in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        #if HAS_QURAN
                        // Two rows an imam, in the same order.
                        QiraatReadersFlow(tags: Array(QiraatCountNumbers.rowTags[(index * 2)...(index * 2 + 1)]),
                                          accent: settings.accentColor.color, compact: true, showsBeta: false)
                        #else
                        Text(pair.imam)
                            .font(.subheadline.weight(.semibold))
                        #endif
                        Spacer(minLength: 8)
                        Text((pair.percent / 100).formatted(.percent.precision(.fractionLength(2))))
                            .font(.subheadline.monospacedDigit())
                            .foregroundColor(settings.accentColor.color)
                    }
                    Text(pair.narrators)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("alike \(pair.alike) · another form \(pair.otherForm)")
                        .font(.caption.monospacedDigit())
                        .foregroundColor(.secondary)
                }
                .padding(.vertical, 2)
            }

            Text("Naafi's two narrators are the furthest apart of any pair, and even there 85 percent of the words are said alike. At the other end, the printed texts of Ishaq and Idris are the same text.")
                .font(.footnote)
                .foregroundColor(.secondary)
        }
    }

    /// Where in the Quran the readings differ: each surah's share of ayahs where at least one of the
    /// riwayat writes a word differently, or differs at all, from the explorer's place index.
    @ViewBuilder
    private var surahSection: some View {
        if let shares {
            let surahs = shares.surahs
            let value: (QiraatSurahShares.Surah) -> Int = { $0.ayahs(tier) }
            let total = surahs.reduce(0) { $0 + value($1) }
            let ayahs = surahs.reduce(0) { $0 + $1.ayahs }
            let chosen = chosenSurah.flatMap { id in surahs.first { $0.id == id } }
            Section {
                #if HAS_QURAN
                QiraatTierPicker()
                #else
                Picker(String(localized: "Count"), selection: $tier) {
                    ForEach(QiraatTier.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                #endif

                DataChartBlock(title: surahTitle,
                               note: String(localized: "\(total) of the Quran's \(ayahs) ayahs (\(DataChartFormat.percent(100 * Double(total) / Double(max(ayahs, 1)), digits: 0))). Tap a surah for its count.")) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(chosen.map { surah in
                            String(localized: "Surah \(surah.id): \(value(surah)) of \(surah.ayahs) ayahs")
                        } ?? String(localized: "Surah 1 at the left, surah 114 at the right"))
                            .font(.caption.weight(chosen == nil ? .regular : .semibold))
                            .monospacedDigit()
                            .foregroundStyle(chosen == nil ? Color.secondary : Color.primary)
                        QiraatSurahChart(surahs: surahs, value: value, chosen: $chosenSurah)
                    }
                }
            } header: {
                Text("SURAH BY SURAH")
            } footer: {
                Text("Counted from the Qiraat Explorer's own list of places, all twenty riwayat together. Real counts a word you would hear said differently on its own, Every Sound adds tajweed, and Every Mark adds what the prints only write differently.")
            }
        }
    }

    private var surahTitle: String {
        switch tier {
        case .real: return String(localized: "Ayahs where any riwayah reads a word differently, by surah")
        case .sounds: return String(localized: "Ayahs where any riwayah says a word differently, by surah")
        case .marks: return String(localized: "Ayahs where any riwayah differs at all, by surah")
        }
    }

    private var sharedSection: some View {
        Section(header: Text("WHAT ALL TWENTY SHARE")) {
            bullet("The same rasm", "the bare letters of the copies Uthman sent to the cities. In 44 places those copies differ by a letter or a small word, and each reading there agrees with one of them, which is the purpose the copies were written to serve.")
            bullet("The same 114 surahs", "in the same order, with the same names and the same openings.")
            bullet("The same length", "77,430 to 77,435 words end to end, the five being words written joined or apart.")
            #if os(iOS) && HAS_QURAN
            QiraatPillarsBlock()
            #endif
            bullet("The same subject matter, ayah for ayah", "the boundary disagreements move where a number is printed; no riwayah has an ayah another lacks.")

            Text("Set against Hafs, another form or word stands in 469 places in Shu‘bah, who studied under the same teacher, and in 1,027 in as-Susi. Even the largest is 1.4 percent of the text, and every one of those words was transmitted, not chosen.")
                .font(.prose)
        }
    }

    private var caveatSection: some View {
        Section(header: Text("WHAT A PRINTED PAGE CANNOT SHOW")) {
            Text("This is the most important limit on everything above. A great deal of what separates one riwayah from another never reaches the page at all.")
                .font(.prose)
                .fontWeight(.medium)

            bullet("Sakt", "a brief pause without breathing. Hamzah and Khalaf al-Aashir are known for it; a print may mark it, may mark it inconsistently, or may not mark it.")
            bullet("Madd lengths", "how many counts a prolongation is held. Two riwayat can write a word identically and hold it for different lengths.")
            bullet("Degrees of imalah and taqlil", "how far a fathah is bent toward a kasrah is a matter of degree, and the sign for it is not standardised across prints.")
            bullet("Idghaam, ikhfa and ghunnah", "junction behaviour between words, only partly reflected in the writing.")
            bullet("Where to stop and start", "waqf and ibtida, which belong to the recitation rather than to the text.")

            Text("Khalaf al-Aashir is the clearest case. Ishaq and Idris come out of this comparison as one identical text, 77,431 words with not a single difference, and that is genuinely what the printed mushafs say. It does not mean the two transmissions are the same recitation. What separates them, and much of what separates Khalaf al-Aashir from Hamzah whose riwayah he himself narrated, lives in sakt, in stopping, and in the other recitation-level matters listed above. Ibn al-Jazari's ad-Durrah records Khalaf al-Aashir's usul as differences from ash-ShaaTibiyyah for the same reason: the reading is defined by how it is recited, not only by how it is written.")
                .font(.prose)

            Text("So read the tables as a comparison of printed texts, which is all they are, and never as a measure of how far apart two recitations sound.")
                .font(.prose)
                .foregroundColor(settings.accentColor.color)
        }
    }

    private var readingSection: some View {
        Section(header: Text("WHERE TO READ THE REAL SCHOLARSHIP")) {
            Text("For the questions this page can only gesture at, these are the works and references to go to.")
                .font(.footnote)
                .foregroundColor(.secondary)

            reference("an-Nashr fī al-Qirāʾāt al-ʿAshr", "Ibn al-Jazari (d. 833 AH). The standard reference for all ten readings and their chains.")
            reference("ad-Durrah al-Muḍiyyah", "Ibn al-Jazari. The three readings beyond the seven, Abu Ja‘far, Ya‘qub and Khalaf al-Aashir, recorded as their differences from ash-ShaaTibiyyah.")
            reference("Ḥirz al-Amānī (ash-Shāṭibiyyah)", "ash-ShaaTibi (d. 590 AH). The seven readings in verse; the reference every later work measures against.")
            reference("al-Bayān fī ʿAdd Āy al-Qurʾān", "ad-Daani (d. 444 AH). The classical treatment of ayah counting and why the traditions differ.")
            reference("Kitāb ʿAdad Āy al-Qurʾān", "al-AnTaaki (d. 377 AH). The agreed and disputed ayah counts of the Makki, Madani, Koofi, BaSri and Shaami traditions.")

            Link(destination: QiraatProfiles.sourceURL) {
                HStack {
                    Text("QiraatHub")
                    Spacer()
                    Image(systemName: "arrow.up.forward")
                }
                .font(.subheadline)
            }
            .foregroundColor(settings.accentColor.color)
        }
    }

    // MARK: - Pieces

    private func bullet(_ title: LocalizedStringKey, _ body: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.subheadline.weight(.semibold))
            Text(body)
                .font(.footnote)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 2)
    }

    private func reference(_ title: String, _ body: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(settings.accentColor.color)
            Text(body)
                .font(.footnote)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 2)
    }
}


/// 114 thin columns, each surah's share of ayahs that differ; a tap picks a surah.
private struct QiraatSurahChart: View {
    @Environment(\.appearance) private var appearance

    let surahs: [QiraatSurahShares.Surah]
    let value: (QiraatSurahShares.Surah) -> Int
    @Binding var chosen: Int?

    var body: some View {
        let accent = appearance.accent
        Chart(surahs) { surah in
            let share = 100 * Double(value(surah)) / Double(max(surah.ayahs, 1))
            BarMark(x: .value("Surah", surah.id), y: .value("Share", share), width: .fixed(2))
                .foregroundStyle(chosen == nil || chosen == surah.id ? accent : accent.opacity(0.35))
                .accessibilityLabel(String(localized: "Surah \(surah.id)"))
                .accessibilityValue(String(localized: "\(value(surah)) of \(surah.ayahs) ayahs"))
        }
        .chartXScale(domain: 0...115)
        .chartYScale(domain: 0...100)
        .chartXAxis {
            AxisMarks(values: [1, 20, 40, 60, 80, 100, 114]) { _ in AxisValueLabel(anchor: .top) }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: [0, 50, 100]) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                AxisValueLabel(anchor: .trailing) {
                    if let number = value.as(Double.self) { Text(DataChartFormat.percent(number, digits: 0)) }
                }
            }
        }
        // A slide reads each surah out as it passes; a tap still picks one for the line above.
        .dataChartScrub(tap: { point in
            guard let surah = point.id.base as? Int else { return }
            Settings.shared.hapticFeedback()
            chosen = chosen == surah ? nil : surah
        }) { proxy, location in
            guard let near = proxy.dataNearest(surahs, toX: location.x, at: { Double($0.id) }) else { return nil }
            let surah = near.item
            return DataScrubPoint(id: surah.id, x: near.x,
                                  callout: DataCallout(String(localized: "Surah \(surah.id)"),
                                                       value: String(localized: "\(value(surah)) of \(surah.ayahs) ayahs")))
        }
        .frame(height: 150)
    }
}

#endif
