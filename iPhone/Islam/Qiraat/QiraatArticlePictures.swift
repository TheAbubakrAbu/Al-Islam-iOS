#if os(iOS)
import SwiftUI

// Two pictures for the qiraat articles (Abu, 2026-12-29: "Mention examples in pillars and beliefs and use
// diagrams and stuff"), drawn from the app's own readings table so that no word is copied into an article:
// - `QiraatSevenKindsCard`: the seven kinds of difference Ibn al-Jazari found, a word of the ten for each.
// - `QiraatMeaningCard`: how many places change the meaning, and who differs most from Hafs.
// The paragraphs beside them carry their words for the Ask AI corpus.

/// The seven kinds of difference with an example each, in the order and with the examples of an-Nashr 1/26. Of
/// his examples these are the ones the ten read. A row opens the place in the Qiraat Explorer.
struct QiraatSevenKindsCard: View {
    var body: some View {
        #if HAS_QURAN
        QiraatSevenKindsBody()
        #else
        EmptyView()
        #endif
    }
}

/// How many of the places where the ten part change the meaning, and who differs most from Hafs.
struct QiraatMeaningCard: View {
    var body: some View {
        #if HAS_QURAN
        QiraatMeaningBody()
        #else
        EmptyView()
        #endif
    }
}

#if HAS_QURAN
struct QiraatSevenKindsBody: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.openScreens) private var openScreens
    @Environment(\.openScreenInstances) private var openScreenInstances
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    struct Kind: Identifiable {
        let id: Int
        let title: String
        let detail: String
        let surah: Int
        let ayah: Int
        /// Which of the ayah's rows in the readings table.
        let row: Int
    }

    nonisolated static let kinds: [Kind] = [
        Kind(id: 1, title: "A vowel", detail: "Writing and meaning stay: “stinginess”", surah: 4, ayah: 37, row: 0),
        Kind(id: 2, title: "A vowel, and the meaning", detail: "Ādam received words, or words reached Ādam", surah: 2, ayah: 37, row: 0),
        Kind(id: 3, title: "A letter, and the meaning", detail: "One written shape: each soul tests, or recites, what it sent ahead", surah: 10, ayah: 30, row: 0),
        Kind(id: 4, title: "A letter, not the meaning", detail: "Two spellings of “the path”", surah: 1, ayah: 6, row: 0),
        Kind(id: 5, title: "A letter, the writing and the meaning", detail: "Mightier than them, or than you", surah: 40, ayah: 21, row: 0),
        Kind(id: 6, title: "The order of the words", detail: "They kill and are killed, or are killed and kill", surah: 9, ayah: 111, row: 0),
        Kind(id: 7, title: "A letter more or less", detail: "Ibrāhīm enjoined it on his sons", surah: 2, ayah: 132, row: 0),
    ]

    @State private var texts: [Int: [String]] = Self.texts(ifLoaded: true)
    @State private var door: QiraatNumbersDoor?

    private nonisolated static func texts(ifLoaded: Bool) -> [Int: [String]] {
        let store = QiraatVariantsStore.shared
        guard !ifLoaded || store.isLoaded else { return [:] }
        return Dictionary(uniqueKeysWithValues: kinds.compactMap { kind in
            let rows = store.junctures(surah: kind.surah, ayah: kind.ayah)
            return rows.indices.contains(kind.row) ? (kind.id, rows[kind.row].readings.map(\.text)) : nil
        })
    }

    var body: some View {
        let accent = appearance.accent
        VStack(alignment: .leading, spacing: 0) {
            ArticleCardTitle(text: "Seven kinds of difference", systemImage: "square.stack.3d.up", accent: accent)
                .padding(.bottom, 6)
            ForEach(Self.kinds) { kind in
                if kind.id > 1 { Divider() }
                Button {
                    Settings.shared.hapticFeedback()
                    door = .place(surah: kind.surah, ayah: kind.ayah)
                } label: {
                    row(kind, accent: accent)
                }
                .buttonStyle(.plain)
                .disabled(openScreens.contains(.qiraatExplorer))
            }
            Text(verbatim: "Ibn al-Jazarī, an-Nashr 1/26. Tap a row for who reads it each way.")
                .font(.caption2.weight(.semibold))
                .foregroundColor(accent)
                .padding(.top, 8)
        }
        .padding(.vertical, 13)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ArticleCardGround(accent: accent, strength: 0.5))
        .sharesArticleCard("Seven kinds of difference")
        .padding(.vertical, 3)
        .pushDestination(item: $door) {
            QiraatNumbersDestination(door: $0).carryingOpenScreens(openScreens, openScreenInstances)
        }
        .task {
            guard texts.isEmpty else { return }
            texts = await Task.detached(priority: .userInitiated) { Self.texts(ifLoaded: false) }.value
        }
    }

    private func row(_ kind: Kind, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: "\(kind.id)")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundColor(accent)
                    .frame(minWidth: 14, alignment: .leading)
                Text(verbatim: kind.title)
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(verbatim: "\(kind.surah):\(kind.ayah)".articleDisplayDigits)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            // Hafs's word on the right, as the readings are set everywhere.
            HStack(spacing: 12) {
                ForEach(Array((texts[kind.id] ?? [" ", " "]).enumerated()), id: \.offset) { index, word in
                    if index > 0 {
                        Text(verbatim: "·").foregroundStyle(.secondary)
                    }
                    Text(verbatim: word)
                        .font(appearance.quranArabicFont(size: 23, relativeTo: .title3))
                        .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                        .foregroundColor(index == 0 ? .primary : accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
            .frame(maxWidth: .infinity)
            .environment(\.layoutDirection, .rightToLeft)
            Text(verbatim: kind.detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, 22)
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

private struct QiraatMeaningBody: View {
    @Environment(\.openScreens) private var openScreens
    @Environment(\.openScreenInstances) private var openScreenInstances

    @State private var places = QiraatWordNumbers.ifMade?.places
    @State private var door: QiraatNumbersDoor?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let places {
                QiraatSenseBlock(places: places, open: { door = $0 })
                DataChartBlock(title: "Who differs most from Ḥafṣ", shares: false) {
                    QiraatFurthestBlock(tag: Settings.Riwayah.hafsTag, places: places, brief: true)
                }
            } else {
                Color.clear.frame(height: 300)
            }
        }
        .pushDestination(item: $door) {
            QiraatNumbersDestination(door: $0).carryingOpenScreens(openScreens, openScreenInstances)
        }
        .task {
            guard places == nil else { return }
            places = await Task.detached(priority: .userInitiated) { QiraatWordNumbers.make().places }.value
        }
    }
}
#endif
#endif
