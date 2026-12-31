import SwiftUI

// MARK: - Alphabet topic links

/// The label of a topic link on the Arabic Alphabet list (Letters with Tashkeel, Default Tashkeel, the
/// stacked ٮحـ shape, Basic Grammar): an Arabic specimen in a tinted tile, the title and what the page
/// holds, and optionally a line of specimens showing what is inside.
///
/// These used to be a plain `Label` whose icon was a one-glyph `Text` in the system font, which left the
/// rows looking like settings rows beside a screen full of large letters (Abu, 2026-09-20).
struct ArabicTopicLinkLabel: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    let specimen: String
    let title: String
    let caption: String
    /// A line of Arabic shown under the caption, e.g. the marks the Tashkeel page covers.
    var preview: String? = nil
    /// A small line ABOVE the title: where the topic lives, on a search result row ("Hamzatul WaSl",
    /// "Reading Test"), so a result found off its section still says which section it is in.
    var eyebrow: String? = nil
    /// Which face draws the Arabic. `.uthmani` is only for a page whose whole subject is a shape that
    /// face draws (the stacked ٮحـ); `.plain` is for text that must stay in the system font (digits,
    /// letters outside Arabic). `.dotted` is for unmarked text whose point is a final yaa's dots: it
    /// follows the reader's face when that face dots a final ي (`arabicFaceDrawsEveryDot`) and falls
    /// back to the system font under the mushaf and Hijazi faces, which would turn بي into the
    /// spelling of alif maqSoorah.
    enum Face { case reader, uthmani, plain, dotted }
    var face: Face = .reader
    /// A symbol at the trailing edge in place of a link's chevron, for a row that is a Button (the
    /// search's scroll-to rows draw the "to the section" arrow).
    var trailingSymbol: String? = nil
    /// A plate wide enough for a whole WORD or two at one size, where the square badge shrinks each to
    /// fit and no two rows agree. For a page whose every row is a word to read (Arabic Practice).
    var wideSpecimen = false
    /// What the reader does next on that page ("Continue: Long Alif"), under the caption in the accent.
    var nextStep: String? = nil

    #if os(watchOS)
    private static let tileSide: CGFloat = 26
    #else
    private static let tileSide: CGFloat = 46
    #endif

    /// The wide plate grows with the words beside it, as far as a phone's row has room for.
    @ScaledMetric(relativeTo: .body) private var plateScale: CGFloat = 1
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private var plateSize: CGSize {
        guard wideSpecimen else { return CGSize(width: Self.tileSide, height: Self.tileSide) }
        let scale = min(max(plateScale, 1), 1.25)
        return CGSize(width: WatchMetric.pick(88, watch: 48) * scale, height: WatchMetric.pick(56, watch: 30) * scale)
    }
    /// On the wide plate a letter by itself is drawn larger than a word, so the two fill it alike.
    private var specimenSize: CGFloat {
        guard wideSpecimen else { return WatchMetric.pick(24, watch: 17) }
        return specimen.unicodeScalars.count <= 2 ? WatchMetric.pick(36, watch: 22) : WatchMetric.pick(27, watch: 17)
    }

    /// `.dotted` in the reader's face: only when that face keeps a final yaa's dots.
    private var dottedUsesReaderFace: Bool {
        settings.useFontArabic && arabicFaceDrawsEveryDot(settings.nonQuranArabicFontName)
    }

    private var usesArabicFace: Bool {
        switch face {
        case .reader: return settings.useFontArabic
        case .uthmani: return true
        case .plain: return false
        case .dotted: return dottedUsesReaderFace
        }
    }

    /// True when the text is in a bundled face and must opt out of the app's rounded design.
    private var usesCustomFace: Bool {
        switch face {
        case .reader: return settings.useFontArabic && settings.islamUsesCustomArabicFace
        case .uthmani: return true
        case .plain: return false
        case .dotted: return dottedUsesReaderFace && settings.islamUsesCustomArabicFace
        }
    }

    private func arabicFont(base: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        switch face {
        case .uthmani: return Font.arabic(Settings.hafsUthmaniFontName, size: base, relativeTo: style)
        case .reader where settings.useFontArabic: return settings.scalableIslamArabicFont(base: base, relativeTo: style)
        case .dotted where dottedUsesReaderFace: return settings.scalableIslamArabicFont(base: base, relativeTo: style)
        case .reader, .plain, .dotted: return .system(style)
        }
    }

    private var stacksPlate: Bool { wideSpecimen && dynamicTypeSize.isAccessibilitySize }

    private var plate: some View {
        Text(specimen)
            .font(arabicFont(base: specimenSize, relativeTo: .title2))
            .arabicFontDesign(custom: usesCustomFace)
            .foregroundColor(settings.accentColor.color)
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .padding(.horizontal, wideSpecimen ? WatchMetric.pick(8, watch: 3) : 0)
            .frame(width: plateSize.width, height: plateSize.height)
            .background(
                RoundedRectangle(cornerRadius: WatchMetric.pick(12, watch: 7), style: .continuous)
                    .fill(settings.accentColor.color.opacity(0.12))
            )
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: WatchMetric.pick(2, watch: 0)) {
            if let eyebrow {
                Text(eyebrow.localizedUppercase)
                    .font(WatchMetric.pick(Font.caption2, watch: Font.footnote).weight(.semibold))
                    .foregroundColor(settings.accentColor.color)
                    .lineLimit(1)
            }

            Text(title)
                .font(WatchMetric.pick(Font.body.weight(.semibold), watch: Font.caption2))
                .foregroundColor(.primary)

            // The caption stays on the phone, as on every index row of the watch.
            #if os(iOS)
            Text(caption)
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            #endif

            if let preview {
                Text(preview)
                    .font(arabicFont(base: 17, relativeTo: face == .plain || (face == .dotted && !dottedUsesReaderFace) ? .callout : .body))
                    .arabicFontDesign(custom: usesCustomFace)
                    .foregroundColor(settings.accentColor.color.opacity(0.85))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.top, usesArabicFace ? 0 : 2)
            }

            if let nextStep {
                Text(nextStep)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(settings.accentColor.color)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }
        }
    }

    var body: some View {
        HStack(alignment: .center, spacing: WatchMetric.pick(12, watch: 8)) {
            // At the accessibility sizes the wide plate stands over the words: beside them it left a
            // column a word wide.
            if stacksPlate {
                VStack(alignment: .leading, spacing: 10) {
                    plate
                    words
                }
            } else {
                plate
                words
            }

            if let trailingSymbol {
                Spacer(minLength: 8)

                Image(systemName: trailingSymbol)
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(Color.secondary.opacity(0.6))
            }
        }
        .padding(.vertical, WatchMetric.pick(4, watch: 0))
        #if os(iOS)
        // The line under a row starts at its title, as in Settings. Left to the List it starts at the first
        // text of the row, the Arabic, which is a different width on every plate.
        .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] + (stacksPlate ? 0 : plateSize.width + 12) }
        #endif
        .accessibilityElement(children: .combine)
        .accessibilityLabel([eyebrow, title, caption, nextStep].compactMap { $0 }.joined(separator: ". "))
    }
}

// MARK: - Default tashkeel

/// What "default tashkeel" is: the marks a reader can supply WITHOUT knowing the word, because the
/// letters themselves force them (Abu, 2026-09-20). Reached from the alphabet's TASHKEEL section and from
/// the WITH ALIF, YAA AND WAAW section of every letter page, which is where the idea first comes up.
///
/// A few worked `ArabicExampleRow`s per section, each rule
/// stated once in the footer. Every example writes the bare spelling first and the marked one after it,
/// because that is the direction the reader actually travels.
struct DefaultTashkeelView: View {
    /// Apple Music-style bar minimization: true while scrolling down.
    @State private var barsCollapsed = false
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    var body: some View {
        List {
            Group {
                heroSection
                meaningSection
                vowelLetterSection
                exceptionsSection
                tanweenEndingSection
                forcedMarksSection
                quranSection
            }
            .themedListRowBackground()
        }
        .selectableArticleList()
        .navigationTitle("Default Tashkeel")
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
        .pageBarShare(.arabicTopic("defaultTashkeel"))
        #endif
    }

    // MARK: Hero

    /// The three defaults at a glance: the bare pair as it is printed, and beneath it the pair as it
    /// is read. Baa is the carrier, as on the Tashkeel table's chips.
    private static let heroPairs: [(bare: String, marked: String, reading: String, mark: String)] = [
        ("\u{0628}\u{0627}", "\u{0628}\u{064E}\u{0627}", "bā", "fatḥah"),
        ("\u{0628}\u{064A}", "\u{0628}\u{0650}\u{064A}", "bī", "kasrah"),
        ("\u{0628}\u{0648}", "\u{0628}\u{064F}\u{0648}", "bū", "ḍammah"),
    ]

    private func arabicFont(base: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        settings.useFontArabic ? settings.scalableIslamArabicFont(base: base, relativeTo: style) : .system(style)
    }

    /// The bare pairs take the reader's face only when it keeps a final yaa's dots.
    private var bareUsesReaderFace: Bool {
        settings.useFontArabic && arabicFaceDrawsEveryDot(settings.nonQuranArabicFontName)
    }

    /// The modifiers go on the Arabic alone: opting the whole tile out of the rounded design, or
    /// raising its type floor, would restyle the English captions under it too.
    private func heroArabic(_ text: String, base: CGFloat, relativeTo style: Font.TextStyle) -> some View {
        Text(text)
            .font(arabicFont(base: base, relativeTo: style))
            .arabicFontDesign(custom: settings.useFontArabic && settings.islamUsesCustomArabicFace)
            .arabicLetterTypeFloor(steps: settings.arabicLetterSizeIndex)
            .lineLimit(1)
            .minimumScaleFactor(0.4)
    }

    private var heroSection: some View {
        Section {
            HStack(alignment: .top, spacing: WatchMetric.pick(8, watch: 4)) {
                ForEach(Self.heroPairs, id: \.bare) { pair in
                    VStack(spacing: WatchMetric.pick(4, watch: 1)) {
                        // In the reader's face when it dots a final yaa (Abu, 2026-12-09: "Let's not use
                        // basic font if using uthmani/indopak/others"); plain print under the mushaf
                        // face and Hijazi, which drop those dots, and a bare, undotted بى is the
                        // spelling of alif maqSoorah ("baa", not "bee").
                        if bareUsesReaderFace {
                            heroArabic(pair.bare, base: WatchMetric.pick(28, watch: 20), relativeTo: .title)
                                .foregroundColor(.secondary)
                        } else {
                            Text(pair.bare)
                                .font(WatchMetric.pick(Font.title, watch: .title3))
                                .arabicLetterTypeFloor(steps: settings.arabicLetterSizeIndex)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.4)
                        }

                        Image(systemName: "arrow.down")
                            .font(WatchMetric.pick(Font.caption, watch: .system(size: 10)).weight(.semibold))
                            .foregroundStyle(.tertiary)

                        heroArabic(pair.marked, base: WatchMetric.pick(34, watch: 24), relativeTo: .largeTitle)
                            .foregroundColor(settings.accentColor.color)

                        // The three tiles' words are equals: they wrap, never shrink one by one
                        // (Abu, 2026-12-10: "it's chopped").
                        if !settings.hideEnglishInArabicLetters {
                            Text(marked: pair.reading)
                                .font(WatchMetric.pick(Font.caption, watch: .caption2).weight(.semibold))
                                .multilineTextAlignment(.center)
                                .wrapOnPhone(watchScale: 0.4)

                            Text(pair.mark)
                                .font(WatchMetric.pick(Font.caption2, watch: .footnote))
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                                .wrapOnPhone(watchScale: 0.4)
                        }
                    }
                    // The three tiles one height, top-aligned, whichever word wraps.
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .padding(.vertical, WatchMetric.pick(10, watch: 4))
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(settings.accentColor.color.opacity(0.08))
                    )
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(pair.reading), read with a \(pair.mark)")
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .environment(\.layoutDirection, .rightToLeft)
            .padding(.vertical, WatchMetric.pick(4, watch: 0))
            .watchBareRow()
        } footer: {
            Text("Printed bare on top, read as beneath: the vowel letter tells you the mark before it.")
        }
    }

    // MARK: Sections

    /// Opens on the article lead (Abu, 2026-10-03: every overview "pretty like pillars and beliefs").
    private var meaningSection: some View {
        Section {
            ArticleLead(String(localized: "Tashkeel is optional in written Arabic. The Quran, children's books and learner texts print every mark; almost everything else (books, news, signs, messages) prints none, and the reader supplies them from knowing the word."), eyebrow: String(localized: "IN SHORT"))

            Text("Default tashkeel is the small set of marks you can supply WITHOUT knowing the word, because the letters themselves force them. It is the first thing a reader leans on in unmarked text.")
                .font(.prose)

            ArabicExampleRow(
                arabic: "كتب \u{2190} كَتَبَ",
                transliteration: "ktb \u{2192} kataba",
                note: String(localized: "\"He wrote.\" Nothing here is forced: the same three letters also spell كُتُب (kutub, books). This is the part you learn word by word.")
            )
        } header: {
            Text("WHAT IT MEANS")
        }
    }

    private var vowelLetterSection: some View {
        Section {
            ArabicExampleRow(
                arabic: "كتاب \u{2190} كِتَاب",
                transliteration: "kitāb",
                note: String(localized: "Book: the taa sits before an alif, so it takes a fatha and reads \"taa\"")
            )
            ArabicExampleRow(
                arabic: "كبير \u{2190} كَبِير",
                transliteration: "kabīr",
                note: String(localized: "Big: the baa sits before a yaa, so assume a kasra, \"bee\"")
            )
            ArabicExampleRow(
                arabic: "نور \u{2190} نُور",
                transliteration: "nūr",
                note: String(localized: "Light: the noon sits before a waaw, so assume a damma, \"noo\"")
            )
        } header: {
            Text("BEFORE A VOWEL LETTER")
        } footer: {
            Text("The mark that matches the vowel letter is the default: a fatha before alif, a kasra before yaa, a damma before waaw. Together the pair is a long vowel, held for 2 counts.")
        }
    }

    /// The "an" tanween a bare ending can hide, in its two spellings (Abu, 2026-12-29: "for بًا also add بًى for
    /// all Arabic letters and for default tashkeel"). A guess from the ending, not a forced mark, so it says
    /// what else the ending can be.
    private var tanweenEndingSection: some View {
        Section {
            ArabicExampleRow(
                arabic: "\u{0643}\u{062A}\u{0627}\u{0628}\u{0627} \u{2190} \u{0643}\u{0650}\u{062A}\u{064E}\u{0627}\u{0628}\u{064B}\u{0627}",
                transliteration: "kitāban",
                note: String(localized: "A book: an alif added after the last letter is usually the seat of this tanwīn")
            )
            ArabicExampleRow(
                arabic: "\u{0647}\u{062F}\u{0649} \u{2190} \u{0647}\u{064F}\u{062F}\u{064B}\u{0649}",
                transliteration: "hudan",
                note: String(localized: "Guidance: the word already ends in ى, so the tanwīn goes before it and no alif is added")
            )
            ArabicExampleRow(
                arabic: "\u{0627}\u{0644}\u{0647}\u{062F}\u{0649} \u{2190} \u{0627}\u{0644}\u{0652}\u{0647}\u{064F}\u{062F}\u{064E}\u{0649}",
                transliteration: "al-hudā",
                note: String(localized: "The guidance: with \u{201C}al-\u{201D} in front there is never a tanwīn, so it is a long ā")
            )
        } header: {
            Text("AN ENDING THAT CAN BE \u{201C}AN\u{201D}")
        } footer: {
            Text("The two spellings are said the same, so بًا and بًى are both \u{201C}ban\u{201D}. A bare ending does not force the tanwīn: كتابا can also be \u{201C}two books\u{201D} before another noun, so the sentence decides.")
        }
    }

    private var exceptionsSection: some View {
        Section {
            ArabicExampleRow(
                arabic: "بيت \u{2190} بَيۡت",
                transliteration: "bayt",
                note: String(localized: "House: a fatha before the yaa, so it glides (\"ay\") instead of stretching")
            )
            ArabicExampleRow(
                arabic: "يوم \u{2190} يَوۡم",
                transliteration: "yawm",
                note: String(localized: "Day: a fatha before the waaw, so it glides (\"aw\")")
            )
            ArabicExampleRow(
                arabic: "ولد \u{2190} وَلَد",
                transliteration: "walad",
                note: String(localized: "Boy: here the waaw is a consonant opening the word, not a vowel at all")
            )
        } header: {
            Text("WHEN THE DEFAULT IS WRONG")
        } footer: {
            Text("For yaa and waaw the default is a first guess, not a law: both can follow a fatha and glide, and both can be plain consonants. Alif has no exceptions. The letter before it carries a fatha every time.")
        }
    }

    private var forcedMarksSection: some View {
        Section {
            ArabicExampleRow(
                arabic: "رحمة \u{2190} رَحۡمَة",
                transliteration: "raḥmah",
                note: String(localized: "Mercy: the letter before taa marbuuTah (ة) always carries a fatha")
            )
            ArabicExampleRow(
                arabic: "على \u{2190} عَلَى",
                transliteration: "ʿalā",
                note: String(localized: "Upon: the letter before alif maqSoorah (ى) always carries a fatha")
            )
            ArabicExampleRow(
                arabic: "القمر \u{2190} ٱلۡقَمَر",
                transliteration: "al-qamar",
                note: String(localized: "The moon: the laam of ال takes a sukoon before a moon letter")
            )
            ArabicExampleRow(
                arabic: "الشمس \u{2190} ٱلشَّمۡس",
                transliteration: "ash-shams",
                note: String(localized: "The sun: before a sun letter the laam goes silent and that letter takes a shaddah")
            )
        } header: {
            Text("OTHER MARKS THE LETTERS FORCE")
        } footer: {
            Text("None of these needs the word's meaning. The spelling alone decides the mark.")
        }
    }

    private var quranSection: some View {
        Section {
            ArabicExampleRow(
                arabic: "قَالَ",
                transliteration: "qāla",
                note: String(localized: "He said: the alif is bare, so it is the long \"aa\"")
            )
            ArabicExampleRow(
                arabic: "قِيلَ",
                transliteration: "qīla",
                note: String(localized: "It was said: a bare yaa after a kasra, the long \"ee\"")
            )
            ArabicExampleRow(
                arabic: "يَقُولُ",
                transliteration: "yaqūlu",
                note: String(localized: "He says: a bare waaw after a damma, the long \"oo\"")
            )
            ArabicExampleRow(
                arabic: "خَوۡفٌ",
                transliteration: "khawfun",
                note: String(localized: "Fear: this waaw CARRIES a sukoon, so it glides (\"aw\")")
            )
        } header: {
            Text("IN THE QURAN")
        } footer: {
            Text("The mushaf marks every letter, so nothing is left to a default. There the rule runs the other way: a vowel letter left bare, with no mark of its own, is the long vowel, and one that carries a sukoon glides.")
        }
    }
}

// MARK: - The stacked baa + haa shape

/// ٮحـ: a baa-shaped letter joined onto a haa-shaped letter, the opening shape of fifteen different
/// letter pairs (Abu, 2026-09-20).
///
/// In the mushaf's Naskh hand the first letter of these pairs does not sit beside the haa on the line:
/// it rides above it as a small hook. A learner who knows ب and ح as separate shapes does not recognize
/// the pair, and once the dots are stripped all fifteen are the SAME shape, so the dots are the only
/// thing telling them apart. The table is the point of the page: every pair, side by side.
///
/// The shapes are drawn in the Uthmani face whatever the reader's Arabic face is. The stack is that
/// face's drawing; Kufi and the system face join the two side by side and the page would show nothing.
struct BaaHaaShapesView: View {
    /// Apple Music-style bar minimization: true while scrolling down.
    @State private var barsCollapsed = false
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    /// The dotless pair: U+066E (dotless baa), haa, and a tatweel so the haa stays in its joining form.
    static let skeleton = "\u{066E}\u{062D}\u{0640}"

    private static let baaShaped: [(letter: String, name: String)] = [
        ("\u{0628}", "bāʾ"), ("\u{062A}", "tāʾ"), ("\u{062B}", "thāʾ"), ("\u{0646}", "nūn"), ("\u{064A}", "yāʾ"),
    ]

    private static let haaShaped: [(letter: String, name: String)] = [
        ("\u{062C}", "jīm"), ("\u{062D}", "ḥāʾ"), ("\u{062E}", "khāʾ"),
    ]

    private static let tatweel = "\u{0640}"

    private func uthmani(_ base: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        Font.arabic(Settings.hafsUthmaniFontName, size: base, relativeTo: style)
    }

    var body: some View {
        List {
            Group {
                shapeSection
                tableSection
                quranSection
            }
            .themedListRowBackground()
        }
        .selectableArticleList()
        .navigationTitle(Self.skeleton)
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
        .pageBarShare(.arabicTopic("baaHaa"))
        #endif
    }

    /// The glyph is a card of its own, then the article lead opens the words under it (2026-10-03): a
    /// lead between two plain rows would split one rounded group into two square-cornered halves.
    @ViewBuilder
    private var shapeSection: some View {
        Section {
            VStack(spacing: 4) {
                Text(Self.skeleton)
                    .font(uthmani(WatchMetric.pick(64, watch: 36), relativeTo: .largeTitle))
                    .arabicFontDesign(custom: true)
                    .arabicLetterTypeFloor(steps: settings.arabicLetterSizeIndex)
                    .foregroundColor(settings.accentColor.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)

                Text("a baa shape joined onto a haa shape, with the dots removed")
                    .font(WatchMetric.pick(Font.caption, watch: Font.footnote))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .rowSeparatorFromLeadingEdge()
            .accessibilityElement(children: .combine)
        } header: {
            Text("THE SHAPE")
        }

        Section {
            ArticleLead(String(localized: "Five letters share the baa shape at the start of a word (ب ت ث ن ي), and three share the haa shape (ج ح خ). Join any of the first onto any of the second and you get this one outline, fifteen ways."), eyebrow: String(localized: "IN SHORT"))

            Text("In the mushaf's hand the first letter does not sit beside the haa on the line. It rides above it as a small hook, which is why the pair is hard to recognize from the two letters you learned separately. Only the dots tell the fifteen apart: the dots on the hook belong to the first letter, and the dot in or over the bowl belongs to the second.")
                .font(.prose)
        }
    }

    private var tableSection: some View {
        Section {
            VStack(spacing: 0) {
                // Column heads: the three haa-shaped letters.
                HStack(spacing: 0) {
                    tableCorner

                    ForEach(Self.haaShaped, id: \.letter) { haa in
                        tableHead(letter: haa.letter, name: haa.name)
                    }
                }

                ForEach(Self.baaShaped, id: \.letter) { baa in
                    Divider()

                    HStack(spacing: 0) {
                        // The opening form, not the isolated letter: noon and yaa only look like a
                        // baa when they open a word, which is the whole reason they are in this table.
                        tableHead(letter: baa.letter + Self.tatweel, name: baa.name)

                        ForEach(Self.haaShaped, id: \.letter) { haa in
                            Text(baa.letter + haa.letter + Self.tatweel)
                                .font(uthmani(WatchMetric.pick(34, watch: 22), relativeTo: .largeTitle))
                                .arabicFontDesign(custom: true)
                                .arabicLetterTypeFloor(steps: settings.arabicLetterSizeIndex)
                                .lineLimit(1)
                                .minimumScaleFactor(0.4)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, WatchMetric.pick(6, watch: 2))
                                .accessibilityLabel("\(baa.name) joined to \(haa.name)")
                        }
                    }
                }
            }
            // Right to left, like the script: the row's first letter on the right, jeem's column next.
            .environment(\.layoutDirection, .rightToLeft)
            .padding(.vertical, 2)
        } header: {
            Text("ALL 15 COMBINATIONS")
        } footer: {
            Text("Each row is one opening letter, each column the letter it joins. The trailing line (ـ) only shows that the word carries on. Shown in the Uthmaani hand the mushaf is printed in, whatever your Arabic face is.")
        }
    }

    private var tableCorner: some View {
        Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
    }

    private func tableHead(letter: String, name: String) -> some View {
        VStack(spacing: 0) {
            Text(letter)
                .font(uthmani(22, relativeTo: .title2))
                .arabicFontDesign(custom: true)
                .foregroundColor(settings.accentColor.color)
                .lineLimit(1)
                .minimumScaleFactor(0.5)

            // The heads' names are equals: they wrap, never shrink one by one (Abu, 2026-12-10).
            if !settings.hideEnglishInArabicLetters {
                Text(name)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .wrapOnPhone(watchScale: 0.5)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    private var quranSection: some View {
        Section {
            ArabicExampleRow(
                arabic: "نَحۡنُ",
                transliteration: "naḥnu",
                note: String(localized: "We: noon on Haa"),
                fontName: Settings.hafsUthmaniFontName
            )
            ArabicExampleRow(
                arabic: "تَحۡتِهَا",
                transliteration: "taḥtihā",
                note: String(localized: "Beneath it: taa on Haa"),
                fontName: Settings.hafsUthmaniFontName
            )
            ArabicExampleRow(
                arabic: "يُحِبُّ",
                transliteration: "yuḥibbu",
                note: String(localized: "He loves: yaa on Haa"),
                fontName: Settings.hafsUthmaniFontName
            )
            ArabicExampleRow(
                arabic: "بِحَمۡدِ",
                transliteration: "bi-ḥamdi",
                note: String(localized: "With the praise of: baa on Haa"),
                fontName: Settings.hafsUthmaniFontName
            )
            ArabicExampleRow(
                arabic: "تَجۡرِي",
                transliteration: "tajrī",
                note: String(localized: "Flows: taa on jeem"),
                fontName: Settings.hafsUthmaniFontName
            )
            ArabicExampleRow(
                arabic: "يَخۡرُجُ",
                transliteration: "yakhruju",
                note: String(localized: "Comes out: yaa on khaa"),
                fontName: Settings.hafsUthmaniFontName
            )
        } header: {
            Text("WORDS YOU MEET IN THE QURAN")
        } footer: {
            Text("Drawn in the mushaf's own Uthmaani hand, the way the Quran reader prints them, whatever your Arabic face is, so the stacked form shows even if your face writes the pair side by side. To read the Quran without it, turn on Letters Side by Side in Quran Settings, Arabic Text, More Options.")
        }
    }
}

// MARK: - Laam alif

/// The one joined shape that is compulsory, laam onto alif, and the marks it carries: the sibling of
/// `BaaHaaShapesView` (Abu, 2026-09-22: "make another thing similar to baa shape on a haa shape" for
/// laam alif). Rebuilt 2026-12-10 (Abu: "Explain more for laam alif ... الأرض is الـ أ رض While الأخرة
/// is ال ءا خرة ... See if there's anything else we can add especially exceptions ... make it all look
/// prettier"): the two letters adding up to the shape, the forms it takes, the alif as a seat or as a
/// second letter (`LaamAlifHamzaSections`), where it sits in a word, the alifs inside it that are not read
/// as aa, the laa sounds that never take the shape, and the words it is met in. The reader's own face
/// throughout: every face joins the pair, so there is no hand to insist on. Every Quran spelling is
/// escaped from the Hafs text by script, never typed.
struct LaamAlifShapesView: View {
    /// Apple Music-style bar minimization: true while scrolling down.
    @State private var barsCollapsed = false
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    /// Laam and alif, which every face draws as the one shape.
    static let skeleton = "\u{0644}\u{0627}"

    /// The shape with each alif it can be joined to. The joined-from-before form is last: the same
    /// ligature, hanging off the letter before it.
    private static let forms: [(form: String, name: String)] = [
        ("\u{0644}\u{0627}", String(localized: "plain")),
        ("\u{0644}\u{0623}", String(localized: "hamza above")),
        ("\u{0644}\u{0625}", String(localized: "hamza below")),
        ("\u{0644}\u{064E}\u{0627}\u{0653}", String(localized: "madd sign")),
        ("\u{0640}\u{0644}\u{0627}", String(localized: "joined from before")),
    ]

    /// A word cut into the pieces it is written in: where a letter does not join the next, a new piece
    /// starts. `lit` is the piece holding the laam alif, and `litText` the laam alif inside it.
    private struct PiecesExample: Identifiable {
        let id: String
        let pieces: [String]
        let lit: Int
        let litText: String
        let reading: String
        let title: String
        let note: String
    }

    private static let positions: [PiecesExample] = [
        PiecesExample(
            id: "\u{0644}\u{064E}\u{0627}", pieces: ["\u{0644}\u{064E}\u{0627}"], lit: 0, litText: "\u{0644}\u{064E}\u{0627}",
            reading: "lā", title: String(localized: "On Its Own (2:2)"),
            note: String(localized: "The whole word is the one shape.")),
        PiecesExample(
            id: "\u{0671}\u{0644}\u{06E1}\u{0623}\u{064E}\u{0631}\u{06E1}\u{0636}\u{0650}",
            pieces: ["\u{0671}", "\u{0644}\u{06E1}\u{0623}\u{064E}", "\u{0631}\u{06E1}", "\u{0636}\u{0650}"], lit: 1,
            litText: "\u{0644}\u{06E1}\u{0623}\u{064E}",
            reading: "al-arḍi", title: String(localized: "In the Middle, Standing Alone (2:11)"),
            note: String(localized: "The alif before it never joins on, so the shape starts a piece of its own, and the raa after it starts the next.")),
        PiecesExample(
            id: "\u{0635}\u{064E}\u{0644}\u{064E}\u{0627}\u{062A}\u{0650}\u{064A}",
            pieces: ["\u{0635}\u{064E}\u{0644}\u{064E}\u{0627}", "\u{062A}\u{0650}\u{064A}"], lit: 0,
            litText: "\u{0644}\u{064E}\u{0627}",
            reading: "ṣalātī", title: String(localized: "In the Middle, Joined From Before (6:162)"),
            note: String(localized: "The Saad joins on, and the taa after it starts a new piece.")),
        PiecesExample(
            id: "\u{0641}\u{064E}\u{0644}\u{064E}\u{0627}", pieces: ["\u{0641}\u{064E}\u{0644}\u{064E}\u{0627}"], lit: 0,
            litText: "\u{0644}\u{064E}\u{0627}",
            reading: "fa-lā", title: String(localized: "At the End, Joined From Before (2:22)"),
            note: String(localized: "The faa joins on, and the word ends with the shape.")),
    ]

    /// An exception, with the symbol and color of what happens to the alif.
    private struct CaseExample: Identifiable {
        var id: String { arabic }
        let arabic: String
        let reading: String
        let title: String
        let note: String
        let symbol: String
        let tint: Color
    }

    /// Laam alifs whose alif is not read as a long aa.
    private static let notRead: [CaseExample] = [
        CaseExample(
            arabic: "\u{0645}\u{064E}\u{062B}\u{064E}\u{0644}\u{0657}\u{0627}",
            reading: String(localized: "mathalan; mathalaa at a stop"),
            title: String(localized: "It Only Holds a Tanween (2:26)"),
            note: String(localized: "The alif carries the tanween on the laam. Reading on you say -lan; only when you stop on the word is it a long -laa."),
            symbol: "pause.circle", tint: .blue),
        CaseExample(
            arabic: "\u{0671}\u{0644}\u{0631}\u{0651}\u{064E}\u{0633}\u{064F}\u{0648}\u{0644}\u{064E}\u{0627}\u{06E0}",
            reading: String(localized: "ar-rasoola; ar-rasoolaa at a stop"),
            title: String(localized: "Read Only at a Stop (33:66)"),
            note: String(localized: "The upright oval over the alif: silent while you read on, a long aa when you stop on the word."),
            symbol: "pause.circle", tint: .blue),
        CaseExample(
            arabic: "\u{0644}\u{0650}\u{0671}\u{0628}\u{06E1}\u{0646}\u{0650}\u{0647}\u{0650}\u{06E6}",
            reading: "li-bnihī",
            title: String(localized: "A Connecting Alif (31:13)"),
            note: String(localized: "The alif is hamzatul waSl, never read in the middle of speech: the laam's kasra runs straight on into the baa."),
            symbol: "speaker.slash", tint: .orange),
        CaseExample(
            arabic: "\u{0644}\u{064E}\u{0623}\u{064E}\u{0627}\u{0652}\u{0630}\u{06E1}\u{0628}\u{064E}\u{062D}\u{064E}\u{0646}\u{0651}\u{064E}\u{0647}\u{064F}\u{06E5}\u{0653}",
            reading: "la-adhbaḥannahū",
            title: String(localized: "A Second Alif, Never Read (27:21)"),
            note: String(localized: "The laam alif carries a hamza, and after it the mushaf writes one more alif under a small circle. That alif is never read."),
            symbol: "eye.slash", tint: .orange),
    ]

    /// A long aa after a laam with no laam alif, because no full alif is written.
    private static let noShape: [CaseExample] = [
        CaseExample(
            arabic: "\u{0648}\u{064E}\u{0644}\u{064E}\u{0670}\u{0643}\u{0650}\u{0646}",
            reading: "wa-lākin",
            title: String(localized: "A Small Alif (2:12)"),
            note: String(localized: "The aa is the small alif over the laam, not a full alif, so the two never join into the shape. The mushaf writes the aa after a laam this way more than 850 times."),
            symbol: "character", tint: .purple),
        CaseExample(
            arabic: "\u{0671}\u{0644}\u{0644}\u{0651}\u{064E}\u{0647}\u{0650}",
            reading: "Allāhi",
            title: String(localized: "The Name of Allah (1:1)"),
            note: String(localized: "Its long aa is not written as an alif at all, so its two laams never take the shape."),
            symbol: "character", tint: .purple),
        CaseExample(
            arabic: "\u{0671}\u{0644}\u{06E1}\u{0640}\u{0654}\u{064E}\u{0670}\u{0646}\u{064E}",
            reading: "al-āna",
            title: String(localized: "Now (2:71)"),
            note: String(localized: "The hamza sits on a short stroke and its aa is a small alif, so this laam never meets a full alif."),
            symbol: "character", tint: .purple),
        CaseExample(
            arabic: "\u{0639}\u{064E}\u{0644}\u{064E}\u{0649}\u{0670}",
            reading: "ʿalā",
            title: String(localized: "Alif MaqSoorah (2:5)"),
            note: String(localized: "Shaped like a dotless yaa, so the laam joins it the way it joins a yaa, not as the laam alif shape."),
            symbol: "character", tint: .purple),
    ]

    private func arabicFont(base: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        settings.useFontArabic ? settings.scalableIslamArabicFont(base: base, relativeTo: style) : .system(style)
    }

    private var usesCustomFace: Bool { settings.useFontArabic && settings.islamUsesCustomArabicFace }
    private var accent: Color { settings.accentColor.color }

    var body: some View {
        ScrollViewReader { proxy in
            List {
                Group {
                    shapeSection
                    formsSection
                    LaamAlifHamzaSections()
                    positionSection
                    caseSection(Self.notRead,
                                header: String(localized: "WHEN THE ALIF IS NOT READ AS AA"), icon: "speaker.slash",
                                footer: String(localized: "The shape is the same in each. The marks on the laam and the alif say what the alif does."))
                    caseSection(Self.noShape,
                                header: String(localized: "SOUNDS LIKE LAA, BUT NO LAAM ALIF"), icon: "ear",
                                footer: String(localized: "The shape needs a full alif written after the laam. A small alif, a dotless yaa or no alif at all leaves the laam in its usual shape."))
                    quranSection
                    alphabetSection
                }
                .themedListRowBackground()
            }
            .selectableArticleList()
            #if DEBUG
            // "-laamAlifScrollTo forms|seat|madd|position|notRead|noShape|quran|alphabet": the simulator cannot
            // be scrolled from a script.
            .onAppear {
                let arguments = ProcessInfo.processInfo.arguments
                guard let index = arguments.firstIndex(of: "-laamAlifScrollTo"), arguments.indices.contains(index + 1) else { return }
                // A List finds a ForEach row only by the ForEach's own id, so the sections built
                // from ForEach map to their first row.
                let anchors = ["seat": LaamAlifHamzaSections.firstRowID,
                               "notRead": Self.notRead[0].id, "noShape": Self.noShape[0].id]
                let target = anchors[arguments[index + 1]] ?? arguments[index + 1]
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { proxy.scrollTo(target, anchor: .top) }
            }
            #endif
        }
        .navigationTitle("Laam Alif")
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
        .pageBarShare(.arabicTopic("laamAlif"))
        #endif
    }

    // MARK: The shape

    /// The glyph, then the sum that makes it, ل + ا = لا, right to left like the script.
    @ViewBuilder
    private var shapeSection: some View {
        Section {
            VStack(spacing: 10) {
                Text(Self.skeleton)
                    .font(arabicFont(base: 64, relativeTo: .largeTitle))
                    .arabicFontDesign(custom: usesCustomFace)
                    .arabicLetterTypeFloor(steps: settings.arabicLetterSizeIndex)
                    .foregroundColor(accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)

                HStack(spacing: 8) {
                    sumTile("\u{0644}", name: String(localized: "laam"))
                    sumSign("+")
                    sumTile("\u{0627}", name: String(localized: "alif"))
                    sumSign("=")
                    sumTile(Self.skeleton, name: String(localized: "laam alif"), lit: true)
                }
                .fixedSize(horizontal: false, vertical: true)
                .environment(\.layoutDirection, .rightToLeft)

                Text("laam joined onto alif, as one shape")
                    .font(WatchMetric.pick(Font.caption, watch: Font.footnote))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .rowSeparatorFromLeadingEdge()
            .accessibilityElement(children: .combine)
        } header: {
            SectionIconHeader(String(localized: "THE SHAPE"), icon: "link")
        }

        Section {
            ArticleLead(String(localized: "When laam (ل) is followed by alif (ا), the two must be written as one joined shape: لا. It is the only compulsory ligature in Arabic script (writing them side by side unjoined is considered incorrect), which is why it is taught alongside the alphabet."), eyebrow: String(localized: "IN SHORT"))

            Text("The sound does not change: read it as laam, then the long alif. Order matters, though: the definite article ٱل is alif then laam, so no ligature forms there. Only when the alif comes second does the laam fold over it.")
                .font(.prose)
        }
    }

    private func sumTile(_ glyph: String, name: String, lit: Bool = false) -> some View {
        VStack(spacing: 2) {
            Text(glyph)
                .font(arabicFont(base: 30, relativeTo: .title))
                .arabicFontDesign(custom: usesCustomFace)
                .foregroundColor(lit ? accent : .primary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(minWidth: 40, minHeight: 44)
            // The three names are equals: they wrap, never shrink one by one (Abu, 2026-12-10).
            if !settings.hideEnglishInArabicLetters {
                Text(name)
                    .font(.caption2.weight(.medium))
                    .foregroundColor(lit ? accent : .secondary)
                    .multilineTextAlignment(.center)
                    .wrapOnPhone(watchScale: 0.7)
            }
        }
        // The sum's tiles one height, whichever name wraps.
        .frame(maxHeight: .infinity)
        .padding(.horizontal, WatchMetric.pick(10, watch: 2))
        .padding(.vertical, WatchMetric.pick(6, watch: 3))
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(accent.opacity(lit ? 0.16 : 0.06)))
        .environment(\.layoutDirection, .leftToRight)
    }

    private func sumSign(_ sign: String) -> some View {
        Text(sign)
            .font(.title3.weight(.semibold))
            .foregroundColor(.secondary)
            .accessibilityHidden(true)
    }

    private var formsSection: some View {
        Section {
            HStack(alignment: .top, spacing: 6) {
                ForEach(Self.forms, id: \.form) { item in
                    VStack(spacing: 4) {
                        Text(item.form)
                            .font(arabicFont(base: 34, relativeTo: .largeTitle))
                            .arabicFontDesign(custom: usesCustomFace)
                            .arabicLetterTypeFloor(steps: settings.arabicLetterSizeIndex)
                            .foregroundColor(accent)
                            .lineLimit(1)
                            .minimumScaleFactor(0.4)
                            .frame(height: 48)

                        // Equals: a third line rather than a smaller name (Abu, 2026-12-10).
                        if !settings.hideEnglishInArabicLetters {
                            Text(item.name)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                                .wrapOnPhone(lines: 3, watchLines: 2, watchScale: 0.7)
                        }
                    }
                    // The five tiles one height, top-aligned, whichever name wraps.
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 2)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.05)))
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityElement(children: .combine)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            // Right to left, like the script: the plain shape first, on the right.
            .environment(\.layoutDirection, .rightToLeft)
            .padding(.vertical, 4)
            .id("forms")
        } header: {
            SectionIconHeader(String(localized: "ONE SHAPE, WHATEVER THE ALIF CARRIES"), icon: "square.on.square")
        } footer: {
            Text("A hamza above or below the alif, or the madd sign over it, rides on the same shape. What that mark means for the sound is below.")
        }
    }

    // MARK: In a word

    /// The two shapes it takes, then four words cut into the pieces they are written in.
    private var positionSection: some View {
        Section {
            HStack(alignment: .top, spacing: 10) {
                positionTile("\u{0644}\u{0627}", title: String(localized: "Starts a Piece"),
                             note: String(localized: "At the start of a word, or after a letter that does not join"))
                positionTile("\u{0640}\u{0644}\u{0627}", title: String(localized: "Joined From Before"),
                             note: String(localized: "After a letter that joins on to it"))
            }
            // Both tiles as tall as the taller, whichever note runs longer.
            .fixedSize(horizontal: false, vertical: true)
            .environment(\.layoutDirection, .rightToLeft)
            .padding(.vertical, 4)
            .id("position")

            ForEach(Self.positions) { example in
                piecesRow(example)
            }
        } header: {
            SectionIconHeader(String(localized: "IN THE MIDDLE OR AT THE END"), icon: "rectangle.split.3x1")
        } footer: {
            Text("An alif never joins the letter after it, so nothing ever joins after a laam alif. That is why the word card calls its alif's shape the end shape even in the middle of a word: start, middle and end name how a letter joins, not where it sits.")
        }
    }

    private func positionTile(_ glyph: String, title: String, note: String) -> some View {
        VStack(spacing: 4) {
            Text(glyph)
                .font(arabicFont(base: 36, relativeTo: .largeTitle))
                .arabicFontDesign(custom: usesCustomFace)
                .foregroundColor(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(height: 50)
            Text(title)
                .font(.footnote.weight(.semibold))
                .multilineTextAlignment(.center)
            Text(note)
                .font(.caption2)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(accent.opacity(0.08)))
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .combine)
    }

    /// One word in its written pieces, the laam alif tinted inside its piece.
    private func piecesRow(_ example: PiecesExample) -> some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(example.title)
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                Text(example.note)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 4) {
                HStack(spacing: 4) {
                    ForEach(Array(example.pieces.enumerated()), id: \.offset) { index, piece in
                        Text(index == example.lit ? tinted(piece, example.litText) : AttributedString(piece))
                            .font(arabicFont(base: 26, relativeTo: .title2))
                            .arabicFontDesign(custom: usesCustomFace)
                            .lineLimit(1)
                            .fixedSize()
                            .padding(.horizontal, 7)
                            .frame(minHeight: 40)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(index == example.lit ? accent.opacity(0.14) : Color.primary.opacity(0.06)))
                    }
                }
                .environment(\.layoutDirection, .rightToLeft)
                if !settings.hideEnglishInArabicLetters {
                    Text(marked: example.reading)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(accent)
                }
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    /// `piece` with `part` in the accent: a color run inside one string, so the joining is untouched.
    private func tinted(_ piece: String, _ part: String) -> AttributedString {
        var attributed = AttributedString(piece)
        if let range = attributed.range(of: part) {
            attributed[range].foregroundColor = accent
        }
        return attributed
    }

    // MARK: Exceptions

    private func caseSection(_ cases: [CaseExample], header: String, icon: String, footer: String) -> some View {
        Section {
            ForEach(cases) { item in
                caseRow(item)
            }
        } header: {
            SectionIconHeader(header, icon: icon)
        } footer: {
            Text(footer)
        }
    }

    private func caseRow(_ item: CaseExample) -> some View {
        HStack(alignment: .top, spacing: 12) {
            AccentIconChip(systemImage: item.symbol, tint: item.tint, size: 28)
                .padding(.top, 2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                Text(item.note)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if !settings.hideEnglishInArabicLetters {
                    Text(marked: item.reading)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(item.tint)
                }
            }
            Spacer(minLength: 8)
            Text(item.arabic)
                .font(arabicFont(base: 26, relativeTo: .title2))
                .arabicFontDesign(custom: usesCustomFace)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .layoutPriority(1)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    // MARK: The Quran and the alphabet

    private var quranSection: some View {
        Section {
            ArabicExampleRow(
                arabic: "لَا",
                transliteration: "lā",
                note: String(localized: "No, not (2:2): the shape on its own")
            )
            .id("quran")
            ArabicExampleRow(
                arabic: "لَآ إِلَٰهَ إِلَّا ٱللَّهُ",
                transliteration: "lā ilāha illā llāh",
                note: String(localized: "There is no god but Allah (37:35): the madd sign, then the shaddah, on the same shape")
            )
            ArabicExampleRow(
                arabic: "أَلَا",
                transliteration: "alā",
                note: String(localized: "Unquestionably (6:31): alif, then a laam alif")
            )
            ArabicExampleRow(
                arabic: "فَلَا",
                transliteration: "fa-lā",
                note: String(localized: "So not (2:22): hanging off the faa before it")
            )
            ArabicExampleRow(
                arabic: "وَلَا",
                transliteration: "wa-lā",
                note: String(localized: "And not (1:7): waaw does not join, so the shape stands alone")
            )
            ArabicExampleRow(
                arabic: "لَأَنتُمۡ",
                transliteration: "la-antum",
                note: String(localized: "You are indeed (59:13): the emphatic laam on a hamza above")
            )
        } header: {
            SectionIconHeader(String(localized: "WORDS YOU MEET IN THE QURAN"), icon: "book")
        } footer: {
            Text("These rows follow your Arabic font setting. Whichever face you read in, the laam and the alif are one shape.")
        }
    }

    private var alphabetSection: some View {
        Section {
            ArticleCallout(
                String(localized: "Some traditional alphabet lists put لا just before the last letter, as if it were a letter of its own. It is two letters, laam and alif. A long alif has no vowel of its own, so it cannot be said by itself: riding on a laam, it can be named and read."),
                title: String(localized: "Why Some Alphabet Lists Show It"),
                systemImage: "list.bullet.rectangle")
            .id("alphabet")
        }
    }
}

// The Arabic Grammar resource (`ArabicGrammarView`) is ArabicGrammarFoundations.swift since 2026-12-06.

// MARK: - The Arabic Practice resource

#if os(iOS)
/// The Arabic Practice resource (Islam tab, 2026-12-01; Abu: "Arabic alphabet practice should be its own
/// Islamic resource"): the alphabet's PRACTICE shelf, moved out the way Arabic Grammar was the day before.
/// The Reading Test to start, then the drills, then the tongue twisters. A phone screen, like every page
/// on it.
///
/// Full-width rows, not the alphabet's shelf tiles (Abu, 2026-12-14: "arabic practice looks so chopped").
/// Two across, each tile was a box inside the section's box, its caption broke mid-phrase, and the Arabic
/// came out at a different size in every one. A drill here is a word to read, so each row gives its word
/// a plate wide enough to hold it whole, and the caption a line of its own. The ladder the Reading Test
/// climbs is the card's drawing (`ReadingLadderArt`).
struct ArabicPracticeView: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    /// The ladder and the Reading Test's row show how far the reader has climbed.
    @ObservedObject private var readingProgress = ReadingTestProgress.shared
    @ObservedObject private var tracingProgress = LetterTracingProgress.shared

    var body: some View {
        List {
            Group {
                ResourceHeroSection(hero.folding(.message).withoutWatermark())

                Section {
                    row(ArabicTopicCatalog.readingTest, caption: readingCaption, nextStep: readingNextStep)
                } header: {
                    ResourceSectionHeader(String(localized: "START HERE"), icon: "flag", accentTitle: true)
                }

                InPicturesSection {
                    NavigationLink(destination: LazyDestination { PracticePicturesView() }) {
                        PictureDoorLabel(title: String(localized: "Your Practice"),
                                         caption: String(localized: "The climb, your letters, and the pairs you mix up")) {
                            ClimbPlate(accent: Settings.shared.accentColor.color,
                                       progress: Double(readingProgress.passedCount) / Double(max(ReadingTier.all.count, 1)))
                        }
                    }
                }

                Section {
                    row(ArabicTopicCatalog.tracing, caption: tracingCaption, nextStep: tracingNextStep)
                } header: {
                    ResourceSectionHeader(String(localized: "WRITE IT"), icon: "hand.draw")
                }

                Section {
                    ForEach(ArabicTopicCatalog.drills) { topic in
                        // The vowel drill's own badge is a lone waaw; here it is a word, like its neighbours:
                        // "noor", whose waaw is a vowel.
                        row(topic, specimen: topic.id == ArabicTopicCatalog.vowelPractice.id ? "نُور" : nil)
                    }
                } header: {
                    ResourceSectionHeader(String(localized: "DRILLS"), count: ArabicTopicCatalog.drills.count, icon: "checklist")
                }

                Section {
                    ForEach(ArabicTopicCatalog.tongueTwisterTopics) { row($0) }
                } header: {
                    // A section of one has no count (Design Grammar 9b).
                    let count = ArabicTopicCatalog.tongueTwisterTopics.count
                    ResourceSectionHeader(String(localized: "SAY IT FAST"), count: count > 1 ? count : nil, icon: "hare")
                }
            }
            .themedListRowBackground()
        }
        .pageFindBar(String(localized: "Search tests and drills")) { query in
            PracticeResults(query: query, parts: Self.parts)
        }
        .islamPageBar(resource: "arabicPractice")
        .navigationTitle("Arabic Practice")
    }

    /// What the search finds: the page's rows, then every tier of the Reading Test.
    private static var parts: [PracticePart] {
        ([ArabicTopicCatalog.readingTest, ArabicTopicCatalog.tracing] + ArabicTopicCatalog.drills
            + ArabicTopicCatalog.tongueTwisterTopics + ArabicTopicCatalog.insideTongueTwisters
            + ArabicTopicCatalog.readingTiers).map { PracticePart($0) }
    }

    private func row(_ topic: ArabicTopic, specimen: String? = nil, caption: String? = nil, nextStep: String? = nil) -> some View {
        NavigationLink(destination: LazyDestination { ArabicTopicDestination(id: topic.id) }) {
            ArabicTopicLinkLabel(specimen: specimen ?? topic.specimen, title: topic.title, caption: caption ?? topic.caption,
                                 face: topic.face, wideSpecimen: true, nextStep: nextStep)
        }
    }

    /// The tiers passed once there are some, the catalogue's own line until then.
    private var readingCaption: String {
        let total = ReadingTier.all.count
        let passed = readingProgress.passedCount
        return passed > 0 ? String(localized: "\(passed) of \(total) tiers passed") : String(localized: "\(total) tiers \u{00B7} letter quiz")
    }

    /// The letters written once there are some, the catalogue's own line until then.
    private var tracingCaption: String? {
        let total = LetterStrokes.alphabet.count
        let done = tracingProgress.lettersDone
        return done > 0 ? String(localized: "\(done) of \(total) letters written") : nil
    }

    /// The letter the page opens on. Nothing once all 28 are written.
    private var tracingNextStep: String? {
        guard tracingProgress.lettersDone < LetterStrokes.alphabet.count,
              let letter = LetterStrokes.data(tracingProgress.nextLetter) else { return nil }
        return tracingProgress.done.isEmpty
            ? String(localized: "Start: \(letter.transliteration)") : String(localized: "Continue: \(letter.transliteration)")
    }

    /// The tier the test opens on, in the words of its own button. Nothing once the ladder is climbed.
    private var readingNextStep: String? {
        guard let next = readingProgress.nextTier else { return nil }
        return readingProgress.passedCount == 0 && readingProgress.placement == nil
            ? String(localized: "Start: \(next.title)") : String(localized: "Continue: \(next.title)")
    }

    private var hero: ResourceHero<ReadingLadderArt> {
        ResourceHero(
            eyebrow: String(localized: "ARABIC PRACTICE"),
            systemImage: "checklist",
            headline: String(localized: "And We have certainly made the Qur\u{2019}an easy for remembrance, so is there any who will remember?"),
            source: String(localized: "Quran 54:17"),
            message: String(localized: "Put the letters to work. The Reading Test climbs from one letter to a page with no tashkeel, a tier at a time. The drills train one skill each, and the tongue twisters race through the letters people mix up."),
            stats: [
                ResourceHeroStat("\(ReadingTier.all.count)".localizedDigits, String(localized: "reading tiers")),
                ResourceHeroStat("\(ArabicTopicCatalog.drills.count)".localizedDigits, String(localized: "drills")),
            ]
        ) {
            ReadingLadderArt(steps: ReadingStage.allCases.map { stage in
                ReadingTier.tiers(in: stage).map { tier in
                    if readingProgress.record(for: tier).passed { return .passed }
                    return readingProgress.nextTier == tier ? .next : .ahead
                }
            })
        }
    }
}

/// The Reading Test's ladder as the card's drawing: one bar a tier, rising from a single letter to a page
/// with no tashkeel, in the six groups the test teaches them in. The tiers passed are lit, the one to take
/// next is outlined, the rest wait. Drawing only: the Reading Test's row says the same in words, so
/// VoiceOver skips it.
struct ReadingLadderArt: View {
    enum Step { case passed, next, ahead }

    @Environment(\.appearance) private var appearance
    /// The stages in order, each with its tiers in order.
    let steps: [[Step]]

    private static let shortest: CGFloat = 12
    private static let tallest: CGFloat = 40

    var body: some View {
        let accent = appearance.accent
        let bars = steps.enumerated().flatMap { stage, tiers in
            tiers.indices.map { (step: tiers[$0], endsStage: $0 == tiers.count - 1 && stage < steps.count - 1) }
        }
        return HStack(alignment: .bottom, spacing: 3) {
            ForEach(bars.indices, id: \.self) { index in
                bar(bars[index].step, height: height(index, of: bars.count), accent: accent)
                if bars[index].endsStage {
                    Color.clear.frame(width: 5, height: 1)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: Self.tallest, alignment: .bottom)
        .accessibilityHidden(true)
    }

    private func height(_ index: Int, of total: Int) -> CGFloat {
        guard total > 1 else { return Self.tallest }
        return Self.shortest + (Self.tallest - Self.shortest) * CGFloat(index) / CGFloat(total - 1)
    }

    private func bar(_ step: Step, height: CGFloat, accent: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: 3, style: .continuous)
        return shape
            .fill(accent.opacity(step == .passed ? 0.95 : step == .next ? 0.4 : 0.2))
            .overlay(shape.strokeBorder(accent.opacity(step == .next ? 1 : 0), lineWidth: 1.5))
            // The ladder runs the card's width on a phone; on a wide card it stops at a bar's good size.
            .frame(maxWidth: 16)
            .frame(height: height)
    }
}
#endif
