#if os(iOS)
import SwiftUI

// Who eases a hamzah, and when (Abu, 2026-12-29: "apparently khalaf an hamza doesn't have hamzas but in our pdf
// and text it does how can we reconcile this which one is true? I just listened to our qiraah of khalaf and he
// says muuminuun ... Check other qiraat too"). Both are true: Hamzah sounds the hamzah when he reads on, which is
// what a mushaf writes, and eases it when he stops, which is what a recording has at the end of every ayah.
//
// The answer stands where the question comes up: on the card of a word his narrators read (`QiraatReadingCard`,
// `RiwayahWordSheet`), over his narrators' recordings (the reciters' page), on his narrators' own card (the (i)
// of the qiraah picker), and on this page, which goes through all twenty.
//
// Sources: ash-Shatibiyyah 214 to 216 (Warsh, as-Susi) and 235 (Hamzah at a stop) with Abu Shamah's
// commentary; an-Nashr 1/352; Ithaf Fudala al-Bashar p. 89 for Hisham, whose final hamzah two ways are
// transmitted for. Abu Jafar's is read off his two printed texts, as every figure here is. See
// `Docs/Quran/Qiraat Hamza and Wasl Audit.md`.

enum QiraatHamzah {
    /// What a riwayah does with a hamzah, by its largest habit.
    enum Habit: Int, CaseIterable, Identifiable {
        case always, meeting, stopping, full

        var id: Int { rawValue }

        var title: String {
            switch self {
            case .always: return String(localized: "Always, and the page shows it")
            case .meeting: return String(localized: "Only where two hamzahs meet")
            case .stopping: return String(localized: "Only when he stops")
            case .full: return String(localized: "Sounded in full")
            }
        }

        var detail: String {
            switch self {
            case .always:
                return String(localized: "A hamzah with no vowel becomes a long vowel. As-Susi and Abu Jafar do it nearly everywhere; Warsh where it is the word's first root letter, and he also gives a hamzah's vowel to the resting letter before it.")
            case .meeting:
                return String(localized: "One of the two is softened or dropped, inside a word or between two. A hamzah on its own is sounded.")
            case .stopping:
                return String(localized: "Hamzah's two narrators ease a hamzah in the middle or at the end of the word they stop on. Hisham does so only with one at the very end, and it is transmitted from him in full as well. Reading on, all three sound it, so the page writes it.")
            case .full:
                return String(localized: "Reading on and at a stop alike, apart from single words each reader transmits otherwise.")
            }
        }

        /// A word both ways, as the print of one of them writes it.
        var example: [String] {
            switch self {
            case .always: return ["يُؤۡمِنُونَ", "يُومِنُونَ"]
            case .meeting: return ["جَآءَ أَحَدٞ", "جَا أَحَدٞ"]
            case .stopping: return ["مُؤۡمِنُونَ", "مُومِنُونۡ"]
            case .full: return ["مُؤۡمِنُونَ"]
            }
        }

        var tags: [String] {
            QiraatRoster.voices.map(\.tag).filter { QiraatHamzah.habit(of: $0) == self }
        }
    }

    private typealias R = Settings.Riwayah

    static func habit(of tag: String) -> Habit {
        switch R.canonicalTag(tag) {
        case R.warsh, R.susi, R.ibnWardan, R.ibnJammaz: return .always
        case R.qaloon, R.buzzi, R.qunbul, R.duri, R.ruways: return .meeting
        case R.khalaf, R.khallad, R.hisham: return .stopping
        default: return .full
        }
    }

    /// Whether a word stopped on loses its hamzah in this riwayah. A hamzah that only a joined particle puts in
    /// the middle (بِأَنَّ) is left out: it is transmitted from Hamzah both ways.
    static func easesAtStop(_ text: String, tag: String) -> Bool {
        let tag = R.canonicalTag(tag)
        guard habit(of: tag) == .stopping, let word = text.split(whereSeparator: \.isWhitespace).last else { return false }
        let letters = Self.letters(String(word))
        guard let last = letters.last else { return false }
        if tag == R.hisham { return last.isHamzah && !last.hasOpenTanween && letters.count > 1 }
        return letters.indices.contains { index in
            guard index > 0, letters[index].isHamzah else { return false }
            if index == letters.count - 1 || letters[index].rests { return true }
            return !joined.contains(String(String.UnicodeScalarView(letters[..<index].map(\.base))))
        }
    }

    private struct Letter {
        let base: Unicode.Scalar
        var isHamzah: Bool
        var rests = false
        var hasOpenTanween = false
    }

    /// The word's letters, a hamzah over a stroke or a small seat counted as the letter it is.
    private static func letters(_ word: String) -> [Letter] {
        var letters: [Letter] = []
        for scalar in word.unicodeScalars {
            switch scalar.value {
            case 0x0621, 0x0623, 0x0624, 0x0625, 0x0626:
                letters.append(Letter(base: "ء", isHamzah: true))
            case 0x0654, 0x0655:
                // Over a drawn letter it is that letter's; over the joining stroke, a letter of its own.
                if letters.last?.base == "ـ" || letters.last.map({ ["و", "ى", "ي", "ا"].contains($0.base) }) == true { letters.removeLast() }
                letters.append(Letter(base: "ء", isHamzah: true))
            case 0x0640:
                letters.append(Letter(base: "ـ", isHamzah: false))
            case 0x0622, 0x0627, 0x0628...0x063A, 0x0641...0x064A, 0x0671:
                if letters.last?.base == "ـ" { letters.removeLast() }
                letters.append(Letter(base: scalar, isHamzah: false))
            case 0x0652, 0x06E1:
                if !letters.isEmpty { letters[letters.count - 1].rests = true }
            case 0x064B, 0x0657, 0x08F0:
                if !letters.isEmpty { letters[letters.count - 1].hasOpenTanween = true }
            default: break
            }
        }
        if letters.last?.base == "ـ" { letters.removeLast() }
        return letters
    }

    /// What can stand before a word's own first hamzah: and, so, by, for, like, will, the article, O, these, the
    /// questioning hamzah.
    private static let joined: Set<String> = {
        let openings = ["", "و", "ف"], particles = ["", "ب", "ل", "ك", "س"], articles = ["", "ٱل", "ال", "ل"]
        var forms: Set<String> = ["ي", "ه", "ء"]
        for opening in openings { for particle in particles { for article in articles { forms.insert(opening + particle + article) } } }
        return forms
    }()

    /// How many of the Quran's ayahs end on a word whose hamzah Hamzah eases: heard so in every recording. Counted
    /// on Hafs's text, whose hamzahs are Hamzah's too but for a few words.
    static func ayahsEndingOnOne() -> Int {
        let quran = QuranData.shared
        return (1...114).reduce(0) { sum, surah in
            sum + (quran.surah(surah)?.ayahs ?? []).filter { ayah in
                QiraatWordDiff.tokens(of: ayah.rawArabicText(surahId: surah, qiraahOverride: "")).last
                    .map { easesAtStop($0.text, tag: R.khalaf) } ?? false
            }.count
        }
    }

    /// The note over Khalaf's, Khallad's and Hisham's recordings, and on their card.
    static func recordingNote(_ tag: String) -> String? {
        switch R.canonicalTag(tag) {
        case R.khalaf, R.khallad:
            return String(localized: "A reciter stops at the end of every ayah, and there Hamzah eases the hamzah of the last word: you hear al-muuminoon where the page writes ٱلۡمُؤۡمِنُونَ. In the middle of an ayah you hear it in full.")
        case R.hisham:
            return String(localized: "A reciter stops at the end of every ayah, and there Hisham eases a hamzah that ends the last word, though the page writes it. Everywhere else you hear it in full.")
        default: return nil
        }
    }
}

// MARK: - On a card

/// The word this reader eases only when he stops, said on its own card.
struct HamzahStopNote: View {
    let text: String
    let tag: String

    var body: some View {
        if QiraatHamzah.easesAtStop(text, tag: tag) {
            VStack(alignment: .leading, spacing: 4) {
                Label("At a stop, the hamzah is eased", systemImage: "pause.circle")
                    .font(.subheadline.weight(.semibold))
                Text("Reading on, he sounds it, and that is what the page writes. When he stops on this word, or a recording ends an ayah on it, it is heard eased.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.05)))
            .accessibilityElement(children: .combine)
        }
    }
}

extension QiraatHamzah {
    /// The line under a word's readings where Hamzah reads it with its hamzah and another reader without: what
    /// is heard in his narrators' recordings is the other form.
    static func cardNote(_ readings: [QiraatSiteReading]) -> String? {
        guard let his = readings.first(where: { $0.tags.contains(R.khalaf) || $0.tags.contains(R.khallad) }),
              easesAtStop(his.text, tag: R.khalaf),
              readings.contains(where: { $0.id != his.id && count($0.text) < count(his.text) }) else { return nil }
        return String(localized: "Hamzah's two narrators sound the hamzah here when they read on. When they stop on the word they ease it, so a recording that ends an ayah on it sounds like the reading without a hamzah.")
    }

    private static func count(_ text: String) -> Int { letters(text).filter(\.isHamzah).count }
}

// MARK: - The two ways he says it

/// The one word both ways: read on, as the page writes it, and stopped on, as a recording ends.
struct HamzahStopFigure: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        SummaryTileGrid(adaptiveMinimum: 140, spacing: 10, alignment: .top) {
            tile(String(localized: "Reading on"), systemImage: "arrow.forward.circle", word: "ٱلۡمُؤۡمِنُونَ", sound: "al-muʾminūna",
                 what: String(localized: "What the page writes"), tinted: false)
            tile(String(localized: "Stopping"), systemImage: "pause.circle", word: "ٱلۡمُومِنُونۡ", sound: "al-mūminūn",
                 what: String(localized: "What you hear at the end of an ayah"), tinted: true)
        }
    }

    private func tile(_ title: String, systemImage: String, word: String, sound: String, what: String, tinted: Bool) -> some View {
        VStack(spacing: 6) {
            Label(title, systemImage: systemImage)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(verbatim: word)
                .font(.custom(Settings.shared.quranArabicFontName(for: ""), size: 28, relativeTo: .title2))
                .foregroundColor(tinted ? appearance.accent : .primary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(verbatim: sound)
                .font(.subheadline.italic())
            Text(what)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill((tinted ? appearance.accent : Color.primary).opacity(tinted ? 0.10 : 0.05)))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - The page

struct QiraatHamzahView: View {
    @Environment(\.appearance) private var appearance
    private let settings = Settings.shared

    @State private var ends: Int?
    @State private var words: QiraatWordCounts?

    var body: some View {
        List {
            Group {
                Section {
                    HamzahStopFigure()
                        .padding(.vertical, 4)
                        .listRowSeparator(.hidden)
                    Text("Khalaf and Khallad, the two narrators of Hamzah, sound every hamzah while they read on, and a mushaf is written for reading on. When they stop on a word, they ease the hamzah in its middle or at its end. So the page and the recording are both right.")
                        .font(.prose)
                    if let ends {
                        Text(String(localized: "A reciter stops at the end of every ayah, and \(ends.formatted()) of the Quran's ayahs end on such a word. That is why it can sound as if they had no hamzah at all. Listen for the same word in the middle of an ayah: there it is sounded.").localizedDigits)
                            .font(.prose)
                    }
                } header: {
                    Text("WHY YOU HEAR ONE AND SEE THE OTHER")
                }

                Section {
                    ForEach(QiraatHamzah.Habit.allCases) { habit in
                        row(habit)
                    }
                } header: {
                    Text("ALL TWENTY")
                }

                if let words {
                    Section {
                        DataChartBlock(title: String(localized: "Words the page writes without Hafs's hamzah"),
                                       note: String(localized: "Counted from the printed texts: a hamzah softened, dropped or moved. Khalaf and Khallad have next to none, because what they do at a stop is not written.")) {
                            DataRowChart(bars: words.riwayat.sorted { $0.total.hamzah > $1.total.hamzah }.map { riwayah in
                                DataBar(id: riwayah.tag, label: QiraatRoster.voice(riwayah.tag)?.fullName ?? riwayah.tag, value: Double(riwayah.total.hamzah),
                                        spoken: String(localized: "\(riwayah.total.hamzah) words"))
                            }, rowHeight: 24)
                        }
                    } header: {
                        Text("ON THE PAGE")
                    }
                }

                Section {
                    Text("Hamzah at a stop: ash-Shatibiyyah, line 235, and Ibn al-Jazari's an-Nashr, 1/352. Hisham's final hamzah, with the two ways transmitted from him: al-Banna's Ithaf, p. 89. Warsh and as-Susi: ash-Shatibiyyah, lines 214 to 216. Abu Jafar and the figures: the printed text of each riwayah.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("SOURCES")
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "qiraatExplorer")
        .navigationTitle("Who Eases a Hamzah")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard words == nil else { return }
            words = await Task.detached(priority: .userInitiated) { QiraatWordCounts.shared }.value
            ends = await Task.detached(priority: .userInitiated) { QiraatHamzah.ayahsEndingOnOne() }.value
        }
    }

    private func row(_ habit: QiraatHamzah.Habit) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(habit.title)
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 6)
                HStack(spacing: 8) {
                    ForEach(Array(habit.example.enumerated()), id: \.offset) { index, word in
                        if index > 0 {
                            Image(systemName: "arrow.forward")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Text(verbatim: word)
                            .font(.custom(settings.quranArabicFontName(for: ""), size: 20, relativeTo: .body))
                            .foregroundColor(index == 0 ? .primary : appearance.accent)
                            .fixedSize()
                    }
                }
                // The full form on the right, and the arrow the way Arabic runs.
                .environment(\.layoutDirection, .rightToLeft)
                .accessibilityElement(children: .combine)
            }
            QiraatReadersFlow(tags: habit.tags, accent: appearance.accent, compact: true, showsBeta: false)
            Text(habit.detail)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 4)
    }
}

struct QiraatHamzahDoorRow: View {
    var body: some View {
        OpenScreensCarryingLink {
            QiraatHamzahView()
        } label: {
            QiraatDoorRow(systemImage: "pause.circle", title: String(localized: "Who Eases a Hamzah"),
                          subtitle: String(localized: "Why Khalaf is heard without one where the page writes it"))
        }
    }
}
#endif
