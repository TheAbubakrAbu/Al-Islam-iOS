import SwiftUI

// MARK: - Small Letters

/// The little letters the mushaf writes on, over or beside its letters, in one place (Abu, 2026-12-25:
/// "add one section for letter on letters at least for hafs an assim about how either is allowed ... like
/// musaytiruun Surah tur ... and maybe even special things ... like Hamzatul wasl and alif sagheera like
/// what is that"). Each of them already had a home: the dagger alif and the small waaw and yaa on the
/// Tashkeel table, the small seen on Special Rules, the small saad on Hamzatul WaSl, the stop letters on
/// Quran Signs. Nothing said they are one idea: the skeleton of letters is never added to, so whatever
/// else is read is written small.
///
/// In the order a reader needs: a letter read that the skeleton leaves out; a letter read as another,
/// with the one word Hafs reads either way; the same small letters used as signs; where the marks
/// themselves came from; the hamza with no seat; and the Maghribi prints. Hafs throughout: how the other
/// riwayahs read the four saad words is the Qiraah Comparison's, opened from here, never typed here.
///
/// Every Quran word is the Hafs text's own letters at the reference given (cut from
/// Quran-Tajweed-Engine/sources/Quran.json by a script, 2026-12-25), drawn in the Uthmani hand. Phone
/// and watch; the watch leaves out the doors to phone-only pages.
struct SmallLettersView: View {
    /// Apple Music-style bar minimization: true while scrolling down.
    @State private var barsCollapsed = false
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    /// The link label's specimen: a saad under its small seen.
    static let specimen = "\u{0635}\u{06DC}"

    private func uthmani(_ base: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        Font.arabic(Settings.hafsUthmaniFontName, size: base, relativeTo: style)
    }

    var body: some View {
        List {
            Group {
                heroSection
                leftOutSection
                readAsAnotherSection
                signsSection
                marksSection
                noSeatSection
                maghribiSection
            }
            .themedListRowBackground()
        }
        .selectableArticleList()
        .navigationTitle("Small Letters")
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
        .pageBarShare(.arabicTopic("smallLetters"))
        #endif
    }

    // MARK: The idea

    private var heroSection: some View {
        Section {
            VStack(spacing: 4) {
                Text(Self.specimen)
                    .font(uthmani(64, relativeTo: .largeTitle))
                    .arabicFontDesign(custom: true)
                    .arabicLetterTypeFloor(steps: settings.arabicLetterSizeIndex)
                    .foregroundColor(settings.accentColor.color)
                    .frame(height: 96)

                Text(verbatim: "\u{0671}\u{0644}\u{06E1}\u{062D}\u{064F}\u{0631}\u{064F}\u{0648}\u{0641}\u{064F} \u{0671}\u{0644}\u{0635}\u{0651}\u{064E}\u{063A}\u{0650}\u{064A}\u{0631}\u{064E}\u{0629}\u{064F}")
                    .font(uthmani(24, relativeTo: .title2))
                    .arabicFontDesign(custom: true)

                if !settings.hideEnglishInArabicLetters {
                    Text("al-ḥurūf aṣ-ṣaghīrah, \u{201C}the small letters\u{201D}")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)

            ArticleLead(String(localized: "The letters of the muṣḥaf were fixed in the copies ʿUthmān sent out, and nothing is added to them. So where a letter is read that those letters do not write, or a letter is read as another, the muṣḥaf says so with a small letter on it or beside it."))
        }
    }

    // MARK: A letter the writing leaves out

    private var leftOutSection: some View {
        Section {
            quranRow("\u{0671}\u{0644}\u{0631}\u{0651}\u{064E}\u{062D}\u{06E1}\u{0645}\u{064E}\u{0670}\u{0646}\u{0650}", reading: "ar-raḥmāni",
                     note: String(localized: "The Most Merciful (1:3): a small alif after the mīm, read as a long \u{201C}ā\u{201D}"),
                     surah: 1, ayah: 3)
            quranRow("\u{062F}\u{064E}\u{0627}\u{0648}\u{064F}\u{06E5}\u{062F}\u{064F}", reading: "dāwūdu",
                     note: String(localized: "Dāwūd (2:251): one wāw is written and two are read, so the second is small"),
                     surah: 2, ayah: 251)
            quranRow("\u{064A}\u{064F}\u{062D}\u{06E1}\u{064A}\u{0650}\u{06E6}", reading: "yuḥyī",
                     note: String(localized: "He gives life (2:258): one yāʾ is written and two are read"),
                     surah: 2, ayah: 258)
            quranRow("\u{0625}\u{0650}\u{0628}\u{06E1}\u{0631}\u{064E}\u{0670}\u{0647}\u{0650}\u{0640}\u{06E7}\u{0645}\u{064E}", reading: "ibrāhīma",
                     note: String(localized: "Ibrāhīm (2:258): in al-Baqarah the name is written with no yāʾ, so a small one rides over the line"),
                     surah: 2, ayah: 258)
            quranRow("\u{0646}\u{064F}\u{0640}\u{06E8}\u{062C}\u{0650}\u{064A}", reading: "nunjī",
                     note: String(localized: "We save (21:88): one nūn is written and two are read"),
                     surah: 21, ayah: 88)

            Text("A small letter of this kind is read exactly as the full letter would be. The small alif is the one called alif ṣaghīrah, or the dagger alif.")
                .font(.prose)
        } header: {
            ResourceSectionHeader(String(localized: "A LETTER THE WRITING LEAVES OUT"), icon: "plus.circle")
        } footer: {
            Text("On a pronoun, as in \u{0644}\u{064E}\u{0647}\u{064F}\u{06E5} and \u{0628}\u{0650}\u{0647}\u{0650}\u{06E6}, the small wāw or yāʾ is the long vowel that carries it into the next word. Stop on the word and it is dropped.")
        }
    }

    // MARK: A letter read as another

    private var readAsAnotherSection: some View {
        Section {
            quranRow("\u{0648}\u{064E}\u{064A}\u{064E}\u{0628}\u{06E1}\u{0635}\u{06DC}\u{064F}\u{0637}\u{064F}", reading: "wa-yabsuṭu",
                     note: String(localized: "And He gives in plenty (2:245): a small sīn over the ṣād, so Ḥafṣ reads a sīn"),
                     surah: 2, ayah: 245)
            quranRow("\u{0628}\u{064E}\u{0635}\u{06DC}\u{06E1}\u{0637}\u{064E}\u{0629}\u{0657}", reading: "basṭatan",
                     note: String(localized: "In stature (7:69): the same, a sīn"),
                     surah: 7, ayah: 69)
            quranRow("\u{0671}\u{0644}\u{06E1}\u{0645}\u{064F}\u{0635}\u{06DC}\u{064E}\u{064A}\u{06E1}\u{0637}\u{0650}\u{0631}\u{064F}\u{0648}\u{0646}\u{064E}", reading: "al-muṣayṭirūn, al-musayṭirūn",
                     note: String(localized: "The ones in control (52:37): either is read. The ṣād is the better known way for Ḥafṣ, and the sīn is sound too"),
                     surah: 52, ayah: 37)
            quranRow("\u{0628}\u{0650}\u{0645}\u{064F}\u{0635}\u{064E}\u{064A}\u{06E1}\u{0637}\u{0650}\u{0631}\u{064D}", reading: "bi-muṣayṭirin",
                     note: String(localized: "A controller (88:22): no small sīn, so a ṣād only"),
                     surah: 88, ayah: 22)
            quranRow("\u{0645}\u{0650}\u{0646}\u{06E2} \u{0628}\u{064E}\u{0639}\u{06E1}\u{062F}\u{0650}", reading: "mim baʿdi",
                     note: String(localized: "After (2:27): a small mīm over the nūn. Before a bāʾ the nūn turns into a mīm, held through the nose"),
                     surah: 2, ayah: 27)

            VStack(alignment: .leading, spacing: 6) {
                ArticleBullet(String(localized: "- **Over the ṣād**: read a sīn."))
                ArticleBullet(String(localized: "- **Under the ṣād**: read either, the ṣād first. The Madinah muṣḥaf prints it this way in one word only, al-muṣayṭirūn; this app draws that small sīn above."))
                ArticleBullet(String(localized: "- **No small sīn**: read the ṣād that is written."))
            }
            .font(.prose)

            #if os(iOS)
            NavigationLink(destination: LazyDestination { SpecialRuleView(rule: .saadOrSeen) }) {
                Label("Saad or Seen", systemImage: "book")
                    .font(.prose)
                    .foregroundColor(settings.accentColor.color)
            }

            #if HAS_QURAN
            // The other riwayahs' readings of the word are the comparison's own, read off their texts.
            Button {
                settings.hapticFeedback()
                AppLinkRouter.open(.qiraah(surah: 52, ayah: 37))
            } label: {
                Label("52:37 in Every Riwāyah", systemImage: "rectangle.on.rectangle")
                    .font(.prose)
                    .foregroundColor(settings.accentColor.color)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            #endif
            #endif
        } header: {
            ResourceSectionHeader(String(localized: "A LETTER READ AS ANOTHER"), icon: "arrow.left.arrow.right")
        } footer: {
            Text("In the reader, tap any of these words to see the same note where it is recited.")
        }
    }

    // MARK: The same letters as signs

    private var signsSection: some View {
        Section {
            quranRow("\u{0645}\u{064E}\u{0646}\u{06E1}\u{06DC} \u{0631}\u{064E}\u{0627}\u{0642}\u{0656}", reading: "man, rāq",
                     note: String(localized: "Who will cure? (75:27): a small sīn at the end of a word is a sakt, a moment of silence with no breath"),
                     surah: 75, ayah: 27)
            quranRow("\u{0671}\u{0644}\u{06E1}\u{062D}\u{064E}\u{0645}\u{06E1}\u{062F}\u{064F}", reading: "al-ḥamdu",
                     note: String(localized: "All praise (1:2): the small ṣād on the alif is hamzat al-waṣl, said only when you start on the word"),
                     surah: 1, ayah: 2)

            Text("The small letters that stand above the line between two words, such as \u{0645}\u{0640} and \u{0644}\u{0627} and \u{062C}, are stop signs. They are never read.")
                .font(.prose)

            NavigationLink(destination: LazyDestination { HamzatulWaslView() }) {
                Label("Hamzatul WaSl", systemImage: "book")
                    .font(.prose)
                    .foregroundColor(settings.accentColor.color)
            }
            NavigationLink(destination: LazyDestination { QuranSignsView() }) {
                Label("Quran Signs", systemImage: "book")
                    .font(.prose)
                    .foregroundColor(settings.accentColor.color)
            }
        } header: {
            ResourceSectionHeader(String(localized: "NOT A LETTER TO READ"), icon: "pause.circle")
        }
    }

    // MARK: Where the marks came from

    private var marksSection: some View {
        Section {
            ForEach(Self.origins) { origin in
                originRow(origin)
            }
        } header: {
            ResourceSectionHeader(String(localized: "EVERY MARK BEGAN AS A LETTER"), icon: "character.textbox")
        } footer: {
            Text("Each short vowel is its long vowel drawn small.") + Text(verbatim: " ") + Text("These shapes are credited to al-Khalīl ibn Aḥmad, who died about 170 AH (786 CE). Before him the vowels were coloured dots, the work of Abū al-Aswad ad-Duʾalī.")
        }
    }

    // MARK: A hamza with no seat

    private var noSeatSection: some View {
        Section {
            quranRow("\u{0671}\u{0644}\u{0651}\u{064E}\u{0670}\u{0653}\u{0640}\u{0654}\u{0650}\u{064A}", reading: "allāʾī",
                     note: String(localized: "Those women who (33:4): the hamzah sits on the line between the lām and the yāʾ"),
                     surah: 33, ayah: 4)
            quranRow("\u{0634}\u{064E}\u{064A}\u{06E1}\u{0640}\u{0654}\u{0657}\u{0627}", reading: "shayʾan",
                     note: String(localized: "A thing (2:48)"),
                     surah: 2, ayah: 48)
            quranRow("\u{0645}\u{064E}\u{0633}\u{06E1}\u{0640}\u{0654}\u{064F}\u{0648}\u{0644}\u{0657}\u{0627}", reading: "masʾūlan",
                     note: String(localized: "Asked about (17:34)"),
                     surah: 17, ayah: 34)

            Text("The hamzah is one more sign added to the old letters. Where they give it an alif, a wāw or a yāʾ to sit on, it sits there. Where they give it none, the muṣḥaf draws it on the line by itself, on a short stretch, so that no letter is added.")
                .font(.prose)
        } header: {
            ResourceSectionHeader(String(localized: "A HAMZAH WITH NO SEAT"), icon: "arrow.down.to.line")
        }
    }

    // MARK: Other mushafs

    private var maghribiSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                ArticleBullet(String(localized: "- **Hamzat al-waṣl**: the muṣḥafs of Warsh and Qālūn in the Maghribī hand mark it with a dot in place of the small ṣād. Where the dot sits is the vowel to start on: above for \u{201C}a\u{201D}, below for \u{201C}i\u{201D}, in front for \u{201C}u\u{201D}."))
                ArticleBullet(String(localized: "- **Fāʾ and qāf**: the Maghribī hand writes fāʾ with its dot underneath, and qāf with one dot on top."))
            }
            .font(.prose)
        } header: {
            ResourceSectionHeader(String(localized: "IN A MAGHRIBĪ MUṢḤAF"), icon: "globe")
        } footer: {
            Text("This app can draw hamzat al-waṣl either way: Quran Settings → Arabic Text → More Options → Hamzat al-Waṣl.")
        }
    }

    /// A mark and the letter it was drawn from.
    private struct Origin: Identifiable {
        let letter: String
        let mark: String
        let name: String
        let from: String
        var id: String { mark }
    }

    private static let origins = [
        Origin(letter: "\u{0627}", mark: "\u{0640}\u{064E}", name: String(localized: "Fatḥah"), from: String(localized: "A small alif laid on its side")),
        Origin(letter: "\u{064A}", mark: "\u{0640}\u{0650}", name: String(localized: "Kasrah"), from: String(localized: "A small yāʾ worn down to a stroke")),
        Origin(letter: "\u{0648}", mark: "\u{0640}\u{064F}", name: String(localized: "Ḍammah"), from: String(localized: "A small wāw")),
        Origin(letter: "\u{0634}", mark: "\u{0640}\u{0651}", name: String(localized: "Shaddah"), from: String(localized: "The head of a shīn, from shadīd, strong")),
        Origin(letter: "\u{062E}", mark: "\u{0640}\u{06E1}", name: String(localized: "Sukūn in the muṣḥaf"), from: String(localized: "The head of a khāʾ with no dot, from khafīf, light")),
        Origin(letter: "\u{0639}", mark: "\u{0621}", name: String(localized: "Hamza"), from: String(localized: "The head of an ʿayn, a throat letter made close to it")),
        Origin(letter: "\u{0635}", mark: "\u{0671}", name: String(localized: "Hamzat al-waṣl"), from: String(localized: "The head of a ṣād, from ṣilah, joining")),
    ]

    private func originRow(_ origin: Origin) -> some View {
        HStack(spacing: WatchMetric.pick(14, watch: 8)) {
            HStack(spacing: WatchMetric.pick(8, watch: 3)) {
                // The mushaf's own face draws a yaa standing alone with no dots; this one keeps them.
                Text(origin.letter)
                    .font(Font.arabic(Settings.drawableArabicFontName(Settings.hafsUthmaniProseFontName), size: WatchMetric.pick(26, watch: 17), relativeTo: .title2))
                    .foregroundColor(.secondary)
                Image(systemName: "arrow.forward")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.secondary)
                Text(origin.mark)
                    .font(uthmani(WatchMetric.pick(30, watch: 19), relativeTo: .title2))
                    .foregroundColor(settings.accentColor.color)
            }
            .arabicFontDesign(custom: true)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(width: WatchMetric.pick(108, watch: 66), height: WatchMetric.pick(56, watch: 38))
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(settings.accentColor.color.opacity(0.08)))
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text(origin.name)
                    .font(.subheadline.weight(.semibold))
                Text(origin.from)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    /// A Quran word or phrase in the Uthmani hand, said by the reciter.
    private func quranRow(_ arabic: String, reading: String, note: String, surah: Int, ayah: Int) -> some View {
        ArabicExampleRow(arabic: arabic, transliteration: reading, note: note,
                         fontName: Settings.hafsUthmaniFontName,
                         recited: RecitedPlace(surah: surah, ayah: ayah, words: arabic))
    }
}
