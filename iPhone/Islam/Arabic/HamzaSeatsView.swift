import SwiftUI

// MARK: - Seats of the Hamzah

/// Why the hamzah is written six ways (Abu, 2026-12-29: "Explain in Arabic alphabet why Hamza on waw and yaa
/// and alif and normal exist and count how many times it is and give some examples and explain why ... at least
/// generally in the middle of the word if there is a fatha it's an alif right? ... but then if there's an alif
/// after u make it seated on a yaa like faa atayna"). His two questions are sections of their own, answered in
/// their first line; the rest is the rule they come from: start, middle, end, and where the mushaf's old
/// spelling differs from everyday Arabic.
///
/// The rule is the one the spelling books give (the strongest of the two vowels, kasrah, then dammah, then
/// fathah, then sukoon; the last letter follows the vowel before it alone). Every count is
/// Scripts/count_quran_letters.py's over the Hafs text, and every Quran word that text's own letters at the
/// reference given (cut by a script), drawn in the Uthmani hand. Phone and watch.
struct HamzaSeatsView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Apple Music-style bar minimization: true while scrolling down.
    @State private var barsCollapsed = false
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    /// The tile's specimen: the hamzah on a waaw, on a yaa and on an alif, right to left.
    static let specimen = "\u{0623} \u{0624} \u{0626}"

    var body: some View {
        List {
            Group {
                heroSection
                whySection
                startSection
                middleSection
                fathahSection
                alifAfterSection
                endSection
                differentSection
                moreSection
            }
            .themedListRowBackground()
        }
        .selectableArticleList()
        .navigationTitle("Seats of the Hamzah")
        .onDisappear {
            ArabicSpeech.shared.stop()
            ArabicPracticeSelection.shared.clear()
        }
        #if os(iOS)
        // Apple Music-style: the bottom bar minimizes while scrolling down, restores on scroll-up.
        .collapseBarsOnScroll($barsCollapsed)
        .adaptiveSafeArea(edge: .bottom) {
            VStack(spacing: SafeAreaInsetVStackSpacing.standard) {
                ArabicSizeSlider()
            }
            .minimizedBarStyle(barsCollapsed)
            .padding(.horizontal, 24)
            .padding(.bottom, BottomBarCushion.standard)
        }
        .pageBarHidesEnglish()
        .pageBarShare(.arabicTopic("hamzaSeats"))
        #endif
    }

    // MARK: The six ways, counted

    /// Each way the hamzah is written, and how many times in the Hafs text. The order is the rule's: the two
    /// alifs, the waaw and the yaa, then the two with no seat.
    private struct Seat: Identifiable {
        let id: String
        let glyph: String
        let name: String
        let count: Int
    }

    private static let seats: [Seat] = [
        Seat(id: "above", glyph: "\u{0623}", name: String(localized: "On an alif"), count: HamzaCount.onAlif),
        Seat(id: "below", glyph: "\u{0625}", name: String(localized: "Under an alif"), count: HamzaCount.underAlif),
        Seat(id: "waaw", glyph: "\u{0624}", name: String(localized: "On a wāw"), count: HamzaCount.onWaaw),
        Seat(id: "yaa", glyph: "\u{0626}", name: String(localized: "On a yāʾ"), count: HamzaCount.onYaa),
        Seat(id: "alone", glyph: "\u{0621}", name: String(localized: "By itself"), count: HamzaCount.alone),
        Seat(id: "line", glyph: "\u{0640}\u{0654}\u{0640}", name: String(localized: "On the line"), count: HamzaCount.onLine),
    ]

    private var heroSection: some View {
        Section {
            ArticleLead(String(localized: "The hamzah is one sound, written six ways. It is a sign, not one of the old letters, so it borrows an alif, a wāw or a yāʾ to sit on. Which one it takes depends on two vowels: its own, and the one before it."))

            SummaryTileGrid(columns: dynamicTypeSize.isAccessibilitySize ? 2 : WatchMetric.pick(3, watch: 2),
                            spacing: WatchMetric.pick(8, watch: 4), alignment: .top, rightToLeft: true) {
                ForEach(Self.seats) { seat in
                    ArabicMarkTile(glyph: seat.glyph, title: seat.count.formatted(), caption: seat.name)
                }
            }
            .padding(.vertical, 4)
            .watchBareRow()
        } footer: {
            Text("How many times each is written in the Quran, in the text of Ḥafṣ: \(HamzaCount.total.formatted()) in all.")
        }
    }

    // MARK: Why it needs one

    private var whySection: some View {
        Section {
            Text("The first muṣḥafs had no sign for the hamzah. The scribes wrote the letter it turns into when it is said softly: a wāw beside a ḍammah, a yāʾ beside a kasrah, an alif beside a fatḥah. When the sign \u{0621} was added later, it was set on the letter that was already there, so not one letter was added or taken away.")
                .font(.prose)

            Text("You can still hear that softer reading. Ḥafṣ says the hamzah of this word, and Warsh reads the wāw itself (2:3):")
                .font(.prose)

            ArticleVersus(
                .init(String(localized: "Ḥafṣ"), arabic: "\u{064A}\u{064F}\u{0624}\u{06E1}\u{0645}\u{0650}\u{0646}\u{064F}\u{0648}\u{0646}\u{064E}", caption: "yuʾminūna"),
                .init(String(localized: "Warsh"), arabic: "\u{064A}\u{064F}\u{0648}\u{0645}\u{0650}\u{0646}\u{064F}\u{0648}\u{0646}\u{064E}", caption: "yūminūna")
            )
        } header: {
            ResourceSectionHeader(String(localized: "WHY IT NEEDS A SEAT"), icon: "questionmark.circle")
        }
    }

    // MARK: At the start

    private var startSection: some View {
        Section {
            quranRow("\u{0623}\u{064E}\u{0646}\u{06E1}\u{0639}\u{064E}\u{0645}\u{06E1}\u{062A}\u{064E}", reading: "anʿamta",
                     note: String(localized: "You have blessed (1:7): a fatḥah, so above the alif"),
                     surah: 1, ayah: 7)
            quranRow("\u{0623}\u{064F}\u{0646}\u{0632}\u{0650}\u{0644}\u{064E}", reading: "unzila",
                     note: String(localized: "Was sent down (2:4): a ḍammah, above the alif too"),
                     surah: 2, ayah: 4)
            quranRow("\u{0625}\u{0650}\u{064A}\u{0651}\u{064E}\u{0627}\u{0643}\u{064E}", reading: "iyyāka",
                     note: String(localized: "You alone (1:5): a kasrah, so under the alif"),
                     surah: 1, ayah: 5)
            quranRow("\u{0628}\u{0650}\u{0623}\u{064E}\u{0633}\u{06E1}\u{0645}\u{064E}\u{0627}\u{0653}\u{0621}\u{0650}", reading: "bi-asmāʾi",
                     note: String(localized: "With the names (2:31): the bāʾ is a word of its own, so the hamzah still counts as first"),
                     surah: 2, ayah: 31)
        } header: {
            ResourceSectionHeader(String(localized: "AT THE START: ALWAYS AN ALIF"), icon: "arrow.right.to.line")
        } footer: {
            Text("Above the alif for a fatḥah or a ḍammah, under it for a kasrah. A short word joined on in front changes nothing.")
        }
    }

    // MARK: In the middle

    private var middleSection: some View {
        Section {
            Text("Look at two vowels: the one on the hamzah, and the one just before it. The stronger of the two picks the seat. A sukūn is weaker than all three.")
                .font(.prose)

            SummaryTileGrid(columns: dynamicTypeSize.isAccessibilitySize ? 1 : 3,
                            spacing: WatchMetric.pick(8, watch: 4), alignment: .top, rightToLeft: true) {
                ArabicMarkTile(glyph: "\u{0626}", title: String(localized: "Kasrah"), caption: String(localized: "Strongest: a yāʾ"))
                ArabicMarkTile(glyph: "\u{0624}", title: String(localized: "Ḍammah"), caption: String(localized: "Second: a wāw"))
                ArabicMarkTile(glyph: "\u{0623}", title: String(localized: "Fatḥah"), caption: String(localized: "Third: an alif"))
            }
            .padding(.vertical, 4)
            .watchBareRow()

            quranRow("\u{0633}\u{064F}\u{0626}\u{0650}\u{0644}\u{064E}", reading: "suʾila",
                     note: String(localized: "Was asked (2:108): a kasrah on it, a ḍammah before it. The kasrah is stronger, so a yāʾ"),
                     surah: 2, ayah: 108)
            quranRow("\u{0623}\u{064E}\u{0646}\u{06E2}\u{0628}\u{0650}\u{0626}\u{06E1}\u{0647}\u{064F}\u{0645}", reading: "anbiʾhum",
                     note: String(localized: "Tell them (2:33): a sukūn on it, a kasrah before it, so a yāʾ"),
                     surah: 2, ayah: 33)
            quranRow("\u{064A}\u{064F}\u{0624}\u{06E1}\u{0645}\u{0650}\u{0646}\u{064F}\u{0648}\u{0646}\u{064E}", reading: "yuʾminūna",
                     note: String(localized: "They believe (2:3): a sukūn on it, a ḍammah before it, so a wāw"),
                     surah: 2, ayah: 3)
        } header: {
            ResourceSectionHeader(String(localized: "IN THE MIDDLE: THE STRONGER VOWEL"), icon: "scalemass")
        }
    }

    // MARK: A fathah in the middle

    private var fathahSection: some View {
        Section {
            ArticleLead(String(localized: "Usually, yes. But check the vowel before it first: a kasrah or a ḍammah there is stronger and takes the seat."),
                        eyebrow: String(localized: "DOES A FATḤAH IN THE MIDDLE MEAN AN ALIF?"))

            quranRow("\u{0633}\u{064E}\u{0623}\u{064E}\u{0644}\u{064E}", reading: "saʾala",
                     note: String(localized: "He asked (70:1): a fatḥah before it as well, so an alif"),
                     surah: 70, ayah: 1)
            quranRow("\u{0633}\u{064E}\u{064A}\u{0651}\u{0650}\u{0626}\u{064E}\u{0629}\u{0657}", reading: "sayyiʾatan",
                     note: String(localized: "An evil deed (2:81): a kasrah before it, so a yāʾ"),
                     surah: 2, ayah: 81)
            quranRow("\u{064A}\u{064F}\u{0624}\u{064E}\u{0627}\u{062E}\u{0650}\u{0630}\u{064F}\u{0643}\u{064F}\u{0645}\u{064F}", reading: "yuʾākhidhukum",
                     note: String(localized: "He holds you to account (2:225): a ḍammah before it, so a wāw"),
                     surah: 2, ayah: 225)
            quranRow("\u{0623}\u{064E}\u{0636}\u{064E}\u{0627}\u{0653}\u{0621}\u{064E}\u{062A}\u{06E1}", reading: "aḍāʾat",
                     note: String(localized: "It lit up (2:17): a long ā before it. That is already an alif, so the hamzah stands by itself"),
                     surah: 2, ayah: 17)
        }
    }

    // MARK: An alif after it

    private var alifAfterSection: some View {
        Section {
            ArticleLead(String(localized: "Then it has no seat, and it isn't on a yāʾ. Two alifs are not written side by side, so the hamzah gives up its own alif."),
                        eyebrow: String(localized: "WHAT IF AN ALIF COMES AFTER IT?"))

            quranRow("\u{0641}\u{064E}\u{0640}\u{0654}\u{064E}\u{0627}\u{062A}\u{064E}\u{064A}\u{06E1}\u{0646}\u{064E}\u{0627}", reading: "fa-ātaynā",
                     note: String(localized: "So We gave (57:27): the fāʾ joins to the alif, and the hamzah rides on the join. Everyday spelling puts the two in one sign: فَآتَيْنَا"),
                     surah: 57, ayah: 27)
            quranRow("\u{0671}\u{0644}\u{06E1}\u{0642}\u{064F}\u{0631}\u{06E1}\u{0621}\u{064E}\u{0627}\u{0646}\u{064F}", reading: "al-qurʾānu",
                     note: String(localized: "The Quran (2:185): a rāʾ joins to nothing after it, so the hamzah stands by itself. Everyday spelling: الْقُرْآنُ"),
                     surah: 2, ayah: 185)
            quranRow("\u{0621}\u{064E}\u{0627}\u{0645}\u{064E}\u{0646}\u{064F}\u{0648}\u{0627}\u{0652}", reading: "āmanū",
                     note: String(localized: "They believed (2:9): the same at the start of a word. Everyday spelling: آمَنُوا"),
                     surah: 2, ayah: 9)
            quranRow("\u{0631}\u{0650}\u{0626}\u{064E}\u{0627}\u{0653}\u{0621}\u{064E}", reading: "riʾāʾa",
                     note: String(localized: "To be seen (2:264): here it is a yāʾ, but the alif is not the reason. The kasrah before it is"),
                     surah: 2, ayah: 264)
        } footer: {
            Text("The short line under the hamzah in \u{200E}\u{0641}\u{064E}\u{0640}\u{0654}\u{064E}\u{0627}\u{062A}\u{064E}\u{064A}\u{06E1}\u{0646}\u{064E}\u{0627} only joins the fāʾ to the alif. It is not a tooth, so there is no letter there to read.")
        }
    }

    // MARK: At the end

    private var endSection: some View {
        Section {
            quranRow("\u{064A}\u{064E}\u{0634}\u{064E}\u{0623}\u{06E1}", reading: "yashaʾ",
                     note: String(localized: "He wills (4:133): a fatḥah before it, so an alif"),
                     surah: 4, ayah: 133)
            quranRow("\u{064A}\u{064E}\u{0633}\u{06E1}\u{062A}\u{064E}\u{0647}\u{06E1}\u{0632}\u{0650}\u{0626}\u{064F}", reading: "yastahziʾu",
                     note: String(localized: "He mocks (2:15): a kasrah before it, so a yāʾ, though a ḍammah is on it"),
                     surah: 2, ayah: 15)
            quranRow("\u{0671}\u{0644}\u{0644}\u{0651}\u{064F}\u{0624}\u{06E1}\u{0644}\u{064F}\u{0624}\u{064F}", reading: "al-luʾluʾu",
                     note: String(localized: "Pearls (55:22): a ḍammah before it, so a wāw"),
                     surah: 55, ayah: 22)
            quranRow("\u{0634}\u{064E}\u{064A}\u{06E1}\u{0621}\u{0656}", reading: "shayʾin",
                     note: String(localized: "A thing (2:20): a sukūn before it, so by itself"),
                     surah: 2, ayah: 20)
            quranRow("\u{0671}\u{0644}\u{0633}\u{0651}\u{064E}\u{0645}\u{064E}\u{0627}\u{0653}\u{0621}\u{0650}", reading: "as-samāʾi",
                     note: String(localized: "The sky (2:19): a long ā before it, so by itself"),
                     surah: 2, ayah: 19)
        } header: {
            ResourceSectionHeader(String(localized: "AT THE END: ONLY THE VOWEL BEFORE"), icon: "arrow.left.to.line")
        } footer: {
            Text("The hamzah's own vowel changes with the word's place in the sentence, so it does not count. After a sukūn or a long vowel there is nothing to follow, and the hamzah stands by itself.")
        }
    }

    // MARK: The mushaf's own spelling

    private var differentSection: some View {
        Section {
            quranRow("\u{064A}\u{064E}\u{0633}\u{06E1}\u{0640}\u{0654}\u{064E}\u{0644}\u{064F}\u{0648}\u{0646}\u{064E}\u{0643}\u{064E}", reading: "yasʾalūnaka",
                     note: String(localized: "They ask you (2:189): on the line, with no alif. Everyday spelling: يَسْأَلُونَكَ"),
                     surah: 2, ayah: 189)
            quranRow("\u{0671}\u{0644}\u{0633}\u{0651}\u{064E}\u{064A}\u{0651}\u{0650}\u{0640}\u{0654}\u{064E}\u{0627}\u{062A}\u{0650}", reading: "as-sayyiʾāti",
                     note: String(localized: "The evil deeds (4:18): on the line, with no yāʾ. Everyday spelling: السَّيِّئَاتِ"),
                     surah: 4, ayah: 18)
            quranRow("\u{0646}\u{064E}\u{0628}\u{064E}\u{0624}\u{064C}\u{0627}\u{0652}", reading: "nabaʾun",
                     note: String(localized: "News (38:67): on a wāw, for its own ḍammah. Everyday spelling: نَبَأٌ"),
                     surah: 38, ayah: 67)
            quranRow("\u{062A}\u{0650}\u{0644}\u{06E1}\u{0642}\u{064E}\u{0627}\u{0653}\u{064A}\u{0655}\u{0650}", reading: "tilqāʾi",
                     note: String(localized: "On the part of (10:15): under a yāʾ, for its own kasrah. Everyday spelling: تِلْقَاءِ"),
                     surah: 10, ayah: 15)
        } header: {
            ResourceSectionHeader(String(localized: "WHERE THE MUṢḤAF IS DIFFERENT"), icon: "book.closed")
        } footer: {
            Text("The muṣḥaf keeps the letters of the copies ʿUthmān sent out, and the spelling rules were settled after it. So some of its words follow those copies and not the rule.")
        }
    }

    // MARK: More

    private var moreSection: some View {
        Section {
            #if os(iOS)
            NavigationLink(destination: LazyDestination { WaawChangesView() }) {
                Label("When a Wāw Changes", systemImage: "book")
                    .font(.prose)
                    .foregroundColor(settings.accentColor.color)
            }
            #endif
            NavigationLink(destination: LazyDestination { HamzatulWaslView() }) {
                Label("Hamzatul WaSl", systemImage: "book")
                    .font(.prose)
                    .foregroundColor(settings.accentColor.color)
            }
            NavigationLink(destination: LazyDestination { SmallLettersView() }) {
                Label("Small Letters", systemImage: "book")
                    .font(.prose)
                    .foregroundColor(settings.accentColor.color)
            }
        } header: {
            ResourceSectionHeader(String(localized: "SEE ALSO"), icon: "link")
        }
    }

    /// A Quran word in the Uthmani hand, said by the reciter.
    private func quranRow(_ arabic: String, reading: String, note: String, surah: Int, ayah: Int) -> some View {
        ArabicExampleRow(arabic: arabic, transliteration: reading, note: note,
                         fontName: Settings.hafsUthmaniFontName,
                         recited: RecitedPlace(surah: surah, ayah: ayah, words: arabic))
    }
}

/// How many times the Hafs text writes the hamzah each way. A hamzah the mushaf sets under a final yaa
/// (تِلۡقَآيِٕ) or a final waaw counts on that letter, so the line's are the ones with no letter at all.
/// Generated by Scripts/count_quran_letters.py; `ArabicSpellingPagesTests` counts the bundled text again.
enum HamzaCount {
    static let onAlif = 9177
    static let underAlif = 5088
    static let onWaaw = 706
    static let onYaa = 921
    static let alone = 2783
    static let onLine = 495
    static let total = onAlif + underAlif + onWaaw + onYaa + alone + onLine
}

/// The way in to `HamzaSeatsView` from the hamzah's own letter pages: a List row of its own.
struct HamzaSeatsLink: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    var body: some View {
        NavigationLink(destination: LazyDestination { HamzaSeatsView() }) {
            Label("Seats of the Hamzah", systemImage: "book")
                .font(.prose)
                .foregroundColor(settings.accentColor.color)
        }
    }
}

// MARK: - A letter or a mark in a tile

/// One Arabic letter large over what it says, for a row of two to three beside each other: the hamzah's seats,
/// the vowels that choose them, the places of the wasl dot. Give it to a `SummaryTileGrid`: it fills its cell,
/// so the tiles of a row are one height whatever their words.
struct ArabicMarkTile: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared

    /// Drawn in the Uthmani hand, whose hamzahs and dots are what these tiles compare.
    let glyph: String
    let title: String
    let caption: String
    /// A word that has it, in `exampleFont`, and how it is read.
    var example: String? = nil
    var exampleFont = Settings.hafsUthmaniFontName
    var reading: String? = nil

    var body: some View {
        VStack(spacing: 3) {
            Text(glyph)
                .font(Font.arabic(Settings.hafsUthmaniFontName, size: WatchMetric.pick(34, watch: 24), relativeTo: .largeTitle))
                .arabicFontDesign(custom: true)
                .foregroundColor(settings.accentColor.color)
                .frame(minHeight: WatchMetric.pick(60, watch: 42))

            Text(title)
                .font(WatchMetric.pick(Font.subheadline, watch: Font.caption2).weight(.semibold))
                .multilineTextAlignment(.center)

            if !settings.hideEnglishInArabicLetters {
                Text(caption)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }

            if let example {
                Text(example)
                    .font(Font.arabic(exampleFont, size: WatchMetric.pick(22, watch: 16), relativeTo: .title3))
                    .arabicFontDesign(custom: true)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)

                if let reading, !settings.hideEnglishInArabicLetters {
                    Text(marked: reading)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.vertical, 8)
        .padding(.horizontal, WatchMetric.pick(6, watch: 2))
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(settings.accentColor.color.opacity(0.08))
        )
        .accessibilityElement(children: .combine)
    }
}
