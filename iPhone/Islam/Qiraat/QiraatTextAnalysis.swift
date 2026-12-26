import SwiftUI

#if os(iOS)
import Charts

// A machine comparison of the twenty riwayaat against Hafs an Asim, reached from the last section
// of the Qiraat guide ("Riwayah Statistics").
//
// WHY IT LEADS WITH THE CAVEAT. Everything else in the Qiraat guide is the settled biographical and
// historical record. This page is not: it is the output of a program that read the printed mushafs
// and diffed them, and while the method is sound the numbers carry the extraction's own errors. A
// reader who meets a table of "how much each riwayah differs" without that context can badly misread
// it, so the page opens with the caveat rather than the data. (Until 2026-09-04 it also hid behind
// seven taps on the guide's closing line; Abu could not find it, so it is a plain row now.)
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
    /// Words identical to Hafs, out of Hafs's 77,430.
    let identical: Int
    /// Same consonantal skeleton, different vowels or spelling.
    let sameSkeleton: Int
    /// A different consonantal skeleton: a genuinely different word form.
    let differentWord: Int

    var identicalPercent: Double { 100.0 * Double(identical) / 77_430.0 }
}

struct QiraahPairRow: Identifiable {
    let id = UUID()
    let imam: String
    let narrators: String
    let identical: Int
    let percent: Double
    let differentWord: Int
}

enum QiraatTextAnalysis {
    /// Hafs's own word total, the denominator for every percentage on the page.
    static let hafsWords = 77_430
    static let hafsAyahs = 6_236

    /// In mushaf order, imam by imam, each imam's two narrators together.
    static let rows: [QiraahComparisonRow] = [
        .init(narrator: String(localized: "Qaaloon"), imam: String(localized: "Naafi al-Madani"), ayahs: 6214, words: 77430,
              identical: 56971, sameSkeleton: 19649, differentWord: 822),
        .init(narrator: String(localized: "Warsh"), imam: String(localized: "Naafi al-Madani"), ayahs: 6214, words: 77427,
              identical: 54562, sameSkeleton: 21367, differentWord: 1544),
        .init(narrator: String(localized: "al-Bazzi"), imam: String(localized: "Ibn Kathir al-Makki"), ayahs: 6220, words: 77432,
              identical: 65019, sameSkeleton: 12040, differentWord: 380),
        .init(narrator: String(localized: "Qunbul"), imam: String(localized: "Ibn Kathir al-Makki"), ayahs: 6220, words: 77433,
              identical: 65064, sameSkeleton: 12035, differentWord: 337),
        .init(narrator: String(localized: "ad-Doori"), imam: String(localized: "Abu Amr al-BaSri"), ayahs: 6217, words: 77426,
              identical: 61241, sameSkeleton: 15881, differentWord: 311),
        .init(narrator: String(localized: "as-Soosi"), imam: String(localized: "Abu Amr al-BaSri"), ayahs: 6217, words: 77468,
              identical: 55599, sameSkeleton: 20809, differentWord: 1093),
        .init(narrator: String(localized: "Hishaam"), imam: String(localized: "Ibn Aamir ash-Shaami"), ayahs: 6226, words: 77425,
              identical: 76039, sameSkeleton: 1152, differentWord: 244),
        .init(narrator: String(localized: "Ibn Dhakwaan"), imam: String(localized: "Ibn Aamir ash-Shaami"), ayahs: 6226, words: 77425,
              identical: 76000, sameSkeleton: 1194, differentWord: 240),
        .init(narrator: String(localized: "Shu‘bah"), imam: String(localized: "Aasim al-Koofi"), ayahs: 6236, words: 77431,
              identical: 76756, sameSkeleton: 540, differentWord: 136),
        .init(narrator: String(localized: "Hafs"), imam: String(localized: "Aasim al-Koofi"), ayahs: 6236, words: 77430,
              identical: 77430, sameSkeleton: 0, differentWord: 0),
        .init(narrator: String(localized: "Khalaf"), imam: String(localized: "Hamzah az-Zayyaat"), ayahs: 6236, words: 77433,
              identical: 70871, sameSkeleton: 6327, differentWord: 242),
        .init(narrator: String(localized: "Khallaad"), imam: String(localized: "Hamzah az-Zayyaat"), ayahs: 6236, words: 77431,
              identical: 74031, sameSkeleton: 3183, differentWord: 222),
        .init(narrator: String(localized: "Abu al-Haarith"), imam: String(localized: "al-Kisaa’i"), ayahs: 6236, words: 77434,
              identical: 74155, sameSkeleton: 3022, differentWord: 264),
        .init(narrator: String(localized: "ad-Doori an al-Kisaa’i"), imam: String(localized: "al-Kisaa’i"), ayahs: 6236, words: 77433,
              identical: 73828, sameSkeleton: 3351, differentWord: 260),
        .init(narrator: String(localized: "Ruways"), imam: String(localized: "Ya‘qub al-HaDrami"), ayahs: 6204, words: 77428,
              identical: 59053, sameSkeleton: 18107, differentWord: 278),
        .init(narrator: String(localized: "RawH"), imam: String(localized: "Ya‘qub al-HaDrami"), ayahs: 6206, words: 77425,
              identical: 59311, sameSkeleton: 17889, differentWord: 233),
        .init(narrator: String(localized: "Ibn Wardaan"), imam: String(localized: "Abu Ja‘far al-Madani"), ayahs: 6214, words: 77424,
              identical: 49447, sameSkeleton: 26552, differentWord: 1561),
        .init(narrator: String(localized: "Ibn Jammaaz"), imam: String(localized: "Abu Ja‘far al-Madani"), ayahs: 6214, words: 77425,
              identical: 49452, sameSkeleton: 26551, differentWord: 1557),
        .init(narrator: String(localized: "Ishaq"), imam: String(localized: "Khalaf al-Aashir"), ayahs: 6236, words: 77432,
              identical: 74395, sameSkeleton: 2834, differentWord: 208),
        .init(narrator: String(localized: "Idris"), imam: String(localized: "Khalaf al-Aashir"), ayahs: 6236, words: 77432,
              identical: 74395, sameSkeleton: 2834, differentWord: 208),
    ]

    /// Each imam's two narrators measured against each other rather than against Hafs.
    static let pairs: [QiraahPairRow] = [
        .init(imam: String(localized: "Naafi"), narrators: String(localized: "Qaaloon and Warsh"),
              identical: 65972, percent: 85.20, differentWord: 852),
        .init(imam: String(localized: "Ibn Kathir"), narrators: String(localized: "al-Bazzi and Qunbul"),
              identical: 77233, percent: 99.74, differentWord: 59),
        .init(imam: String(localized: "Abu Amr"), narrators: String(localized: "ad-Doori and as-Soosi"),
              identical: 70484, percent: 90.98, differentWord: 724),
        .init(imam: String(localized: "Ibn Aamir"), narrators: String(localized: "Hishaam and Ibn Dhakwaan"),
              identical: 76676, percent: 99.03, differentWord: 23),
        .init(imam: String(localized: "Aasim"), narrators: String(localized: "Shu‘bah and Hafs"),
              identical: 76756, percent: 99.13, differentWord: 136),
        .init(imam: String(localized: "Hamzah"), narrators: String(localized: "Khalaf and Khallaad"),
              identical: 73959, percent: 95.51, differentWord: 48),
        .init(imam: String(localized: "al-Kisaa’i"), narrators: String(localized: "Abu al-Haarith and ad-Doori"),
              identical: 77059, percent: 99.51, differentWord: 7),
        .init(imam: String(localized: "Ya‘qub"), narrators: String(localized: "Ruways and RawH"),
              identical: 76959, percent: 99.39, differentWord: 77),
        .init(imam: String(localized: "Abu Ja‘far"), narrators: String(localized: "Ibn Wardaan and Ibn Jammaaz"),
              identical: 77400, percent: 99.97, differentWord: 5),
        .init(imam: String(localized: "Khalaf al-Aashir"), narrators: String(localized: "Ishaq and Idris"),
              identical: 77432, percent: 100.00, differentWord: 0),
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
    }

    let surahs: [Surah]

    static func make(store: QiraatPlacesStore, tags: [String]) -> QiraatSurahShares? {
        guard QiraatPlacesStore.isBundled else { return nil }
        var surahs: [Surah] = []
        for surah in 1...114 {
            var words = Set<Int>(), every = Set<Int>()
            for tag in tags {
                for (ayah, list) in store.placesOffMain(surah: surah, tag: tag) {
                    every.insert(ayah)
                    if QiraatPlacesStore.counts(list, everyDifference: false) { words.insert(ayah) }
                }
            }
            let ayahs = ScriptureCitations.ayahCounts.indices.contains(surah - 1) ? ScriptureCitations.ayahCounts[surah - 1] : 1
            surahs.append(Surah(id: surah, ayahs: ayahs, words: words.count, every: every.count))
        }
        return QiraatSurahShares(surahs: surahs)
    }
}

struct QiraatTextAnalysisView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @State private var shares: QiraatSurahShares?
    @State private var everyDifference = false
    @State private var chosenSurah: Int?

    var body: some View {
        ScrollViewReader { scroll in
            List {
                disclaimerSection
                methodSection
                ayahCountSection
                againstHafsSection
                withinPairSection
                surahSection
                sharedSection
                caveatSection
                readingSection
            }
            .applyConditionalListStyle()
            .themedListRowBackground()
            .islamPageBar()
            .navigationTitle("Textual Comparison")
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
                String(localized: "Everywhere else in this guide reports the settled record of the qurra: names, chains, dates, what each reading is known for. This page does not. It reports measurements, and a measurement can be wrong in ways a biography cannot: a mark misread off the page, two words joined where the print separated them, a rule applied one letter too wide."),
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

            Text("Every word then falls into one of three buckets:")
                .font(.prose)

            bullet("Identical", "the same word, spelled and voweled exactly as Hafs spells it.")
            bullet("Same skeleton", "the same consonantal outline, written with different vowels or a different orthographic convention. This is the large middle: a fathah where Hafs has a dammah, the Madani prints' اَ۬ where Hafs writes ٱ, a drawn-out pronoun vowel.")
            bullet("Different word", "the consonantal outline itself differs, after setting aside the hamzah seats, alif maqsurah against ya, and the silah waw and ya. This is the narrow bucket, and it is the one that corresponds to what a reader would hear as a different word.")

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
                HStack(alignment: .firstTextBaseline) {
                    Text(QiraatTextAnalysis.countingTitle(name))
                        .font(.subheadline.weight(.semibold))
                    Spacer(minLength: 8)
                    Text("\(count)")
                        .font(.subheadline.monospacedDigit())
                        .foregroundColor(settings.accentColor.color)
                }
                Text(who)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Text("The two Madinan counts are named as ad-Daani names them, the earlier 6,217 and the later 6,214; some books give the names the other way round. Abu Amr's printed mushafs follow the earlier Madinan count, not the Basran one.")
                .font(.footnote)
                .foregroundColor(.secondary)
                .id("qiraatAnalysis.ayahCounts")

            Text("The proof that this is boundary-drawing and not more or less Quran is the word count. Across all twenty the whole text runs between 77,424 and 77,468 words: a spread of 44 words, well under a tenth of one percent, against an ayah-count spread of 32.")
                .font(.prose)
        }
    }

    private var againstHafsSection: some View {
        Section(header: Text("EACH RIWAAYAH AGAINST HAFS")) {
            Text("Reading across: how many of Hafs's 77,430 words this riwayah writes identically, how many it writes with the same skeleton but different vowelling, and how many are a different word form.")
                .font(.footnote)
                .foregroundColor(.secondary)

            // The rows below as two charts (Abu, 2026-12-06: "diagrams and histograms ... qiraat and
            // analysis of that"): everything written differently, then the narrow bucket alone, on its
            // own scale, because beside the vowel differences it is too thin to read.
            let others = QiraatTextAnalysis.rows.filter { $0.identical < QiraatTextAnalysis.hafsWords }
            DataChartBlock(title: String(localized: "Words written differently from Hafs"),
                           note: String(localized: "Imam by imam, each imam's two narrators together. Almost all of it is vowelling and spelling on the same skeleton.")) {
                DataStackedRowChart(
                    rows: others.map { row in
                        DataStackRow(id: row.narrator, label: row.narrator,
                                     parts: [Double(row.sameSkeleton), Double(row.differentWord)],
                                     spoken: String(localized: "\(row.sameSkeleton) same skeleton, \(row.differentWord) different word"))
                    },
                    partNames: [String(localized: "Same skeleton"), String(localized: "Different word")],
                    figure: { Int($0.parts.reduce(0, +)).formatted() }
                )
            }

            DataChartBlock(title: String(localized: "Different words only"),
                           note: String(localized: "The bucket a listener would hear as another word: from 136 words in Shu‘bah to 1,561 in Ibn Wardaan, never more than two percent of the text.")) {
                DataRowChart(bars: others.map { row in
                    DataBar(id: row.narrator, label: row.narrator, value: Double(row.differentWord),
                            spoken: String(localized: "\(row.differentWord) different words"))
                }, rowHeight: 28)
            }

            ForEach(QiraatTextAnalysis.rows) { row in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(row.narrator)
                            .font(.subheadline.weight(.semibold))
                        Spacer(minLength: 8)
                        Text((row.identicalPercent / 100).formatted(.percent.precision(.fractionLength(2))))
                            .font(.subheadline.monospacedDigit())
                            .foregroundColor(settings.accentColor.color)
                    }
                    Text("\(row.imam.shownMarks) · \(row.ayahs) ayahs · \(row.words) words")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("identical \(row.identical) · same skeleton \(row.sameSkeleton) · different word \(row.differentWord)")
                        .font(.caption.monospacedDigit())
                        .foregroundColor(.secondary)
                }
                .padding(.vertical, 2)
            }

            Text("The percentage is not a measure of how much of the Quran a riwayah shares with Hafs: it is a measure of how much of it is spelled identically in print. Ibn Wardaan sits lowest at 63.86 percent because the Madani print writes almost every definite article differently, not because a third of his reading is different.")
                .font(.footnote)
                .foregroundColor(.secondary)
        }
    }

    private var withinPairSection: some View {
        Section(header: Text("THE TWO NARRATORS OF EACH IMAM")) {
            Text("Each qiraah reaches us through two narrators. Measured against each other rather than against Hafs, this is how far apart the two transmissions of one imam are.")
                .font(.footnote)
                .foregroundColor(.secondary)

            DataChartBlock(title: String(localized: "Words the two narrators write differently")) {
                DataRowChart(bars: QiraatTextAnalysis.pairs.map { pair in
                    let apart = max(0, QiraatTextAnalysis.hafsWords - pair.identical)
                    return DataBar(id: pair.imam, label: pair.imam, value: Double(apart),
                                   spoken: String(localized: "\(apart) words written differently"))
                }, rowHeight: 28)
            }

            ForEach(QiraatTextAnalysis.pairs) { pair in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(pair.imam)
                            .font(.subheadline.weight(.semibold))
                        Spacer(minLength: 8)
                        Text((pair.percent / 100).formatted(.percent.precision(.fractionLength(2))))
                            .font(.subheadline.monospacedDigit())
                            .foregroundColor(settings.accentColor.color)
                    }
                    Text(pair.narrators)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("identical \(pair.identical) · different word \(pair.differentWord)")
                        .font(.caption.monospacedDigit())
                        .foregroundColor(.secondary)
                }
                .padding(.vertical, 2)
            }

            Text("Naafi's two narrators are the furthest apart of any pair, and even there 85 percent of the words are spelled identically. At the other end, the printed texts of Ishaq and Idris are the same text.")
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
            let value: (QiraatSurahShares.Surah) -> Int = { everyDifference ? $0.every : $0.words }
            let total = surahs.reduce(0) { $0 + value($1) }
            let ayahs = surahs.reduce(0) { $0 + $1.ayahs }
            let chosen = chosenSurah.flatMap { id in surahs.first { $0.id == id } }
            Section {
                Picker(String(localized: "Count"), selection: $everyDifference) {
                    Text("Words").tag(false)
                    Text("Every Difference").tag(true)
                }
                .pickerStyle(.segmented)

                DataChartBlock(title: everyDifference
                                ? String(localized: "Ayahs where any riwayah differs at all, by surah")
                                : String(localized: "Ayahs where any riwayah reads a word differently, by surah"),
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
                Text("Counted from the Qiraat Explorer's own list of places, all twenty riwayat together. Words counts the places the explorer shows by default; Every Difference adds the vowels and spellings.")
            }
        }
    }

    private var sharedSection: some View {
        Section(header: Text("WHAT ALL TWENTY SHARE")) {
            bullet("The same rasm", "the consonantal skeleton of the copies Uthman sent to the cities. Every reading among the twenty agrees with it; where those copies differ by a letter or a word, as they do in a few dozen places, each reading agrees with one of them, which is exactly the point the copies were written to serve.")
            bullet("The same 114 surahs", "in the same order, with the same names and the same openings.")
            bullet("The same length", "77,424 to 77,468 words end to end.")
            #if os(iOS) && HAS_QURAN
            QiraatPillarsBlock()
            #endif
            bullet("The same subject matter, ayah for ayah", "the boundary disagreements move where a number is printed; no riwayah has an ayah another lacks.")

            Text("Set against Hafs, the different-word bucket runs from 136 words (Shu‘bah, who studied under the same teacher) to 1,561 (Ibn Wardaan). Even the largest is two percent of the text, and every one of those words was transmitted, not chosen.")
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

            Text("Khalaf al-Aashir is the clearest case. Ishaq and Idris come out of this comparison as one identical text, 77,432 words with not a single difference, and that is genuinely what the printed mushafs say. It does not mean the two transmissions are the same recitation. What separates them, and much of what separates Khalaf al-Aashir from Hamzah whose riwayah he himself narrated, lives in sakt, in stopping, and in the other recitation-level matters listed above. Ibn al-Jazari's ad-Durrah records Khalaf al-Aashir's usul as differences from ash-ShaaTibiyyah for the same reason: the reading is defined by how it is recited, not only by how it is written.")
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
                    Image(systemName: "arrow.up.right.square")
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
