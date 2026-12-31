import SwiftUI

// MARK: - The two kinds of tanween

/// Stacked and staggered tanween, and the small meem (Abu, 2026-12-13: "have a section in Arabic alphabet
/// explaining the difference between staggered and unstaggered tanween the 2 types"). A tile on the MARKS
/// shelf, after Default Tashkeel.
///
/// The Madinah mushaf writes every tanween in the shape its next letter calls for: the two marks stacked
/// before a throat letter or a connecting alif (the noon is said), staggered before the letters that merge
/// or hide it, and a small meem in place of the second mark before a baa. An ayah's last tanween is written
/// for the next ayah's first letter, and a surah's last for the baa that opens the next surah. Checked over
/// every tanween of the Hafs text on 2026-12-13 with no exception; the word card's tanween note
/// (`TajweedReadingNote.Kind.tanweenStacked` and its two siblings) says the same of each word.
///
/// Every Arabic sample is drawn in the Uthmani hand the mushaf is printed in, whatever the reader's face; IN EVERY
/// FONT sets the two shapes in all five (Abu, 2026-12-30: "basic and indopak ... only supported one type of tanween
/// instead of both so can we have it support both"). The phone's.
struct TanweenShapesView: View {
    /// Apple Music-style bar minimization: true while scrolling down.
    @State private var barsCollapsed = false
    @Environment(\.dynamicTypeSize) private var typeSize
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared

    /// The tile's specimen: a stacked tanween, then a staggered one, right to left.
    static let specimen = "\u{0628}\u{064C} \u{0628}\u{065E}"

    private var accent: Color { settings.accentColor.color }

    private func uthmani(_ base: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        Font.arabic(Settings.hafsUthmaniFontName, size: base, relativeTo: style)
    }

    /// The same Hafs face with the dots on a final yaa (`UthmaniProse.ttf`), for letters standing alone:
    /// the mushaf's face draws a lone ي as ى, which read as an alif maqsurah in the ي ن م و row.
    private func lettersFace(_ base: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        Font.arabic(Settings.drawableArabicFontName(Settings.hafsUthmaniProseFontName), size: base, relativeTo: style)
    }

    /// One shape: its three vowels on a baa (an, in, un, read right to left), its name, and what it says.
    private struct Shape: Identifiable {
        let id: String
        let glyphs: String
        let arabicName: String
        let name: String
        let meaning: String
    }

    private static let shapes: [Shape] = [
        Shape(id: "stacked",
              glyphs: "\u{0628}\u{064B}\u{0627} \u{0628}\u{064D} \u{0628}\u{064C}",
              arabicName: "\u{0645}\u{064F}\u{062A}\u{064E}\u{0631}\u{064E}\u{0627}\u{0643}\u{0650}\u{0628}",
              name: String(localized: "Stacked"),
              meaning: String(localized: "The two marks sit one right over the other. The noon is said clearly (idhaar): the next word starts with a throat letter, or with a connecting alif that the noon joins with a kasra.")),
        Shape(id: "staggered",
              glyphs: "\u{0628}\u{0657}\u{0627} \u{0628}\u{0656} \u{0628}\u{065E}",
              arabicName: "\u{0645}\u{064F}\u{062A}\u{064E}\u{062A}\u{064E}\u{0627}\u{0628}\u{0650}\u{0639}",
              name: String(localized: "Staggered"),
              meaning: String(localized: "The second mark is set a little after the first. The noon is not said clearly: it merges into the next letter (idghaam) or hides before it behind a hum (ikhfaa).")),
        Shape(id: "meem",
              glyphs: "\u{0628}\u{064E}\u{06E2}\u{0627} \u{0628}\u{0650}\u{06ED} \u{0628}\u{064F}\u{06E2}",
              arabicName: "\u{0625}\u{0650}\u{0642}\u{0644}\u{064E}\u{0627}\u{0628}",
              name: String(localized: "With a Small Meem"),
              meaning: String(localized: "A small meem takes the place of the second mark. The next word starts with a baa, so the noon is said as a meem, softly, with a hum (iqlaab).")),
    ]

    /// The letters that decide each rule, with the shape the mushaf writes before them.
    private struct NextLetterGroup: Identifiable {
        let id: String
        /// Shown only where the map above has no cell for it.
        var letters: String? = nil
        /// The map's colour for the rule; nil is its plain ink.
        var color: Color? = nil
        let shape: String
        let rule: String
    }

    private static let groups: [NextLetterGroup] = [
        NextLetterGroup(id: "throat",
              shape: String(localized: "Stacked"), rule: String(localized: "Idhaar: the noon said clearly")),
        NextLetterGroup(id: "wasl", letters: "\u{0671}",
              shape: String(localized: "Stacked"), rule: String(localized: "The noon joined with a kasra")),
        NextLetterGroup(id: "ynmw", letters: "\u{064A} \u{0646} \u{0645} \u{0648}", color: LetterMapDiagram.idghaamHue,
              shape: String(localized: "Staggered"), rule: String(localized: "Idghaam: merged, with a hum")),
        NextLetterGroup(id: "lr", letters: "\u{0644} \u{0631}", color: LetterMapDiagram.idghaamHue,
              shape: String(localized: "Staggered"), rule: String(localized: "Idghaam: merged, with no hum")),
        NextLetterGroup(id: "ikhfaa", color: LetterMapDiagram.ikhfaaHue,
              shape: String(localized: "Staggered"), rule: String(localized: "Ikhfaa: hidden behind a hum")),
        NextLetterGroup(id: "baa", color: LetterMapDiagram.iqlaabHue,
              shape: String(localized: "With a Small Meem"), rule: String(localized: "Iqlaab: said as a meem")),
    ]

    /// The Quran's own examples, word spans counted in the app's Hafs text (waqf signs left off).
    private static let places: [TajweedLessonExample] = [
        TajweedLessonExample(surahId: 2, ayahNumber: 7, wordSpan: 10...11,
                             focus: String(localized: "Stacked before an 'ayn, a throat letter: the noon is said clearly.")),
        TajweedLessonExample(surahId: 2, ayahNumber: 180, wordSpan: 8...9,
                             focus: String(localized: "Stacked before a connecting alif: the noon takes a kasra, khayranil-waSiyyah.")),
        TajweedLessonExample(surahId: 2, ayahNumber: 5, wordSpan: 2...3,
                             focus: String(localized: "Staggered before a meem: the noon merges into it with a hum.")),
        TajweedLessonExample(surahId: 2, ayahNumber: 2, wordSpan: 5...6,
                             focus: String(localized: "Staggered before a laam: the noon merges into it with no hum.")),
        TajweedLessonExample(surahId: 2, ayahNumber: 18, wordSpan: 2...3,
                             focus: String(localized: "Staggered before a faa: the noon is hidden behind a hum.")),
        TajweedLessonExample(surahId: 2, ayahNumber: 18, wordSpan: 0...1,
                             focus: String(localized: "A small meem before a baa, then a stacked tanween before an 'ayn.")),
    ]

    var body: some View {
        List {
            Group {
                heroSection
                shapesSection
                howSection
                lettersSection
                ayahEndSection
                otherMushafsSection
                everyFontSection
                placesSection
                moreSection
            }
            .themedListRowBackground()
        }
        .selectableArticleList()
        .navigationTitle("Two Kinds of Tanween")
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
        .pageBarShare(.arabicTopic("tanweenShapes"))
    }

    // MARK: In short

    private var heroSection: some View {
        Section {
            VStack(spacing: 4) {
                Text(verbatim: Self.specimen)
                    .font(uthmani(52, relativeTo: .largeTitle))
                    .arabicFontDesign(custom: true)
                    .arabicLetterTypeFloor(steps: settings.arabicLetterSizeIndex)
                    .foregroundColor(accent)
                    .environment(\.layoutDirection, .rightToLeft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(height: 90)

                Text(verbatim: "\u{0627}\u{0644}\u{062A}\u{0651}\u{064E}\u{0646}\u{0648}\u{0650}\u{064A}\u{0646} \u{0627}\u{0644}\u{0645}\u{064F}\u{062A}\u{064E}\u{0631}\u{064E}\u{0627}\u{0643}\u{0650}\u{0628} \u{0648}\u{064E}\u{0627}\u{0644}\u{0645}\u{064F}\u{062A}\u{064E}\u{062A}\u{064E}\u{0627}\u{0628}\u{0650}\u{0639}")
                    .font(uthmani(24, relativeTo: .title2))
                    .arabicFontDesign(custom: true)

                if !settings.hideEnglishInArabicLetters {
                    Text("Tanween Mutaraakib and Mutataabi'")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)

            ArticleLead(String(localized: "Every tanween ends a word with a noon sound. The Madinah mushaf writes it in one of two shapes, and the shape tells you how to say that noon before you even look at the next word: stacked marks mean say it clearly, staggered marks mean it merges into the next word or hides before it. A third shape trades the second mark for a small meem."),
                        eyebrow: String(localized: "IN SHORT"))
        }
    }

    // MARK: The shapes

    private var shapesSection: some View {
        Section {
            ForEach(Self.shapes) { shape in
                HStack(alignment: .center, spacing: 14) {
                    Text(verbatim: shape.glyphs)
                        .font(uthmani(30, relativeTo: .title))
                        .arabicFontDesign(custom: true)
                        .arabicLetterTypeFloor(steps: settings.arabicLetterSizeIndex)
                        .foregroundColor(accent)
                        .environment(\.layoutDirection, .rightToLeft)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .frame(width: 112, height: 64)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(accent.opacity(0.10)))

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(shape.name)
                                .font(.headline)
                            Text(verbatim: shape.arabicName)
                                .font(uthmani(18, relativeTo: .subheadline))
                                .arabicFontDesign(custom: true)
                                .foregroundColor(.secondary)
                        }
                        Text(shape.meaning)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, 4)
                .accessibilityElement(children: .combine)
            }
        } header: {
            Text("THE THREE SHAPES")
        } footer: {
            Text("Each shape on a baa, right to left: -an, -in, -un.")
        }
    }

    // MARK: How to read it

    private var howSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                ArticleBullet(verbatim: String(localized: "A tanween is a doubled vowel at the end of a word: -an, -in or -un. The doubled mark stands for a noon you say but do not see written."))
                ArticleBullet(verbatim: String(localized: "Look at the shape first. Stacked: say the noon. Staggered: do not say it plainly. A small meem: say a meem."))
                ArticleBullet(verbatim: String(localized: "Then look at the next letter to know which rule it is. In the mushaf the shape and the letter always agree."))
                ArticleBullet(verbatim: String(localized: "Stopping on the word changes the tanween: -an becomes a long aa, and -in or -un is dropped, leaving the last letter with a sukoon."))
            }
            .font(.body)
        } header: {
            Text("HOW TO READ IT")
        }
    }

    // MARK: The next letter

    private var lettersSection: some View {
        Section {
            LetterMapDiagram(.noon)

            ForEach(Self.groups) { group in
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill((group.color ?? Color.secondary).opacity(group.color == nil ? 0.25 : 0.8))
                            .frame(width: 10, height: 10)
                        Text(group.rule)
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        Text(group.shape)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(accent)
                            .multilineTextAlignment(.trailing)
                    }
                    if let letters = group.letters {
                        Text(verbatim: letters)
                            .font(lettersFace(22, relativeTo: .title2))
                            .arabicFontDesign(custom: true)
                            .arabicLetterTypeFloor(steps: settings.arabicLetterSizeIndex)
                            .padding(.leading, 18)
                    }
                }
                .padding(.vertical, 2)
                .accessibilityElement(children: .combine)
            }
        } header: {
            Text("THE NEXT LETTER DECIDES")
        } footer: {
            Text("All 28 letters fall in one of these groups, so every tanween in the Quran has its shape.")
        }
    }

    // MARK: At the end of an ayah

    private var ayahEndSection: some View {
        Section {
            VStack(spacing: 4) {
                // عَظِيمٞ ends 2:7 and وَمِنَ opens 2:8. A digit in the Hafs face draws the ayah's ring.
                Text(verbatim: "\u{0639}\u{064E}\u{0638}\u{0650}\u{064A}\u{0645}\u{065E} \u{0667} \u{0648}\u{064E}\u{0645}\u{0650}\u{0646}\u{064E}")
                    .font(uthmani(30, relativeTo: .title))
                    .arabicFontDesign(custom: true)
                    .arabicLetterTypeFloor(steps: settings.arabicLetterSizeIndex)
                    .environment(\.layoutDirection, .rightToLeft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text("The end of 2:7, then the start of 2:8")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)

            Text("The mushaf writes an ayah's last tanween for the first letter of the next ayah, as if you read straight on: the tanween that ends 2:7 is staggered because 2:8 begins with a waaw. Most readers stop at an ayah's end, and then the stop decides instead: -an becomes a long aa, and -in or -un is dropped. The last tanween of a surah always takes the small meem, for the baa that opens the next surah.")
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)
        } header: {
            Text("AT THE END OF AN AYAH")
        }
    }

    // MARK: Other mushafs

    private var otherMushafsSection: some View {
        Section {
            Text("These shapes are the Madinah mushaf's way of writing a tanween. Not every mushaf draws them: many printed in South Asia write every tanween alike, and there the next letter alone tells you the rule. The rule itself never changes, only the help the shape gives you.")
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)
        } header: {
            Text("IN OTHER MUSHAFS")
        }
    }

    // MARK: In every font

    /// The faces of the Arabic Font picker, in its order.
    private static let faces: [(fontName: String, label: String)] = [
        (Settings.hafsUthmaniFontName, String(localized: "Uthmani")),
        (Settings.indopakFontName, String(localized: "Indopak")),
        (Settings.hijaziFontName, String(localized: "Hijazi")),
        (Settings.kufiFontName, String(localized: "Kufi")),
        (Settings.systemArabicFontName, String(localized: "Basic")),
    ]

    private var everyFontSection: some View {
        Section {
            OneRow {
                SummaryTileGrid(columns: typeSize.isAccessibilitySize ? 2 : 5, spacing: 8, columnSpacing: 6) {
                    ForEach(Self.faces, id: \.fontName) { face in
                        VStack(spacing: 2) {
                            ForEach(["\u{0628}\u{064C}", "\u{0628}\u{065E}"], id: \.self) { shape in
                                Text(verbatim: shape)
                                    .font(Font.arabic(face.fontName, size: 28, relativeTo: .title))
                                    .arabicFontDesign(custom: true)
                                    .foregroundColor(accent)
                                    .frame(height: 50)
                            }
                            Text(verbatim: face.label)
                                .font(.caption2.weight(.semibold))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(accent.opacity(0.10)))
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(verbatim: face.label))
                    }
                }
                .padding(.vertical, 4)
            }
        } header: {
            Text("IN EVERY FONT")
        } footer: {
            Text("Stacked above, staggered below. Every Arabic font of the app writes both.")
        }
    }

    // MARK: In the Quran

    private var placesSection: some View {
        Section {
            ForEach(Self.places.filter { TajweedExampleCard.hasAyah($0) }) { example in
                OneRow { TajweedExampleCard(example: example, accent: accent) }
            }
        } header: {
            Text("IN THE QURAN")
        } footer: {
            Text("Press play to hear the ayah recited.")
        }
    }

    // MARK: Learn more

    private var moreSection: some View {
        Section {
            TajweedLessonLink(lessonID: "tanween-shapes") {
                Label("The Tajweed Course Lesson", systemImage: "graduationcap")
                    .font(.body)
                    .foregroundColor(accent)
            }
            TajweedLessonLink(lessonID: "nun-sakin-overview") {
                Label("Noon Saakinah and Tanween", systemImage: "graduationcap")
                    .font(.body)
                    .foregroundColor(accent)
            }
        } header: {
            Text("LEARN MORE")
        } footer: {
            Text("In the Quran, a word's study card says on its Tajweed page which shape its tanween has and what the next letter does to it.")
        }
    }
}
