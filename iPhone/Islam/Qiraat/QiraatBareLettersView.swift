#if os(iOS) && HAS_QURAN
import SwiftUI

// The letters under the marks (Abu, 2026-12-28: "we mention in qiraat that they just match the uthmani
// manuscript only problem with that is sometimes we have letters added so let's do an analysis ... if u were
// to compare the no tashkeel no diacretics to the differences will there be a difference like a و added and
// I've heard like even different words used and how can we reconcile this?").
//
// The numbers and the places are counted ahead of time (`QiraatWordCounts`), each place with its page in
// ad-Dani's al-Muqniʿ. The prose is English in every language, like the articles this page stands among.

/// How much is left of a word: all of it, its letters and their dots, or the bare letters alone.
private enum LetterLayer: Int, CaseIterable, Identifiable {
    case marks, dots, bare
    var id: Int { rawValue }

    var title: String {
        switch self {
        case .marks: return "Every Mark"
        case .dots: return "Dots"
        case .bare: return "Bare"
        }
    }
}

struct QiraatBareLettersView: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.openScreens) private var openScreens
    @Environment(\.openScreenInstances) private var openScreenInstances
    private let settings = Settings.shared

    @State private var counts: QiraatWordCounts?
    @State private var layer = LetterLayer.bare
    @State private var door: QiraatNumbersDoor?

    /// The places set out on the page itself: a letter, a word, and a word cut in two.
    private static let samples = ["2:116", "9:100", "57:24", "74:33"]

    var body: some View {
        List {
            if let counts {
                Group {
                    summarySection(counts)
                    layersSection(counts)
                    copiesSection(counts)
                    placesSection(counts)
                    answersSection
                    sourcesSection
                }
                .themedListRowBackground()
            }
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "qiraatExplorer")
        .navigationTitle(Text(verbatim: "The Bare Letters"))
        .navigationBarTitleDisplayMode(.inline)
        .openScreen(.qiraatBareLetters)
        .pushDestination(item: $door) {
            QiraatNumbersDestination(door: $0)
                .carryingOpenScreens(openScreens.union([.qiraatBareLetters]), openScreenInstances)
        }
        .task {
            guard counts == nil else { return }
            counts = await Task.detached(priority: .userInitiated) { QiraatWordCounts.shared }.value
        }
    }

    // MARK: In short

    @ViewBuilder
    private func summarySection(_ counts: QiraatWordCounts) -> some View {
        let bare = counts.riwayat.map(\.total.bare)
        let byCity = counts.places.filter { $0.kind == .city }.count
        Section(header: ArticleHeader("SUMMARY")) {
            ArticleLead("Yes: every one of the twenty riwāyāt fits the letters of the copies ʿUthmān (may Allah be pleased with him) sent out. Those copies were not letter for letter the same. In \(byCity) places a copy has a letter or a small word that another does not, and each reading there follows one of them.")
        }
        Section(header: ArticleHeader("IN NUMBERS")) {
            ArticleStatGrid([
                ArticleStat(counts.hafsWords.formatted(), "words in Ḥafṣ’s text"),
                ArticleStat("\(bare.min() ?? 0) to \(bare.max() ?? 0)", "of them have other bare letters in another riwāyah"),
                ArticleStat("\(counts.places.count)", "places where that is more than spelling"),
                ArticleStat("\(byCity)", "of those are in the copy of a city"),
            ])
        }
    }

    // MARK: Take the marks away

    private func layersSection(_ counts: QiraatWordCounts) -> some View {
        Section(header: ArticleHeader("TAKE THE MARKS AWAY")) {
            ArticleParagraph(verbatim: "The first copies had no dots and no vowel signs. Here is one word, from 4:94, as Ḥafṣ reads it and as Ḥamzah does.")
            LetterLayerPicture(layer: $layer, accent: appearance.accent)
                .padding(.vertical, 4)

            DataChartBlock(title: layerTitle, note: layerNote(counts)) {
                DataStackedRowChart(
                    rows: counts.riwayat.map { riwayah in
                        let parts = layerParts(riwayah.total)
                        return DataStackRow(id: riwayah.tag, label: QiraatRoster.voice(riwayah.tag)?.fullName ?? riwayah.tag,
                                            parts: parts.map(Double.init),
                                            spoken: zip(layerNames, parts).map { "\($0): \($1)" }.joined(separator: ", "))
                    },
                    partNames: layerNames, rowHeight: 26,
                    figure: { Int($0.parts.reduce(0, +)).formatted() }
                )
                .id(layer)
            }
        }
    }

    private var layerTitle: String {
        switch layer {
        case .marks: return "Words said differently from Ḥafṣ"
        case .dots: return "Words with other letters or dots than Ḥafṣ’s"
        case .bare: return "Words with other bare letters than Ḥafṣ’s"
        }
    }

    private var layerNames: [String] {
        switch layer {
        case .marks: return ["The reader’s own rules", "Another form or word"]
        case .dots: return ["Spelling", "Other dots", "Other letters"]
        case .bare: return ["Spelling", "Other letters"]
        }
    }

    private func layerParts(_ total: QiraatWordCounts.Counts) -> [Int] {
        switch layer {
        case .marks: return [total.rules, total.word]
        case .dots: return [total.long, total.dots, total.city + total.joined]
        case .bare: return [total.long, total.city + total.joined]
        }
    }

    private func layerNote(_ counts: QiraatWordCounts) -> String {
        switch layer {
        case .marks:
            return "Rules are what a reader does everywhere: leaning a vowel, easing a hamzah, joining a mīm. Another form or word is a change in this word alone."
        case .dots:
            return "Without the vowel signs, almost everything above is gone. Dots separate yāʾ from tāʾ, as in “you know” and “they know”."
        case .bare:
            return "Spelling is a long vowel one print writes as a letter and another as a small sign over the line: Nāfiʿ’s and Abū Jaʿfar’s prints do it most. Other letters are the places listed below."
        }
    }

    // MARK: The cities' copies

    private func copiesSection(_ counts: QiraatWordCounts) -> some View {
        let places = counts.places.filter { $0.kind == .city }
        return Section(header: ArticleHeader("THE COPIES OF THE CITIES")) {
            ArticleParagraph(verbatim: "Abū ʿAmr ad-Dānī (d. 444 AH) gathered in al-Muqniʿ what the copies of Madinah, Makkah, Kūfah, Baṣrah and Shām had, from scholars who had seen them. Ḥafṣ’s text follows the copy of Kūfah, so the chart counts how often each other copy parts from Kūfah’s.")
            DataChartBlock(title: "Places where a city’s copy differs from Kūfah’s",
                           note: "Of \(places.count) places in all. The copy of Shām stands furthest from it, and Ibn ʿĀmir, the reader of Shām, reads by that copy.") {
                DataRowChart(bars: [QiraatCopyCity.sham, .madinah, .makkah, .basrah].map { city in
                    let count = places.filter { $0.cities.contains(city) != $0.cities.contains(.kufah) }.count
                    return DataBar(label: city.articleName, value: Double(count), spoken: "\(count) places")
                }, rowHeight: 30)
            }
            ArticleParagraph(verbatim: "The readings and the copies were handed down apart, one by mouth and one by pen, and they agree: every narrator reads at least \(Self.fewestByOwnCopy(counts)) of the \(places.count) places the way the copy of his own city has them, and Nāfiʿ, Ḥamzah and al-Kisāʾī read all \(places.count) so.")
        }
    }

    /// The fewest of the city places any narrator reads as his own city's copy has them.
    static func fewestByOwnCopy(_ counts: QiraatWordCounts) -> Int {
        let places = counts.places.filter { $0.kind == .city }
        return QiraatRoster.voices.compactMap { voice -> Int? in
            guard let city = QiraatCopyCity.of(teacher: QiraatRoster.imams[voice.imam].id) else { return nil }
            return places.filter { $0.readers.contains(voice.tag) == $0.cities.contains(city) }.count
        }.min() ?? 0
    }

    // MARK: The places

    private func placesSection(_ counts: QiraatWordCounts) -> some View {
        Section(header: ArticleHeader("WHAT THE DIFFERENCES ARE")) {
            ForEach(Self.samples.compactMap { sample in counts.places.first { $0.reference == sample } }) { place in
                Button {
                    settings.hapticFeedback()
                    door = .place(surah: place.surah, ayah: place.ayah)
                } label: {
                    QiraatLetterPlaceRow(place: place, accent: appearance.accent, fontName: settings.quranArabicFontName(for: nil))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            OpenScreensCarryingLink {
                QiraatLetterPlacesView()
            } label: {
                QiraatDoorRow(systemImage: "list.bullet.rectangle", title: "All \(counts.places.count) Places",
                              subtitle: "Both forms, who reads each, which copies have it, and what it means")
            }
        }
    }

    // MARK: How it fits

    private var answersSection: some View {
        Section(header: ArticleHeader("HOW THIS FITS ONE QURAN")) {
            ArticleParagraph(articleMarkdown: "**Why were the copies not all the same?**")
            ArticleParagraph(verbatim: "Ad-Dānī answers this himself. ʿUthmān knew that these letters were all revealed so and all heard from the Messenger of Allah ﷺ. One copy could not hold both forms without writing the word twice, which would have confused its reader. So he spread them among the copies, present in some and absent in others, for the Ummah to keep them as they were revealed (al-Muqniʿ, pp. 118–119).")

            ArticleParagraph(articleMarkdown: "**Then what does “it fits the ʿUthmānī script” mean?**")
            ArticleParagraph(verbatim: "That it fits at least one of the copies. Ibn al-Jazarī gives these very examples: Ibn ʿĀmir’s “qālū” without a wāw in 2:116 is in the copy of Shām, and Ibn Kathīr’s added “min” in 9:100 is in the copy of Makkah. Had a reading been in none of the copies, he says, it would have been irregular, and not recited (an-Nashr 1/11).")

            ArticleParagraph(articleMarkdown: "**And the long vowels, mālik and malik?**")
            ArticleParagraph(verbatim: "The copies often left a long alif unwritten, so مَلِك carries both. He calls this fitting the script by what it allows, beside fitting it to the letter (an-Nashr 1/11). It is why the spelling differences in the chart above are no difference in the Quran’s words.")

            ArticleParagraph(articleMarkdown: "**Are there really different words?**")
            ArticleParagraph(verbatim: "A few, and most of them stand on the same letters. In 4:94 “clarify” and “hold off, to verify” are one row of teeth under other dots. In 10:22 “He makes you travel” and “He spreads you out” differ by one tooth, and each is in a copy. In 57:24 “He” is there in some copies and not in others, and the sentence says the same with it or without it. None of them contradicts another: each adds to what the āyah says.")

            ArticleParagraph(articleMarkdown: "**How far may a reading go from the letters?**")
            ArticleParagraph(verbatim: "Ibn al-Jazarī draws the line. A letter merged, exchanged, kept or dropped is not counted as leaving the script when the reading is well known and soundly passed on, and he names the ẓāʾ of 81:24 among his examples. Adding, dropping or moving a word is, even a word of one letter that carries a meaning, unless a copy has it (an-Nashr 1/12–13).")

            ArticleParagraph(articleMarkdown: "**Did each reader simply read his city’s copy?**")
            ArticleParagraph(verbatim: "No. Abū ʿAmr of Baṣrah reads “yā ʿibādī” with a yāʾ in 43:68, though his city’s copy has none. Asked about it, he said he had seen it in the copies of Madinah. Ad-Dānī warns against working out what a copy had from what its city recites: the reading was learned from teachers, and the copy was its witness (al-Muqniʿ, pp. 117–118).")

            ArticleParagraph(articleMarkdown: "**Could these be slips of the scribes?**")
            ArticleParagraph(verbatim: "There is a report that ʿUthmān saw mistakes in the copies and left them for the Arabs to put right. Ad-Dānī rejects it: its chain is broken and confused, and it is unthinkable that he would gather the Ummah on a text and leave errors in it (al-Muqniʿ, p. 119). Abū ʿUbayd, who had seen the copies, said of these letters that all of them are the speech of Allah (p. 112).")
        }
    }

    private var sourcesSection: some View {
        Section(header: ArticleHeader("SOURCES")) {
            ArticleParagraph(verbatim: "Abū ʿAmr ad-Dānī (d. 444 AH), al-Muqniʿ fī Rasm Maṣāḥif al-Amṣār, pp. 106–120: the places and the copies.", textStyle: .footnote, secondary: true)
            ArticleParagraph(verbatim: "Ibn al-Jazarī (d. 833 AH), an-Nashr fī al-Qirāʾāt al-ʿAshr, 1/9–13: what fitting the script means.", textStyle: .footnote, secondary: true)
            ArticleParagraph(verbatim: "The counts are this app’s own, made from its twenty texts. Twelve of those were read by machine from their printed muṣḥafs, and every difference in letters was checked against the books above.", textStyle: .footnote, secondary: true)
        }
    }
}

extension QiraatCopyCity {
    /// As the articles spell it.
    var articleName: String {
        switch self {
        case .madinah: return "Madinah"
        case .makkah: return "Makkah"
        case .kufah: return "Kūfah"
        case .basrah: return "Baṣrah"
        case .sham: return "Shām"
        }
    }
}

// MARK: - One word, less and less of it

/// 4:94's word as two readers have it, with its marks, with its dots alone, and bare: the last two alike.
private struct LetterLayerPicture: View {
    @Binding var layer: LetterLayer
    let accent: Color

    private static let forms: [LetterLayer: (hafs: String, hamzah: String)] = [
        .marks: ("فَتَبَيَّنُواْ", "فَتَثَبَّتُواْ"),
        .dots: ("فتبينوا", "فتثبتوا"),
        .bare: ("ڡٮٮٮٮوا", "ڡٮٮٮٮوا"),
    ]

    var body: some View {
        let form = Self.forms[layer] ?? ("", "")
        VStack(spacing: 12) {
            Picker(selection: $layer) {
                ForEach(LetterLayer.allCases) { Text(verbatim: $0.title).tag($0) }
            } label: {
                Text(verbatim: "Show")
            }
            .pickerStyle(.segmented)

            Grid(horizontalSpacing: 10, verticalSpacing: 0) {
                GridRow {
                    side(form.hafs, reader: "Ḥafṣ", meaning: "clarify", emphasized: false)
                    side(form.hamzah, reader: "Ḥamzah", meaning: "hold off, to verify", emphasized: layer != .bare)
                }
            }
            Text(verbatim: layer == .bare ? "The same letters: the copies carry both." : "Two readings of one word.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
        }
    }

    private func side(_ word: String, reader: String, meaning: String, emphasized: Bool) -> some View {
        VStack(spacing: 6) {
            Text(verbatim: word)
                .font(layer == .marks ? .custom(Settings.shared.quranArabicFontName(for: nil), size: 30) : .system(size: 30))
                .foregroundColor(emphasized ? accent : .primary)
                .frame(minHeight: 56)
            Text(verbatim: reader)
                .font(.subheadline.weight(.semibold))
            Text(verbatim: "“\(meaning)”")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(accent.opacity(0.08)))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - The places

/// A place where the letters part: both forms with their readers and their English, then which copies have
/// each. Read, not tapped: the row is the door to the Explorer.
struct QiraatLetterPlaceRow: View {
    let place: QiraatWordCounts.Place
    let accent: Color
    let fontName: String

    private var hafsReaders: [String] {
        QiraatRoster.voices.map(\.tag).filter { !place.readers.contains($0) }
    }

    /// What kind of difference the letters make, where no city's copy is named for it.
    private var note: String {
        if place.kind == .city {
            let cities = place.cities.map(\.articleName)
            return "The second is in the copies of \(ListFormatter.localizedString(byJoining: cities)) (al-Muqniʿ, p. \(place.page ?? 0))"
        }
        switch place.reference {
        case "72:16", "73:20": return "A nūn written on its own, or merged into the lām: the same words"
        case "81:24": return "Written with a ḍād in every copy (an-Nashr 2/399); the two letters differ by one upright stroke"
        default: return "The same letters in a row, divided into words another way"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: "\(QiraatPrintNumbers.surahName(place.surah)) \(place.reference)")
                    .font(.subheadline.weight(.semibold))
                Spacer(minLength: 8)
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            form(place.hafs, english: place.hafsEnglish, readers: hafsReaders, emphasized: false)
            form(place.other, english: place.oneMeaning ? "The same meaning" : place.otherEnglish, readers: place.readers, emphasized: true)
            Text(verbatim: note)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    private func form(_ word: String, english: String, readers: [String], emphasized: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                Text(verbatim: english)
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(verbatim: word)
                    .font(.custom(fontName, size: 24))
                    .arabicFontDesign(custom: true)
                    .foregroundColor(emphasized ? accent : .primary)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 150, alignment: .trailing)
                    .environment(\.layoutDirection, .leftToRight)
            }
            // Under both words, so nine readers take two lines and not five.
            QiraatReaderPills(tags: readers, accent: accent)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Every place where the letters part, with a filter by the copy that has the other form.
struct QiraatLetterPlacesView: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.openScreens) private var openScreens
    @Environment(\.openScreenInstances) private var openScreenInstances
    private let settings = Settings.shared

    @State private var counts = QiraatWordCounts.shared
    @State private var city: QiraatCopyCity?
    @State private var door: QiraatNumbersDoor?

    var body: some View {
        let places = (counts?.places ?? []).filter { place in city.map(place.cities.contains) ?? true }
        List {
            Group {
                Section {
                    FlowLayout(spacing: 6) {
                        chip("All", nil)
                        ForEach(QiraatCopyCity.allCases) { chip($0.articleName, $0) }
                    }
                    .padding(.vertical, 2)
                    Text(verbatim: city.map { "Where the copy of \($0.articleName) has the second form." }
                         ?? "Ḥafṣ’s form first, then the other. Choose a city to see what its copy had.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } header: {
                    SectionPillHeader(title: "PLACES", count: places.count)
                }
                Section {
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
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "qiraatExplorer")
        .navigationTitle(Text(verbatim: "Where the Letters Differ"))
        .navigationBarTitleDisplayMode(.inline)
        .pushDestination(item: $door) {
            QiraatNumbersDestination(door: $0)
                .carryingOpenScreens(openScreens, openScreenInstances)
        }
    }

    private func chip(_ title: String, _ value: QiraatCopyCity?) -> some View {
        Button {
            settings.hapticFeedback()
            city = value
        } label: {
            Text(verbatim: title)
        }
        .buttonStyle(.accentChip(filled: city == value))
        .accessibilityAddTraits(city == value ? .isSelected : [])
    }
}

/// The door to this page, for Riwayah Statistics, the qiraat pages and Preservation of the Quran.
struct QiraatBareLettersDoorRow: View {
    var body: some View {
        OpenScreenLink(screen: .qiraatBareLetters) {
            QiraatBareLettersView()
        } label: {
            QiraatDoorRow(systemImage: NewerSymbol.named("character.magnify"), title: "The Bare Letters",
                          subtitle: "Without dots or vowels, do all ten fit ʿUthmān’s copies? Every place, with its source")
        }
    }
}
#endif
