import SwiftUI

// MARK: - Hamzatul waSl

/// ٱ, the hamza that is said only at a start, with drills (Abu, 2026-10-27: "have a whole hamzatul
/// wasl section in Arabic alphabet with exercises especially tanween then hamzatul wasl how you have
/// to say in"). A section of its own on the alphabet, after LETTER SHAPES: this page and its three
/// drills, one link per row.
///
/// What it teaches, in the order a reader meets it: the two hamzas; which vowel to START on (the
/// article takes a fatha, nouns a kasra, verbs follow their third letter, five verbs only look like
/// a damma); that reading ON drops it; and what the word before does when it has no vowel of its own
/// to carry you in. A long vowel shortens and a sukoon takes a vowel, both printed or plain to see in
/// the mushaf. A TANWEEN is the one the mushaf does not write out: its noon takes a kasra and joins
/// on (نُوحٌ ٱبۡنَهُۥ, "nooHuni bnahu"), so it gets a section and a drill of its own.
///
/// Every Quran word and phrase is the Hafs text's own spelling at the reference given (checked
/// against Quran-Tajweed-Engine/sources/Quran.json, 2026-10-27; the 46 tanween-before-waSl junctures
/// inside an ayah were listed from it, and the examples come from them), drawn in the Uthmani hand.
/// The "said as" lines are NOT mushaf spellings: they write out what is heard, as the Tajweed topic's
/// بِغُلَٰمِنِ سۡمُهُۥ does, and the voice reads those respellings, because read as printed it says the
/// hamza the rule drops. Since 2026-11-08 (Abu: "break down tanween and hamzatul wasl more ... be
/// clear give examples") every phrase row shows what is heard, a selected row opens the ladder from the
/// printed phrase to the said one (`Phrase.steps`, derived from `saidAs`), a tanween row adds the contrast
/// with a plain vowel (نُوحُ بۡنَهُۥ), the tanween section opens on كِتَابٌ = كِتَابُنۡ, and the drills'
/// choices carry the Arabic of each reading (`Phrase.wrongArabic`).
///
/// What is heard stays TWO words, نُوحُنِ بۡنَهُۥ and فِ لۡأَرۡضِ, the alif gone and the space kept (Abu,
/// 2026-12-29: "instead of writing it as one word nuh ibnuh write it as two like how simple mode does it").
/// From 11-08 until then the space was closed too, and the two words could no longer be told apart.
///
/// Hafs throughout. Some readers give that noon a damma before a verb that starts on a damma (see
/// `wasl-sign-notation-setting`); Hafs always says the kasra, and the drill asks about it once
/// (خَبِيثَةٍ ٱجۡتُثَّتۡ, 14:26).
struct HamzatulWaslView: View {
    /// Apple Music-style bar minimization: true while scrolling down.
    @State private var barsCollapsed = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    /// The link label's specimen.
    static let specimen = "ٱ"

    /// A section to open at, "sukoon" or "tanween", for a door that is about one of them.
    private let opensAt: String?
    @Environment(\.pageOpening) private var pageOpening

    init() { opensAt = nil }
    init(opensAt: String) { self.opensAt = opensAt }

    private func uthmani(_ base: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        Font.arabic(Settings.hafsUthmaniFontName, size: base, relativeTo: style)
    }

    var body: some View {
        ScrollViewReader { proxy in
        List {
            Group {
                letterSection
                twoHamzasSection
                startAndStopSection
                startSection
                nounSection
                verbSection
                exceptionSection
                dotSection
                raaSection
                readOnSection
                longVowelSection
                sukoonSection
                tanweenSection
                tanweenRowsSection
                #if os(iOS)
                practiceSection
                moreSection
                #endif
            }
            .themedListRowBackground()
        }
        .selectableArticleList()
        .navigationTitle("Hamzatul WaSl")
        .onDisappear {
            ArabicSpeech.shared.stop()
            ArabicPracticeSelection.shared.clear()
        }
        .onAppear {
            guard let opensAt else { return }
            // Twice: the rows above it have only guessed heights the first time.
            func land() { proxy.scrollTo("waslSection_" + opensAt, anchor: UnitPoint(x: 0.5, y: 0.12)) }
            pageOpening.whenBuilt {
                land()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { land() }
            }
        }
        #if DEBUG
        // "-waslScrollTo <section>" (dot, raa, readOn, longVowel, sukoon, tanween, tanweenRows: the section ids
        // below) brings a section below the fold into a screenshot, and "-waslSelect <reference>"
        // ("11:42") selects that phrase's row so its ladder is open. The page cannot be scrolled or
        // tapped from a script.
        .onAppear {
            let arguments = ProcessInfo.processInfo.arguments
            if let idx = arguments.firstIndex(of: "-waslSelect"), arguments.indices.contains(idx + 1) {
                let reference = arguments[idx + 1]
                if let phrase = WaslData.phrases.first(where: { $0.reference == reference }) {
                    // After the alphabet's onDisappear, which clears the shared selection as this
                    // page is pushed over it.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                        ArabicPracticeSelection.shared.toggle("wasl:" + phrase.arabic)
                    }
                }
            }
            if let idx = arguments.firstIndex(of: "-waslScrollTo"), arguments.indices.contains(idx + 1) {
                let target = arguments[idx + 1]
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    withAnimation { proxy.scrollTo("waslSection_" + target, anchor: .top) }
                }
            }
        }
        #endif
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
        .pageBarShare(.arabicTopic("wasl"))
        #endif
        }
    }

    // MARK: The letter

    private var letterSection: some View {
        Section {
            VStack(spacing: 4) {
                Text(Self.specimen)
                    .font(uthmani(64, relativeTo: .largeTitle))
                    .arabicFontDesign(custom: true)
                    .arabicLetterTypeFloor(steps: settings.arabicLetterSizeIndex)
                    .foregroundColor(settings.accentColor.color)
                    .frame(height: 96)

                Text(verbatim: "هَمۡزَةُ ٱلۡوَصۡلِ")
                    .font(uthmani(24, relativeTo: .title2))
                    .arabicFontDesign(custom: true)

                if !settings.hideEnglishInArabicLetters {
                    Text("hamzatul waSl, \u{201C}the joining hamza\u{201D}")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)

            ArticleLead(String(localized: "Hamzatul waSl is a hamza you say only when you START on its word. Read on from the word before and it is silent: the sound before it runs straight into the letter after it."), eyebrow: String(localized: "IN SHORT"))

            Text("The mushaf marks it with a small saad over the alif, ٱ, from صِلَة (\u{201C}joining\u{201D}). It only ever begins a word: the article ٱلۡ, a handful of nouns, and many verbs.")
                .font(.prose)

            // Abu, 2026-11-23: "outside of the Quran hamzatul wasl is generally written with an alif but
            // an alif can never really start at the beginning of the word". The two words are the hadith
            // of intentions' own (Sahih al-Bukhari 1 on the shelf). The same text is on the ٱ letter page.
            Text(String(localized: "Outside the Quran it is generally written as a plain alif, ا, with no mark: the hadith in this app write امْرِئٍ (a man) and الْأَعْمَالُ (the deeds) this way. It is still easy to spot. An alif is a long vowel, and no word can begin on a vowel, so a plain alif can never really start a word: when one does, it is hamzatul waSl. A hamza that is always said is written أ or إ.").shownProseTashkeel)
                .font(.prose)

            Text("Some muṣḥafs, in the Maghribī tradition of Warsh and Qālūn, mark it with a dot instead of the ṣād, and where the dot sits tells you the vowel to start on. That is further down, under Where the Mark Is a Dot.")
                .font(.prose)
        }
    }

    private var twoHamzasSection: some View {
        Section {
            HStack(alignment: .top, spacing: 8) {
                hamzaCard(glyph: "أ إ",
                          name: String(localized: "Hamzatul qaT\u{2019}"),
                          meaning: String(localized: "the cutting hamza"),
                          rule: String(localized: "Always said, at a start or in the middle of reading."),
                          example: "أَنۡعَمۡتَ", reading: "anʿamta (1:7)")
                hamzaCard(glyph: "ٱ",
                          name: String(localized: "Hamzatul waSl"),
                          meaning: String(localized: "the joining hamza"),
                          rule: String(localized: "Said only when you start on its word."),
                          example: "ٱهۡدِنَا", reading: "ihdinā (1:6)")
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 4)

            // The same phrase is a row of AFTER A LONG VOWEL too: its own selection id, so one tap
            // never selects both.
            waslRow(Self.ihdinaSirat, selectionScope: "twoHamzas")
        } header: {
            Text("TWO KINDS OF HAMZA")
        } footer: {
            Text("In ٱهۡدِنَا ٱلصِّرَٰطَ the first hamza is said, because you start on it; the second is silent, because you are reading on into it.")
        }
    }

    /// Why the joining hamza exists at all, as the mirror of a stop (Abu, 2026-12-25: "A beginning letter
    /// starting with a sukoon is like a beginning letter starting with a vowel but the opposite"): speech is
    /// never begun on a sukoon and never stopped on a vowel. Read as that pair; the two cards are one height.
    private var startAndStopSection: some View {
        Section {
            HStack(alignment: .top, spacing: 8) {
                hamzaCard(glyph: "\u{0671}",
                          name: String(localized: "A start needs a vowel"),
                          meaning: String(localized: "never on a sukūn"),
                          rule: String(localized: "A word that opens on a sukūn borrows a vowel to start on: hamzat al-waṣl."),
                          example: "\u{0671}\u{0647}\u{06E1}\u{062F}\u{0650}\u{0646}\u{064E}\u{0627}", reading: "ihdinā (1:6)")
                hamzaCard(glyph: "\u{0640}\u{06E1}",
                          name: String(localized: "A stop needs a sukūn"),
                          meaning: String(localized: "never on a vowel"),
                          rule: String(localized: "A word that ends on a short vowel drops it to stop on."),
                          example: "\u{0646}\u{064E}\u{0633}\u{06E1}\u{062A}\u{064E}\u{0639}\u{0650}\u{064A}\u{0646}\u{064F}", reading: "nastaʿīn (1:5)")
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 4)

            Text("The two are one rule seen from both ends: speech begins moving and ends still. The second letter of ٱهۡدِنَا has a sukūn, so starting on the word needs a vowel in front of it; reading on from the word before brings its own vowel, and the hamzah is not needed.")
                .font(.prose)
        } header: {
            Text("A START AND A STOP ARE OPPOSITES")
        } footer: {
            Text("The rule as it is taught: لَا يُبۡتَدَأُ بِسَاكِنٍ وَلَا يُوقَفُ عَلَى مُتَحَرِّكٍ, \u{201C}no starting on a still letter, no stopping on a moving one.\u{201D}")
        }
    }

    private func hamzaCard(glyph: String, name: String, meaning: String, rule: String, example: String, reading: String) -> some View {
        VStack(spacing: 4) {
            Text(glyph)
                .font(uthmani(34, relativeTo: .largeTitle))
                .arabicFontDesign(custom: true)
                .foregroundColor(settings.accentColor.color)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(height: 50)

            Text(name)
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.center)

            if !settings.hideEnglishInArabicLetters {
                Text(meaning)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }

            Text(rule)
                .font(.caption)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Text(example)
                .font(uthmani(22, relativeTo: .title3))
                .arabicFontDesign(custom: true)
                .lineLimit(1)
                .minimumScaleFactor(0.5)

            if !settings.hideEnglishInArabicLetters {
                Text(marked: reading)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(settings.accentColor.color.opacity(0.08))
        )
        .accessibilityElement(children: .combine)
    }

    // MARK: Starting on it

    private var startSection: some View {
        Section {
            #if os(iOS) && HAS_QURAN
            TajweedArt(.starts)
            #endif

            ForEach(WaslData.starts.filter { $0.group == .article }.prefix(5), id: \.arabic) { item in
                startRow(item)
            }
        } header: {
            Text("STARTING ON IT: THE ARTICLE TAKES A FATHA")
        } footer: {
            Text("Starting on ٱلۡ, say \u{201C}a\u{201D}. Before a sun letter the laam is not heard and the next letter doubles: ar-RaHmaan, an-naas.")
        }
    }

    private var nounSection: some View {
        Section {
            ForEach(WaslData.starts.filter { $0.group == .noun }, id: \.arabic) { item in
                startRow(item)
            }
        } header: {
            Text("NOUNS TAKE A KASRA")
        } footer: {
            Text("Seven nouns in the Quran begin with hamzatul waSl: son, daughter, a man, a woman, two (both genders), and name. They and the verbal nouns of the longer verbs, like ٱبۡتِغَآءَ (ibtighaa\u{2019}a, seeking), all start on \u{201C}i\u{201D}.")
        }
    }

    private var verbSection: some View {
        Section {
            ForEach(WaslData.starts.filter { $0.group == .verbDamma }.prefix(4), id: \.arabic) { item in
                startRow(item)
            }
            ForEach(WaslData.starts.filter { $0.group == .verbKasra }.prefix(5), id: \.arabic) { item in
                startRow(item)
            }
        } header: {
            Text("VERBS: LOOK AT THE THIRD LETTER")
        } footer: {
            Text("Count the hamza as the first letter. A damma on the third letter: start on \u{201C}u\u{201D}. A fatha or a kasra there: start on \u{201C}i\u{201D}. A shaddah is two letters, so in ٱتَّقُواْ the third letter is the second taa, with its fatha: ittaqoo.")
        }
    }

    private var exceptionSection: some View {
        Section {
            ForEach(WaslData.starts.filter { $0.group == .exception }, id: \.arabic) { item in
                startRow(item)
            }
        } header: {
            Text("FIVE THAT ONLY LOOK LIKE A DAMMA")
        } footer: {
            Text("Their third letter carries a damma only because of the waaw after it; the verb's own vowel there is a kasra (imshiyoo became imshoo), so they start on \u{201C}i\u{201D}. The fifth, ٱمۡضُواْ (imDoo, 15:65), comes in the Quran only after wa. In ٱئۡتُواْ the hamza with a sukoon turns into a long \u{201C}ee\u{201D}: eetoo.")
        }
    }

    // MARK: The dot

    /// The other mark for the same alif (Abu, 2026-12-29: "explain how in other scripts and qiraat the hamzatul
    /// wasl can have the dot instead and tell u where to start"). After the start vowels, because the dot is
    /// their answer printed. The three places are the King Fahd Warsh print's own key to its signs, and
    /// ad-Dani gives the same three for the older coloured dot (al-Muhkam fi Naqt al-Masahif, the chapter on
    /// the connecting alif). The words are the Warsh text's (cut from QiraahWarsh.json by a script), in its face.
    private var dotSection: some View {
        Section {
            ArticleLead(String(localized: "In the muṣḥafs of Warsh, Qālūn and others, the connecting alif carries a round dot instead of the small ṣād. The ṣād only says \u{201C}connect\u{201D}. The dot also says how to start: its place is the vowel."),
                        eyebrow: String(localized: "WHERE THE MARK IS A DOT"))
                .id("waslSection_dot")

            // Fatḥah first on the right, as every table of vowels here. The bare alif is drawn in the Hafs face,
            // whose dot stands clear of it; the Warsh face draws a stroke there without a vowel.
            SummaryTileGrid(columns: dynamicTypeSize.isAccessibilitySize ? 1 : 3,
                            spacing: WatchMetric.pick(8, watch: 4), alignment: .top, rightToLeft: true) {
                ArabicMarkTile(glyph: "\u{0627}\u{06EC}", title: String(localized: "Start on \u{201C}a\u{201D}"), caption: String(localized: "Dot above"),
                               example: Self.warshKitab, exampleFont: Settings.warshUthmaniFontName, reading: "al-kitābu")
                ArabicMarkTile(glyph: "\u{0627}\u{06EA}", title: String(localized: "Start on \u{201C}i\u{201D}"), caption: String(localized: "Dot below"),
                               example: Self.warshIhbitu, exampleFont: Settings.warshUthmaniFontName, reading: "ihbiṭū")
                ArabicMarkTile(glyph: "\u{0627}\u{06DF}", title: String(localized: "Start on \u{201C}u\u{201D}"), caption: String(localized: "Dot in front"),
                               example: Self.warshUdu, exampleFont: Settings.warshUthmaniFontName, reading: "udʿu")
            }
            .padding(.vertical, 4)
            .watchBareRow()

            VStack(alignment: .leading, spacing: 6) {
                ArticleBullet(String(localized: "- **The dot**: the vowel to start on. A stop, then this word: read the vowel the dot stands for. Reading on into it, the alif is silent, the same as under a ṣād."))
                ArticleBullet(String(localized: "- **The small stroke**: the vowel you arrive with, the one that ends the word before. It is not said a second time. In \(Self.warshHamd) (1:2) the stroke is below, from ar-raḥīmi before it, and the dot is above: read on and it is ar-raḥīmi l-ḥamdu, start here and it is al-ḥamdu."))
                ArticleBullet(String(localized: "- **Above, nearly always**: 9,984 words in the Warsh text have the dot above, most of them the article al-. 645 have it below and 143 in front."))
            }
            .font(.prose)

            Text("Prints from India and Pakistan do it a third way: a plain alif. Where you are meant to start on it, at the head of an āyah or after a strong stop sign, it carries its vowel (اَلۡحَمۡدُ, اِهۡدِنَا). Everywhere else it carries nothing, and you read straight past it.")
                .font(.prose)
        } footer: {
            Text("In this app the dot is in the texts of Warsh, Qālūn, Abū ʿAmr, Abū Jaʿfar and Yaʿqūb. To see it in every text, Ḥafṣ too: Quran Settings → Arabic Text → More Options → Hamzat al-Waṣl → Dot. The practice is old: ad-Dānī (died 444 AH) describes a green or blue dot in the same three places.")
        }
    }

    /// Four words of the Warsh text, each with its stroke and its dot: 2:2, 2:36, 16:125 and 1:2 by the Hafs count.
    private static let warshKitab = "\u{0627}\u{064E}\u{06EC}\u{0644}\u{06E1}\u{0643}\u{0650}\u{062A}\u{064E}\u{0670}\u{0628}\u{064F}"
    private static let warshIhbitu = "\u{0627}\u{064E}\u{06EA}\u{0647}\u{06E1}\u{0628}\u{0650}\u{0637}\u{064F}\u{0648}\u{0627}\u{0652}"
    private static let warshUdu = "\u{0627}\u{064E}\u{06DF}\u{062F}\u{06E1}\u{0639}\u{064F}"
    private static let warshHamd = "\u{0627}\u{0650}\u{06EC}\u{0644}\u{06E1}\u{062D}\u{064E}\u{0645}\u{06E1}\u{062F}\u{064F}"

    // MARK: The raa after it

    /// The starting vowel is the one kasrah a learner meets that is not the word's own. Abu read
    /// ٱرۡجِعِيٓ's raa light because he starts it on "i", and asked three times before it made sense
    /// (2026-12-07: "YO WHAT THE HECK HOW DID I NOT KNOW THAT okay can u add that somewhere in arabic
    /// too"), so the rule sits right after the third-letter one. The rows' badges are the engine's
    /// (`LetterWeightExampleRow`), and `TajweedPaintTests.testEverySaakinRaaAfterHamzatWaslIsHeavy`
    /// holds all 51 sites in the Quran heavy.
    private var raaSection: some View {
        Section {
            ArticleLead(String(localized: "Starting on ٱرۡجِعِيٓ you say \u{201C}irji\u{2019}ee\u{201D}, so its raa seems to come after a kasra, and a raa with a sukoon after a kasra is light. This one is heavy. That kasra is not part of the word: hamzatul waSl takes it only so the word can be started, and when you read on from the word before, it is gone. ٱلۡمُطۡمَئِنَّةُ ٱرۡجِعِيٓ is read al-muTma\u{2019}innatu rji\u{2019}ee."),
                        eyebrow: String(localized: "THE RAA AFTER IT STAYS HEAVY"))
                .id("waslSection_raa")

            #if os(iOS)
            ForEach(LetterWeightExamples.afterHamzatulWasl, id: \.self) { example in
                LetterWeightExampleRow(example: example)
            }
            #endif
        } footer: {
            Text("Only a kasra that is the word\u{2019}s own makes a raa with a sukoon light, as in فِرۡعَوۡنَ (fir\u{2019}awn). The third letter picks the vowel you start on; it never makes that vowel part of the word. Reading on is no different: in أَمِ ٱرۡتَابُوٓاْ the kasra on the meem is only there to keep two sukoons apart. A raa with a sukoon comes right after hamzatul waSl 51 times in the Quran, and it is heavy every time.")
        }
    }

    // MARK: Reading on

    private var readOnSection: some View {
        Section {
            ForEach(WaslData.phrases.filter { $0.kind == .vowel }, id: \.arabic) { waslRow($0) }
        } header: {
            Text("READING ON: IT IS SILENT").id("waslSection_readOn")
        } footer: {
            Text("The vowel at the end of the word before carries you straight into the letter after the alif. The alif stays written, and nothing of it is said.")
        }
    }

    private var longVowelSection: some View {
        Section {
            ForEach(WaslData.phrases.filter { $0.kind == .longVowel }, id: \.arabic) { waslRow($0) }
        } header: {
            Text("AFTER A LONG VOWEL: IT SHORTENS").id("waslSection_longVowel")
        } footer: {
            Text("The letter after the alif has a sukoon or a shaddah, and Arabic never says a long vowel straight into one. So the long vowel is written but said short: fee becomes fi.")
        }
    }

    private var sukoonSection: some View {
        Section {
            ForEach(WaslData.phrases.filter { $0.kind == .sukoon }, id: \.arabic) { waslRow($0) }
        } header: {
            Text("AFTER A SUKOON: IT TAKES A VOWEL").id("waslSection_sukoon")
        } footer: {
            Text("Two sukoons cannot be said one after the other, so the first takes a vowel: usually a kasra, a damma on the meem of a plural (ـهُمُ، ـكُمُ) and on a plural verb's waaw, and a fatha on مِنَ before the article. You never have to work it out: the mushaf prints the vowel.")
        }
    }

    // MARK: Tanween before it

    private var tanweenSection: some View {
        Section {
            ArticleLead(String(localized: "A tanween is a hidden noon. كِتَابٌ is really said كِتَابُنۡ: the damma, then a noon with a sukoon that is never written. Before hamzatul waSl that noon is what joins: نُوحٌ ٱبۡنَهُۥ is read نُوحُنِ بۡنَهُۥ (nooHuni bnahu)."), eyebrow: String(localized: "TANWEEN THEN WASL"))
                .id("waslSection_tanween")

            // The three tanween on one word, each beside the noon it hides (Abu, 2026-11-08: "when it
            // says كتابٌ say this is really pronounced كتابُنْ").
            ForEach(TanweenWord.all) { word in
                TanweenWordRow(word: word, sukoon: "\u{06E1}", face: .uthmani)
            }

            VStack(alignment: .leading, spacing: 6) {
                ArticleBullet(String(localized: "- **Why the kasra:** with the alif silent, the tanween\u{2019}s noon meets the sukoon of the letter after it. Two sukoons cannot be said together, so the noon takes a vowel like any other sukoon does: a kasra."))
                ArticleBullet(String(localized: "- **Compare a plain damma:** نُوحُ ٱبۡنَهُۥ would be said نُوحُ بۡنَهُۥ, the damma running straight into the baa. With the tanween you hear نُوحُنِ بۡنَهُۥ: the extra نِ is the hidden noon."))
                ArticleBullet(String(localized: "- **All three:** -an, -in and -un become -ani, -ini and -uni: خَيۡرًا ٱلۡوَصِيَّةُ is خَيۡرَنِ لۡوَصِيَّةُ, بِغُلَٰمٍ ٱسۡمُهُۥ is بِغُلَٰمِنِ سۡمُهُۥ, نُوحٌ ٱبۡنَهُۥ is نُوحُنِ بۡنَهُۥ."))
                ArticleBullet(String(localized: "- **Hafs says the kasra even before a verb you would start on a damma:** خَبِيثَةٍ ٱجۡتُثَّتۡ is خَبِيثَتِنِ جۡتُثَّتۡ, khabeethatini jtuththat (14:26)."))
                ArticleBullet(String(localized: "- **Stopping instead:** stop on the tanween word the way any stop goes (خَيۡرًا, khayraa), then start the next on its hamza (أَلۡوَصِيَّةُ, al-waSiyyatu)."))
            }
            .font(.prose)

            Text("It happens 46 times inside an ayah in the Hafs text. Tap a row to hear it as it is said, and to see it taken apart step by step.")
                .font(.prose)
        }
    }

    private var tanweenRowsSection: some View {
        Section {
            ForEach(WaslData.tanween.prefix(7), id: \.arabic) { waslRow($0) }
        } header: {
            Text("TANWEEN THEN WASL IN THE QURAN").id("waslSection_tanweenRows")
        } footer: {
            Text("Under each phrase, \u{201C}said as\u{201D} writes out what you hear: the tanwīn turned into a nūn with a kasrah, and the alif gone, the two words said in one breath. It is not how the mushaf spells it. Select a row for the steps in between, and for how it would sound with a plain vowel instead.")
        }
    }

    // MARK: Practice

    #if os(iOS)
    /// One link per row (`one-link-per-list-row`).
    private var practiceSection: some View {
        Section {
            ForEach(HamzatulWaslPracticeView.Mode.allCases) { mode in
                NavigationLink(destination: LazyDestination { HamzatulWaslPracticeView(mode: mode) }) {
                    ArabicTopicLinkLabel(specimen: mode.specimen, title: mode.title, caption: mode.caption, face: .uthmani)
                }
                .tint(settings.accentColor.color)
            }
        } header: {
            Text("PRACTICE")
        } footer: {
            Text("Ten Quran words or phrases a round, in the mushaf's hand.")
        }
    }

    private var moreSection: some View {
        Section {
            NavigationLink(destination: LazyDestination { TajweedHamzatulWaslView() }) {
                Label("Hamzatul WaSl in Tajweed Foundations", systemImage: "book")
                    .font(.prose)
                    .foregroundColor(settings.accentColor.color)
            }

            TajweedLessonLink(lessonID: "hamzat-al-wasl") {
                Label("The Tajweed Course Lesson", systemImage: "graduationcap")
                    .font(.prose)
                    .foregroundColor(settings.accentColor.color)
            }
        } header: {
            Text("LEARN MORE")
        }
    }
    #endif

    // MARK: Rows

    private func startRow(_ item: WaslData.Start) -> some View {
        WaslExampleRow(arabic: item.arabic,
                       reading: item.reading,
                       note: "\(item.gloss) (\(item.reference.localizedDigits))",
                       saidAs: item.saidAs,
                       spoken: item.saidAs,
                       highlightsWasla: true)
    }

    /// Every kind of phrase shows what is heard (Abu, 2026-11-08: "في الأرض it's pronounced فِلْأرض"),
    /// as two words; the tanween rows used to be the only ones that did. Selecting the row opens the
    /// ladder from the printed phrase to the said one.
    private func waslRow(_ phrase: WaslData.Phrase, selectionScope: String = "") -> some View {
        WaslExampleRow(arabic: phrase.arabic,
                       reading: phrase.reading,
                       note: "\(phrase.gloss) (\(phrase.reference.localizedDigits))",
                       saidAs: phrase.saidAs,
                       spoken: phrase.spoken,
                       highlightsWasla: true,
                       selectionScope: selectionScope,
                       steps: phrase.steps,
                       withoutTanween: phrase.withoutTanween)
    }

    private static let ihdinaSirat = WaslData.phrases.first { $0.reference == "1:6" } ?? WaslData.phrases[0]
}

/// A Quran word or phrase in the Uthmani hand with its reading and gloss, ArabicExampleRow's layout
/// and tap-to-hear. Its own row because the voice must read `spoken` (what is heard), not the
/// printed text: read as printed, a tanween before hamzatul waSl comes out with the hamza the rule
/// drops. Hamzatul waSl itself is tinted wherever it is written.
private struct WaslExampleRow: View {
    @Environment(\.appearance) private var appearance
    /// Snapshotted at creation (the NameRow rule): the page observes the slices and rebuilds the rows.
    var letterSizeSteps: Int = Settings.shared.arabicLetterSizeIndex
    var hideEnglish: Bool = Settings.shared.hideEnglishInArabicLetters
    @ObservedObject private var selection = ArabicPracticeSelection.shared

    let arabic: String
    let reading: String
    let note: String
    /// What you hear, written out under the phrase. Not a mushaf spelling.
    let saidAs: String?
    let spoken: String
    var highlightsWasla = false
    /// Set where a phrase is shown twice on the page, so the two rows keep separate selections.
    var selectionScope = ""
    /// The ladder from the printed phrase to the said one, shown while the row is selected (Abu,
    /// 2026-11-08: "break down tanween and hamzatul wasl more ... be clear give examples").
    var steps: [WaslData.Phrase.Step] = []
    /// A tanween phrase as it would sound with a plain vowel instead, the contrast under its ladder.
    var withoutTanween: (printed: String, said: String)? = nil

    private var arabicText: Text {
        guard highlightsWasla else { return Text(arabic) }
        return Self.tinting(arabic, accent: appearance.accent)
    }

    /// `text` with every hamzatul waSl in the accent, one colour run per alif in one Text.
    static func tinting(_ text: String, accent: Color) -> Text {
        var attributed = AttributedString(text)
        var cursor = attributed.startIndex
        while let range = attributed[cursor...].range(of: "ٱ") {
            attributed[range].foregroundColor = accent
            cursor = range.upperBound
        }
        return Text(attributed)
    }

    var body: some View {
        let id = "wasl:" + selectionScope + arabic
        let isSelected = selection.isSelected(id)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                if !hideEnglish {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(marked: reading)
                            .font(.subheadline.weight(.semibold))

                        Text(note)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 2) {
                    arabicText
                        .font(Font.arabic(Settings.hafsUthmaniFontName, size: 24, relativeTo: .title2))
                        .arabicFontDesign(custom: true)
                        .arabicLetterTypeFloor(steps: letterSizeSteps)
                        .multilineTextAlignment(.trailing)
                        .lineLimit(2)
                        .minimumScaleFactor(0.5)

                    if let saidAs {
                        HStack(spacing: 4) {
                            Text(saidAs)
                                .font(Font.arabic(Settings.hafsUthmaniFontName, size: 17, relativeTo: .body))
                                .arabicFontDesign(custom: true)
                                .foregroundColor(appearance.accent)
                                .lineLimit(1)
                                .minimumScaleFactor(0.5)

                            if !hideEnglish {
                                Text("said as")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        }
                        // Right to left, like the script: the respelling on the right, under the phrase.
                        .environment(\.layoutDirection, .rightToLeft)
                    }
                }
            }
            .opensBeside(isSelected, spacing: 12) { PracticeListenButton(text: spoken) }
            .opensBelow(isSelected && !steps.isEmpty, spacing: 10) {
                WaslStepLadder(steps: steps, withoutTanween: withoutTanween,
                               letterSizeSteps: letterSizeSteps, hideEnglish: hideEnglish)
            }

        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .arabicPracticeRowSelection(isSelected, hInset: -8, vInset: -2)
        .onTapGesture {
            Settings.shared.hapticFeedback()
            RowGrowth.toggle { selection.toggle(id) }
        }
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(isSelected
            ? String(localized: "\(reading), \(note), selected")
            : String(localized: "\(reading), \(note)"))
    }
}

/// The phrase taken apart under its row: each rung is the Arabic at that stage, in the mushaf's
/// hand, with one line saying what changed. A tanween phrase ends with the contrast that shows the
/// noon: the same words with a plain vowel, and what THEY would sound like.
private struct WaslStepLadder: View {
    @Environment(\.appearance) private var appearance

    let steps: [WaslData.Phrase.Step]
    let withoutTanween: (printed: String, said: String)?
    let letterSizeSteps: Int
    let hideEnglish: Bool

    private func arabicLine(_ text: String, size: CGFloat) -> some View {
        WaslExampleRow.tinting(text, accent: appearance.accent)
            .font(Font.arabic(Settings.hafsUthmaniFontName, size: size, relativeTo: .title3))
            .arabicFontDesign(custom: true)
            .arabicLetterTypeFloor(steps: letterSizeSteps)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                HStack(alignment: .top, spacing: 10) {
                    Text("\(index + 1)".localizedDigits)
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundColor(appearance.accent)
                        .frame(width: 18, height: 18)
                        .background(Circle().fill(appearance.accent.opacity(0.12)))

                    if !hideEnglish {
                        Text(step.note)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 8)

                    arabicLine(step.arabic, size: 21)
                        // The last rung is the answer: in the accent, like the "said as" line.
                        .foregroundColor(index == steps.count - 1 ? appearance.accent : .primary)
                }
            }

            if let withoutTanween {
                Divider()

                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.secondary)
                        .frame(width: 18, height: 18)

                    if !hideEnglish {
                        Text("With a plain vowel instead of the tanween, there would be no noon to hear.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 8)

                    VStack(alignment: .trailing, spacing: 2) {
                        arabicLine(withoutTanween.printed, size: 19)
                        arabicLine(withoutTanween.said, size: 19)
                            .foregroundColor(.secondary)
                    }
                }
            }
        }
        .padding(.top, 2)
        .accessibilityElement(children: .combine)
    }
}

/// The way in to `HamzatulWaslView` from hamzatul waSl's own letter page. A List row of its own
/// wherever it goes (one link per row).
struct HamzatulWaslLink: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    var body: some View {
        NavigationLink(destination: LazyDestination { HamzatulWaslView() }) {
            Label("Hamzatul WaSl, With Practice", systemImage: "book")
                .font(.prose)
                .foregroundColor(settings.accentColor.color)
        }
    }
}

// MARK: - The words

/// The page's and the drills' Quran words, each the Hafs text's spelling at its reference.
enum WaslData {
    /// The vowel a word starts on.
    enum Vowel: Int, CaseIterable {
        case a, i, u
    }

    struct Start {
        enum Group { case article, noun, verbDamma, verbKasra, exception }

        let arabic: String
        /// Read from a start.
        let reading: String
        let gloss: String
        let reference: String
        let group: Group
        /// The word with the hamza written in, as it is said from a start (also what the voice reads).
        let saidAs: String
        let why: String

        var vowel: Vowel {
            switch group {
            case .article: return .a
            case .verbDamma: return .u
            case .noun, .verbKasra, .exception: return .i
            }
        }
    }

    struct Phrase {
        enum Kind { case vowel, longVowel, sukoon, tanween }

        let arabic: String
        /// Read on, joined: the right answer.
        let reading: String
        /// Two wrong readings: the hamza said, and the other slip this kind invites.
        let wrong: [String]
        /// The two wrong readings written in Arabic, as each slip would sound (Abu, 2026-11-08:
        /// "include Arabic in the test in how it's pronounced"), in `wrong`'s order. Hand-written:
        /// the hamza said with its start vowel in place of the ٱ (a sukoon word back on its sukoon,
        /// a tanween as its bare noon), and the second slip (a long vowel kept, a wrong helping
        /// vowel, the tanween's noon dropped) spelled out. `WaslDataTests` cross-checks their
        /// skeletons against the derived forms.
        let wrongArabic: [String]
        let gloss: String
        let reference: String
        let kind: Kind
        /// What you hear, written out, with the alif gone and ONE space left at the join so the two
        /// words can still be told apart: نُوحُنِ بۡنَهُۥ. The "said as" line under the phrase, and how the
        /// word card's Simple tab writes the pair. Not a mushaf spelling.
        let saidAs: String
        /// What the voice reads.
        let spoken: String
        let why: String

        /// The word before the join as `saidAs` writes it, and the word after.
        private var saidAsWords: (before: String, after: String) {
            let parts = saidAs.split(separator: " ", maxSplits: 1).map(String.init)
            return (parts.first ?? saidAs, parts.count > 1 ? parts[1] : "")
        }

        /// The word after the join as the mushaf prints it, ٱ and all.
        private var printedAfter: String {
            let parts = arabic.split(separator: " ", maxSplits: 1).map(String.init)
            return parts.count > 1 ? parts[1] : ""
        }

        /// A tanween phrase with its hidden noon written out and nothing else changed yet: the noon
        /// with a sukoon, the alif still there (نُوحُنۡ ٱبۡنَهُۥ). `saidAs` always ends its first word
        /// in the noon with a kasra; this is that noon before it took the kasra. Nil for other kinds.
        var noonWritten: String? {
            guard kind == .tanween else { return nil }
            let before = saidAsWords.before
            guard before.hasSuffix(Self.noonKasra) else { return nil }
            return String(before.dropLast(Self.noonKasra.count)) + Self.noonSukoon + " " + printedAfter
        }

        /// The same phrase if the tanween were a PLAIN vowel, printed (نُوحُ ٱبۡنَهُۥ) and read
        /// on into the next word (نُوحُ بۡنَهُۥ): the contrast that shows the نِ you hear is the tanween (Abu, 2026-11-08:
        /// "where it would normally be نوحُبنه"). Nil for other kinds.
        var withoutTanween: (printed: String, said: String)? {
            guard kind == .tanween else { return nil }
            let before = saidAsWords.before
            guard before.hasSuffix(Self.noonKasra) else { return nil }
            let bare = String(before.dropLast(Self.noonKasra.count))
            return (bare + " " + printedAfter, bare + " " + saidAsWords.after)
        }

        /// One rung of the ladder from the printed phrase to what is heard.
        struct Step: Identifiable {
            let arabic: String
            let note: String
            var id: String { arabic }
        }

        /// The phrase taken apart, written to said: how the mushaf prints it, then what changes at the
        /// join. A tanween gets the extra rung where its noon appears.
        var steps: [Step] {
            var steps = [Step(arabic: arabic, note: String(localized: "As the mushaf writes it."))]
            switch kind {
            case .vowel:
                steps.append(Step(arabic: saidAs, note: String(localized: "The alif is silent: the vowel at the end of the word before runs straight into the letter after it.")))
            case .longVowel:
                steps.append(Step(arabic: saidAs, note: String(localized: "The alif is silent, and the long vowel before it is said short: a sukoon or a shaddah comes next, and Arabic never holds a long vowel into one.")))
            case .sukoon:
                steps.append(Step(arabic: saidAs, note: String(localized: "The alif is silent. The sukoon that ended the word before already carries the vowel the mushaf printed for it, so the two words meet on that vowel.")))
            case .tanween:
                if let noonWritten {
                    steps.append(Step(arabic: noonWritten, note: String(localized: "The tanween is a hidden noon with a sukoon. Written out, it shows.")))
                }
                steps.append(Step(arabic: saidAs, note: String(localized: "The alif is silent, so that noon meets the sukoon of the letter after it. Two sukoons cannot be said together: the noon takes a kasra.")))
            }
            return steps
        }

        private static let noonKasra = "\u{0646}\u{0650}"
        private static let noonSukoon = "\u{0646}\u{06E1}"
    }

    static let starts: [Start] = [
        // The article: a fatha.
        Start(arabic: "ٱلۡحَمۡدُ", reading: "al-ḥamdu", gloss: String(localized: "all praise"), reference: "1:2", group: .article, saidAs: "أَلۡحَمۡدُ",
              why: String(localized: "The article ٱلۡ always starts on a fatha: \u{201C}al\u{201D}.")),
        Start(arabic: "ٱلۡكِتَٰبُ", reading: "al-kitābu", gloss: String(localized: "the Book"), reference: "2:2", group: .article, saidAs: "أَلۡكِتَٰبُ",
              why: String(localized: "The article: start on a fatha.")),
        Start(arabic: "ٱلنَّاسُ", reading: "an-nāsu", gloss: String(localized: "the people"), reference: "2:13", group: .article, saidAs: "أَلنَّاسُ",
              why: String(localized: "The article, before a sun letter: start on a fatha and the noon doubles, \u{201C}an-naasu\u{201D}.")),
        Start(arabic: "ٱلرَّحۡمَٰنُ", reading: "ar-raḥmānu", gloss: String(localized: "the Most Merciful"), reference: "20:5", group: .article, saidAs: "أَلرَّحۡمَٰنُ",
              why: String(localized: "The article before a sun letter: \u{201C}ar-RaHmaanu\u{201D}, on a fatha.")),
        Start(arabic: "ٱلۡقَمَرُ", reading: "al-qamaru", gloss: String(localized: "the moon"), reference: "54:1", group: .article, saidAs: "أَلۡقَمَرُ",
              why: String(localized: "The article: start on a fatha.")),
        Start(arabic: "ٱلصِّرَٰطَ", reading: "aṣ-ṣirāṭa", gloss: String(localized: "the path"), reference: "1:6", group: .article, saidAs: "أَلصِّرَٰطَ",
              why: String(localized: "The article before a sun letter: \u{201C}aS-SiraaTa\u{201D}, on a fatha.")),
        Start(arabic: "ٱلَّذِينَ", reading: "alladhīna", gloss: String(localized: "those who"), reference: "1:7", group: .article, saidAs: "أَلَّذِينَ",
              why: String(localized: "It begins with the article's alif and laam: start on a fatha, \u{201C}alladheena\u{201D}.")),

        // The nouns: a kasra.
        Start(arabic: "ٱبۡنُ", reading: "ibnu", gloss: String(localized: "son"), reference: "3:45", group: .noun, saidAs: "إِبۡنُ",
              why: String(localized: "A noun without the article: start on a kasra.")),
        Start(arabic: "ٱسۡمُهُ", reading: "ismuhu", gloss: String(localized: "his name"), reference: "3:45", group: .noun, saidAs: "إِسۡمُهُ",
              why: String(localized: "The noun ٱسۡم (name) is one of those that start on a kasra.")),
        Start(arabic: "ٱمۡرَأَتُ", reading: "imraʾatu", gloss: String(localized: "the wife of"), reference: "3:35", group: .noun, saidAs: "إِمۡرَأَتُ",
              why: String(localized: "A noun: start on a kasra, even though the third letter has a fatha (that rule is for verbs).")),
        Start(arabic: "ٱثۡنَانِ", reading: "ithnāni", gloss: String(localized: "two"), reference: "5:106", group: .noun, saidAs: "إِثۡنَانِ",
              why: String(localized: "A noun: start on a kasra.")),
        Start(arabic: "ٱبۡنَتَ", reading: "ibnata", gloss: String(localized: "the daughter of"), reference: "66:12", group: .noun, saidAs: "إِبۡنَتَ",
              why: String(localized: "A noun: start on a kasra.")),
        Start(arabic: "ٱمۡرُؤٌاْ", reading: "imruʾun", gloss: String(localized: "a man"), reference: "4:176", group: .noun, saidAs: "إِمۡرُؤٌ",
              why: String(localized: "A noun, so a kasra, even with a damma on the third letter: the third-letter rule is only for verbs.")),

        // Verbs with a damma on the third letter: a damma.
        Start(arabic: "ٱدۡعُ", reading: "udʿu", gloss: String(localized: "invite"), reference: "16:125", group: .verbDamma, saidAs: "أُدۡعُ",
              why: String(localized: "A verb whose third letter, the \u{2018}ayn, has a damma: start on a damma.")),
        Start(arabic: "ٱنظُرۡ", reading: "unẓur", gloss: String(localized: "look"), reference: "6:65", group: .verbDamma, saidAs: "أُنظُرۡ",
              why: String(localized: "The third letter, Zhaa, has a damma: start on a damma.")),
        Start(arabic: "ٱعۡبُدُواْ", reading: "uʿbudū", gloss: String(localized: "worship"), reference: "2:21", group: .verbDamma, saidAs: "أُعۡبُدُواْ",
              why: String(localized: "The third letter, baa, has a damma: start on a damma.")),
        Start(arabic: "ٱذۡكُرُواْ", reading: "udhkurū", gloss: String(localized: "remember"), reference: "2:40", group: .verbDamma, saidAs: "أُذۡكُرُواْ",
              why: String(localized: "The third letter, kaaf, has a damma: start on a damma.")),
        Start(arabic: "ٱخۡرُجۡ", reading: "ukhruj", gloss: String(localized: "get out"), reference: "7:18", group: .verbDamma, saidAs: "أُخۡرُجۡ",
              why: String(localized: "The third letter, raa, has a damma: start on a damma.")),
        Start(arabic: "ٱتۡلُ", reading: "utlu", gloss: String(localized: "recite"), reference: "29:45", group: .verbDamma, saidAs: "أُتۡلُ",
              why: String(localized: "The third letter, laam, has a damma: start on a damma.")),
        Start(arabic: "ٱضۡطُرَّ", reading: "uḍṭurra", gloss: String(localized: "is forced"), reference: "2:173", group: .verbDamma, saidAs: "أُضۡطُرَّ",
              why: String(localized: "The third letter, Taa, has a damma: start on a damma.")),

        // Verbs with a fatha or a kasra on the third letter: a kasra.
        Start(arabic: "ٱهۡدِنَا", reading: "ihdinā", gloss: String(localized: "guide us"), reference: "1:6", group: .verbKasra, saidAs: "إِهۡدِنَا",
              why: String(localized: "The third letter, daal, has a kasra: start on a kasra.")),
        Start(arabic: "ٱذۡهَبۡ", reading: "idhhab", gloss: String(localized: "go"), reference: "20:24", group: .verbKasra, saidAs: "إِذۡهَبۡ",
              why: String(localized: "The third letter, haa, has a fatha: start on a kasra.")),
        Start(arabic: "ٱضۡرِب", reading: "iḍrib", gloss: String(localized: "strike"), reference: "2:60", group: .verbKasra, saidAs: "إِضۡرِبۡ",
              why: String(localized: "The third letter, raa, has a kasra: start on a kasra.")),
        Start(arabic: "ٱسۡتَغۡفِرُواْ", reading: "istaghfirū", gloss: String(localized: "ask forgiveness"), reference: "11:3", group: .verbKasra, saidAs: "إِسۡتَغۡفِرُواْ",
              why: String(localized: "The third letter, taa, has a fatha: start on a kasra.")),
        Start(arabic: "ٱتَّقُواْ", reading: "ittaqū", gloss: String(localized: "fear (Allah)"), reference: "2:278", group: .verbKasra, saidAs: "إِتَّقُواْ",
              why: String(localized: "The shaddah is two taas, so the third letter is the second taa, with a fatha: start on a kasra.")),
        Start(arabic: "ٱرۡكَعُواْ", reading: "irkaʿū", gloss: String(localized: "bow"), reference: "22:77", group: .verbKasra, saidAs: "إِرۡكَعُواْ",
              why: String(localized: "The third letter, kaaf, has a fatha: start on a kasra.")),
        Start(arabic: "ٱهۡبِطُواْ", reading: "ihbiṭū", gloss: String(localized: "go down"), reference: "2:36", group: .verbKasra, saidAs: "إِهۡبِطُواْ",
              why: String(localized: "The third letter, baa, has a kasra: start on a kasra.")),
        Start(arabic: "ٱعۡلَمُوٓاْ", reading: "iʿlamū", gloss: String(localized: "know"), reference: "5:98", group: .verbKasra, saidAs: "إِعۡلَمُواْ",
              why: String(localized: "The third letter, laam, has a fatha: start on a kasra.")),

        // The verbs whose damma is not their own: a kasra.
        Start(arabic: "ٱمۡشُواْ", reading: "imshū", gloss: String(localized: "go on"), reference: "38:6", group: .exception, saidAs: "إِمۡشُواْ",
              why: String(localized: "One of the five: the damma on the sheen is only there for the waaw after it. Start on a kasra.")),
        Start(arabic: "ٱقۡضُوٓاْ", reading: "iqḍū", gloss: String(localized: "carry it out"), reference: "10:71", group: .exception, saidAs: "إِقۡضُواْ",
              why: String(localized: "One of the five: the verb's own vowel there is a kasra. Start on a kasra.")),
        Start(arabic: "ٱبۡنُواْ", reading: "ibnū", gloss: String(localized: "build"), reference: "18:21", group: .exception, saidAs: "إِبۡنُواْ",
              why: String(localized: "One of the five: the damma comes from the waaw, not the verb. Start on a kasra.")),
        Start(arabic: "ٱئۡتُواْ", reading: "ītū", gloss: String(localized: "come"), reference: "20:64", group: .exception, saidAs: "إِيتُواْ",
              why: String(localized: "One of the five, so a kasra; and the hamza with a sukoon after it turns into a long \u{201C}ee\u{201D}: eetoo.")),
    ]

    static let phrases: [Phrase] = [
        // A vowel before it.
        Phrase(arabic: "بِسۡمِ ٱللَّهِ", reading: "bismi llāhi", wrong: ["bismi allāhi", "bisma llāhi"],
               wrongArabic: ["بِسۡمِ أَللَّهِ", "بِسۡمَ للَّهِ"],
               gloss: String(localized: "in the name of Allah"), reference: "1:1", kind: .vowel,
               saidAs: "بِسۡمِ للَّهِ", spoken: "بِسْمِلَّاهِ",
               why: String(localized: "The kasra on the meem carries you straight into the laam; the alif is silent.")),
        Phrase(arabic: "رَبِّ ٱلۡعَٰلَمِينَ", reading: "rabbi l-ʿālamīn", wrong: ["rabbi al-ʿālamīn", "rabba l-ʿālamīn"],
               wrongArabic: ["رَبِّ أَلۡعَٰلَمِينَ", "رَبَّ لۡعَٰلَمِينَ"],
               gloss: String(localized: "Lord of the worlds"), reference: "1:2", kind: .vowel,
               saidAs: "رَبِّ لۡعَٰلَمِينَ", spoken: "رَبِّلْعَالَمِينَ",
               why: String(localized: "The kasra under the baa joins straight onto the laam: \u{201C}rabbil\u{201D}.")),
        Phrase(arabic: "ذَٰلِكَ ٱلۡكِتَٰبُ", reading: "dhālika l-kitābu", wrong: ["dhālika al-kitābu", "dhāliki l-kitābu"],
               wrongArabic: ["ذَٰلِكَ أَلۡكِتَٰبُ", "ذَٰلِكِ لۡكِتَٰبُ"],
               gloss: String(localized: "that is the Book"), reference: "2:2", kind: .vowel,
               saidAs: "ذَٰلِكَ لۡكِتَٰبُ", spoken: "ذَالِكَلْكِتَابُ",
               why: String(localized: "The kaaf's fatha runs into the laam: \u{201C}dhaalikal\u{201D}. The article's own fatha is only for a start.")),

        // A long vowel before it.
        Phrase(arabic: "ٱهۡدِنَا ٱلصِّرَٰطَ", reading: "ihdina ṣ-ṣirāṭa", wrong: ["ihdinā aṣ-ṣirāṭa", "ihdinā ṣ-ṣirāṭa"],
               wrongArabic: ["إِهۡدِنَا أَلصِّرَٰطَ", "إِهۡدِنَا صِّرَٰطَ"],
               gloss: String(localized: "guide us to the path"), reference: "1:6", kind: .longVowel,
               saidAs: "إِهۡدِنَ صِّرَٰطَ", spoken: "إِهْدِنَصِّرَاطَ",
               why: String(localized: "The alif after the noon is written but not lengthened: a doubled Saad comes next, so \u{201C}naa\u{201D} is said \u{201C}na\u{201D}.")),
        Phrase(arabic: "فِي ٱلۡأَرۡضِ", reading: "fi l-arḍi", wrong: ["fī al-arḍi", "fī l-arḍi"],
               wrongArabic: ["فِي أَلۡأَرۡضِ", "فِي لۡأَرۡضِ"],
               gloss: String(localized: "on the earth"), reference: "2:11", kind: .longVowel,
               saidAs: "فِ لۡأَرۡضِ", spoken: "فِلْأَرْضِ",
               why: String(localized: "A laam with a sukoon follows, so the long \u{201C}ee\u{201D} of فِي is said short: \u{201C}fil\u{201D}.")),
        Phrase(arabic: "إِذَا ٱلشَّمۡسُ", reading: "idha sh-shamsu", wrong: ["idhā ash-shamsu", "idhā sh-shamsu"],
               wrongArabic: ["إِذَا أَلشَّمۡسُ", "إِذَا شَّمۡسُ"],
               gloss: String(localized: "when the sun"), reference: "81:1", kind: .longVowel,
               saidAs: "إِذَ شَّمۡسُ", spoken: "إِذَشَّمْسُ",
               why: String(localized: "A doubled sheen follows, so the alif of إِذَا is not lengthened: \u{201C}idhash\u{201D}.")),
        Phrase(arabic: "عَلَى ٱلۡمَلَٰٓئِكَةِ", reading: "ʿala l-malāʾikati", wrong: ["ʿalā al-malāʾikati", "ʿalā l-malāʾikati"],
               wrongArabic: ["عَلَى أَلۡمَلَٰٓئِكَةِ", "عَلَا لۡمَلَٰٓئِكَةِ"],
               gloss: String(localized: "to the angels"), reference: "2:31", kind: .longVowel,
               saidAs: "عَلَ لۡمَلَٰٓئِكَةِ", spoken: "عَلَلْمَلَائِكَةِ",
               why: String(localized: "The alif maqSoorah is not read before hamzatul waSl; you go straight to the laam: \u{201C}\u{2019}alal\u{201D}.")),
        Phrase(arabic: "وَأَقِيمُواْ ٱلصَّلَوٰةَ", reading: "wa-aqīmu ṣ-ṣalāta", wrong: ["wa-aqīmū aṣ-ṣalāta", "wa-aqīmū ṣ-ṣalāta"],
               wrongArabic: ["وَأَقِيمُواْ أَلصَّلَوٰةَ", "وَأَقِيمُو صَّلَوٰةَ"],
               gloss: String(localized: "and establish prayer"), reference: "2:43", kind: .longVowel,
               saidAs: "وَأَقِيمُ صَّلَوٰةَ", spoken: "وَأَقِيمُصَّلَاةَ",
               why: String(localized: "The waaw and the alif after the meem are written, but the long \u{201C}oo\u{201D} is said short before the doubled Saad: \u{201C}aqeemuS\u{201D}.")),

        // A sukoon before it.
        Phrase(arabic: "وَقَالَتِ ٱلۡيَهُودُ", reading: "wa-qālati l-yahūdu", wrong: ["wa-qālat al-yahūdu", "wa-qālatu l-yahūdu"],
               wrongArabic: ["وَقَالَتۡ أَلۡيَهُودُ", "وَقَالَتُ لۡيَهُودُ"],
               gloss: String(localized: "and the Jews said"), reference: "2:113", kind: .sukoon,
               saidAs: "وَقَالَتِ لۡيَهُودُ", spoken: "وَقَالَتِلْيَهُودُ",
               why: String(localized: "The sukoon that ends قَالَتۡ takes a kasra before hamzatul waSl, and the mushaf prints it: \u{201C}qaalatil\u{201D}.")),
        Phrase(arabic: "قُلِ ٱللَّهُمَّ", reading: "quli llāhumma", wrong: ["qul allāhumma", "qula llāhumma"],
               wrongArabic: ["قُلۡ أَللَّهُمَّ", "قُلَ للَّهُمَّ"],
               gloss: String(localized: "say, O Allah"), reference: "3:26", kind: .sukoon,
               saidAs: "قُلِ للَّهُمَّ", spoken: "قُلِلَّاهُمَّ",
               why: String(localized: "The laam of قُلۡ takes the printed kasra: \u{201C}qulil-laahumma\u{201D}.")),
        Phrase(arabic: "أَوِ ٱدۡعُواْ", reading: "awi dʿū", wrong: ["aw udʿū", "awu dʿū"],
               wrongArabic: ["أَوۡ أُدۡعُواْ", "أَوُ دۡعُواْ"],
               gloss: String(localized: "or call upon"), reference: "17:110", kind: .sukoon,
               saidAs: "أَوِ دۡعُواْ", spoken: "أَوِدْعُوا",
               why: String(localized: "The waaw of أَوۡ takes the printed kasra and joins onto the daal: \u{201C}awid-\u{2019}oo\u{201D}. The damma you would start ٱدۡعُواْ on is never heard here.")),
        Phrase(arabic: "عَلَيۡهِمُ ٱلذِّلَّةُ", reading: "ʿalayhimu dh-dhillatu", wrong: ["ʿalayhim adh-dhillatu", "ʿalayhimi dh-dhillatu"],
               wrongArabic: ["عَلَيۡهِمۡ أَلذِّلَّةُ", "عَلَيۡهِمِ ذِّلَّةُ"],
               gloss: String(localized: "humiliation upon them"), reference: "2:61", kind: .sukoon,
               saidAs: "عَلَيۡهِمُ ذِّلَّةُ", spoken: "عَلَيْهِمُذِّلَّةُ",
               why: String(localized: "The meem of a plural takes a damma, printed in the mushaf: \u{201C}\u{2019}alayhimudh\u{201D}.")),
        Phrase(arabic: "ٱشۡتَرَوُاْ ٱلضَّلَٰلَةَ", reading: "ishtarawu ḍ-ḍalālata", wrong: ["ishtaraw aḍ-ḍalālata", "ishtarawi ḍ-ḍalālata"],
               wrongArabic: ["إِشۡتَرَوۡاْ أَلضَّلَٰلَةَ", "إِشۡتَرَوِ ضَّلَٰلَةَ"],
               gloss: String(localized: "they bought error"), reference: "2:16", kind: .sukoon,
               saidAs: "إِشۡتَرَوُ ضَّلَٰلَةَ", spoken: "إِشْتَرَوُضَّلَالَةَ",
               why: String(localized: "A plural verb's waaw takes a damma, printed: \u{201C}ishtarawuD\u{201D}.")),
    ] + tanween

    static let tanween: [Phrase] = [
        Phrase(arabic: "نُوحٌ ٱبۡنَهُۥ", reading: "nūḥuni bnahū", wrong: ["nūḥun ibnahū", "nūḥu bnahū"],
               wrongArabic: ["نُوحُنۡ إِبۡنَهُۥ", "نُوحُ بۡنَهُۥ"],
               gloss: String(localized: "Nuh (called) his son"), reference: "11:42", kind: .tanween,
               saidAs: "نُوحُنِ بۡنَهُۥ", spoken: "نُوحُنِبْنَهُ",
               why: String(localized: "The tanween\u{2019}s noon takes a kasra and joins on: \u{201C}nooHu-ni-bnahu\u{201D}. The hamza of ٱبۡنَهُۥ is not said.")),
        Phrase(arabic: "خَيۡرًا ٱلۡوَصِيَّةُ", reading: "khayrani l-waṣiyyatu", wrong: ["khayran al-waṣiyyatu", "khayra l-waṣiyyatu"],
               wrongArabic: ["خَيۡرَنۡ أَلۡوَصِيَّةُ", "خَيۡرَ لۡوَصِيَّةُ"],
               gloss: String(localized: "wealth, the bequest"), reference: "2:180", kind: .tanween,
               saidAs: "خَيۡرَنِ لۡوَصِيَّةُ", spoken: "خَيْرَنِلْوَصِيَّةُ",
               why: String(localized: "-an becomes -ani and runs into the laam: \u{201C}khayra-nil-waSiyyatu\u{201D}.")),
        Phrase(arabic: "بِغُلَٰمٍ ٱسۡمُهُۥ", reading: "bi-ghulāmini smuhū", wrong: ["bi-ghulāmin ismuhū", "bi-ghulāmi smuhū"],
               wrongArabic: ["بِغُلَٰمِنۡ إِسۡمُهُۥ", "بِغُلَٰمِ سۡمُهُۥ"],
               gloss: String(localized: "of a boy whose name"), reference: "19:7", kind: .tanween,
               saidAs: "بِغُلَٰمِنِ سۡمُهُۥ", spoken: "بِغُلَامِنِسْمُهُ",
               why: String(localized: "-in becomes -ini and joins the seen: \u{201C}bighulaami-ni-smuhu\u{201D}.")),
        Phrase(arabic: "عُزَيۡرٌ ٱبۡنُ", reading: "ʿuzayruni bnu", wrong: ["ʿuzayrun ibnu", "ʿuzayru bnu"],
               wrongArabic: ["عُزَيۡرُنۡ إِبۡنُ", "عُزَيۡرُ بۡنُ"],
               gloss: String(localized: "\u{2019}Uzayr is the son of"), reference: "9:30", kind: .tanween,
               saidAs: "عُزَيۡرُنِ بۡنُ", spoken: "عُزَيْرُنِبْنُ",
               why: String(localized: "-un becomes -uni: \u{201C}\u{2019}Uzayru-ni-bnu\u{201D}, with no hamza.")),
        Phrase(arabic: "يَوۡمَئِذٍ ٱلۡحَقُّ", reading: "yawmaʾidhini l-ḥaqqu", wrong: ["yawmaʾidhin al-ḥaqqu", "yawmaʾidhi l-ḥaqqu"],
               wrongArabic: ["يَوۡمَئِذِنۡ أَلۡحَقُّ", "يَوۡمَئِذِ لۡحَقُّ"],
               gloss: String(localized: "that Day, the true"), reference: "25:26", kind: .tanween,
               saidAs: "يَوۡمَئِذِنِ لۡحَقُّ", spoken: "يَوْمَئِذِنِلْحَقُّ",
               why: String(localized: "-in becomes -ini and joins the laam: \u{201C}yawma\u{2019}idhi-nil-Haqqu\u{201D}.")),
        Phrase(arabic: "جَمِيعًا ٱلَّذِي", reading: "jamīʿani lladhī", wrong: ["jamīʿan alladhī", "jamīʿa lladhī"],
               wrongArabic: ["جَمِيعَنۡ أَلَّذِي", "جَمِيعَ لَّذِي"],
               gloss: String(localized: "all, (from) the One who"), reference: "7:158", kind: .tanween,
               saidAs: "جَمِيعَنِ لَّذِي", spoken: "جَمِيعَنِلَّذِي",
               why: String(localized: "-an becomes -ani and runs into the doubled laam: \u{201C}jamee\u{2019}a-nil-ladhee\u{201D}.")),
        Phrase(arabic: "رَجُلٌ ٱفۡتَرَىٰ", reading: "rajuluni ftarā", wrong: ["rajulun iftarā", "rajulu ftarā"],
               wrongArabic: ["رَجُلُنۡ إِفۡتَرَىٰ", "رَجُلُ فۡتَرَىٰ"],
               gloss: String(localized: "a man who invented"), reference: "23:38", kind: .tanween,
               saidAs: "رَجُلُنِ فۡتَرَىٰ", spoken: "رَجُلُنِفْتَرَى",
               why: String(localized: "-un becomes -uni and joins the faa: \u{201C}rajulu-nif-taraa\u{201D}.")),
        Phrase(arabic: "لُوطٍ ٱلۡمُرۡسَلِينَ", reading: "lūṭini l-mursalīn", wrong: ["lūṭin al-mursalīn", "lūṭi l-mursalīn"],
               wrongArabic: ["لُوطِنۡ أَلۡمُرۡسَلِينَ", "لُوطِ لۡمُرۡسَلِينَ"],
               gloss: String(localized: "(the people of) Lut, the messengers"), reference: "26:160", kind: .tanween,
               saidAs: "لُوطِنِ لۡمُرۡسَلِينَ", spoken: "لُوطِنِلْمُرْسَلِينَ",
               why: String(localized: "-in becomes -ini: \u{201C}LooTi-nil-mursaleen\u{201D}.")),
        Phrase(arabic: "قَرۡيَةٍ ٱسۡتَطۡعَمَآ", reading: "qaryatini staṭʿamā", wrong: ["qaryatin istaṭʿamā", "qaryati staṭʿamā"],
               wrongArabic: ["قَرۡيَتِنۡ إِسۡتَطۡعَمَآ", "قَرۡيَتِ سۡتَطۡعَمَآ"],
               gloss: String(localized: "a town, they asked for food"), reference: "18:77", kind: .tanween,
               saidAs: "قَرۡيَتِنِ سۡتَطۡعَمَآ", spoken: "قَرْيَتِنِسْتَطْعَمَا",
               why: String(localized: "The taa marbuuTah is read as a taa, and its -in becomes -ini: \u{201C}qaryati-nis-taT\u{2019}amaa\u{201D}.")),
        Phrase(arabic: "خَبِيثَةٍ ٱجۡتُثَّتۡ", reading: "khabīthatini jtuththat", wrong: ["khabīthatin ujtuththat", "khabīthatinu jtuththat"],
               wrongArabic: ["خَبِيثَتِنۡ أُجۡتُثَّتۡ", "خَبِيثَتِنُ جۡتُثَّتۡ"],
               gloss: String(localized: "a bad tree, uprooted"), reference: "14:26", kind: .tanween,
               saidAs: "خَبِيثَتِنِ جۡتُثَّتۡ", spoken: "خَبِيثَتِنِجْتُثَّتْ",
               why: String(localized: "Started on, ٱجۡتُثَّتۡ takes a damma (ujtuththat). Joined to a tanween, Hafs still gives the noon a kasra: \u{201C}khabeethati-nij-tuththat\u{201D}.")),
        Phrase(arabic: "وَرَهۡبَانِيَّةً ٱبۡتَدَعُوهَا", reading: "wa-rahbāniyyatani btadaʿūhā", wrong: ["wa-rahbāniyyatan ibtadaʿūhā", "wa-rahbāniyyata btadaʿūhā"],
               wrongArabic: ["وَرَهۡبَانِيَّتَنۡ إِبۡتَدَعُوهَا", "وَرَهۡبَانِيَّتَ بۡتَدَعُوهَا"],
               gloss: String(localized: "and monasticism, which they invented"), reference: "57:27", kind: .tanween,
               saidAs: "وَرَهۡبَانِيَّتَنِ بۡتَدَعُوهَا", spoken: "وَرَهْبَانِيَّتَنِبْتَدَعُوهَا",
               why: String(localized: "-an becomes -ani and joins the baa: \u{201C}rahbaaniyyata-nib-tada\u{2019}oohaa\u{201D}.")),
        Phrase(arabic: "كَرَمَادٍ ٱشۡتَدَّتۡ", reading: "ka-ramādini shtaddat", wrong: ["ka-ramādin ishtaddat", "ka-ramādi shtaddat"],
               wrongArabic: ["كَرَمَادِنۡ إِشۡتَدَّتۡ", "كَرَمَادِ شۡتَدَّتۡ"],
               gloss: String(localized: "like ashes, blown hard upon"), reference: "14:18", kind: .tanween,
               saidAs: "كَرَمَادِنِ شۡتَدَّتۡ", spoken: "كَرَمَادِنِشْتَدَّتْ",
               why: String(localized: "-in becomes -ini and joins the sheen: \u{201C}karamaadi-nish-taddat\u{201D}.")),
        Phrase(arabic: "يَوۡمَئِذٍ ٱلسَّلَمَۖ", reading: "yawmaʾidhini s-salama", wrong: ["yawmaʾidhin as-salama", "yawmaʾidhi s-salama"],
               wrongArabic: ["يَوۡمَئِذِنۡ أَلسَّلَمَ", "يَوۡمَئِذِ سَّلَمَ"],
               gloss: String(localized: "that Day, submission"), reference: "16:87", kind: .tanween,
               saidAs: "يَوۡمَئِذِنِ سَّلَمَ", spoken: "يَوْمَئِذِنِسَّلَمَ",
               why: String(localized: "Before a sun letter too: -in becomes -ini and the seen doubles, \u{201C}yawma\u{2019}idhi-nis-salama\u{201D}.")),
        Phrase(arabic: "لَهۡوًا ٱنفَضُّوٓاْ", reading: "lahwani nfaḍḍū", wrong: ["lahwan infaḍḍū", "lahwa nfaḍḍū"],
               wrongArabic: ["لَهۡوَنۡ إِنفَضُّوٓاْ", "لَهۡوَ نفَضُّوٓاْ"],
               gloss: String(localized: "some amusement, they rushed to it"), reference: "62:11", kind: .tanween,
               saidAs: "لَهۡوَنِ نفَضُّوٓاْ", spoken: "لَهْوَنِنْفَضُّوا",
               why: String(localized: "-an becomes -ani, then the noon of the verb: \u{201C}lahwa-nin-faDDoo\u{201D}, two noons heard.")),
    ]
}

// MARK: - Practice

#if os(iOS)
/// The page's three drills, in `MaqsurahPracticeView`'s grammar (a big prompt, tiles to choose from,
/// the reason once you have chosen, then the next): which vowel starts a word, how a tanween joins
/// hamzatul waSl, and how any phrase reads on. Ten a round.
struct HamzatulWaslPracticeView: View {
    @Environment(\.appearance) private var appearance

    enum Mode: String, CaseIterable, Identifiable {
        /// Which vowel does the hamza take at a start?
        case start
        /// A tanween, then hamzatul waSl: how is it read joined?
        case tanween
        /// Any phrase: how is it read joined?
        case readOn

        var id: String { rawValue }

        var title: String {
            switch self {
            case .start: return String(localized: "Start on It")
            case .tanween: return String(localized: "Tanween Then WaSl")
            case .readOn: return String(localized: "Read It On")
            }
        }

        var caption: String {
            switch self {
            case .start: return String(localized: "Which vowel begins the word: a, i, or u")
            case .tanween: return String(localized: "Say the noon with a kasra and join")
            case .readOn: return String(localized: "Vowels, long vowels, sukoons and tanween")
            }
        }

        var specimen: String {
            switch self {
            case .start: return "ٱهۡدِنَا"
            case .tanween: return "نُوحٌ ٱبۡنَهُۥ"
            case .readOn: return "فِي ٱلۡأَرۡضِ"
            }
        }
    }

    /// One question, whichever drill: a prompt, its choices, and the right one.
    private struct Question {
        let arabic: String
        /// The right reading.
        let reading: String
        let gloss: String
        let reference: String
        let choices: [Choice]
        let answer: Int
        let saidAs: String
        let spoken: String
        let why: String
    }

    private struct Choice: Identifiable {
        let id: Int
        let text: String
        /// A small Arabic line above the text (the start drill's hamza and vowel).
        var arabic: String? = nil
    }

    let mode: Mode

    @State private var current: Mode
    @State private var questions: [Question] = []
    @State private var index = 0
    @State private var chosen: Int?
    @State private var correct = 0
    @State private var finished = false

    init(mode: Mode) {
        self.mode = mode
        _current = State(initialValue: mode)
    }

    var body: some View {
        List {
            Group {
                if finished {
                    resultsSection
                } else if questions.indices.contains(index) {
                    questionSections(questions[index])
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "arabicPractice")
        .navigationTitle(current.title)
        .onAppear { if questions.isEmpty { start(current) } }
        .onDisappear { ArabicSpeech.shared.stop() }
    }

    // MARK: Asking

    private var ask: String {
        switch current {
        case .start: return String(localized: "You are starting on this word. Which vowel does the hamza take?")
        case .tanween, .readOn: return String(localized: "Reading straight on, without stopping, how is it said?")
        }
    }

    /// The prompt with every hamzatul waSl tinted. One colour run per alif in one Text, so the joining
    /// is untouched.
    private func prompt(_ arabic: String) -> Text {
        var attributed = AttributedString(arabic)
        var cursor = attributed.startIndex
        while let range = attributed[cursor...].range(of: "ٱ") {
            attributed[range].foregroundColor = appearance.accent
            cursor = range.upperBound
        }
        return Text(attributed)
    }

    @ViewBuilder
    private func questionSections(_ question: Question) -> some View {
        Section {
            VStack(spacing: 10) {
                prompt(question.arabic)
                    .font(Font.arabic(Settings.hafsUthmaniFontName, size: 52, relativeTo: .largeTitle))
                    .arabicFontDesign(custom: true)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.3)
                    .frame(minHeight: 96)

                Text(ask)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        } header: {
            HStack {
                Text("QUESTION \(index + 1) OF \(questions.count)")

                Spacer()

                if correct > 0 {
                    Text("\(correct) right")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(appearance.accent)
                        .textCase(nil)
                }
            }
        }

        Section {
            // Not lazy (`SummaryTileGrid`): a lazy grid in a List row can answer a different height on
            // each self-sizing pass, which iOS 26 traps on. Readings are phrases, so they stack.
            SummaryTileGrid(columns: current == .start ? 3 : 1) {
                ForEach(question.choices) { choice in
                    choiceButton(choice, right: question.answer)
                }
            }
            .padding(.vertical, 4)

            if let chosen {
                VStack(alignment: .leading, spacing: 6) {
                    Label(chosen == question.answer ? String(localized: "Right") : String(localized: "Not quite"),
                          systemImage: chosen == question.answer ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(chosen == question.answer ? .green : .red)

                    Text(question.why)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 2)

                // What is heard, written out, then the reading and where it is in the Quran.
                HStack(spacing: 12) {
                    PracticeListenButton(text: question.spoken)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(marked: question.reading)
                            .font(.subheadline.weight(.semibold))

                        Text("\u{201C}\(question.gloss)\u{201D} (Quran \(question.reference.localizedDigits))")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 8)

                    VStack(alignment: .trailing, spacing: 0) {
                        Text(question.saidAs)
                            .font(Font.arabic(Settings.hafsUthmaniFontName, size: 22, relativeTo: .title3))
                            .arabicFontDesign(custom: true)
                            .foregroundColor(appearance.accent)
                            .lineLimit(1)
                            .minimumScaleFactor(0.4)

                        Text("said as")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }

                StudyAdvanceButton(title: index + 1 == questions.count ? String(localized: "See Results") : String(localized: "Next Question")) {
                    advance()
                }
            }
        }
    }

    private func choiceButton(_ choice: Choice, right: Int) -> some View {
        let answered = chosen != nil
        let isAnswer = choice.id == right
        let isWrongPick = chosen == choice.id && !isAnswer
        let stroke: Color = !answered ? .clear : isAnswer ? .green : isWrongPick ? .red : .clear

        return Button {
            guard chosen == nil else { return }
            Settings.shared.hapticFeedback()
            withAnimation(StudyMotion.settle) { chosen = choice.id }
            if isAnswer { correct += 1 }
        } label: {
            VStack(spacing: 2) {
                // The start drill's hamza with its vowel; on the phrase drills, how this reading would
                // sound, written out in Arabic, above its Latin (Abu, 2026-11-08).
                if let arabic = choice.arabic {
                    Text(arabic)
                        .font(Font.arabic(Settings.hafsUthmaniFontName, size: current == .start ? 30 : 27,
                                          relativeTo: current == .start ? .title : .title2))
                        .arabicFontDesign(custom: true)
                        .foregroundColor(appearance.accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }

                // Answers are equals: each wraps rather than shrinking alone (Abu, 2026-12-10).
                Text(choice.text)
                    .font(current == .start ? .title3.weight(.semibold) : .subheadline.weight(.semibold))
                    .foregroundColor(current == .start ? .primary : .secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // A row's answers one height, whichever wraps.
            .frame(maxWidth: .infinity, minHeight: current == .start ? 76 : 66, maxHeight: .infinity)
            .padding(.horizontal, 6)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(appearance.accent.opacity(answered && isAnswer ? 0.18 : 0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(stroke, lineWidth: 2)
            )
            .opacity(answered && !isAnswer && !isWrongPick ? 0.45 : 1)
            .studyAnswerFeedback(StudyChoiceState(answered: answered, isAnswer: isAnswer, picked: chosen == choice.id))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(choice.text)
    }

    // MARK: Results

    private var resultsSection: some View {
        Section {
            VStack(spacing: 8) {
                Text("\(correct) of \(questions.count)")
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .foregroundColor(appearance.accent)

                Text(correct == questions.count ? String(localized: "Every one right.")
                     : correct * 2 >= questions.count ? String(localized: "Most of it is there. Another round will settle the rest.")
                     : String(localized: "Read the page's rules once more, then come back for another round."))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)

            Button {
                Settings.shared.hapticFeedback()
                start(current)
            } label: {
                Label("Play Again", systemImage: "arrow.clockwise")
                    .font(.body.weight(.semibold))
                    .foregroundColor(appearance.accent)
            }

            ForEach(Mode.allCases.filter { $0 != current }) { other in
                Button {
                    Settings.shared.hapticFeedback()
                    start(other)
                } label: {
                    Label(other.title, systemImage: "arrow.forward.circle")
                        .font(.prose)
                        .foregroundColor(appearance.accent)
                }
            }
        } header: {
            Text("RESULTS")
        }
    }

    // MARK: Running a round

    private func start(_ mode: Mode) {
        current = mode
        questions = Self.makeRound(mode)
        index = 0
        chosen = nil
        correct = 0
        finished = false
    }

    private func advance() {
        chosen = nil
        if index + 1 >= questions.count {
            finished = true
            // The round's results are up: the review prompt hears how it went (AppReview.swift).
            AppReviewManager.shared.noteFinishedRun(correct: correct, attempts: questions.count)
        } else {
            index += 1
        }
    }

    /// Ten a round. Start on It: three article words, three damma verbs, and four kasras (nouns, kasra
    /// verbs, and one of the five look-alikes), so each vowel comes up. Tanween Then WaSl: ten of the
    /// tanween phrases. Read It On: two of each other kind and four tanween, the one to drill.
    private static func makeRound(_ mode: Mode) -> [Question] {
        switch mode {
        case .start:
            var picked: [WaslData.Start] = []
            picked += sample(WaslData.starts, 3) { $0.group == .article }
            picked += sample(WaslData.starts, 3) { $0.group == .verbDamma }
            picked += sample(WaslData.starts, 3) { $0.group == .noun || $0.group == .verbKasra }
            picked += sample(WaslData.starts, 1) { $0.group == .exception }
            return picked.shuffled().map(startQuestion)
        case .tanween:
            return WaslData.tanween.shuffled().prefix(10).map(phraseQuestion)
        case .readOn:
            var picked: [WaslData.Phrase] = []
            picked += sample(WaslData.phrases, 2) { $0.kind == .vowel }
            picked += sample(WaslData.phrases, 2) { $0.kind == .longVowel }
            picked += sample(WaslData.phrases, 2) { $0.kind == .sukoon }
            picked += sample(WaslData.phrases, 4) { $0.kind == .tanween }
            return picked.shuffled().map(phraseQuestion)
        }
    }

    /// `count` items at random from those `matching`.
    private static func sample<T>(_ items: [T], _ count: Int, matching: (T) -> Bool) -> [T] {
        Array(items.filter(matching).shuffled().prefix(count))
    }

    private static func startQuestion(_ item: WaslData.Start) -> Question {
        let choices = [
            Choice(id: WaslData.Vowel.a.rawValue, text: "a", arabic: "أَ"),
            Choice(id: WaslData.Vowel.i.rawValue, text: "i", arabic: "إِ"),
            Choice(id: WaslData.Vowel.u.rawValue, text: "u", arabic: "أُ"),
        ]
        return Question(arabic: item.arabic, reading: item.reading, gloss: item.gloss, reference: item.reference,
                        choices: choices, answer: item.vowel.rawValue,
                        saidAs: item.saidAs, spoken: item.saidAs, why: item.why)
    }

    /// The right reading and the two slips, in a shuffled order, each with how it would sound written
    /// in Arabic (Abu, 2026-11-08: "include Arabic in the test in how it's pronounced").
    private static func phraseQuestion(_ phrase: WaslData.Phrase) -> Question {
        let pairs = zip([phrase.reading] + phrase.wrong, [phrase.saidAs] + phrase.wrongArabic).shuffled()
        let choices = pairs.enumerated().map { Choice(id: $0.offset, text: $0.element.0, arabic: $0.element.1) }
        let answer = pairs.firstIndex { $0.0 == phrase.reading } ?? 0
        return Question(arabic: phrase.arabic, reading: phrase.reading, gloss: phrase.gloss, reference: phrase.reference,
                        choices: choices, answer: answer,
                        saidAs: phrase.saidAs, spoken: phrase.spoken, why: phrase.why)
    }
}
#endif
