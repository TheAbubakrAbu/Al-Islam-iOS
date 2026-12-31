#if os(iOS)
import SwiftUI

// The painted scene of every dua collection: the ten of the Dua page, the fourteen shelves of Hisn al-Muslim
// and its 132 chapters (Abu, 2026-12-22: "in terms of pictures and diagrams and charts and artworks"). A
// scene is the place or the thing the dua is said at. No person, no animal, nothing unseen: the chapters on
// the grave, on Dajjal or on an evil dream get a quiet place, never a picture of what they speak of.

enum DuaScenes {
    /// The scene of a collection, by its Hisn chapter or by its English title (`DuaCollection.id`).
    static func scene(for collection: DuaCollection) -> String? {
        if let id = collection.hisnChapterID { return chapter(id) }
        return titled[collection.title]
    }

    /// A Hisn al-Muslim chapter's, by its id ("hisn-category-27").
    static func chapter(_ id: String) -> String? {
        id.split(separator: "-").last.flatMap { Int($0) }.flatMap { chapters[$0] }
    }

    /// The Dua page's collections and Hisn al-Muslim's shelves, by their English titles.
    static let titled: [String: String] = [
        "Common Duas": "meadow", "Morning & Evening": "dawn", "Sleep & Waking": "bedNight", "Distress & Anxiety": "stillLake",
        "Travel": "aboveClouds", "Home & Mosque": "homeDoor", "Food & Drink": "datesAndWater", "Forgiveness & Repentance": "rainMercy",
        "Duas of the Prophets": "shipNight", "40 Rabbana Duas": "openMushaf",
        "Morning": "dawn", "Evening": "eveningTown", "After Salaah": "prayerHall", "Before Sleep": "bedNight", "Waking Up": "morningWindow",
        "Prayer": "prayerMat", "Mosque": "masjidGate", "Food": "datesAndWater", "Home": "homeDoor",
        "Anxiety": "stillLake", "Protection": "fortress", "Forgiveness": "rainMercy", "Hajj & Umrah": "kaabahDay",
    ]

    /// Hisn al-Muslim's chapters, by al-Qahtani's numbers.
    static let chapters: [Int: String] = {
        var all: [Int: String] = [:]
        func set(_ scene: String, _ numbers: Int...) { for number in numbers { all[number] = scene } }
        set("morningWindow", 1)
        set("garments", 2, 3, 4, 5)
        set("ablution", 6, 7, 8, 9, 44)
        set("homeDoor", 10, 11, 100, 101, 108, 132)
        set("masjidGate", 12, 13, 14)
        set("adhan", 15)
        set("prayerHall", 16, 18, 22, 25)
        set("prayerMat", 17, 19, 20, 24, 32, 33, 42, 129, 131)
        set("openMushaf", 21, 88)
        set("firstMasjid", 23, 107)
        set("forkRoads", 26)
        set("dawn", 27, 47, 103, 106, 110, 123)
        set("bedNight", 28, 29, 30, 48)
        set("nightSky", 31, 40, 92, 126)
        set("stillLake", 34, 35, 46, 53, 54, 57, 82)
        set("fortress", 36, 37, 38, 39, 45, 128)
        set("coins", 41, 91)
        set("bareMountain", 43)
        set("sickroom", 49, 50, 51, 52, 83, 124)
        set("graves", 55, 56, 58, 59, 60)
        set("winds", 61)
        set("rainClouds", 62, 63, 64)
        set("rainMercy", 65, 66)
        set("crescent", 67)
        set("datesAndWater", 68, 73, 74, 75)
        set("spread", 69, 70, 71, 72)
        set("orchard", 76, 125)
        set("meadow", 77, 78, 122, 127)
        set("lanterns", 79, 80, 81)
        set("majlis", 84, 85, 86, 87, 89, 93, 109, 112, 113, 114)
        set("market", 90, 98)
        set("road", 94, 95, 99, 102, 105)
        set("aboveClouds", 96)
        set("eveningTown", 97, 111)
        set("tents", 104)
        set("kaabahDay", 115, 116, 117)
        set("safaMarwah", 118)
        set("arafah", 119)
        set("pebbles", 120, 121)
        set("palmStream", 130)
        return all
    }()
}

/// A scene cut to a wide band, for the head of a page or of a card. Its words, if it has any, stand on it.
struct SceneBanner: View {
    let scene: String
    /// What stands on the picture: a chapter's Arabic title, a collection's line.
    var title: String? = nil
    var isArabic = false
    var ratio: CGFloat = 2.35
    var corner: CGFloat = 18
    @Environment(\.appearance) private var appearance
    @Environment(\.verticalSizeClass) private var height

    var body: some View {
        // On a phone turned on its side a band of the same shape would be half the screen.
        SceneCanvas(scene: scene, ratio: height == .compact ? 5 : ratio)
            .overlay(alignment: isArabic ? .bottomTrailing : .bottomLeading) { words }
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: corner, style: .continuous).strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.5))
            .frame(maxWidth: 620).frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityHidden(title == nil)
    }

    @ViewBuilder
    private var words: some View {
        if let title, !title.isEmpty {
            ZStack {
                if isArabic {
                    Text(verbatim: title)
                        .font(.arabic(appearance.islamArabicFontName, size: UIFont.preferredFont(forTextStyle: .title3).pointSize + 3))
                        .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                        .multilineTextAlignment(.trailing)
                } else {
                    Text(title.localizedDigits).font(.subheadline.weight(.semibold))
                }
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.6), radius: 3, y: 1)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 14).padding(.bottom, 10).padding(.top, 34)
            .frame(maxWidth: .infinity, alignment: isArabic ? .trailing : .leading)
            .background(LinearGradient(colors: [.clear, .black.opacity(0.58)], startPoint: .top, endPoint: .bottom))
            .environment(\.layoutDirection, isArabic ? .leftToRight : (AppLanguage.isRightToLeft ? .rightToLeft : .leftToRight))
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
    }
}

/// The painting a page of pictures opens on, in a section of its own at the top, as a dua's chapter has
/// (Abu, 2026-12-30). No words on it: the bar above names the page. Flatter than a chapter's, so the first
/// chart is still on the first screen.
struct SceneSection: View {
    let scene: String

    var body: some View {
        Section { SceneBanner(scene: scene, ratio: 2.8).articleCardRow() }
    }
}

/// The scene in a tile or beside a row, with no words on it.
struct SceneThumb: View {
    let scene: String
    var ratio: CGFloat = 16 / 9
    var corner: CGFloat = 10

    var body: some View {
        SceneCanvas(scene: scene, ratio: ratio)
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: corner, style: .continuous).strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.5))
            .accessibilityHidden(true)
    }
}
#endif
