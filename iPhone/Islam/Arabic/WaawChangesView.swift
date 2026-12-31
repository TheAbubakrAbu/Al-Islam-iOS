import SwiftUI

// MARK: - When a Waaw Changes

/// Two words Abu asked about in one breath (2026-12-29: "Explain why for qaffayna and salaah the waw is
/// replaced with yaa or alif"), because they look like one question and are two. In qaffayna the waaw of the
/// root became a yaa in the mouth and on the page, by a rule of the verb; in as-salah it is still on the page
/// and read as a long "aa", by the mushaf's spelling. The page opens on the two side by side and then takes
/// each in turn.
///
/// The verb rule is Ibn `Aqil's on the Alfiyyah and al-Hamalawi's in Shadha al-`Arf, and three tafsirs say it
/// of qaffayna by name (as-Samin al-Halabi, Abu Hayyan, al-`Ukbari). The spelling's two reasons are ad-Dani's
/// chapter heading in al-Muqni`; as-Suyuti gives the first. Every Quran word and count is the Hafs text's
/// (cut and counted by a script), drawn in the Uthmani hand. Phone and watch.
struct WaawChangesView: View {
    /// Apple Music-style bar minimization: true while scrolling down.
    @State private var barsCollapsed = false
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    /// The tile's specimen: a waaw under the small alif that says "read me as a long aa".
    static let specimen = "\u{0648}\u{0670}"

    var body: some View {
        List {
            Group {
                heroSection
                qaffaynaSection
                verbsSection
                salahSection
                spellingSection
                moreSection
            }
            .themedListRowBackground()
        }
        .selectableArticleList()
        .navigationTitle("When a Wāw Changes")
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
        .pageBarShare(.arabicTopic("waawChanges"))
        #endif
    }

    // MARK: The two side by side

    private var heroSection: some View {
        Section {
            ArticleLead(String(localized: "Both of these words come from a root that ends in a wāw, but two different things happen to it. In one the sound changed. In the other only the spelling looks different."))

            ArticleVersus(
                .init(String(localized: "The sound changed"), arabic: "\u{0642}\u{064E}\u{0641}\u{0651}\u{064E}\u{064A}\u{06E1}\u{0646}\u{064E}\u{0627}",
                      caption: String(localized: "qaffaynā: the wāw became a yāʾ. You write a yāʾ and say a yāʾ.")),
                .init(String(localized: "Only the spelling"), arabic: "\u{0671}\u{0644}\u{0635}\u{0651}\u{064E}\u{0644}\u{064E}\u{0648}\u{0670}\u{0629}\u{064E}",
                      caption: String(localized: "aṣ-ṣalāta: the wāw is still written, but you read a long ā."))
            )
        }
    }

    // MARK: Qaffayna

    private var qaffaynaSection: some View {
        Section {
            WaawBecomesYaa()

            Text("A wāw that ends a verb of four letters or more, after a fatḥah, becomes a yāʾ.")
                .font(.prose)

            quranRow("\u{0648}\u{064E}\u{0642}\u{064E}\u{0641}\u{0651}\u{064E}\u{064A}\u{06E1}\u{0646}\u{064E}\u{0627}", reading: "wa-qaffaynā",
                     note: String(localized: "And We sent one after another (2:87)"),
                     surah: 2, ayah: 87)
        } header: {
            ResourceSectionHeader(String(localized: "WHY QAFFAYNĀ HAS A YĀʾ"), icon: "arrow.triangle.2.circlepath")
        } footer: {
            Text("The present tense is the reason. It is yuqaffī, with a kasrah before the last letter, and after a kasrah a wāw turns into a yāʾ. The past then follows the present.")
        }
    }

    // MARK: More verbs

    private var verbsSection: some View {
        Section {
            quranRow("\u{0623}\u{064E}\u{0639}\u{06E1}\u{0637}\u{064E}\u{064A}\u{06E1}\u{0646}\u{064E}\u{0670}\u{0643}\u{064E}", reading: "aʿṭaynāka",
                     note: String(localized: "We have given you (108:1): from ʿ-ṭ-w, and it was aʿṭawnāka"),
                     surah: 108, ayah: 1)
            quranRow("\u{0671}\u{0635}\u{06E1}\u{0637}\u{064E}\u{0641}\u{064E}\u{064A}\u{06E1}\u{0646}\u{064E}\u{0670}\u{0647}\u{064F}", reading: "iṣṭafaynāhu",
                     note: String(localized: "We chose him (2:130): from ṣ-f-w"),
                     surah: 2, ayah: 130)
            quranRow("\u{0671}\u{0633}\u{06E1}\u{062A}\u{064E}\u{0639}\u{06E1}\u{0644}\u{064E}\u{0649}\u{0670}", reading: "istaʿlā",
                     note: String(localized: "He came out on top (20:64): from ʿ-l-w. At the end of a word this yāʾ is written ى and read ā"),
                     surah: 20, ayah: 64)
            quranRow("\u{0635}\u{064E}\u{0644}\u{0651}\u{064E}\u{0649}\u{0670}", reading: "ṣallā",
                     note: String(localized: "He prayed (75:31): the root of aṣ-ṣalāh itself, ṣ-l-w"),
                     surah: 75, ayah: 31)
            quranRow("\u{062F}\u{064E}\u{0639}\u{064E}\u{0627}", reading: "daʿā",
                     note: String(localized: "He called on (3:38): only three letters, d-ʿ-w, so an alif"),
                     surah: 3, ayah: 38)
            quranRow("\u{064A}\u{064E}\u{062F}\u{06E1}\u{0639}\u{064F}\u{0648}\u{0627}\u{0652}", reading: "yadʿū",
                     note: String(localized: "He calls on (22:12): the same verb after a ḍammah, so the wāw is there"),
                     surah: 22, ayah: 12)
        } header: {
            ResourceSectionHeader(String(localized: "THE SAME RULE IN OTHER VERBS"), icon: "list.bullet")
        } footer: {
            Text("With only three letters the wāw becomes an alif. After a ḍammah it stays a wāw.")
        }
    }

    // MARK: As-salah

    private var salahSection: some View {
        Section {
            Text("The small alif over the wāw is the sign: read a long ā, not a wāw. The books on the muṣḥaf's spelling give two reasons for writing it this way.")
                .font(.prose)

            VStack(alignment: .leading, spacing: 6) {
                ArticleBullet(String(localized: "- **To show the root**: ṣalāh is from ṣ-l-w. The plural says the wāw aloud, ṣalawāt."))
                ArticleBullet(String(localized: "- **To show a fuller ā** (tafkhīm): some Arabs said this ā deeper, leaning toward a wāw. The Quran is not recited that way, and the ā is an ordinary one."))
            }
            .font(.prose)

            quranRow("\u{0671}\u{0644}\u{0635}\u{0651}\u{064E}\u{0644}\u{064E}\u{0648}\u{064E}\u{0670}\u{062A}\u{0650}", reading: "aṣ-ṣalawāti",
                     note: String(localized: "The prayers (2:238): the plural, with its wāw read"),
                     surah: 2, ayah: 238)
            quranRow("\u{0635}\u{064E}\u{0644}\u{064E}\u{0627}\u{062A}\u{0650}\u{064A}", reading: "ṣalātī",
                     note: String(localized: "My prayer (6:162): with a pronoun joined, a plain alif"),
                     surah: 6, ayah: 162)
        } header: {
            ResourceSectionHeader(String(localized: "WHY AṢ-ṢALĀH HAS A WĀW"), icon: "character.textbox")
        } footer: {
            Text("With a pronoun joined to it the word usually takes a plain alif. Everyday spelling uses the alif always: الصَّلَاة.")
        }
    }

    // MARK: The eight words

    /// The eight words the mushaf spells with a waaw read as a long "aa", with how many times, most first.
    /// `ArabicSpellingPagesTests` counts them again in the bundled text.
    struct SpelledWithWaaw: Identifiable {
        let arabic: String
        let reading: String
        let meaning: String
        let count: Int
        let surah: Int
        let ayah: Int
        var id: String { reading }
    }

    static let spelledWithWaaw: [SpelledWithWaaw] = [
        SpelledWithWaaw(arabic: "\u{0671}\u{0644}\u{06E1}\u{062D}\u{064E}\u{064A}\u{064E}\u{0648}\u{0670}\u{0629}\u{0650}", reading: "al-ḥayāh",
                        meaning: String(localized: "Life"), count: 71, surah: 2, ayah: 85),
        SpelledWithWaaw(arabic: "\u{0671}\u{0644}\u{0635}\u{0651}\u{064E}\u{0644}\u{064E}\u{0648}\u{0670}\u{0629}\u{064E}", reading: "aṣ-ṣalāh",
                        meaning: String(localized: "The prayer"), count: 69, surah: 2, ayah: 3),
        SpelledWithWaaw(arabic: "\u{0671}\u{0644}\u{0632}\u{0651}\u{064E}\u{0643}\u{064E}\u{0648}\u{0670}\u{0629}\u{064E}", reading: "az-zakāh",
                        meaning: String(localized: "Zakāh"), count: 32, surah: 2, ayah: 43),
        SpelledWithWaaw(arabic: "\u{0671}\u{0644}\u{0631}\u{0651}\u{0650}\u{0628}\u{064E}\u{0648}\u{0670}\u{0627}\u{0652}", reading: "ar-ribā",
                        meaning: String(localized: "Interest"), count: 7, surah: 2, ayah: 275),
        SpelledWithWaaw(arabic: "\u{0628}\u{0650}\u{0671}\u{0644}\u{06E1}\u{063A}\u{064E}\u{062F}\u{064E}\u{0648}\u{0670}\u{0629}\u{0650}", reading: "bi-l-ghadāh",
                        meaning: String(localized: "In the morning"), count: 2, surah: 6, ayah: 52),
        SpelledWithWaaw(arabic: "\u{0643}\u{064E}\u{0645}\u{0650}\u{0634}\u{06E1}\u{0643}\u{064E}\u{0648}\u{0670}\u{0629}\u{0656}", reading: "ka-mishkāh",
                        meaning: String(localized: "Like a niche"), count: 1, surah: 24, ayah: 35),
        SpelledWithWaaw(arabic: "\u{0671}\u{0644}\u{0646}\u{0651}\u{064E}\u{062C}\u{064E}\u{0648}\u{0670}\u{0629}\u{0650}", reading: "an-najāh",
                        meaning: String(localized: "Safety"), count: 1, surah: 40, ayah: 41),
        SpelledWithWaaw(arabic: "\u{0648}\u{064E}\u{0645}\u{064E}\u{0646}\u{064E}\u{0648}\u{0670}\u{0629}\u{064E}", reading: "wa-manāh",
                        meaning: String(localized: "And Manāh, an idol"), count: 1, surah: 53, ayah: 20),
    ]

    private var spellingSection: some View {
        Section {
            #if os(iOS)
            DataChartBlock(title: String(localized: "How Often Each Is Spelled This Way")) {
                DataRowChart(bars: Self.spelledWithWaaw.map {
                    DataBar(label: $0.reading, value: Double($0.count), spoken: "\($0.count.formatted()), \($0.meaning)")
                })
            }
            .padding(.vertical, 4)
            #endif
            ForEach(Self.spelledWithWaaw) { word in
                #if os(iOS)
                let note = "\(word.meaning) (\(word.surah):\(word.ayah))".localizedDigits
                #else
                let note = String(localized: "\(word.meaning) (\(word.surah):\(word.ayah)): \(word.count) in the Quran")
                #endif
                quranRow(word.arabic, reading: word.reading, note: note, surah: word.surah, ayah: word.ayah)
            }
        } header: {
            ResourceSectionHeader(String(localized: "THE EIGHT WORDS WRITTEN THIS WAY"), icon: "square.grid.2x2")
        } footer: {
            Text("The rule for the verbs is in Ibn ʿAqīl's commentary on the Alfiyyah, and as-Samīn al-Ḥalabī says it of qaffaynā. The spelling is from ad-Dānī's al-Muqniʿ and as-Suyūṭī's al-Itqān.")
        }
    }

    // MARK: More

    private var moreSection: some View {
        Section {
            NavigationLink(destination: LazyDestination { ArabicGrammarTopic.weakVerbs.pagedDestination }) {
                Label("Weak Verbs", systemImage: "book")
                    .font(.prose)
                    .foregroundColor(settings.accentColor.color)
            }
            MaqsurahOrYaaLink()
            HamzaSeatsLink()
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

/// The word on its way from the root to the page, one line a step, with the letter that changes lit in each.
private struct WaawBecomesYaa: View {
    private let settings = Settings.shared

    private struct Step { let before: String; let letter: String; var after = ""; let reading: String; let says: String }

    private static let steps = [
        Step(before: "\u{0642} \u{0641} ", letter: "\u{0648}", reading: "q-f-w",
             says: String(localized: "The root: to walk behind someone")),
        Step(before: "\u{064A}\u{064E}\u{0642}\u{06E1}\u{0641}\u{064F}", letter: "\u{0648}", reading: "yaqfū",
             says: String(localized: "The present tense: you hear the wāw")),
        Step(before: "\u{0642}\u{064E}\u{0641}\u{0651}\u{064E}", letter: "\u{0648}\u{06E1}", after: "\u{0646}\u{064E}\u{0627}", reading: "qaffawnā",
             says: String(localized: "Doubling the fāʾ makes a new verb, to send one after another, and the wāw is now the fourth letter")),
        Step(before: "\u{0642}\u{064E}\u{0641}\u{0651}\u{064E}", letter: "\u{064A}\u{06E1}", after: "\u{0646}\u{064E}\u{0627}", reading: "qaffaynā",
             says: String(localized: "The word the Quran has: the wāw is a yāʾ")),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Self.steps.indices, id: \.self) { index in
                let step = Self.steps[index], isLast = index == Self.steps.count - 1
                HStack(spacing: 12) {
                    (Text(step.before) + Text(step.letter).foregroundColor(settings.accentColor.color) + Text(step.after))
                        .font(Font.arabic(Settings.hafsUthmaniFontName, size: WatchMetric.pick(28, watch: 18), relativeTo: .title2))
                        .arabicFontDesign(custom: true)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .frame(width: WatchMetric.pick(104, watch: 62), height: WatchMetric.pick(58, watch: 38))
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(settings.accentColor.color.opacity(isLast ? 0.2 : 0.08)))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(marked: step.reading)
                            .font(.subheadline.weight(.semibold))
                        Text(step.says)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                if !isLast {
                    Image(systemName: "arrow.down")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.secondary)
                        .frame(width: WatchMetric.pick(104, watch: 62))
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

/// The way in to `WaawChangesView` from the waaw's own letter page: a List row of its own.
struct WaawChangesLink: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    var body: some View {
        NavigationLink(destination: LazyDestination { WaawChangesView() }) {
            Label("When a Wāw Changes", systemImage: "book")
                .font(.prose)
                .foregroundColor(settings.accentColor.color)
        }
    }
}
