import SwiftUI

struct CommonDhikr: Identifiable {
    let arabicText: String
    let transliteration: String
    let translation: String
    /// Where the words come from, in the dua rows' house style ("Bukhari 6405; Muslim 2691", "Tirmidhi
    /// 3383, hasan"): sahih or hasan only, with the grading named outside the two Sahihs.
    let source: String?
    let searchBlob: String

    var id: String { transliteration }

    /// The number a `dhikr=` link carries: the dhikr's place in `commonDhikrItems`, counted from 1.
    /// Stable because that list is only ever appended to (the Tasbih Counter's rule).
    var linkNumber: Int? {
        commonDhikrItems.firstIndex { $0.id == id }.map { $0 + 1 }
    }

    init(arabicText: String, transliteration: String, translation: String, source: String? = nil) {
        self.arabicText = arabicText
        self.transliteration = transliteration
        self.translation = translation
        self.source = source
        self.searchBlob = Self.searchBlob(arabicText: arabicText, transliteration: transliteration, translation: translation,
                                          source: source)
    }

    private static func searchBlob(arabicText: String, transliteration: String, translation: String, source: String?) -> String {
        RemembranceSearch.blob([transliteration, translation, source ?? ""].joined(separator: " "), arabic: arabicText)
    }
}

/// The remembrances, in a FIXED order: the Tasbih Counter keeps each preset's count by its index in
/// this list (`TasbihCounters`), so a new dhikr is only ever appended, never inserted or reordered.
/// The second group (Abu, 2026-11-24: "More dhikr") is the Sunnah's best-known remembrances, each
/// from a sahih or hasan narration, spelled in the same style as the first nine.
let commonDhikrItems: [CommonDhikr] = [
    CommonDhikr(arabicText: "سُبحَانَ اللَّهِ", transliteration: "Subḥāna llāh", translation: "Glory be to Allah",
                source: "Muslim 2698"),
    CommonDhikr(arabicText: "الحَمدُ لِلَّهِ", transliteration: "Al-ḥamdu li-llāh", translation: "Praise be to Allah",
                source: "Muslim 223"),
    CommonDhikr(arabicText: "اللَّهُ أَكبَرُ", transliteration: "Allāhu akbar", translation: "Allah is the Greatest",
                source: "Muslim 597"),
    CommonDhikr(arabicText: "لَا إِلَٰهَ إِلَّا اللَّهُ", transliteration: "Lā ilāha illā llāh", translation: "There is no deity worthy of worship except Allah",
                source: "Tirmidhī 3383, ḥasan"),
    CommonDhikr(arabicText: "أَستَغفِرُ اللَّهَ", transliteration: "Astaghfiru llāh", translation: "I seek forgiveness from Allah",
                source: "Muslim 591"),
    CommonDhikr(arabicText: "لَا حَولَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ", transliteration: "Lā ḥawla wa-lā quwwata illā bi-llāh", translation: "There is no power or might except with Allah",
                source: "Bukhārī 6384; Muslim 2704"),
    CommonDhikr(arabicText: "سُبحَانَ اللَّهِ وَبِحَمدِهِ سُبحَانَ اللَّهِ العَظِيمِ", transliteration: "Subḥāna llāhi wa-bi-ḥamdihi, subḥāna llāhi l-ʿaẓīm", translation: "Glory be to Allah and praise be to Him; Glory be to Allah, the Most Great",
                source: "Bukhārī 6682; Muslim 2694"),
    CommonDhikr(arabicText: "اللَّهُمَّ صَلِّ عَلَىٰ مُحَمَّدٍ وَعَلَىٰ آلِ مُحَمَّدٍ", transliteration: "Allāhumma ṣalli ʿalā muḥammadin wa-ʿalā āli muḥammad", translation: "O Allah, send blessings upon Muḥammad and his family",
                source: "Bukhārī 3370"),
    CommonDhikr(arabicText: "لَا إِلَٰهَ إِلَّا اللَّهُ وَحدَهُ لَا شَرِيكَ لَهُ لَهُ المُلكُ وَلَهُ الحَمدُ وَهُوَ عَلَىٰ كُلِّ شَيءٍ قَدِيرٌ", transliteration: "Lā ilāha illā llāhu waḥdahu lā sharīka lah, lahu l-mulku wa-lahu l-ḥamd, wa-huwa ʿalā kulli shayʾin qadīr", translation: "There is no deity worthy of worship except Allah, alone, without any partner. His is the sovereignty and His is the praise, and He is capable of all things",
                source: "Bukhārī 6403; Muslim 2691"),
    // 2026-11-24: appended (the order above is the Tasbih Counter's key).
    CommonDhikr(arabicText: "سُبحَانَ اللَّهِ وَبِحَمدِهِ", transliteration: "Subḥāna llāhi wa-bi-ḥamdih", translation: "Glory be to Allah and praise be to Him",
                source: "Bukhārī 6405; Muslim 2691"),
    CommonDhikr(arabicText: "سُبحَانَ اللَّهِ، وَالحَمدُ لِلَّهِ، وَلَا إِلَٰهَ إِلَّا اللَّهُ، وَاللَّهُ أَكبَرُ", transliteration: "Subḥāna llāh, wa-l-ḥamdu li-llāh, wa-lā ilāha illā llāh, wa-llāhu akbar", translation: "Glory be to Allah, praise be to Allah, there is no deity worthy of worship except Allah, and Allah is the Greatest",
                source: "Muslim 2137"),
    CommonDhikr(arabicText: "سُبحَانَ اللَّهِ وَبِحَمدِهِ، عَدَدَ خَلقِهِ، وَرِضَا نَفسِهِ، وَزِنَةَ عَرشِهِ، وَمِدَادَ كَلِمَاتِهِ", transliteration: "Subḥāna llāhi wa-bi-ḥamdihi, ʿadada khalqihi, wa-riḍā nafsihi, wa-zinata ʿarshihi, wa-midāda kalimātih", translation: "Glory be to Allah and praise be to Him, as many times as the number of His creation, as much as pleases Him, as much as the weight of His Throne, and as much as the ink of His words",
                source: "Muslim 2726"),
    CommonDhikr(arabicText: "أَستَغفِرُ اللَّهَ وَأَتُوبُ إِلَيهِ", transliteration: "Astaghfiru llāha wa-atūbu ilayh", translation: "I seek the forgiveness of Allah and turn to Him in repentance",
                source: "Bukhārī 6307"),
    CommonDhikr(arabicText: "سُبحَانَ اللَّهِ وَبِحَمدِهِ، أَستَغفِرُ اللَّهَ وَأَتُوبُ إِلَيهِ", transliteration: "Subḥāna llāhi wa-bi-ḥamdihi, astaghfiru llāha wa-atūbu ilayh", translation: "Glory be to Allah and praise be to Him; I seek the forgiveness of Allah and turn to Him in repentance",
                source: "Muslim 484"),
    CommonDhikr(arabicText: "رَبِّ اغفِر لِي وَتُب عَلَيَّ، إِنَّكَ أَنتَ التَّوَّابُ الرَّحِيمُ", transliteration: "Rabbi ghfir lī wa-tub ʿalayya, innaka anta t-tawwābu r-raḥīm", translation: "My Lord, forgive me and accept my repentance; indeed, You are the Accepter of repentance, the Most Merciful",
                source: "Abū Dāwūd 1516, Ṣaḥīḥ"),
    CommonDhikr(arabicText: "لَا إِلَٰهَ إِلَّا أَنتَ سُبحَانَكَ إِنِّي كُنتُ مِنَ الظَّالِمِينَ", transliteration: "Lā ilāha illā anta subḥānaka innī kuntu mina ẓ-ẓālimīn", translation: "There is no deity except You; glory be to You. Indeed, I have been of the wrongdoers",
                source: "Quran 21:87; Tirmidhī 3505, Ṣaḥīḥ"),
    CommonDhikr(arabicText: "حَسبُنَا اللَّهُ وَنِعمَ الوَكِيلُ", transliteration: "Ḥasbunā llāhu wa-niʿma l-wakīl", translation: "Allah is sufficient for us, and He is the best Disposer of affairs",
                source: "Quran 3:173; Bukhārī 4563"),
    CommonDhikr(arabicText: "رَضِيتُ بِاللَّهِ رَبًّا، وَبِالإِسلَامِ دِينًا، وَبِمُحَمَّدٍ رَسُولًا", transliteration: "Raḍītu bi-llāhi rabban, wa-bi-l-islāmi dīnan, wa-bi-muḥammadin rasūlā", translation: "I am pleased with Allah as my Lord, with Islam as my religion, and with Muḥammad as Messenger",
                source: "Abū Dāwūd 1529, Ṣaḥīḥ; Muslim 1884"),
    CommonDhikr(arabicText: "سُبحَانَ اللَّهِ العَظِيمِ وَبِحَمدِهِ", transliteration: "Subḥāna llāhi l-ʿaẓīmi wa-bi-ḥamdih", translation: "Glory be to Allah, the Most Great, and praise be to Him",
                source: "Tirmidhī 3464, Ṣaḥīḥ"),
    CommonDhikr(arabicText: "الحَمدُ لِلَّهِ حَمدًا كَثِيرًا طَيِّبًا مُبَارَكًا فِيهِ", transliteration: "Al-ḥamdu li-llāhi ḥamdan kathīran ṭayyiban mubārakan fīh", translation: "Praise be to Allah, abundant, good and blessed praise",
                source: "Bukhārī 799"),
    CommonDhikr(arabicText: "اللَّهُ أَكبَرُ كَبِيرًا، وَالحَمدُ لِلَّهِ كَثِيرًا، وَسُبحَانَ اللَّهِ بُكرَةً وَأَصِيلًا", transliteration: "Allāhu akbaru kabīrā, wa-l-ḥamdu li-llāhi kathīrā, wa-subḥāna llāhi bukratan wa-aṣīlā", translation: "Allah is the Greatest, truly great; abundant praise be to Allah; and glory be to Allah, morning and evening",
                source: "Muslim 601"),
    CommonDhikr(arabicText: "سُبحَانَ المَلِكِ القُدُّوسِ", transliteration: "Subḥāna l-maliki l-quddūs", translation: "Glory be to the King, the Most Holy",
                source: "Abū Dāwūd 1430, Ṣaḥīḥ"),
    CommonDhikr(arabicText: "سُبحَانَكَ اللَّهُمَّ وَبِحَمدِكَ، أَشهَدُ أَن لَا إِلَٰهَ إِلَّا أَنتَ، أَستَغفِرُكَ وَأَتُوبُ إِلَيكَ", transliteration: "Subḥānaka llāhumma wa-bi-ḥamdika, ashhadu an lā ilāha illā anta, astaghfiruka wa-atūbu ilayk", translation: "Glory be to You, O Allah, and praise be to You. I bear witness that there is no deity worthy of worship except You. I seek Your forgiveness and turn to You in repentance",
                source: "Tirmidhī 3433, Ṣaḥīḥ"),
    CommonDhikr(arabicText: "اللَّهُمَّ أَعِنِّي عَلَىٰ ذِكرِكَ وَشُكرِكَ وَحُسنِ عِبَادَتِكَ", transliteration: "Allāhumma aʿinnī ʿalā dhikrika wa-shukrika wa-ḥusni ʿibādatik", translation: "O Allah, help me to remember You, to thank You, and to worship You well",
                source: "Abū Dāwūd 1522, Ṣaḥīḥ"),
    CommonDhikr(arabicText: "بِسمِ اللَّهِ الَّذِي لَا يَضُرُّ مَعَ اسمِهِ شَيءٌ فِي الأَرضِ وَلَا فِي السَّمَاءِ وَهُوَ السَّمِيعُ العَلِيمُ", transliteration: "Bismi llāhi lladhī lā yaḍurru maʿa smihi shayʾun fī l-arḍi wa-lā fī s-samāʾi, wa-huwa s-samīʿu l-ʿalīm", translation: "In the name of Allah, with whose name nothing on earth or in the heavens can cause harm, and He is the All-Hearing, the All-Knowing",
                source: "Abū Dāwūd 5088; Tirmidhī 3388, ḥasan Ṣaḥīḥ"),
    CommonDhikr(arabicText: "أَعُوذُ بِكَلِمَاتِ اللَّهِ التَّامَّاتِ مِن شَرِّ مَا خَلَقَ", transliteration: "Aʿūdhu bi-kalimāti llāhi t-tāmmāti min sharri mā khalaq", translation: "I seek refuge in the perfect words of Allah from the evil of what He has created",
                source: "Muslim 2708"),
]

/// The soft accent wash behind the row being read aloud. Its OWN view because it is the only per-row
/// piece that tracks the speech queue: when AdhkarRow itself observed `ArabicSpeech`, every queue
/// advance during Listen All re-ran every row's body (re-folding all its highlight fields). Now a
/// queue advance re-renders just these washes and the Listen buttons.
///
/// On the phone it is the row's whole cell, the `rowWash` fill (Abu, 2026-10-09: every highlight
/// takes up the full row); the watch keeps its band behind the text.
private struct SpokenRowWash: View {
    @ObservedObject private var speech = ArabicSpeech.shared
    let text: String
    let color: Color

    var body: some View {
        let active = speech.currentText == text
        #if os(iOS)
        RowWashBackground(wash: active ? color.opacity(0.12) : nil, fade: 0.25)
        #else
        RoundedRectangle(cornerRadius: 12)
            .fill(active ? color.opacity(0.12) : .clear)
            .padding(.horizontal, -10)
            .padding(.vertical, -2)
            .animation(.easeInOut(duration: 0.25), value: active)
        #endif
    }
}

extension View {
    /// The phone's spoken-row wash: the row being read aloud wears the accent over its whole cell
    /// (`SpokenRowWash`). Apply it where the List holds the row, after `.equatable()`: from inside
    /// `AdhkarRow`'s body a cell background never reaches the List.
    func spokenRowWash(_ arabicText: String) -> some View {
        modifier(SpokenRowWashModifier(text: arabicText))
    }
}

/// See `spokenRowWash`.
private struct SpokenRowWashModifier: ViewModifier {
    @Environment(\.appearance) private var appearance

    let text: String

    func body(content: Content) -> some View {
        #if os(iOS)
        content.listRowBackground(SpokenRowWash(text: text, color: appearance.accent))
        #else
        content
        #endif
    }
}

#if os(iOS)
/// A dua or dhikr row's play control: the ayah row's round play button to the point, a 25 pt glyph on a 28 pt
/// surface, the height of the capsules beside it, with the finger's room reaching past it. A
/// "Listen" pill under every row until 2026-12-14: twenty-six of them down the dhikr page outshouted the
/// words they read.
struct RowPlayGlyph: View {
    @Environment(\.appearance) private var appearance
    let playing: Bool

    var body: some View {
        Image(systemName: playing ? "stop.circle.fill" : "play.circle")
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(width: 25, height: 25)
            .foregroundColor(appearance.accent)
            .frame(width: 28, height: 28)
            .contentSurface(circle: true, inRow: true)
            .padding(8)
            .contentShape(Rectangle())
            .padding(-8)
    }
}
#endif

/// The Listen/Stop control - the other speech-reactive piece, split out for the same reason. The ayah
/// row's round play button on the phone (`RowPlayGlyph`), and the watch's ayah row's on the watch.
private struct AdhkarListenButton: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var speech = ArabicSpeech.shared
    let text: String

    var body: some View {
        let isBeingSpoken = speech.currentText == text
        Button {
            settings.hapticFeedback()
            if isBeingSpoken {
                speech.stop()
            } else {
                // speak() cuts off whatever else was playing - one voice at a time.
                speech.speak(text, rate: 0.4)
            }
        } label: {
            #if os(iOS)
            RowPlayGlyph(playing: isBeingSpoken)
            #else
            Image(systemName: isBeingSpoken ? "stop.fill" : "play.fill")
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(settings.accentColor.color)
                .frame(width: 24, height: 24)
                .background(Circle().fill(settings.accentColor.color.opacity(isBeingSpoken ? 0.34 : 0.18)))
                // The finger's room reaches past the disc.
                .padding(8)
                .contentShape(Rectangle())
                .padding(-8)
            #endif
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isBeingSpoken ? String(localized: "Stop the recitation") : String(localized: "Hear the Arabic read aloud"))
    }
}

extension Settings {
    /// Every Settings field `AdhkarRow`'s body reads, folded into one compared input - the Islam-tab
    /// counterpart of `ayahRenderSettingsSignature`/`hadithRenderSettingsSignature`.
    var adhkarRenderSettingsSignature: String {
        [
            nonQuranArabicFontName,
            islamUsesCustomArabicFace ? "1" : "0",
            highlightAllahNamesIslam ? "1" : "0",
            hideIslamTashkeel ? "1" : "0",
            "\(arabicWriting.rawValue)",
            accentColor.rawValue,
            customAccentColorHex,
            // Whose verdict a Hisn al-Muslim dua's grade line puts first.
            hadithGrader
        ].joined(separator: "|")
    }
}

/// What the top of a Hisn al-Muslim dua's card says, as a hadith card's top line does: the book's own
/// number for the dua, where it stands on the page, and how many times it is said.
struct DuaCardBadges: Equatable {
    /// Hisn al-Muslim's number for the dua ("12"), its citation as the book numbers it.
    let number: String
    /// Its place on the page, from 1, and how many the page holds.
    let position: Int
    let count: Int
    /// How many times the book says to recite it; the capsule shows only above one.
    let repeatCount: Int
}

#if os(iOS)
/// A Hisn dua card's capsules, in the hadith card's grammar (`HadithRow`'s citation pill and its
/// "3 of 51" capsule): the citation in the accent, the place in grey, then the repeat count. They
/// stand in one row; where the play button beside them leaves no room the repeat count drops to a second,
/// and at the largest text sizes they stack.
struct DuaCardBadgeLine: View {
    @Environment(\.appearance) private var appearance
    let badges: DuaCardBadges
    /// The capsules' one height, growing with the text size: fixed at 28 points, the words stood
    /// taller than their capsule at the larger sizes (2026-12-25). One number for all three, so
    /// they stay the same height side by side.
    @ScaledMetric(relativeTo: .caption) private var capsuleHeight: CGFloat = 28

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                citation
                place
                repeats
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    citation
                    place
                }
                repeats
            }
            VStack(alignment: .leading, spacing: 6) {
                citation
                place
                repeats
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var citation: some View {
        HStack(spacing: 5) {
            Text(badges.number.localizedDigits)
                .font(.subheadline.monospacedDigit().weight(.semibold))
            Text("Hisn al-Muslim")
                .font(.caption.weight(.semibold))
        }
        .foregroundColor(appearance.accent)
        .lineLimit(1)
        .padding(.horizontal, 8)
        .frame(height: capsuleHeight)
        .contentSurface(interactive: false, inRow: true)
        .fixedSize()
        .accessibilityLabel(Text("Hisn al-Muslim \(badges.number.localizedDigits)"))
    }

    @ViewBuilder
    private var place: some View {
        if badges.count > 1 {
            capsule(String(localized: "\(badges.position) of \(badges.count)"))
                .accessibilityLabel(Text("Dua \(badges.position) of \(badges.count)"))
        }
    }

    @ViewBuilder
    private var repeats: some View {
        if badges.repeatCount > 1 {
            capsule(String(localized: "Recite \(badges.repeatCount)x"))
        }
    }

    private func capsule(_ text: String) -> some View {
        Text(text)
            .font(.caption.monospacedDigit().weight(.semibold))
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .padding(.horizontal, 8)
            .frame(height: capsuleHeight)
            .contentSurface(interactive: false, inRow: true)
            .fixedSize()
    }
}
#endif

/// A dua or a dhikr, wherever the app lists one, laid out as the ayah and hadith rows are (Abu, 2026-12-14:
/// "a lot of dua rows and dhikr rows look hideous lets make them look pretty"): the citation's capsule and
/// the round play button on top, the Arabic in the text's own colour at the right edge, the
/// transliteration in grey, then the meaning. Until then the Arabic was painted in the accent (beside
/// Allah's name in red, two loud colours on every line), a one-line dhikr sat flush left under an Arabic
/// page's worth of duas sitting right, and the citation and a worded pill made a strip under each row.
struct AdhkarRow: View, Equatable {
    @Environment(\.appearance) private var appearance
    let arabicText: String
    let transliteration: String
    let translation: String
    var useQuranicFont: Bool = false
    var searchQuery: String = ""
    /// Shows a small "hear it" button that reads the Arabic aloud with the system's Arabic voice. There are
    /// no recordings for adhkar and duas, so this is synthesized - the same best-effort TTS the alphabet
    /// screens use; the button only appears when the device actually has an Arabic voice.
    var speechEnabled: Bool = false
    /// The citation ("Bukhari 6306", "Quran 3:8"): the capsule on top of the row, or the line that closes a
    /// Hisn al-Muslim dua's card, whose capsule is the book's own number.
    var source: String? = nil
    /// The capsules on top of a Hisn al-Muslim dua's card (`DuaCardBadges`): nil on every other row.
    var badges: DuaCardBadges? = nil
    /// The dua's recitation (Hisn al-Muslim's, from hisnmuslim.com): set, it stands where the Listen
    /// button would, so a card has one way to hear it, and the reciter's voice over the system's.
    var recitation: URL? = nil
    /// What the citation opens (`DuaItem.sourceTarget`): set, the citation is a button to the whole
    /// narration or ayah the dua is taken from (Abu, 2026-12-01).
    var sourceTarget: DuaSourceTarget? = nil
    /// The graders' verdicts on a Hisn al-Muslim dua's narration, under its citation.
    var grades: [DuaGrade] = []
    /// Captured at construction; see `Settings.adhkarRenderSettingsSignature`.
    var renderSettingsSignature: String = Settings.shared.adhkarRenderSettingsSignature
    /// The row's id in its list, so "Scroll To" can land on it. Nil on rows that are not scroll
    /// targets (the AI matches).
    var rowID: String? = nil
    /// "Scroll To ...": clears the search and scrolls the list to this row's home - its own place in
    /// the list, or its collection on the Duas root. Excluded from `==` (a closure; the row's CONTENT
    /// decides a redraw). Nil where the screen has nowhere to scroll to.
    var onScrollTo: (() -> Void)? = nil
    var scrollLabel: String = String(localized: "Scroll To Dhikr")
    #if os(iOS)
    /// The link Share Dua / Share Dhikr offers (`DuaShareSheet`): the `dua=` or `dhikr=` link that opens
    /// this row in the app. Nil shares the words and the card only.
    var shareLink: AppLink? = nil
    /// Which word the menu says, Dua or Dhikr.
    var shareKind: DuaShareContent.Kind = .dua
    /// The Share sheet, raised by the row's own menu: on the row's content, a single view, never on
    /// the Section the body wraps it in (see `sheet-on-section-double-bridge`).
    @State private var sharing: DuaShareContent? = nil
    #endif

    /// The body lays out a full dhikr/dua (Arabic + transliteration + translation) - the expensive rows of
    /// the Adhkar and Dua screens, whose parents re-render on every Settings publish. The spoken-row wash
    /// and Listen button are child structs with their OWN speech subscriptions, so they keep updating
    /// during playback even while this body is skipped.
    static func == (l: Self, r: Self) -> Bool {
        l.arabicText == r.arabicText &&
        l.transliteration == r.transliteration &&
        l.translation == r.translation &&
        l.useQuranicFont == r.useQuranicFont &&
        l.searchQuery == r.searchQuery &&
        l.speechEnabled == r.speechEnabled &&
        l.source == r.source &&
        l.badges == r.badges &&
        l.recitation == r.recitation &&
        l.sourceTarget == r.sourceTarget &&
        l.grades == r.grades &&
        l.sameShare(as: r) &&
        l.renderSettingsSignature == r.renderSettingsSignature
    }

    private func sameShare(as other: Self) -> Bool {
        #if os(iOS)
        return shareLink == other.shareLink && shareKind == other.shareKind
        #else
        return true
        #endif
    }

    #if os(iOS)
    /// The row with its Share link and word set. A method rather than initializer arguments: the row
    /// is built in files the watch compiles too, where links do not exist.
    func shared(_ link: AppLink?, as kind: DuaShareContent.Kind) -> AdhkarRow {
        var row = self
        row.shareLink = link
        row.shareKind = kind
        return row
    }

    /// What the row's Share sends: its own words and the citation as it shows it.
    private var shareContent: DuaShareContent {
        DuaShareContent(kind: shareKind,
                        arabic: arabicText, transliteration: transliteration, translation: translation,
                        source: source.map(QuranSurahNames.naming), link: shareLink)
    }
    #endif

    private var arabicFont: Font {
        // Islam Settings' Arabic size grows the phone's cards; the watch keeps its own.
        useQuranicFont ? Font.arabic(appearance.islamArabicFontName, size: WatchMetric.pick((30 * appearance.islamArabicScale).rounded(), watch: 20))
                       : WatchMetric.pick(Font.arabicStyle(.title2, scale: appearance.islamArabicScale), watch: .body)
    }

    /// Whether `arabicFont` resolves to a bundled face, and so must opt out of the app-wide rounded design.
    private var usesCustomArabicFace: Bool {
        useQuranicFont && appearance.islamUsesCustomArabicFace
    }

    /// The row's one way to be heard: the recitation where there is one, the system's Arabic voice
    /// otherwise. The voice waits on `ArabicVoiceGate`: this row does not observe the speech engine, and
    /// the voice resolves after the first rows draw, so a plain check here left those rows with no button.
    @ViewBuilder
    private var listenControl: some View {
        #if os(iOS)
        if let recitation {
            HisnDuaAudioButton(url: recitation, round: true)
        } else if speechEnabled {
            ArabicVoiceGate { AdhkarListenButton(text: arabicText) }
        }
        #else
        if speechEnabled {
            ArabicVoiceGate { AdhkarListenButton(text: arabicText) }
        }
        #endif
    }

    /// The citation's words as the row shows them: a verse names its surah, "Quran Al-Anbya 21:87"
    /// (`QuranSurahNames.naming`).
    private var citation: String? { source.map(QuranSurahNames.naming) }

    #if os(iOS)
    /// What stands over the words: a Hisn dua's capsules or the citation's own, then the play button.
    @ViewBuilder
    private var topLine: some View {
        if badges == nil, citation == nil, recitation == nil {
            // Nothing but the voice: the gate holds the whole line, so a device with no Arabic voice spends
            // no space on it.
            if speechEnabled {
                ArabicVoiceGate {
                    AdhkarListenButton(text: arabicText)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
        } else {
            HStack(alignment: .top, spacing: 8) {
                if let badges {
                    DuaCardBadgeLine(badges: badges)
                } else if let citation {
                    citationCapsule(citation)
                }

                Spacer(minLength: 0)

                listenControl
            }
        }
    }

    /// The citation in the hadith row's capsule. In the accent, with a chevron, when a tap opens the whole
    /// narration or ayah; in grey when it only says where the words are from. One too long for a capsule
    /// is a plain line of text.
    @ViewBuilder
    private func citationCapsule(_ citation: String) -> some View {
        if let sourceTarget {
            DuaSourceButton(target: sourceTarget, showsMark: false) {
                citationLabel(citation, opens: true)
            }
        } else {
            citationLabel(citation, opens: false)
        }
    }

    private func citationLabel(_ citation: String, opens: Bool) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 5) {
                citationText(citation, color: opens ? appearance.accent : .secondary)
                    .lineLimit(1)
                if opens {
                    Image(systemName: "chevron.forward")
                        .font(.caption2.weight(.bold))
                        .foregroundColor(appearance.accent)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 10)
            .frame(minHeight: 28)
            .contentSurface(interactive: false, inRow: true)
            .fixedSize()

            citationText(citation, color: opens ? appearance.accent : .secondary)
                .frame(minHeight: 28)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
    #endif

    private func citationText(_ citation: String, color: Color) -> some View {
        HighlightedSnippet(
            source: citation,
            term: searchQuery,
            font: WatchMetric.pick(Font.caption, watch: Font.footnote).weight(.semibold),
            accent: appearance.accent,
            fg: color,
            guaranteeMatch: matches(citation)
        )
        // An English citation keeps its own direction; one shown in Arabic (`DuaItem.displayReference`)
        // takes the interface's.
        .leftToRightContent(!citation.isMostlyArabicScript)
    }

    var body: some View {
        Section {
            rowContent
        }
    }

    /// Folded copies of the row fields, cached by source string. `matches` used to fold each FULL field
    /// (a dua can be a paragraph) on every body pass while a search was active - four fresh folds per
    /// visible row per keystroke. The fields are immutable content, so the fold is computed once ever.
    private static let foldedFieldCache = NSCache<NSString, NSString>()

    private static func folded(_ field: String) -> String {
        if let cached = foldedFieldCache.object(forKey: field as NSString) { return cached as String }
        let folded = RemembranceSearch.blob(field)
        foldedFieldCache.setObject(folded as NSString, forKey: field as NSString)
        return folded
    }

    /// Guarantees a highlight only on the field(s) that actually contain the query (folded the same way the
    /// dhikr search itself matches), so a match in one field doesn't force-color the other two.
    private func matches(_ field: String) -> Bool {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return false }
        return Self.folded(field).containsAny(of: RemembranceSearch.spellings(of: query))
    }

    private var rowContent: some View {
        VStack(alignment: .leading, spacing: WatchMetric.pick(12, watch: 3)) {
            #if os(iOS)
            topLine
            #endif

            HighlightedSnippet(
                source: appearance.tashkeel(arabicText, searched: !searchQuery.isEmpty),
                term: searchQuery,
                font: arabicFont,
                accent: appearance.accent,
                fg: .primary,
                highlightAllahNames: appearance.highlightAllahIslam,
                guaranteeMatch: matches(arabicText)
            )
            .arabicFontDesign(custom: usesCustomArabicFace)
            .multilineTextAlignment(.trailing)
            .frame(maxWidth: .infinity, alignment: .trailing)
            // `.trailing` is the RIGHT edge only left to right: Arabic keeps the right edge in the Arabic
            // interface too, as in the hadith rows.
            .environment(\.layoutDirection, .leftToRight)
            // The classical faces carry a tall line box of their own, most of it under the line.
            .padding(.top, useQuranicFont ? WatchMetric.pick(-4, watch: -3) : 0)
            .padding(.bottom, useQuranicFont ? WatchMetric.pick(-12, watch: -4) : 0)

            VStack(alignment: .leading, spacing: WatchMetric.pick(6, watch: 2)) {
                HighlightedSnippet(
                    source: transliteration,
                    term: searchQuery,
                    font: WatchMetric.pick(.subheadline, watch: .footnote),
                    accent: appearance.accent,
                    fg: .secondary,
                    guaranteeMatch: matches(transliteration)
                )
                .fixedSize(horizontal: false, vertical: true)
                .leftToRightContent()

                HighlightedSnippet(
                    source: translation,
                    term: searchQuery,
                    font: WatchMetric.pick(.subheadline, watch: .caption2),
                    accent: appearance.accent,
                    fg: .primary,
                    highlightAllahNames: appearance.highlightAllahIslam,
                    guaranteeMatch: matches(translation)
                )
                .fixedSize(horizontal: false, vertical: true)
                .leftToRightContent()
            }

            #if os(iOS)
            // A Hisn dua's capsule is the book's own number, so the narration it is taken from closes the card.
            if badges != nil, let citation {
                if let sourceTarget {
                    DuaSourceButton(target: sourceTarget) { citationText(citation, color: .secondary) }
                } else {
                    citationText(citation, color: .secondary)
                }
                DuaGradeLine(grades: grades)
            }
            #else
            // The watch's closing line: the citation, then the worded Listen pill. Without a citation the
            // gate holds the whole line, so a watch with no Arabic voice spends no space on it.
            if let citation {
                HStack(spacing: 4) {
                    citationText(citation, color: .secondary)
                    Spacer(minLength: 4)
                    listenControl
                }
            } else if speechEnabled {
                ArabicVoiceGate {
                    HStack(spacing: 8) {
                        Spacer(minLength: 8)
                        AdhkarListenButton(text: arabicText)
                    }
                }
            }
            #endif
        }
        // Without this the List is free to hand these rows a height that truncates the long duas to a single
        // ellipsized line; it lets each block claim the height its text actually needs.
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, WatchMetric.pick(4, watch: 0))
        #if os(iOS)
        // The line between two rows spans the row. Left to the List, it started at the row's first
        // plain `Text`, the Listen button's word, and drew a short dash under each button.
        .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
        #endif
        // The row being read aloud carries a soft accent wash; during Listen All it walks down the
        // section one row at a time as the queue advances. (Its own observing view - see SpokenRowWash.)
        // On the phone it is the row's whole cell, applied where the List holds the row (`spokenRowWash`).
        #if os(watchOS)
        .background(SpokenRowWash(text: arabicText, color: appearance.accent))
        #endif
        #if os(iOS)
        .contextMenu {
            Button {
                Settings.shared.hapticFeedback()
                sharing = shareContent
            } label: {
                Label(shareContent.title, systemImage: "square.and.arrow.up")
            }

            CopyPartsMenuRow(arabic: arabicText, transliteration: transliteration, translation: translation)

            if let onScrollTo {
                Divider()

                Button {
                    Settings.shared.hapticFeedback()
                    onScrollTo()
                } label: {
                    Label(scrollLabel, systemImage: "arrow.down.circle")
                }
            }
        }
        // The reader's leading swipe on a search result: the search ends at the row's own place.
        .swipeActions(edge: .leading) {
            if let onScrollTo { ScrollDownButton(action: onScrollTo) }
        }
        .sheet(item: $sharing) { content in
            DuaShareSheet(content: content)
                .smallMediumSheetPresentation(startLarge: true)
        }
        #endif
        .modifier(OptionalRowID(id: rowID))
    }
}

/// `.id(_:)` only when the row has one: a shared placeholder id on every row would make them all "the
/// same" row to the scroll proxy.
private struct OptionalRowID: ViewModifier {
    let id: String?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let id {
            content.id(id)
        } else {
            content
        }
    }
}

struct AdhkarView: View {
    private let settings = Settings.shared
    @ObservedObject private var hadithSettings = HadithSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @State private var searchText = ""
    #if os(iOS)
    /// The "About" card's single open door (one @State + one destination on the List:
    /// every chip lives in the SAME List row, and two links in one row both fire).
    @State private var aboutDoor: SignsAboutDoor?
    #endif
    /// Apple Music-style bar minimization: true while scrolling down.
    @State private var barsCollapsed = false
    /// The dhikr a result asked to scroll to ("Scroll To Dhikr"), consumed once the search clears.
    @State private var scrollTarget: String?

    #if os(iOS)
    // AI (semantic) dhikr search - the hadith book search's exact grammar, over the remembrances:
    // on-device meaning matching over the English translations, shown automatically above the
    // keyword matches. No mode to enter; the section appears (with one-time build progress the
    // first time) whenever it can help.
    @ObservedObject private var semanticEngine = SemanticSearchEngine.shared
    @State private var aiHits: [CommonDhikr] = []
    @State private var aiSearchTask: Task<Void, Never>?

    private static let semanticCorpusID = "adhkar-en"

    /// True when the live query is one the semantic engine can answer (English text, long enough).
    private var aiQueryEligible: Bool {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return SemanticSearchEngine.isSupported
            && trimmed.count >= 3
            && !trimmed.containsArabicScript
    }

    private func prepareSemanticCorpus() {
        guard SemanticSearchEngine.isSupported, !semanticEngine.isReady(Self.semanticCorpusID) else { return }
        // The transliterated "title" plus the English text; the Arabic embeds to nothing anyway.
        let texts = commonDhikrItems.map { "\($0.transliteration) \($0.translation)" }
        // Keyed by the dhikr's own id, so index -> dhikr resolution survives any reorder of the source.
        let keys = commonDhikrItems.map(\.id)
        // v5 and v6 (2026-12-22, 12-23): respelled with marks (Scripts/transliteration_marks.py), which the engine folds away
        // before it embeds a word, so an earlier build in Caches holds stale texts.
        semanticEngine.prepare(corpusID: Self.semanticCorpusID, version: "v6-\(texts.count)", texts: texts, keys: keys)
    }

    private func runAISearch(query: String) {
        aiSearchTask?.cancel()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard SemanticSearchEngine.isSupported, trimmed.count >= 3, !trimmed.containsArabicScript else {
            if !aiHits.isEmpty { aiHits = [] }
            return
        }
        prepareSemanticCorpus()

        aiSearchTask = Task {
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else { return }
            let results = await semanticEngine.search(corpusID: Self.semanticCorpusID, query: trimmed, limit: 10)
            guard !Task.isCancelled else { return }
            // Resolve through the corpus KEYS (the dhikr's id), falling back to position only for
            // a corpus persisted before keys existed.
            let keys = await MainActor.run { semanticEngine.corpus(Self.semanticCorpusID)?.itemKeys }
            await MainActor.run {
                guard trimmed == searchText.trimmingCharacters(in: .whitespacesAndNewlines) else { return }
                // Plain apply: an animated section insert racing another async apply is the
                // collection-view assertion crash the Quran search hit.
                aiHits = results.compactMap { result in
                    if let keys, keys.indices.contains(result.index) {
                        let key = keys[result.index]
                        return commonDhikrItems.first(where: { $0.id == key })
                    }
                    return commonDhikrItems.indices.contains(result.index) ? commonDhikrItems[result.index] : nil
                }
            }
        }
    }

    // Ask AI: the on-device chat (`AskAIChatView`), opened from the ASK AI row above the matches
    // with the typed query as its first question - the Quran search's rule. Exists only on Apple
    // Intelligence devices (`OnDeviceAsk.isAvailable`).
    @State private var showAskAI = false
    /// The AI-vs-keyword segmented switch, shown only when BOTH result kinds exist. Reset to the
    /// AI list on every new query.
    @State private var showKeywordResults = false

    /// "ASK AI" with the sparkles glyph in the header gray, as the Quran search's `askAIHeader` draws it.
    private var askAIHeader: some View {
        HStack(spacing: 6) {
            Image(systemName: "sparkles")
            Text("ASK AI")

            Spacer()
        }
    }

    private var askPromptRow: some View {
        Button {
            settings.hapticFeedback()
            showAskAI = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.caption)

                Text("Ask AI about \u{201C}\(searchText.trimmingCharacters(in: .whitespacesAndNewlines))\u{201D}")
                    .font(.caption.weight(.semibold))

                Spacer()

                Image(systemName: "chevron.forward")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .foregroundColor(settings.accentColor.color)
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .contentSurface(clear: true, rectangle: true)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// The ASK AI section: the one-tap row that opens the chat with the query as its first question.
    @ViewBuilder
    private func askAISection(hasResults: Bool) -> some View {
        if OnDeviceAsk.isAvailable {
            Section(header: askAIHeader) { askPromptRow }
        }
    }

    private var resultsPickerSection: some View {
        Section {
            Picker("Results", selection: $showKeywordResults) {
                Text("AI Results").tag(false)
                Text("Keyword Results").tag(true)
            }
            .pickerStyle(.segmented)
        }
    }

    /// The AI (semantic) matches for the live query, shown automatically: build progress the first
    /// time, then the ranked matches - the same rows the keyword matches use. Deliberately SILENT
    /// otherwise (Arabic query, build failed, no semantic matches): an automatic section must
    /// never nag.
    @ViewBuilder
    private var aiMatchesSection: some View {
        if aiQueryEligible {
            if semanticEngine.isReady(Self.semanticCorpusID) {
                if !aiHits.isEmpty {
                    Section {
                        ForEach(aiHits, id: \.id) { dhikr in
                            AdhkarRow(
                                arabicText: dhikr.arabicText,
                                transliteration: dhikr.transliteration,
                                translation: dhikr.translation,
                                useQuranicFont: settings.useFontArabic,
                                searchQuery: searchText,
                                speechEnabled: true,
                                source: dhikr.source
                            )
                            // The same Share Dhikr, link and all, as the dhikr's own row.
                            .shared(dhikr.linkNumber.map { .dhikr($0) }, as: .dhikr)
                            .equatable()
                            .spokenRowWash(dhikr.arabicText)
                        }
                    } header: {
                        SectionPillHeader(title: String(localized: "AI MATCHES"), count: aiHits.count, icon: "sparkles")
                    }
                }
            } else if !semanticEngine.failedCorpora.contains(Self.semanticCorpusID) {
                Section { AISearchStatusRow(corpusID: Self.semanticCorpusID, failed: false) }
            }
        }
    }
    #endif

    var body: some View {
        // Both result kinds landed: ONE segmented switch decides which list fills the page (the
        // hadith book search's rule). With only one kind present, no picker - it just shows.
        #if os(iOS)
        let searchActive = !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let keywordMatchesExist = searchActive && commonDhikrItems.contains(where: { matchesSearch($0) })
        let showResultsPicker = !aiHits.isEmpty && keywordMatchesExist
        let keywordVisible = !showResultsPicker || showKeywordResults
        #else
        let keywordVisible = true
        #endif

        return ScrollViewReader { proxy in
        List {
            Group {
                #if os(iOS)
                if !searchActive {
                    ResourceHeroSection(ResourceHero(
                        eyebrow: String(localized: "REMEMBRANCE OF ALLAH"),
                        systemImage: "book.closed.fill",
                        headline: String(localized: "Unquestionably, by the remembrance of Allah hearts are assured."),
                        source: String(localized: "Quran 13:28"),
                        message: String(localized: "Words of praise, thanks and glorification from the Quran and the Sunnah, each in Arabic with its transliteration and meaning, to keep on your tongue through the day.")
                    ) {
                        DhikrFourWordsArt()
                    }.folding(.message).learnMore(proxy))

                    InPicturesSection {
                        NavigationLink(destination: LazyDestination { DhikrPicturesView() }) {
                            PictureDoorLabel(title: String(localized: "Dhikr in Pictures"),
                                             caption: String(localized: "The hundred after a prayer, what it is worth, and your day of remembrance")) {
                                HundredPlate()
                            }
                        }
                    }
                }
                #endif
                #if os(iOS)
                if searchActive {
                    askAISection(hasResults: !aiHits.isEmpty || keywordMatchesExist)
                    if showResultsPicker { resultsPickerSection }
                    // AI matches appear AUTOMATICALLY above the keyword results - no mode to enter.
                    if !showResultsPicker || !showKeywordResults { aiMatchesSection }
                }
                #endif
                if keywordVisible {
                    adhkarRows
                }
                etymologySection
                virtuesSection

                Section {
                    SpeechQualityHint()
                }
                #if os(iOS)
                AboutSignsSection(heading: String(localized: "About Dhikr & Remembrance"),
                                  systemImage: "book.closed",
                                  doors: [.allah, .tawhid, .makeDua],
                                  openDoor: $aboutDoor)
                #endif
            }
            .themedListRowBackground()
        }
        #if os(iOS)
        // Apple Music-style: the bottom bar minimizes while scrolling down, restores on scroll-up.
        .collapseBarsOnScroll($barsCollapsed)
        // Applied BEFORE the bottom bar below it: bottom safe-area insets stack outward, so the inset
        // added first sits nearest the content and later ones go underneath it. With the bar first, the
        // Now Playing player landed UNDER it (Abu, 2026-10-07). The Quran tab's order is the same.
        .applyConditionalListStyle()
        .adaptiveSafeArea(edge: .bottom) {
            // The Arabic face picker used to float here, above the search bar. It was the same control
            // on six screens writing one `settings.islamArabicFace`, which is a SETTING, not a reading
            // control - it now lives once, in Settings -> Islam Settings -> Arabic Text
            // (Abu, 2026-09-19). The bar is just the search bar again.
            VStack(spacing: SafeAreaInsetVStackSpacing.standard) {
                SearchBarWithShare(text: (AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut)),
                                   placeholder: String(localized: "Search dhikr"),
                                   share: PageShare(link: .resource("commonAdhkar"), title: String(localized: "Dhikr & Remembrances")))
                    .minimizedBarStyle(barsCollapsed)
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
            .padding(.horizontal, 24)
            .padding(.bottom, BottomBarCushion.standard)
            .background(Color.white.opacity(0.00001))
        }
        #elseif os(watchOS)
        .searchable(text: (AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut)), prompt: Text("Search"))
        #endif
        #if os(watchOS)
        // The watch has no floating bottom bar to order against, so it is styled here.
        .applyConditionalListStyle()
        #endif
        .compactListSectionSpacing()
        #if os(iOS)
        .aboutSignsDestination($aboutDoor)
        #endif
        #if os(watchOS)
        .navigationTitle("Dhikr")
        #else
        .islamPageBar()
        .navigationTitle("Dhikr & Remembrances")
        #endif
        #if os(iOS)
        .onChange(of: searchText) { text in
            // A new query starts back on the AI list.
            showKeywordResults = false
            runAISearch(query: text)
        }
        .sheet(isPresented: $showAskAI) {
            if #available(iOS 16.0, *) {
                AskAIChatSheet(initialQuestion: searchText)
            }
        }
        // The one-time vector build finishing mid-query: surface the results without another keystroke.
        .onChange(of: semanticEngine.readyCorpora) { ready in
            guard ready.contains(Self.semanticCorpusID) else { return }
            runAISearch(query: searchText)
        }
        #endif
        // A running "Listen All" queue must not follow the user out of this screen (it kept speaking -
        // and kept the ducking audio session alive - after navigating away).
        .onDisappear { DuaVoices.stop() }
        .onChange(of: scrollTarget) { target in
            guard let target else { return }
            // The search rows are still animating out; scroll once the full list is back.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                withAnimation { proxy.scrollTo(target, anchor: .top) }
                // Spent, so asking for the same one again scrolls again.
                scrollTarget = nil
            }
        }
        }
    }

    private func matchesSearch(_ dhikr: CommonDhikr) -> Bool {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return true }

        return dhikr.searchBlob.containsAny(of: RemembranceSearch.spellings(of: query))
    }

    /// One remembrance's row. The search filters the DATA (`adhkarRows`), not the row: a row that is
    /// an `if` is not one view by its type, and the List then deletes and re-inserts the section's
    /// off-screen rows when this page's body runs again after a scroll (measured 2026-11-17; see
    /// `SummaryTileGrid.body`).
    private func adhkarRow(_ dhikr: CommonDhikr) -> some View {
        let searching = !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return AdhkarRow(
            arabicText: dhikr.arabicText,
            transliteration: dhikr.transliteration,
            translation: dhikr.translation,
            useQuranicFont: settings.useFontArabic,
            searchQuery: searchText,
            speechEnabled: true,
            source: dhikr.source,
            rowID: dhikr.id,
            // Only while searching: with the full list showing, the row is already where it lives.
            onScrollTo: searching ? {
                withAnimation { searchText = "" }
                scrollTarget = dhikr.id
            } : nil
        )
        #if os(iOS)
        .shared(dhikr.linkNumber.map { .dhikr($0) }, as: .dhikr)
        #endif
        .equatable()
        .spokenRowWash(dhikr.arabicText)
    }

    /// "REMEMBRANCES OF ALLAH" over the list, with how many are shown and Listen All.
    private func remembrancesHeader(_ shown: [CommonDhikr]) -> some View {
        // One word on the watch: the long title broke mid-word beside the count and the button.
        SectionHeaderLine(WatchMetric.pick(String(localized: "REMEMBRANCES OF ALLAH"), watch: String(localized: "DHIKR")), icon: "heart.text.square") {
            // Count pill first (the SectionPillHeader rule); the pill plays every dhikr below, in order.
            CountPill(count: shown.count)

            ListenAllPill(texts: shown.map(\.arabicText))
        }
    }

    /// The article kit's etymology card (Abu, 2026-10-03: "make it pretty like pillars and beliefs").
    private var etymologySection: some View {
        Section(header: SectionIconHeader(String(localized: "ETYMOLOGY"), icon: "character.book.closed")) {
            ArticleEtymologyCard("Dhikr", arabic: "ذِكر", root: "ذ ك ر", rootLatin: "dh-k-r",
                                 coreMeaning: String(localized: "to remember, to mention, to be mindful"),
                                 text: String(localized: "Dhikr literally means remembrance or mentioning. It includes saying SubHaanAllah, AlHamdulillah, Allahu Akbar, reciting the Quran, and keeping Allah always present in the heart and tongue."))
                .heroInfo()
        }
    }

    @ViewBuilder
    private var adhkarRows: some View {
        let shown = commonDhikrItems.filter { matchesSearch($0) }
        #if os(iOS)
        // Every dhikr in a card of its own, as every dua of a collection is (`DuaCollectionView.duaCards`):
        // twenty-six of them behind hairlines in one card ran together (Abu, 2026-12-14). The header rides
        // on the first card's Section, since an empty Section of its own opens a gap under it. The branch
        // is round the Section, never round the row.
        let first = shown.first?.id
        ForEach(shown) { dhikr in
            if dhikr.id == first {
                Section(header: remembrancesHeader(shown)) { adhkarRow(dhikr) }
                    .readerSectionSpacing(compact: false)
            } else {
                Section { adhkarRow(dhikr) }
                    .readerSectionSpacing(compact: false)
            }
        }
        #else
        // The first dhikr leads the page (Abu, 2026-12-05, of the phone: "a lot of yap ... at the top
        // before getting to the meat"): the ayah and the opening words are with the virtues below.
        Section(header: remembrancesHeader(shown)) {
            ForEach(shown) { dhikr in
                adhkarRow(dhikr)
            }
        }
        #endif

        // The rows above vanish one by one as the query narrows; when they've ALL gone, say so
        // instead of leaving a silent gap.
        if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, shown.isEmpty {
            #if os(iOS)
            EmptyStateView(aiHits.isEmpty
                           ? String(localized: "No remembrances match your search.")
                           : String(localized: "No keyword matches; see the AI results above."),
                           symbol: "magnifyingglass")
            #else
            EmptyStateView("No remembrances match your search.", symbol: "magnifyingglass")
            #endif
        }
    }

    private var virtuesSection: some View {
        // A lead, the two quoted callouts, and a closing card: the Pillars & Beliefs page grammar.
        Section(header: SectionIconHeader(String(localized: "VIRTUES OF DHIKR"), icon: "sparkles")) {
            ArticleLead(String(localized: "Dhikr is a continuous awareness of Allah. It revives the heart, protects the soul, and keeps a believer steady in trials."),
                        eyebrow: String(localized: "IN SHORT"))

            ArticleCallout(
                bullets: [
                    String(localized: "So remember Me; I will remember you. And be grateful to Me and do not deny Me. (Quran 2:152)"),
                    String(localized: "Unquestionably, by the remembrance of Allah hearts are assured. (Quran 13:28)"),
                    String(localized: "O you who have believed, remember Allah with much remembrance. (Quran 33:41)"),
                    String(localized: "Indeed, the Muslim men and Muslim women, the believing men and believing women, the obedient men and obedient women, the truthful men and truthful women, the patient men and patient women, the humble men and humble women, the charitable men and charitable women, the fasting men and fasting women, the men who guard their private parts and the women who do so, and the men who remember Allah often and the women who do so: for them Allah has prepared forgiveness and a great reward. (Quran 33:35)")
                ],
                title: String(localized: "Quranic Reminders"),
                systemImage: "book.closed.fill"
            )
            .articleCardRow()

            ArticleCallout(
                bullets: [
                    String(localized: "The best of your deeds, and the purest with your Master, is the remembrance of Allah. (Tirmidhi 3377, Sahih)"),
                    String(localized: "Two words are light on the tongue, heavy on the Scale, and beloved to the Most Merciful: SubHaanAllahi wa biHamdihi, SubHaanAllahil ADheem. (Bukhari 6682; Muslim 2694)"),
                    String(localized: "Keep your tongue moist with the remembrance of Allah. (Tirmidhi 3375, hasan)")
                ],
                title: String(localized: "Prophetic Encouragement"),
                systemImage: "quote.bubble.fill"
            )
            .articleCardRow()

            ArticleClosing(String(localized: "Make dhikr a daily rhythm: morning, evening, after Salaah, before sleep, and during ordinary moments. A heart that remembers Allah does not stay empty."))
                .articleCardRow()
        }
    }
}

#Preview {
    AlIslamPreviewContainer {
        AdhkarView()
    }
}
