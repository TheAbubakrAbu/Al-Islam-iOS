import SwiftUI

// Settings › Tashkeel and Marks (Abu, 2026-12-24: "a button in the app that turns on/off tashkeel in the app:
// one for Arabic and one for transliteration"). Two switches, each over the same words without and with it:
//
// - Arabic Tashkeel moves the three switches the app already keeps one for each area (`Settings.showsTashkeel`),
//   and TASHKEEL BY PLACE at the foot sets them apart. It takes effect at once.
// - Transliteration Marks changes the interface's own table (`AppLanguage.applyMarksChoice`), which is chosen as
//   the app starts, so the page says when the change will show (`LatinMarks`).
//
// Under them, how the Arabic outside the Quran is written (Abu, 2026-12-25): the mushaf's sukoon and its way of
// writing آ, each a switch, both on (`ArabicWriting`).

/// The row on the Settings home, and what the page is called wherever it is named.
enum TashkeelAndMarksDoor {
    static let systemImage = "character.textbox"
    static var title: String { String(localized: "Tashkeel and Marks") }
    static var subtitle: String { String(localized: "Arabic vowels, and letters like ḥ and ā") }
}

struct TashkeelAndMarksView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    #if HAS_QURAN
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    #endif
    #if HAS_HADITH
    @ObservedObject private var hadithSettings = HadithSettings.shared
    #endif

    var body: some View {
        List {
            Group {
                // The two switches first, on one screen; setting the places apart comes under them.
                arabicSection
                if AppLanguage.offersMarksChoice { transliterationSection }
                writingSection
                placesSection
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Tashkeel and Marks")
    }

    // MARK: Arabic

    /// السَّلَامُ عَلَيكُم, in the face the Islam tab's Arabic is set in.
    private static let greeting = "\u{0627}\u{0644}\u{0633}\u{0651}\u{064E}\u{0644}\u{064E}\u{0627}\u{0645}\u{064F} \u{0639}\u{064E}\u{0644}\u{064E}\u{064A}\u{0643}\u{064F}\u{0645}"

    private var arabicSection: some View {
        Section(header: Text("ARABIC")) {
            SettingsPreviewToggle(String(localized: "Arabic Tashkeel"),
                                  caption: String(localized: "The vowel marks on Arabic words, everywhere in the app."),
                                  isOn: showsTashkeel,
                                  off: Self.greeting.removingArabicDiacriticsAndSigns, on: Self.greeting,
                                  fontName: settings.nonQuranArabicFontName, size: 26)
        }
    }

    /// Written through `Settings`, which moves the three; the slices observed here say when any of them did.
    private var showsTashkeel: Binding<Bool> {
        Binding(get: { settings.showsTashkeel }, set: { settings.showsTashkeel = $0 })
    }

    // MARK: As in the Quran

    /// مَنْ يَعْمَلْ, "whoever does": three sukoons in two words.
    private static let sukoonSample = "\u{0645}\u{064E}\u{0646}\u{0652} \u{064A}\u{064E}\u{0639}\u{0652}\u{0645}\u{064E}\u{0644}\u{0652}"
    /// آدَمُ وَالآيَة, "Adam and the sign": the two ways the mushaf writes a آ, at the start of a word and after a laam.
    private static let maddSample = "\u{0622}\u{062F}\u{064E}\u{0645}\u{064F} \u{0648}\u{064E}\u{0627}\u{0644}\u{0622}\u{064A}\u{064E}\u{0629}"

    private var writingSection: some View {
        Section {
            SettingsPreviewToggle(String(localized: "Quranic Sukoon"),
                                  caption: String(localized: "The mark on a letter with no vowel, drawn as the Quran draws it."),
                                  isOn: $appearanceSettings.quranicSukoon,
                                  off: Self.sukoonSample, on: ArabicWriting.written(Self.sukoonSample, .sukoon),
                                  fontName: settings.nonQuranArabicFontName, size: 26)
            SettingsPreviewToggle(String(localized: "Quranic Madd"),
                                  caption: String(localized: "A hamza with a long alif after it, written as the Quran writes it."),
                                  isOn: $appearanceSettings.quranicMadd,
                                  off: Self.maddSample.decomposingAlefMadda, on: ArabicWriting.written(Self.maddSample, .madd),
                                  fontName: settings.nonQuranArabicFontName, size: 26)
        } header: {
            Text("HADITHS, TAFSIRS, DUAS AND ARTICLES")
        } footer: {
            Text("Only how the words are drawn. What you copy or share as text keeps its ordinary spelling.")
        }
    }

    private var placesSection: some View {
        Section {
            #if HAS_QURAN
            SettingsToggle(String(localized: "Quran"), isOn: shown(\.cleanArabicText, in: $quranDisplay))
            #endif
            #if HAS_HADITH
            SettingsToggle(String(localized: "Hadith"), isOn: shown(\.hideHadithTashkeel, in: $hadithSettings))
            #endif
            SettingsToggle(String(localized: "Everything Else"),
                           caption: String(localized: "Duas, dhikr, the Names of Allah, the tafsirs and the articles."),
                           isOn: shown(\.hideIslamTashkeel, in: $islamSettings))
        } header: {
            Text("TASHKEEL BY PLACE")
        } footer: {
            Text("The lessons on Arabic and tajweed always keep their marks, because the marks are the lesson.")
        }
    }

    /// A "hide" setting as a switch that is on while the marks show.
    private func shown<Slice: ObservableObject>(_ hides: ReferenceWritableKeyPath<Slice, Bool>,
                                                in slice: ObservedObject<Slice>.Wrapper) -> Binding<Bool> {
        let hidden = slice[dynamicMember: hides]
        return Binding(get: { !hidden.wrappedValue }, set: { hidden.wrappedValue = !$0 })
    }

    // MARK: Transliteration

    private var transliterationSection: some View {
        Section(header: Text("TRANSLITERATION")) {
            VStack(alignment: .leading, spacing: 8) {
                SettingsToggle(String(localized: "Transliteration Marks"),
                               caption: String(localized: "The dots and lines that show the exact Arabic letters in English."),
                               isOn: shown(\.hideTransliterationMarks, in: $appearanceSettings))
                SettingsChoiceTiles([.init(false, String(localized: "Off")), .init(true, String(localized: "On"))]) { on in
                    VStack(spacing: 4) {
                        ForEach(["Ṣaḥīḥ Muslim", "Sūrah Yā Sīn"], id: \.self) { name in
                            Text(marked: on ? name : LatinMarks.plain(name))
                                .font(.callout)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                    }
                }
            }

            if appearanceSettings.hideTransliterationMarks != LatinMarks.hidden {
                Label {
                    Text("This shows the next time the app opens. Close the app and open it again to see it now.")
                        .font(.footnote)
                        .foregroundStyle(.primary)
                } icon: {
                    Image(systemName: "arrow.clockwise.circle.fill")
                        .foregroundStyle(settings.accentColor.color)
                }
            }
        }
    }
}
