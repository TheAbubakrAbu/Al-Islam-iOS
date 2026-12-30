#if os(iOS) && HAS_QURAN
import SwiftUI

/// Everything Show Riwayah / Qiraah adds, place by place (Abu, 2026-12-28: "explain that with this toggle opens a
/// lot of new things in the app and mention all the places u can see qiraah stuff now"). A place that starts or
/// stops reading `Settings.showQiraahDetails` changes its line here in the same round.
struct QiraatAcrossAppView: View {
    @Environment(\.appearance) private var appearance

    private struct Spot: Identifiable {
        let title: String
        let detail: String
        let systemImage: String
        var id: String { title }
    }

    private struct Area: Identifiable {
        let title: String
        let spots: [Spot]
        var id: String { title }
    }

    private static let areas: [Area] = [
        Area(title: String(localized: "READING"), spots: [
            Spot(title: String(localized: "The Reader's Bottom Bar"),
                 detail: String(localized: "The qiraah beside the page and the juz, in the list, the pages and the printed mushaf. Tap it to read in another."),
                 systemImage: "dock.rectangle"),
            Spot(title: String(localized: "The Legend"),
                 detail: String(localized: "The colors and rules of any riwayah, and all of them side by side at the foot."),
                 systemImage: "paintpalette"),
            Spot(title: String(localized: "Uthmani Script"),
                 detail: String(localized: "An Automatic choice in Arabic Text: each riwayah in the script it is printed in."),
                 systemImage: "character.textbox"),
        ]),
        Area(title: String(localized: "AN AYAH, A WORD, A SURAH"), spots: [
            Spot(title: String(localized: "Qiraah Comparison"),
                 detail: String(localized: "In an ayah's menu, its sheet and its tafsir: the ayah in every riwayah, with what differs marked."),
                 systemImage: "character.book.closed.fill.ar"),
            Spot(title: String(localized: "Other Qiraat"),
                 detail: String(localized: "On an ayah's sheet: the words read in more than one way, who reads each way, and its English."),
                 systemImage: "text.word.spacing"),
            Spot(title: String(localized: "A Word's Qiraat Tab"),
                 detail: String(localized: "Tap a word: how each riwayah says and writes it."),
                 systemImage: "hand.tap"),
            Spot(title: String(localized: "Qiraah Stats of a Surah"),
                 detail: String(localized: "In About this Surah: its ayahs in each count, the words that change, and the places the ten part."),
                 systemImage: "chart.bar.fill"),
        ]),
        Area(title: String(localized: "STUDY"), spots: [
            Spot(title: String(localized: "Qiraat Explorer"),
                 detail: String(localized: "Every place the readings part, from the Quran tab, the Islam tab and below this switch."),
                 systemImage: "arrow.left.and.right.text.vertical"),
            Spot(title: String(localized: "Qiraat Stats"),
                 detail: String(localized: "The twenty in pictures, from Quran Stats and Your Stats."),
                 systemImage: "chart.xyaxis.line"),
            Spot(title: String(localized: "Ask AI"),
                 detail: String(localized: "The readings of an ayah are read along with it when you ask."),
                 systemImage: "sparkles"),
        ]),
        Area(title: String(localized: "LISTENING AND SHARING"), spots: [
            Spot(title: String(localized: "Reciters in CarPlay"),
                 detail: String(localized: "The reciters of every riwayah, each under its own name."),
                 systemImage: "car"),
            Spot(title: String(localized: "Sharing an Ayah"),
                 detail: String(localized: "Pick its riwayah, and add the riwayah's name and chain of narration to the image or the text."),
                 systemImage: "square.and.arrow.up"),
        ]),
    ]

    var body: some View {
        List {
            Group {
                ForEach(Self.areas) { area in
                    Section {
                        ForEach(area.spots) { spot in
                            SettingsRowLabel(title: spot.title, systemImage: spot.systemImage, subtitle: spot.detail,
                                             tint: SettingsTint.quran, subtitleLineLimit: 6)
                                .accessibilityElement(children: .combine)
                        }
                    } header: {
                        Text(area.title)
                    } footer: {
                        if area.id == Self.areas.last?.id {
                            Text("All of it goes with Show Riwayah / Qiraah. The articles on the Ahruf and the Qiraat stay either way.")
                        }
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle(String(localized: "What This Adds"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
#endif
