#if os(iOS)
import SwiftUI

/// One credited source, as data: what it is, whose it is, the line the Credits pages print, its link, and the
/// words a searcher types for it. Shared by the pages' own search and by the Settings search
/// (`SettingsSearchEntry.creditEntries`), whose results open the credit's page on its row.
struct CreditItem: Identifiable, Hashable {
    /// The tab a credit belongs to. The Credits page prints one card of doors per group, in this order,
    /// and skips a group no credit in this app belongs to (Al-Adhan has no hadith books, so it
    /// prints no HADITH card at all).
    enum Group: String, CaseIterable {
        case adhan = "Prayer Times"
        case quran = "Quran"
        case hadith = "Hadith"
        /// The Islam tab's own libraries: the Names, Hisn al-Muslim, the Miracles articles,
        /// the hadith encyclopedia behind the topic pages, and the Journal.
        case islam = "Islam"

        /// The tab's own color, on its doors' chips.
        var tint: Color {
            switch self {
            case .adhan: return SettingsTint.prayer
            case .quran: return SettingsTint.quran
            case .hadith: return SettingsTint.hadith
            case .islam: return SettingsTint.islam
            }
        }

        /// The parts of this group that this app credits, in `Part`'s own order.
        var parts: [Part] { CreditItem.partsPresent.filter { $0.group == self } }
    }

    /// One door on the Credits page, and the page behind it (Abu, 2026-12-29: "make it split up and divided
    /// and make it beautiful"). It was one page of 66 credits under four headers, forty of them under
    /// QURAN; a part holds seven at most, so a page is read without hunting. A new credit joins the part it
    /// fits; a new part needs at least three of its own. The raw value is the English title, which the
    /// Settings search's breadcrumb translates by the word.
    enum Part: String, CaseIterable, Identifiable {
        case sky = "Prayer Times and Moon"
        case sounds = "Adhan and Alert Sounds"
        case arabicText = "Arabic Text and Qiraat"
        case fonts = "Fonts"
        case translations = "Translations"
        case recitations = "Recitations"
        case words = "Words and Grammar"
        case topics = "Topics and Similar Ayahs"
        case tafsir = "Tafsir and Surah Info"
        case tajweed = "Tajweed and Search"
        case books = "Books and Gradings"
        case musnad = "Musnad Ahmad"
        case library = "Names, Duas and Articles"
        case tools = "Maps and Tools"

        var id: String { rawValue }

        var group: Group {
            switch self {
            case .sky, .sounds: return .adhan
            case .arabicText, .fonts, .translations, .recitations, .words, .topics, .tafsir, .tajweed: return .quran
            case .books, .musnad: return .hadith
            case .library, .tools: return .islam
            }
        }

        var title: String {
            switch self {
            case .sky: return String(localized: "Prayer Times and Moon")
            case .sounds: return String(localized: "Adhan and Alert Sounds")
            case .arabicText: return String(localized: "Arabic Text and Qiraat")
            case .fonts: return String(localized: "Fonts")
            case .translations: return String(localized: "Translations")
            case .recitations: return String(localized: "Recitations")
            case .words: return String(localized: "Words and Grammar")
            case .topics: return String(localized: "Topics and Similar Ayahs")
            case .tafsir: return String(localized: "Tafsir and Surah Info")
            case .tajweed: return String(localized: "Tajweed and Search")
            case .books: return String(localized: "Books and Gradings")
            case .musnad: return String(localized: "Musnad Ahmad")
            case .library: return String(localized: "Names, Duas and Articles")
            case .tools: return String(localized: "Maps and Tools")
            }
        }

        /// What is behind the door, on one line.
        var caption: String {
            switch self {
            case .sky: return String(localized: "The calculations, the moon, the crescent")
            case .sounds: return String(localized: "Every adhan and every alert tone")
            case .arabicText: return String(localized: "The mushaf's words, pages and readings")
            case .fonts: return String(localized: "Uthmani, Indopak, Kufi, Hijazi and Amiri")
            case .translations: return String(localized: "English, other languages, footnotes")
            case .recitations: return String(localized: "Surahs, ayahs and their timings")
            case .words: return String(localized: "Word by word, roots, Word of the Day")
            case .topics: return String(localized: "Themes, concepts, repeated phrases")
            case .tafsir: return String(localized: "Commentary, introductions, outlines")
            case .tajweed: return String(localized: "Lessons, search, themes, reminders")
            case .books: return String(localized: "The collections and their gradings")
            case .musnad: return String(localized: "Its Arabic text, numbers and open copy")
            case .library: return String(localized: "The 99 Names, Hisn al-Muslim, answers")
            case .tools: return String(localized: "Hajj Map, Journal, Rakah Counter")
            }
        }

        var symbol: String {
            switch self {
            case .sky: return "moon.stars.fill"
            case .sounds: return "speaker.wave.2.fill"
            case .arabicText: return "book.fill"
            case .fonts: return NewerSymbol.named("textformat.ar")
            case .translations: return "character.book.closed.fill"
            case .recitations: return "headphones"
            case .words: return "text.magnifyingglass"
            case .topics: return "square.stack.3d.up.fill"
            case .tafsir: return "text.book.closed.fill"
            case .tajweed: return "graduationcap.fill"
            case .books: return "books.vertical.fill"
            case .musnad: return "scroll.fill"
            case .library: return "hands.sparkles.fill"
            case .tools: return "map.fill"
            }
        }
    }

    /// The license a source is used under, where its line names one. The badge repeats what the line says in
    /// full; it never says more than the line, so a source whose line names no license has no badge.
    enum License: String {
        case cc0 = "CC0"
        case ccBy = "CC BY 4.0"
        case ccBySA = "CC BY-SA 4.0"
        case ccBySA3 = "CC BY-SA 3.0"
        case ccByNC = "CC BY-NC 4.0"
        case ccByNCSA = "CC BY-NC-SA 4.0"
        case ofl = "SIL OFL 1.1"
        case odbl = "ODbL 1.0"
        case permission

        var label: String {
            self == .permission ? String(localized: "With Permission") : rawValue
        }
    }

    /// Stable slug: the row id on its page and the Settings search destination.
    let id: String
    /// "What it is: whose it is", the name a Settings search result shows ("Arabic text and qiraat data:
    /// KFGQPC"). A credit's row sets the two halves on two lines (`work`, `people`).
    let title: String
    /// The full credit line, word for word: some licenses ask for these words.
    let detail: String
    let url: String
    let part: Part
    var license: License? = nil
    /// Whose it is, for a title that does not say it after a colon, or says it in the middle of a sentence.
    var who: String? = nil
    /// Words the line does not carry but a searcher might type.
    var keywords: String = ""

    var group: Group { part.group }
    var rowID: String { "credit_\(id)" }

    /// The title's two halves, cut at its colon. Every translation of a title keeps one (French with a space
    /// before it), and `CreditsTests` holds every title to it, so the rows needed no new strings.
    private var halves: (work: String, people: String?) {
        guard let colon = title.firstIndex(where: { $0 == ":" || $0 == "\u{FF1A}" }) else { return (title, nil) }
        return (title[..<colon].trimmingCharacters(in: .whitespacesAndNewlines),
                title[title.index(after: colon)...].trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// What it is: "Kufi Quran font".
    var work: String {
        let halves = halves
        return halves.people == nil ? withoutLicense(halves.work) : halves.work
    }

    /// Whose it is: "Noto Kufi Arabic".
    var people: String? { who ?? halves.people.map(withoutLicense) }

    /// A title ends with its license in brackets where it has one ("Adam-synagda (CC0)"); on the row the
    /// badge says it.
    private func withoutLicense(_ text: String) -> String {
        guard let license, license != .permission, let last = text.last, last == ")" || last == "\u{FF09}",
              let open = text.lastIndex(where: { $0 == "(" || $0 == "\u{FF08}" }) else { return text }
        return text[..<open].trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The site the row opens: "github.com".
    var site: String {
        let host = URL(string: url)?.host ?? url
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    static let all: [CreditItem] = [
        // Prayer times
        CreditItem(id: "adhan-calculations", title: String(localized: "Adhan calculations: Batoul Apps"),
                   detail: String(localized: "Credit for the Adhan calculations, which does everything offline on the device, goes to Batoul Apps"),
                   url: "https://github.com/batoulapps/adhan-swift", part: .sky, keywords: "prayer times library swift"),
        CreditItem(id: "adhan-sounds", title: String(localized: "Adhan sounds: Omar Al-Ejel"),
                   detail: String(localized: "Credit for the Adhan sounds goes to Omar Al-Ejel"),
                   url: "https://github.com/oalejel/Athan-Utility", part: .sounds, keywords: "audio athan utility"),
        CreditItem(id: "serene-adhan", title: String(localized: "Serene adhan: Adam-synagda (CC0)"),
                   detail: String(localized: "The Serene adhan is \"Beautiful adhan\" by Adam-synagda (CC0, via Wikimedia Commons), trimmed and loudness-normalized"),
                   url: "https://commons.wikimedia.org/wiki/File:Beautiful_adhan.ogg", part: .sounds, license: .cc0, keywords: "audio sound license"),
        CreditItem(id: "aaqib-adhan", title: String(localized: "Aaqib Azeez adhan (CC BY-SA 4.0)"),
                   detail: String(localized: "The Aaqib Azeez adhan is by Aaqib Azeez (CC BY-SA 4.0, via Wikimedia Commons), trimmed and loudness-normalized; the clips remain CC BY-SA 4.0"),
                   url: "https://commons.wikimedia.org/wiki/File:The_Adhan_-_Muslim_Call_to_Prayer_-_Aaqib_Azeez.mp3", part: .sounds, license: .ccBySA, who: "Aaqib Azeez", keywords: "audio sound license"),
        CreditItem(id: "mishary-adhan", title: String(localized: "Adhan: Mishary Alafasy"),
                   detail: String(localized: "The adhan by Mishary Alafasy comes from Islamic Network (aladhan.com)"),
                   url: "https://aladhan.com/download-adhans", part: .sounds, keywords: "audio sound rashid afasy mishari"),
        CreditItem(id: "takbir-tone", title: String(localized: "Takbir alert tone: Aaqib Azeez (CC BY-SA 4.0)"),
                   detail: String(localized: "The Takbir alert tone is the opening takbir pair of the Aaqib Azeez adhan (CC BY-SA 4.0, via Wikimedia Commons), trimmed and loudness-normalized; the clip remains CC BY-SA 4.0"),
                   url: "https://commons.wikimedia.org/wiki/File:The_Adhan_-_Muslim_Call_to_Prayer_-_Aaqib_Azeez.mp3", part: .sounds, license: .ccBySA, keywords: "notification sound reminder"),
        CreditItem(id: "chime-tone", title: String(localized: "Chime alert tone: GabFitzgerald (CC0)"),
                   detail: String(localized: "The Chime alert tone is \"[UI Sound] Approval - High Pitched Bell Synth\" by GabFitzgerald (CC0, via Freesound), trimmed, repeated, and loudness-normalized"),
                   url: "https://freesound.org/people/GabFitzgerald/sounds/625174/", part: .sounds, license: .cc0, keywords: "notification sound reminder"),
        CreditItem(id: "ring-tone", title: String(localized: "Ring alert tone: Vendarro (CC0)"),
                   detail: String(localized: "The Ring alert tone is \"Signal-Ring 1\" by Vendarro (CC0, via Freesound), trimmed, repeated, and loudness-normalized"),
                   url: "https://freesound.org/people/Vendarro/sounds/399315/", part: .sounds, license: .cc0, keywords: "notification sound reminder"),
        CreditItem(id: "alarm-tone", title: String(localized: "Alarm alert tone: Kesu (CC0)"),
                   detail: String(localized: "The Alarm alert tone is \"Alarm clock beep\" by Kesu (CC0, via Freesound), trimmed, repeated, and loudness-normalized"),
                   url: "https://freesound.org/people/Kesu/sounds/182351/", part: .sounds, license: .cc0, keywords: "notification sound reminder"),
        CreditItem(id: "moon-phase", title: String(localized: "Moon phase algorithm: SunCalc"),
                   detail: String(localized: "Credit for the moon phase algorithm behind the sky card and the Moon widgets goes to SunCalc by Vladimir Agafonkin, built on the lunar theory in Meeus' Astronomical Algorithms"),
                   url: "https://github.com/mourner/suncalc", part: .sky, keywords: "lunar hijri widget sky"),
        CreditItem(id: "moon-globe", title: String(localized: "3D moon maps: NASA's Scientific Visualization Studio"),
                   detail: String(localized: "The 3D moon opened from the sky card is drawn with the CGI Moon Kit by NASA's Scientific Visualization Studio (Ernie Wright, with Noah Petro): its color map from the Lunar Reconnaissance Orbiter Camera and its elevation map from the Lunar Orbiter Laser Altimeter"),
                   url: "https://svs.gsfc.nasa.gov/4720", part: .sky, keywords: "nasa lro lroc lola lunar globe texture 3d moon"),
        CreditItem(id: "crescent-visibility", title: String(localized: "Seeing the new crescent: HM Nautical Almanac Office"),
                   detail: String(localized: "New Crescent in AR judges whether the crescent can be seen by the test B. D. Yallop drew from 295 recorded sightings, published by HM Nautical Almanac Office as Technical Note 69"),
                   url: "https://webspace.science.uu.nl/~gent0113/islam/downloads/naotn_69.pdf", part: .sky, keywords: "hilal moon sighting yallop crescent ar"),

        // Quran
        CreditItem(id: "kfgqpc-text", title: String(localized: "Arabic text and qiraat data: KFGQPC"),
                   detail: String(localized: "Credit for all the Quranic Arabic text and all qiraat/riwayaat data goes to quran-data-kfgqpc (KFGQPC)"),
                   url: "https://github.com/thetruetruth/quran-data-kfgqpc", part: .arabicText, keywords: "king fahd complex uthmani hafs warsh qaloon riwayah readings"),
        CreditItem(id: "islamweb", title: String(localized: "Printed mushaf PDFs and beta qiraat text: Islamweb"),
                   detail: String(localized: "Credit for the printed mushaf PDFs of the nineteen riwayat other than Hafs, the Islamweb edition of the Hafs printed mushaf, and the beta qiraat text goes to Islamweb"),
                   url: "https://www.islamweb.net", part: .arabicText, keywords: "mushaf pdf riwayah beta"),
        CreditItem(id: "hafs-facsimile-layout", title: String(localized: "Hafs printed-mushaf page layout: Quran.com"),
                   detail: String(localized: "The Hafs printed mushaf is set by this app from its own KFGQPC text; its line breaks follow the Madinah Mushaf (1421 AH print) as published in the Quran.com word-by-word data"),
                   url: "https://quran.com", part: .arabicText, keywords: "mushaf pdf hafs madinah lines layout"),
        CreditItem(id: "quran-com-qiraat", title: String(localized: "Readings of the Ten: Quran.com (Quran Foundation)"),
                   detail: String(localized: "Credit for the annotated variant readings under an ayah (who among the Ten reads which form, with its meaning and notes) goes to the qiraat reference of Quran.com by the Quran Foundation"),
                   url: "https://quran.com/1:4/qiraat", part: .arabicText, keywords: "qiraat readings variants ten imams transmitters"),
        CreditItem(id: "qiraathub", title: String(localized: "Qiraat companion reference: QiraatHub"),
                   detail: String(localized: "Credit for the qiraat guide's companion reference on the ten imams and twenty narrators goes to QiraatHub"),
                   url: "https://qiraathub.com/", part: .arabicText, keywords: "imams narrators readings"),
        CreditItem(id: "tilawa-qiraat-explorer", title: String(localized: "Qiraat Explorer and place index: Tilawa and Quran.com"),
                   detail: String(localized: "Credit for the Qiraat Explorer's idea (every place the riwayat differ, by ayah and by surah) and for the worked examples on each narrator's page (where he differs from Hafs, with a recording where one exists) goes to Tilawa, by my friend Jamil Hammoudeh; the place index is computed from this app's own riwayah texts, and the readings' meanings draw on Quran.com's qiraat reference"),
                   url: "https://github.com/jamilhammoudeh/quran-app", part: .arabicText, keywords: "qiraat explorer riwayat differences tilawa"),
        CreditItem(id: "saheeh", title: String(localized: "Saheeh International translation: Global Quran"),
                   detail: String(localized: "Credit for the English Saheeh International translation of the Quran data goes to Global Quran"),
                   url: "https://globalquran.com/", part: .translations, keywords: "english translation"),
        CreditItem(id: "saheeh-footnotes", title: String(localized: "Saheeh International footnotes: QuranEnc.com"),
                   detail: String(localized: "Credit for the footnotes in Saheeh International goes to its publisher, Noor International Center, and to QuranEnc.com (Encyclopedia of the Noble Quran), version \(TranslationFootnotes.saheeh.version ?? "1.1.2"). Their words are as published; the app numbers them from 1 in each ayah"),
                   url: "https://quranenc.com/en/browse/english_saheeh", part: .translations, keywords: "english translation footnotes notes noor international"),
        CreditItem(id: "clear-quran", title: String(localized: "Clear Quran translation and footnotes: Dr. Mustafa Khattab"),
                   detail: String(localized: "The Clear Quran® by Dr. Mustafa Khattab, the translation and its footnotes, used with permission. The words are the book's; the app numbers the footnotes from 1 in each ayah"),
                   url: "https://theclearquran.org/", part: .translations, license: .permission, keywords: "english translation footnotes notes khattab"),
        CreditItem(id: "transliteration", title: String(localized: "English transliteration: the app's own"),
                   detail: String(localized: "The ayah transliteration is made by the app from its own Arabic text of Ḥafṣ, in the spelling every other page uses, and checked against Risan Bagja Pradana's quran-json, where the app's first transliteration came from"),
                   url: "https://github.com/risan/quran-json", part: .translations, who: String(localized: "The app's own"), keywords: "quran json latin pronunciation tarteel qul"),
        CreditItem(id: "translation-api", title: String(localized: "Translation comparison API: Al Quran Cloud"),
                   detail: String(localized: "Credit for the English Quran translation comparison API goes to Al Quran Cloud"),
                   url: "https://alquran.cloud/api", part: .translations, keywords: "translations compare"),
        CreditItem(id: "uthmani-fonts", title: String(localized: "Uthmani Quran fonts: KFGQPC"),
                   detail: String(localized: "Credit for the Uthmani Quran fonts (the Hafs face, and the Warsh face behind the Maghribi script style) goes to King Fahad Complex (KFGQPC)"),
                   url: "https://qul.tarteel.ai/resources/font/245", part: .fonts, keywords: "font typeface script hafs warsh maghribi"),
        CreditItem(id: "indopak-font", title: String(localized: "Indopak Nastaleeq font: Ayman Siddiqui and R. Siddiqua"),
                   detail: String(localized: "Credit for the Indopak Nastaleeq Quran font goes to Ayman Siddiqui and R. Siddiqua"),
                   url: "https://qul.tarteel.ai/resources/font/242", part: .fonts, keywords: "font typeface script urdu"),
        CreditItem(id: "kufi-font", title: String(localized: "Kufi Quran font: Noto Kufi Arabic"),
                   detail: String(localized: "Credit for the Kufi Quran font (Noto Kufi Arabic) goes to the Noto Project Authors at Google, used under the SIL Open Font License 1.1"),
                   url: "https://fonts.google.com/noto/specimen/Noto+Kufi+Arabic", part: .fonts, license: .ofl, keywords: "font typeface script google"),
        CreditItem(id: "hijazi-font", title: String(localized: "Hijazi Quran font: Khalid Alabdullah"),
                   detail: String(localized: "Credit for the Hijazi Quran font goes to Khalid Alabdullah, whose hijazifont models the hand of the earliest mushafs (CC BY-NC 4.0, used with the author's permission); the vowel marks, hamza, digits and mark positioning of Al-Islam Hijazi, in its light, bold and dot-vowel styles, were added by this app"),
                   url: "https://github.com/khalidalabdullah/hijazifont", part: .fonts, license: .ccByNC, keywords: "font typeface script early mushaf"),
        CreditItem(id: "amiri-font", title: String(localized: "Amiri font (frame labels of the Hafs printed mushaf)"),
                   detail: String(localized: "The surah and juz labels, surah banners' notes and page numbers of the Hafs printed mushaf are set in Amiri by Khaled Hosny, SIL Open Font License 1.1"),
                   url: "https://github.com/aliftype/amiri", part: .fonts, license: .ofl, who: "Khaled Hosny", keywords: "naskh font ofl mushaf pdf"),
        CreditItem(id: "mp3quran", title: String(localized: "Surah recitations: MP3 Quran"),
                   detail: String(localized: "Credit for the Surah Quran Recitations goes to MP3 Quran"),
                   url: "https://mp3quran.net/eng", part: .recitations, keywords: "audio reciters reciter listen"),
        CreditItem(id: "quranenc", title: String(localized: "The Quran in other languages: QuranEnc.com"),
                   detail: String(localized: "Credit for most of the downloaded translations, their footnotes, and the Translation Audio of twelve languages goes to their publishers and to QuranEnc.com (Encyclopedia of the Noble Quran). The text is shown as published, and the translator and version are named under it"),
                   url: "https://quranenc.com", part: .translations, keywords: "translation languages urdu french indonesian audio noble encyclopedia hilali khan rowwad english"),
        CreditItem(id: "alquran-cloud-translations", title: String(localized: "The Quran in other languages: Al Quran Cloud"),
                   detail: String(localized: "Credit for the remaining downloaded translations, and for the Translation Audio in English, Kazakh, Russian, Turkish, Urdu and Uzbek, goes to Al Quran Cloud; the Bosnian audio comes from EveryAyah"),
                   url: "https://alquran.cloud/api", part: .translations, keywords: "translation languages turkish russian audio yusuf ali pickthall mubarakpuri english"),
        CreditItem(id: "alquran-cloud-audio", title: String(localized: "Ayah recitations: Al Quran Cloud"),
                   detail: String(localized: "Credit for the Ayah Quran Recitations goes to Al Quran"),
                   url: "https://alquran.cloud/cdn", part: .recitations, keywords: "audio reciters reciter listen verse"),
        CreditItem(id: "everyayah", title: String(localized: "Additional ayah recitations: EveryAyah"),
                   detail: String(localized: "Credit for additional Ayah Quran Recitations goes to EveryAyah"),
                   url: "https://everyayah.com/", part: .recitations, keywords: "audio reciters reciter listen verse"),
        CreditItem(id: "qdc-timings", title: String(localized: "Ayah audio timings: Quran.com (Quran Foundation)"),
                   detail: String(localized: "Credit for the ayah audio timings that power offline ayah playback goes to the QDC audio API by Quran.com (Quran Foundation)"),
                   url: "https://api-docs.quran.foundation/", part: .recitations, keywords: "audio offline playback segments"),
        CreditItem(id: "word-by-word-meanings", title: String(localized: "Word-by-word meanings: Quran.com and the Quranic Arabic Corpus"),
                   detail: String(localized: "Credit for the word-by-word English meanings, shown when you tap a word while reading, goes to the QDC content API by Quran.com (Quran Foundation), whose per-word glosses come from the Quranic Arabic Corpus by Kais Dukes"),
                   url: "https://corpus.quran.com/", part: .words, keywords: "gloss word card translation"),
        CreditItem(id: "tilawa-word-by-word", title: String(localized: "Word-by-word reader: Tilawa, by Jamil Hammoudeh"),
                   detail: String(localized: "Credit for the word-by-word reader itself (the idea, and the assembled gloss corpus this app's pack was built from) goes to Tilawa, by my friend Jamil Hammoudeh"),
                   url: "https://github.com/jamilhammoudeh/quran-app", part: .words, keywords: "gloss word card"),
        CreditItem(id: "qac-morphology", title: String(localized: "Roots, dictionary forms and grammar: Quranic Arabic Corpus"),
                   detail: String(localized: "Credit for the root, dictionary form and grammar of every word (its prefixes, stem and suffixes, part of speech and analysis), on the Word Study card and behind the root search, goes to the Quranic Arabic Corpus morphology by Kais Dukes, via the Quranic Universal Library and Tilawa; Word Study itself follows Tilawa's, by my friend Jamil Hammoudeh"),
                   url: "https://corpus.quran.com/", part: .words, keywords: "root lemma morphology grammar word study prefix suffix"),
        CreditItem(id: "word-endings", title: String(localized: "Why each word ends as it does: two books of iʿrāb and the Extended Quranic Treebank"),
                   detail: String(localized: "The reasons under Why It Ends This Way were written for this app in its own words, after al-Jadwal fī Iʿrāb al-Qurʾān by Maḥmūd Ṣāfī and Iʿrāb al-Qurʾān by Aḥmad ad-Daʿʿās, both read from Quranpedia, and the Extended Quranic Treebank by Noor Bayan, used under the MIT license. They also put right about 1,100 cases, moods and persons in the grammar of each word"),
                   url: "https://quranpedia.net", part: .words, keywords: "irab iraab ending endings case mood jadwal safi daas treebank quranpedia why"),
        CreditItem(id: "root-meanings", title: String(localized: "What the roots mean: Ibn F\u{0101}ris and ar-R\u{0101}ghib"),
                   detail: String(localized: "The line under each root was written for this app in its own words, after two classical dictionaries: Maq\u{0101}y\u{012B}s al-Lughah by Ibn F\u{0101}ris and al-Mufrad\u{0101}t by ar-R\u{0101}ghib al-A\u{1E63}fah\u{0101}n\u{012B}"),
                   url: "https://shamela.ws/book/21710", part: .words, keywords: "root roots meaning dictionary maqayis mufradat ibn faris raghib"),
        CreditItem(id: "lanes-lexicon", title: String(localized: "Lane\u{2019}s Full Entry: Edward Lane and the Perseus Digital Library"),
                   detail: String(localized: "An Arabic-English Lexicon by Edward William Lane. Text provided by Perseus Digital Library, with funding from The U.S. Department of Education and The Max Planck Society, and corrected by the Lane\u{2019}s Lexicon project. The app\u{2019}s copy keeps the same license"),
                   url: "https://github.com/laneslexicon/lexicon_xml", part: .words, license: .ccBySA3, keywords: "root dictionary lane lexicon perseus english arabic"),
        CreditItem(id: "foreign-words", title: String(localized: "Foreign words in the Quran: as-Suy\u{016B}\u{1E6D}\u{012B}"),
                   detail: String(localized: "What the word card says of names like Pharaoh, which have no Arabic root, was written for this app in its own words, after al-Muhadhdhab and al-Itq\u{0101}n by as-Suy\u{016B}\u{1E6D}\u{012B}, who gathers what al-Jaw\u{0101}l\u{012B}q\u{012B} and the early commentators said of each, and al-Mufrad\u{0101}t by ar-R\u{0101}ghib"),
                   url: "https://shamela.ws/book/11728", part: .words, keywords: "foreign ajami borrowed names firawn pharaoh itqan muhadhdhab suyuti jawaliqi"),
        CreditItem(id: "tilawa-word-of-day", title: String(localized: "Word of the Day: Tilawa and Quran.com"),
                   detail: String(localized: "Credit for the Word of the Day's first 149 words goes to my friend Jamil Hammoudeh, who chose them for Tilawa and gave his permission to bring them here; the other 151 were chosen for this app. Each meaning starts from Quran.com's word-by-word English, and every occurrence is located in this app's own Hafs text"),
                   url: "https://github.com/jamilhammoudeh/quran-app", part: .words, license: .permission, keywords: "vocabulary word of the day tilawa gloss"),
        CreditItem(id: "similar-ayahs", title: String(localized: "Similar Ayahs: qurani.ai, Tilawa and QUL"),
                   detail: String(localized: "Credit for the verified Similar Ayahs matches goes to qurani.ai's similar-ayah corpus; the phrase-overlap matches come from Tilawa's generator, built on the Quranic Arabic Corpus morphology by Kais Dukes; the tinted shared words and further pairs come from the similar-ayah table of the Quranic Universal Library"),
                   url: "https://qurani.ai/", part: .topics, keywords: "verses related shared words"),
        CreditItem(id: "qul-mutashabihat", title: String(localized: "Repeated phrases (Mutashabihat): QUL (Tarteel)"),
                   detail: String(localized: "Credit for the repeated phrases of the Quran, every occurrence with its words marked, goes to the Mutashabihat ul Quran dataset of the Quranic Universal Library by Tarteel"),
                   url: "https://qul.tarteel.ai/resources/mutashabihat", part: .topics, keywords: "mutashabihat phrases memorisation hifz"),
        CreditItem(id: "clear-quran-topics", title: String(localized: "Thematic topics: The Clear Quran"),
                   detail: String(localized: "Credit for the Topics corpus of Browse by Theme (Doctrine, Stories, The Unseen) goes to the thematic index of The Clear Quran by Dr. Mustafa Khattab, via the Quranic Universal Library"),
                   url: "https://theclearquran.org/", part: .topics, keywords: "topics themes doctrine stories unseen khattab"),
        CreditItem(id: "quran-ontology", title: String(localized: "Quranic concepts: Quranic Arabic Corpus ontology"),
                   detail: String(localized: "Credit for the Concepts corpus of Browse by Theme goes to the Quranic Ontology of the Quranic Arabic Corpus by Kais Dukes, via the Quranic Universal Library"),
                   url: "https://corpus.quran.com/ontology.jsp", part: .topics, keywords: "concepts ontology named entities"),
        CreditItem(id: "qul-index", title: String(localized: "Topic index, passage themes and mushaf divisions: QUL (Tarteel)"),
                   detail: String(localized: "Credit for the general A-Z topic index, the passage themes (one line per run of ayahs) and the hizb, ruku and manzil boundaries goes to the Quranic Universal Library by Tarteel"),
                   url: "https://qul.tarteel.ai/", part: .topics, keywords: "index passages themes hizb ruku manzil"),
        CreditItem(id: "qsac-themes", title: String(localized: "Browse by Theme topics: QSAC by Ahmad Bilal"),
                   detail: String(localized: "Credit for the Browse by Theme topics goes to the Quran Semantic Annotation Corpus (QSAC) by Ahmad Bilal, used under CC BY 4.0"),
                   url: "https://github.com/dev-ahmadbilal/quran-semantic-annotation-corpus", part: .topics, license: .ccBy, keywords: "topics themes subjects"),
        CreditItem(id: "surah-info", title: String(localized: "Surah Info: Quran.com (Quran Foundation)"),
                   detail: String(localized: "Credit for the Surah Info goes to Quran.com (Quran Foundation)"),
                   url: "https://api-docs.quran.foundation/docs/content_apis_versioned/4.0.0/get-chapter-info/#get-chapter-info", part: .tafsir, keywords: "about this surah chapter"),

        CreditItem(id: "quranpedia-outlines", title: String(localized: "Surah outlines: Quranpedia"),
                   detail: String(localized: "Credit for the surah outlines (the Outline source in About this Surah) goes to Quranpedia"),
                   url: "https://quranpedia.net/", part: .tafsir, keywords: "surah info sections"),
        CreditItem(id: "tafsir-api", title: String(localized: "English Tafsir API: Quran API Pages"),
                   detail: String(localized: "Credit for the English Tafsir API goes to Quran API Pages"),
                   url: "https://quranapi.pages.dev/", part: .tafsir, keywords: "tafseer commentary"),
        CreditItem(id: "arabic-tafsir-api", title: String(localized: "Arabic Tafsirs: Tafsir API by spa5k"),
                   detail: String(localized: "Credit for the Arabic Tafsirs (Ibn Kathir, al-Tabari, as-Sa'di) goes to the Tafsir API by spa5k, built from QUL (Tarteel) data"),
                   url: "https://github.com/spa5k/tafsir_api", part: .tafsir, keywords: "tafseer commentary ibn kathir tabari saadi"),
        CreditItem(id: "tajweed-lessons", title: String(localized: "Tajweed Lessons course: Jamil Hammoudeh (Tilawa)"),
                   detail: String(localized: "Credit for the Tajweed Lessons course (every chapter, lesson, drill, and example) goes to my friend Jamil Hammoudeh, who wrote it for Tilawa and gave his permission to bring it here"),
                   url: "https://github.com/jamilhammoudeh/quran-app", part: .tajweed, license: .permission, keywords: "tajwid rules course"),
        CreditItem(id: "tilawa-theme-wash", title: String(localized: "Theme wash and share backdrops: Tilawa"),
                   detail: String(localized: "Credit for lighting the ayahs of a theme in the reader (the theme wash) and for the four share backdrop designs goes to Tilawa, by my friend Jamil Hammoudeh, with his permission; the wash here is fainter than Tilawa's, like the bookmark highlighter"),
                   url: "https://github.com/jamilhammoudeh/quran-app", part: .tajweed, license: .permission, keywords: "highlight theme wash share image backdrop tilawa"),
        CreditItem(id: "tilawa-ranked-search", title: String(localized: "Ranked search lanes: Tilawa"),
                   detail: String(localized: "Credit for the ranked, forgiving search of the Quran and the hadith shelf (stems, spelling correction, consonant skeletons and the strict-then-relaxed passes) goes to Tilawa's search engines, by my friend Jamil Hammoudeh, ported with his permission onto this app's own indexes"),
                   url: "https://github.com/jamilhammoudeh/quran-app", part: .tajweed, license: .permission, keywords: "search ranked typo correction skeleton tilawa"),
        CreditItem(id: "tilawa-daily", title: String(localized: "Reminder of the Day, Names depth, hadith topics, qiraat clips: Tilawa"),
                   detail: String(localized: "Credit for the Reminder of the Day corpus, the themes, roots, explanations and living lines behind the 99 Names, the hadith topic library, the paired riwayah recordings table, and the reminder kinds goes to my friend Jamil Hammoudeh, who built them for Tilawa and gave his permission to bring them here; the Quran and hadith text in every one of them is this app's own"),
                   url: "https://github.com/jamilhammoudeh/quran-app", part: .tajweed, license: .permission, keywords: "tilawa daily reminder names topics qiraat audio streak"),

        // Hadith
        CreditItem(id: "hadith-json", title: String(localized: "Hadith collections: hadith-json by Ahmed Baset"),
                   detail: String(localized: "Credit for the Hadith collections goes to hadith-json by Ahmed Baset"),
                   url: "https://github.com/AhmedBaset/hadith-json", part: .books, keywords: "bukhari muslim books"),
        CreditItem(id: "hadith-restored", title: String(localized: "Restored English narrations: sunnah.com scrapes"),
                   detail: String(localized: "The English narrations that hadith-json truncated are restored from the clean scrapes of fawazahmed0/hadith-api and CheeseWithSauce/HadithsJSONFormat; all of them trace back to sunnah.com"),
                   url: "https://sunnah.com", part: .books, keywords: "translation english text"),
        CreditItem(id: "hadith-gradings", title: String(localized: "Hadith gradings and numbering: sunnah.com"),
                   detail: String(localized: "The scholar gradings (sahih, hasan, da'if) and the standard hadith numbering shown throughout the app also come from those two scrapes of sunnah.com, which quotes the published verdicts of Al-Albani, Zubair Ali Zai, Ahmad Muhammad Shakir, Shuaib Al Arnaut, the Darussalam editors, and others"),
                   url: "https://sunnah.com", part: .books, keywords: "grade authentic weak albani"),
        // The Musnad past its sunnah.com slice (2026-11-10). Open-Hadith-Data is under the Open Database
        // License, which asks for a notice carrying the license's address (the first row) and an open copy
        // of the rows as arranged here (the third, the Hadith-JSON-Engine). The second credits the copy
        // the numbers and the Arabic section headings were read from, under its own license.
        CreditItem(id: "musnad-arabic", title: String(localized: "Full Arabic text of Musnad Ahmad: Open-Hadith-Data (ODbL)"),
                   detail: String(localized: "The Arabic text of Musnad Ahmad, apart from the 1,359 narrations that carry an English translation, contains information from Open-Hadith-Data by Muhammad Hashim, which is made available under the Open Database License (ODbL) 1.0, opendatacommons.org/licenses/odbl, with its contents under the Database Contents License 1.0"),
                   url: "https://github.com/mhashim6/Open-Hadith-Data", part: .musnad, license: .odbl, keywords: "ahmad ahmed ibn hanbal musnad arabic odbl open database license mhashim6"),
        CreditItem(id: "musnad-numbering", title: String(localized: "Musnad Ahmad numbering and section headings: ar-Risalah edition, via OpenITI (CC BY-NC-SA 4.0)"),
                   detail: String(localized: "The numbers and section headings of Musnad Ahmad follow the ar-Risalah edition (Shuaib Al Arnaut, Adil Murshid and others, 2001), read from the OpenITI corpus's copy of the Shamela text, which is released under CC BY-NC-SA 4.0; the Arabic section headings come from that copy, the narrations' wording does not"),
                   url: "https://github.com/OpenITI/0250AH", part: .musnad, license: .ccByNCSA, keywords: "ahmad ahmed ibn hanbal musnad risalah arnaut shamela numbers chapters companions creative commons license"),
        CreditItem(id: "musnad-open-copy", title: String(localized: "Musnad Ahmad as arranged here, open copy: Hadith-JSON-Engine (ODbL)"),
                   detail: String(localized: "The Musnad Ahmad narrations taken from Open-Hadith-Data, as this app arranges and numbers them, are published with the method that built them under the same Open Database License in the Hadith-JSON-Engine, the open data behind this app's Hadith tab"),
                   url: "https://github.com/TheAbubakrAbu/Hadith-JSON-Engine", part: .musnad, license: .odbl, keywords: "ahmad ahmed musnad odbl open database license share alike source data github"),

        // Islam
        CreditItem(id: "names-of-allah", title: String(localized: "99 Names of Allah: MyIslam"),
                   detail: String(localized: "Credit for the 99 Names of Allah goes to MyIslam"),
                   url: "https://myislam.org/99-names-of-allah/", part: .library, keywords: "asma ul husna"),
        CreditItem(id: "hisn-al-muslim", title: String(localized: "Hisn al-Muslim: islamic.app and hisnmuslim.com"),
                   detail: String(localized: "Credit for the Hisn al-Muslim texts, transliterations, translations and references goes to the Dhikr API of islamic.app; the recitations stream from hisnmuslim.com; the library came to the app from Tilawa, by my friend Jamil Hammoudeh, with his permission"),
                   url: "https://www.hisnmuslim.com/", part: .library, license: .permission, keywords: "fortress of the muslim dua dhikr audio tilawa"),
        CreditItem(id: "miracles-of-quran", title: String(localized: "Miracles of the Quran: miracles-of-quran.com and Tilawa"),
                   detail: String(localized: "Credit for the Miracles of the Quran articles goes to miracles-of-quran.com, whose author waived rights on the site's own prose; the illustrations stream from Tilawa's copy, by my friend Jamil Hammoudeh, with his permission, and third-party excerpts are kept short and attributed to their sources"),
                   url: "https://www.miracles-of-quran.com/", part: .library, keywords: "science miracles articles tilawa"),
        CreditItem(id: "hajj-map-ground", title: String(localized: "Hajj map, the ground: NASA's Shuttle Radar Topography Mission"),
                   detail: String(localized: "The mountains and valleys of Hajj Map in 3D are the heights measured by NASA's Shuttle Radar Topography Mission, courtesy of the U.S. Geological Survey, through the open Terrain Tiles"),
                   url: "https://registry.opendata.aws/terrain-tiles/", part: .tools, keywords: "nasa srtm elevation mina arafah muzdalifah mountains 3d"),
        CreditItem(id: "hajj-map-places", title: String(localized: "Hajj map, the places: OpenStreetMap (ODbL)"),
                   detail: String(localized: "The places and bounds on Hajj Map in 3D are © OpenStreetMap contributors, available under the Open Database License"),
                   url: "https://www.openstreetmap.org/copyright", part: .tools, license: .odbl, keywords: "osm mina arafah muzdalifah jamarat namirah bounds 3d"),
        CreditItem(id: "islamqa", title: String(localized: "Islam articles and Ask AI: IslamQA"),
                   detail: String(localized: "Credit for the answers the Islam articles and Ask AI link out to, and for the views Ask AI's written answers follow where scholars differ, goes to IslamQA; the articles and the answers themselves are written for this app in its own words"),
                   url: "https://islamqa.info/en", part: .library, keywords: "fatwa answers questions articles further reading ask ai"),
        CreditItem(id: "hadeeth-encyclopedia", title: String(localized: "Hadith Encyclopedia: hadeethenc.com"),
                   detail: String(localized: "Credit for the Hadith Encyclopedia's 2,328 narrations with their explanations, lessons, gradings and sources goes to hadeethenc.com, prepared under the supervision of the Dawah and Guidance Association and the Association for Serving Islamic Content in Languages, with the ayahs it quotes set in the mushaf's spelling, with permission; the pack was assembled from Tilawa's capture, by my friend Jamil Hammoudeh, with his permission"),
                   url: "https://hadeethenc.com/", part: .library, license: .permission, keywords: "encyclopedia explained hadeeth enc tilawa"),
        CreditItem(id: "tilawa-journal", title: String(localized: "Islamic Journal: Tilawa"),
                   detail: String(localized: "Credit for the Islamic Journal (its kinds, prompts, tags, attachments and the margin notes drawn from bookmarks) goes to Tilawa, by my friend Jamil Hammoudeh, with his permission"),
                   url: "https://github.com/jamilhammoudeh/quran-app", part: .tools, license: .permission, keywords: "journal notes khutbah tilawa"),
        // The idea only: his repository has no license, so the counter is the app's own code (Abu,
        // 2026-12-01: "can we use it and credit him").
        CreditItem(id: "rakah-counter-idea", title: String(localized: "Rakah Counter idea: Rak'ah Counter by Belal"),
                   detail: String(localized: "Credit for the idea behind the Rakah Counter, a phone lying face up on the prayer mat that counts each sujood, goes to Rak'ah Counter, an Android app by Belal; Al-Islam's version is its own code and counts with the Face ID camera's distance sensor"),
                   url: "https://github.com/3dBelal/rakah-counter", part: .tools, keywords: "rakah rakat counter sujood prayer camera android 3dbelal"),
    ]

    static let byID: [String: CreditItem] = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })

    /// The credits of one group, in the order `all` lists them.
    static func inGroup(_ group: Group) -> [CreditItem] {
        all.filter { $0.group == group }
    }

    /// The credits of one part, in the order `all` lists them.
    static func inPart(_ part: Part) -> [CreditItem] {
        all.filter { $0.part == part }
    }

    /// The groups and the parts this app actually credits, in their own order. An app that ships no
    /// hadith books contributes no hadith credits, so that card never appears.
    static let groupsPresent: [Group] = Group.allCases.filter { !inGroup($0).isEmpty }
    static let partsPresent: [Part] = Part.allCases.filter { !inPart($0).isEmpty }

    /// Case- and diacritic-insensitive, the Settings search's folding.
    static func fold(_ text: String) -> String {
        text.foldedForLatinSearch
    }

    /// True when every word of the query appears in the title, the line, the part's name, the license or
    /// the keywords.
    func matches(_ terms: [[String]]) -> Bool {
        let haystack = Self.fold("\(title) \(detail) \(part.title) \(license?.label ?? "") \(keywords)")
        return terms.allSatisfy { haystack.containsAny(of: $0) }
    }
}

/// The Credits page: who made what the app is built on, one door for each part, in the colors of the tabs the
/// parts belong to. The credits themselves are on the pages behind the doors (`CreditPartView`), the app's
/// story and its maker's other apps behind two more.
struct CreditsView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared

    /// True as the sheet the Settings tab presents (its own NavigationView + dismiss X); false when
    /// PUSHED from the About page or a Settings search result, where the surrounding navigation provides
    /// the chrome.
    var presentedAsSheet: Bool = true
    /// A credit to land on (`CreditItem.id`): a Settings search result opens the credit's own part, on it.
    var scrollTo: String? = nil

    /// The page's own search: credits, apps and bots whose text carries every word typed. Results
    /// replace the page while a query is typed, the Islam tab's grammar.
    @State private var searchText = ""
    /// Apple Music-style bar minimization: true while scrolling down.
    @State private var barsCollapsed = false
    /// The credit whose part a result's menu opened.
    @State private var shownInPart: CreditItem?

    var body: some View {
        if presentedAsSheet {
            SheetNavigationContainer {
                page
                    // Dismisses through the same X every other sheet uses, instead of a full-width "Done"
                    // button pinned over the bottom of the content.
                    .sheetDismissToolbar()
            }
        } else {
            page
        }
    }

    @ViewBuilder
    private var page: some View {
        if let scrollTo, let item = CreditItem.byID[scrollTo] {
            CreditPartView(part: item.part, landingOn: item.rowID)
        } else {
            home
        }
    }

    private var query: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var home: some View {
        List {
            Group {
                if query.isEmpty {
                    heroSection
                    partSections
                    appSection
                } else {
                    searchResults
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .compactListSectionSpacing()
        .navigationTitle("Credits")
        .pushDestination(item: $shownInPart) { item in
            CreditPartView(part: item.part, landingOn: item.rowID)
        }
        // Apple Music-style: the bottom bar minimizes while scrolling down, restores on scroll-up.
        .collapseBarsOnScroll($barsCollapsed)
        .adaptiveSafeArea(edge: .bottom) {
            SearchBar(text: (AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut)),
                      placeholder: String(localized: "Search credits"))
                .minimizedBarStyle(barsCollapsed)
                .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
                .padding(.horizontal, 24)
                .padding(.bottom, BottomBarCushion.standard)
                .background(Color.white.opacity(0.00001))
        }
        #if DEBUG
        // `-creditsSearch <query>`: seeds the page's search a moment after it appears.
        .onAppear {
            let arguments = ProcessInfo.processInfo.arguments
            if let idx = arguments.firstIndex(of: "-creditsSearch"), arguments.indices.contains(idx + 1), searchText.isEmpty {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { searchText = arguments[idx + 1] }
            }
        }
        #endif
    }

    // MARK: - The page

    private var heroSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("Built on the Work of Many")
                        .font(.headline)
                    Spacer(minLength: 8)
                    CountPill(count: CreditItem.all.count, countText: String(localized: "\(CreditItem.all.count) credits"))
                }

                Text("Here is each of them, what their work does in the app, and the license it comes with.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .listRowSeparator(.hidden)
        }
    }

    /// One card per tab, one door per part, each with how many it holds.
    private var partSections: some View {
        ForEach(CreditItem.groupsPresent, id: \.self) { group in
            Section(header: Text(group.rawValue.localizedDisplay.localizedUppercase)) {
                ForEach(group.parts) { part in
                    NavigationLink(destination: LazyDestination { CreditPartView(part: part) }) {
                        SettingsRowLabel(title: part.title, systemImage: part.symbol, subtitle: part.caption, tint: group.tint,
                                         accessory: AnyView(CountPill(count: CreditItem.inPart(part).count, inRow: true)))
                    }
                }
            }
        }
    }

    private var appSection: some View {
        Section(header: Text("THE APP"), footer: Text(String(localized: "Version \(CreditsStoryView.version)").localizedDigits)) {
            NavigationLink(destination: LazyDestination { CreditsStoryView() }) {
                SettingsRowLabel(title: String(localized: "The Story"), systemImage: "heart.text.square.fill",
                                 subtitle: String(localized: "Who made this app, and why"),
                                 tint: SettingsTint.brand, secondaryTint: SettingsTint.brandSecondary)
            }

            NavigationLink(destination: LazyDestination { MoreByAbubakrView() }) {
                SettingsRowLabel(title: String(localized: "Apps and Discord Bots"), systemImage: "square.grid.2x2.fill",
                                 subtitle: String(localized: "More by Abubakr Elmallah"),
                                 tint: SettingsTint.brand, secondaryTint: SettingsTint.brandSecondary)
            }
        }
    }

    // MARK: - Search

    @ViewBuilder
    private var searchResults: some View {
        let words = LatinSpelling.terms(of: query)
        let credits = SearchRank.sorted(CreditItem.all.filter { $0.matches(words) }, by: query) { [$0.title] }
        let apps = appsByAbubakr.filter { app in words.allSatisfy { CreditItem.fold(app.title).containsAny(of: $0) } }
        let bots = botsByAbubakr.filter { bot in words.allSatisfy { CreditItem.fold(bot.title).containsAny(of: $0) } }

        if credits.isEmpty, apps.isEmpty, bots.isEmpty {
            Section {
                EmptyStateView("Nothing in the credits matches your search.", symbol: "magnifyingglass", size: .page)
            }
        }

        if !credits.isEmpty {
            Section(header: SectionPillHeader(title: String(localized: "CREDITS"), count: credits.count)) {
                ForEach(LinkedCredit.all(in: credits)) { credit in
                    CreditRow(credit: credit, query: query) { shownInPart = credit.item }
                }
            }
        }

        if !apps.isEmpty {
            Section(header: SectionPillHeader(title: String(localized: "APPS"), count: apps.count)) {
                ForEach(apps) { app in
                    AppLinkRow(imageName: app.imageName, title: app.title, url: app.url, query: query)
                }
            }
        }

        if !bots.isEmpty {
            Section(header: SectionPillHeader(title: String(localized: "DISCORD BOTS"), count: bots.count)) {
                ForEach(bots) { bot in
                    AppLinkRow(imageName: bot.imageName, title: bot.title, url: bot.url, query: query)
                }
            }
        }
    }
}

/// One part of the credits: a card for each, so every source stands apart from the next.
struct CreditPartView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared

    let part: CreditItem.Part
    /// The row a search asked for (`CreditItem.rowID`): the page opens on it.
    var landingOn: String? = nil

    /// The row tinted for a moment after a landing, so the reader sees which credit they searched for.
    @State private var highlighted: String?
    /// A page that comes back from the browser or a push stays where it was left.
    @State private var hasLanded = false

    var body: some View {
        ScrollViewReader { proxy in
            List {
                Group {
                    ForEach(LinkedCredit.all(in: CreditItem.inPart(part))) { credit in
                        Section {
                            CreditRow(credit: credit)
                                .id(credit.item.rowID)
                                .rowWash(highlighted == credit.item.rowID ? settings.accentColor.color.opacity(0.16) : nil,
                                         fade: Self.landingFade)
                        }
                    }
                }
                .themedListRowBackground()
            }
            .applyConditionalListStyle()
            .compactListSectionSpacing()
            .navigationTitle(part.title)
            .onAppear {
                guard let landingOn, !hasLanded else { return }
                hasLanded = true
                // The pushed page lays its rows out first; scrolling in the same frame lands on nothing.
                land(on: landingOn, proxy: proxy, after: 0.45)
            }
        }
    }

    /// The landing tint comes and goes slowly: it is a pointer, not a state.
    private static let landingFade = 0.45

    /// Jumps to a row three times a third of a second apart (the article pages' rule, `ArticleScroll`: an
    /// animated scroll measures rows on its way and overshoots a far row, a jump lands and the next jump
    /// corrects from the measured layout) and tints the row for a moment once it has settled.
    private func land(on rowID: String, proxy: ScrollViewProxy, after delay: Double) {
        for step in 0..<3 {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay + Double(step) * 0.35) {
                proxy.scrollTo(rowID, anchor: .center)
                guard step == 2 else { return }
                withAnimation(.easeInOut(duration: 0.3)) { highlighted = rowID }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                    withAnimation(.easeInOut(duration: 0.6)) {
                        if highlighted == rowID { highlighted = nil }
                    }
                }
            }
        }
    }
}

/// A credit: what it is, whose it is, the whole credit line, then its license and the site a tap opens.
/// The same row on a part's page and in the search, where the match is colored.
private struct CreditRow: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    let credit: LinkedCredit
    var query: String = ""
    /// A search result's way to its own part of the page.
    var onShowInPart: (() -> Void)? = nil

    private var item: CreditItem { credit.item }

    var body: some View {
        Link(destination: credit.destination) {
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    line(item.work, font: .body.weight(.semibold), color: .primary)

                    if let people = item.people {
                        line(people, font: .subheadline.weight(.medium), color: query.isEmpty ? settings.accentColor.color : .primary)
                    }
                }

                line(item.detail.localizedDigits, font: .footnote, color: .secondary)

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { licenseAndSite }
                    VStack(alignment: .leading, spacing: 6) { licenseAndSite }
                }
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .contextMenu {
            Text(item.work)
                .foregroundStyle(.secondary)

            if let onShowInPart {
                Button(action: onShowInPart) {
                    Label(String(localized: "Show in \(item.part.title)"), systemImage: item.part.symbol)
                }
            }

            Button {
                settings.hapticFeedback()
                AppClipboard.copy(item.url)
            } label: {
                Label("Copy Link", systemImage: "doc.on.doc")
            }
        }
    }

    /// The last line: the license as a badge where the credit names one, and the site a tap opens.
    @ViewBuilder
    private var licenseAndSite: some View {
        if let license = item.license {
            Text(license.label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.secondaryOnGlass)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .contentSurface()
                .accessibilityLabel(Text("License: \(license.label)"))
        }

        HStack(spacing: 4) {
            Text(verbatim: item.site)
            Image(systemName: "arrow.up.forward")
                .imageScale(.small)
                .accessibilityHidden(true)
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(settings.accentColor.color)
    }

    private func line(_ text: String, font: Font, color: Color) -> some View {
        HighlightedSnippet(source: text, term: query, font: font, accent: settings.accentColor.color, fg: color)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A credit with its link already parsed. The rows are built from these, so each row is one view by
/// its type. They used to be `if let destination = URL(string:) { Link }` inside the ForEach, and a
/// row that is a branch makes the List delete and re-insert its section's off-screen rows the next
/// time the page's body runs after a scroll (measured 2026-11-17: 23 of the Quran group's 36 rows at
/// once; see `SummaryTileGrid.body`). A credit whose link does not parse gives no row, as before.
private struct LinkedCredit: Identifiable {
    let item: CreditItem
    let destination: URL

    var id: CreditItem.ID { item.id }

    static func all(in items: [CreditItem]) -> [LinkedCredit] {
        items.compactMap { item in
            URL(string: item.url).map { LinkedCredit(item: item, destination: $0) }
        }
    }
}

/// The app's story, behind its door on the Credits page: who made it and when, why, its source code, and the
/// note on intent. Word for word what the Credits page opened and closed with until 2026-12-29.
struct CreditsStoryView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared

    static var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    }

    var body: some View {
        List {
            Group {
                makerSection
                storySection
                sourceSection
                intentSection
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .compactListSectionSpacing()
        .navigationTitle("The Story")
    }

    private var makerSection: some View {
        Section {
            VStack(alignment: .center, spacing: 10) {
                AppIconHero()

                Text(String(localized: "Created by Abubakr Elmallah (أَبُوبَكر المَلَّاح), a 17-year-old high school student when the app launched on July 26, 2023.").localizedDigits.shownProseTashkeel)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, alignment: .center)

                if let url = URL(string: "https://abubakrelmallah.com/") {
                    Link(destination: url) {
                        Text("abubakrelmallah.com")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(settings.accentColor.color)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                    }
                    .conditionalGlassEffect()
                    .contextMenu {
                        Text("Website")
                            .foregroundStyle(.secondary)

                        Button {
                            settings.hapticFeedback()
                            AppClipboard.copy("https://abubakrelmallah.com/")
                        } label: {
                            Label("Copy Website", systemImage: "doc.on.doc")
                        }
                    }
                }

                ornamentalDivider
                    .padding(.top, 6)
            }
            .frame(maxWidth: .infinity)
            .listRowSeparator(.hidden)
        }
    }

    /// The plain accent line, dressed up: gradient strands fading toward the edges around a small
    /// sparkle - the AI sections' motif, doubling as a signature.
    private var ornamentalDivider: some View {
        HStack(spacing: 10) {
            LinearGradient(
                colors: [.clear, settings.accentColor.color.opacity(0.55)],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(height: 1.5)
            .clipShape(Capsule())

            Image(systemName: "sparkle")
                .font(.caption2)
                .foregroundColor(settings.accentColor.color)

            LinearGradient(
                colors: [settings.accentColor.color.opacity(0.55), .clear],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(height: 1.5)
            .clipShape(Capsule())
        }
        .accessibilityHidden(true)
    }

    private var storySection: some View {
        Section {
            ProseText(text: String(localized: """
            This app was inspired by my desire to help new reverts and non-Muslims learn about Islam and easily access the Quran and prayer times. I’m deeply grateful to my parents for instilling in me a love for the faith (may Allah reward them).

            I also want to express my gratitude to my high school teacher, Mr. Joe Silvey, who, despite not being Muslim, stood with our Muslim Student Association and helped us organize weekly Jumuah prayers.
            """))
        }
    }

    private var sourceSection: some View {
        Section {
            if let url = URL(string: Self.source) {
                Link(destination: url) {
                    SettingsActionLabel(title: String(localized: "View the Source Code"),
                                        systemImage: "chevron.left.forwardslash.chevron.right",
                                        caption: "github.com/TheAbubakrAbu/Al-Islam-iOS")
                }
                .contextMenu {
                    Text("Source Code")
                        .foregroundStyle(.secondary)

                    Button {
                        settings.hapticFeedback()
                        AppClipboard.copy(Self.source)
                    } label: {
                        Label("Copy Link", systemImage: "doc.on.doc")
                    }
                }
            }
        }
    }

    private static let source = "https://github.com/TheAbubakrAbu/Al-Islam-iOS"

    private var intentSection: some View {
        Section(header: Text("A NOTE ON INTENT")) {
            ProseText(text: String(localized: "This app is offered as *sadaqah jariyah*, a contribution for the benefit of the Muslim community and anyone building tools to read, learn, and listen to the Quran. If it helps you, please keep the chain of attribution intact and consider contributing improvements back."))
        }
    }
}

/// The maker's other apps and Discord bots, behind their door on the Credits page.
struct MoreByAbubakrView: View {
    var body: some View {
        List {
            Group {
                Section(header: Text("APPS BY ABUBAKR ELMALLAH")) {
                    ForEach(appsByAbubakr) { app in
                        AppLinkRow(imageName: app.imageName, title: app.title, url: app.url)
                    }
                }

                Section(header: Text("DISCORD BOTS BY ABUBAKR ELMALLAH")) {
                    ForEach(botsByAbubakr) { bot in
                        AppLinkRow(imageName: bot.imageName, title: bot.title, url: bot.url)
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .compactListSectionSpacing()
        .navigationTitle("Apps and Discord Bots")
    }
}

/// The app icon as the hero, in the splash screen's card language, with the app's name under it.
/// The About sheet's header, and the Credits page's and its story's.
struct AppIconHero: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    var body: some View {
        VStack(alignment: .center, spacing: 10) {
            Image(AppIdentifiers.appName)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 76, height: 76)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(settings.accentColor.color.opacity(0.35), lineWidth: 1)
                )
                .shadow(color: settings.accentColor.color.opacity(0.35), radius: 14, x: 0, y: 6)
                .padding(.top, 6)

            Text(AppIdentifiers.displayName)
                .font(.title2.bold())
        }
        .frame(maxWidth: .infinity)
    }
}

/// About Al-Islam: the sheet behind the ⓘ in the Settings toolbar (Abu, 2026-10-25: "top right of
/// settings add an info button that shows something about Al-Islam"). The app on one screen: its icon,
/// name and version, what it is and who made it, and the doors on from there (the Credits page pushed
/// inside the sheet, the store, the website, the inbox). The Credits page keeps the long story and
/// every source.
struct AboutAppView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// The ⓘ's sheet, or pushed from the Settings home's last card (2026-12-13), where it is a page
    /// of the stack with no container or Done of its own.
    var presentedAsSheet = true

    private static let website = "https://abubakrelmallah.com/"
    private static let email = "contact@abubakrelmallah.com"
    private static var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    }
    /// Contact's mail draft, its subject the app's own name from the bundle.
    private static var contactURL: URL? {
        let info = Bundle.main.infoDictionary
        let name = info?["CFBundleDisplayName"] as? String ?? info?["CFBundleName"] as? String ?? AppIdentifiers.appName
        var components = URLComponents(string: "mailto:\(email)")
        components?.queryItems = [URLQueryItem(name: "subject", value: name)]
        return components?.url
    }

    var body: some View {
        if presentedAsSheet {
            SheetNavigationContainer {
                aboutList
                    .navigationBarTitleDisplayMode(.inline)
                    .sheetDismissToolbar()
            }
        } else {
            aboutList
        }
    }

    private var aboutList: some View {
        List {
            Section {
                VStack(alignment: .center, spacing: 10) {
                    AppIconHero()

                    Text(String(localized: "Version \(Self.version)").localizedDigits)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(settings.accentColor.color)

                    Text(String(localized: "Created by Abubakr Elmallah (أَبُوبَكر المَلَّاح), a 17-year-old high school student when the app launched on July 26, 2023.").localizedDigits.shownProseTashkeel)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.bottom, 4)
                }
                .frame(maxWidth: .infinity)
                .listRowSeparator(.hidden)
            }

            Section {
                ProseText(text: String(localized: "This app brings together the Quran with its recitations, translations and tafsir, prayer times and the adhan, the books of hadith, and a library on Islam: its pillars and beliefs, the proofs of Islam, duas, the 99 Names, Arabic and tajweed. Its texts live on the device and read offline. It is free, with no ads, no accounts and nothing collected about you."))
            }

            // The one door, in a card of its own: a card holds a door or actions, never both
            // (Design Grammar, section 8), and the chevron and the accent tell the two apart.
            Section {
                NavigationLink(destination: LazyDestination { CreditsView(presentedAsSheet: false) }) {
                    SettingsRowLabel(title: String(localized: "View Credits"), systemImage: "scroll.fill",
                                     tint: SettingsTint.credits)
                }
            }

            Section(header: Text("SHARE AND CONTACT")) {
                Button {
                    settings.hapticFeedback()
                    if let url = URL(string: "itms-apps://itunes.apple.com/app/id\(AppIdentifiers.appStoreID)?action=write-review") {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    SettingsActionLabel(title: String(localized: "Leave a Review"), systemImage: "star.bubble")
                }
                if #available(iOS 16.0, *) {
                    ShareLink(item: AppIdentifiers.appStoreURL) {
                        SettingsActionLabel(title: String(localized: "Share \(AppIdentifiers.displayName)"), systemImage: "square.and.arrow.up")
                    }
                }
                if let url = URL(string: Self.website) {
                    Link(destination: url) {
                        SettingsActionLabel(title: String(localized: "Website"), systemImage: "globe", caption: "abubakrelmallah.com")
                    }
                    .contextMenu {
                        Text("Website")
                            .foregroundStyle(.secondary)

                        Button {
                            settings.hapticFeedback()
                            AppClipboard.copy(Self.website)
                        } label: {
                            Label("Copy Website", systemImage: "doc.on.doc")
                        }
                    }
                }
                if let url = Self.contactURL {
                    Link(destination: url) {
                        SettingsActionLabel(title: String(localized: "Contact"), systemImage: "envelope", caption: Self.email)
                    }
                    .contextMenu {
                        Text("Email")
                            .foregroundStyle(.secondary)

                        Button {
                            settings.hapticFeedback()
                            AppClipboard.copy(Self.email)
                        } label: {
                            Label("Copy Email", systemImage: "doc.on.doc")
                        }
                    }
                }
            }
        }
        .applyConditionalListStyle()
        // `about.app`, not the catalog's "About %@" (the letter families' حول %@): in Arabic the app
        // is "تطبيق %@", a bare الإسلام being the religion (the Localization Guide's rule).
        .navigationTitle(String(localized: "about.app", defaultValue: "About \(AppIdentifiers.displayName)"))
    }
}

let appsByAbubakr: [AppItem] = [
    AppItem(imageName: "Al-Adhan", title: "Al-Adhan | Prayer Times", url: "https://apps.apple.com/us/app/al-adhan-prayer-times/id6475015493?platform=iphone"),
    AppItem(imageName: "Al-Islam", title: "Al-Islam | Islamic Pillars", url: "https://apps.apple.com/us/app/al-islam-islamic-pillars/id6449729655?platform=iphone"),
    AppItem(imageName: "Al-Quran", title: "Al-Quran | Beginner Quran", url: "https://apps.apple.com/us/app/al-quran-beginner-quran/id6474894373?platform=iphone"),
    AppItem(imageName: "Aurebesh", title: "Aurebesh Translator", url: "https://apps.apple.com/us/app/aurebesh-translator/id6670201513?platform=iphone"),
    AppItem(imageName: "Datapad", title: "Datapad | Aurebesh Translator", url: "https://apps.apple.com/us/app/datapad-aurebesh-translator/id6450498054?platform=iphone"),
]

let botsByAbubakr: [AppItem] = [
    AppItem(imageName: "SabaccDroid", title: "Sabacc Droid", url: "https://discordbotlist.com/bots/sabaac-droid"),
    AppItem(imageName: "AurebeshDroid", title: "Aurebesh Droid", url: "https://discordbotlist.com/bots/aurebesh-droid")
]

struct AppItem: Identifiable {
    let id = UUID()
    let imageName: String
    let title: String
    let url: String
}

struct AppLinkRow: View {
    @Environment(\.displayScale) private var displayScale
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    var imageName: String
    var title: String
    var url: String
    /// A search query to colour in the title (the Credits page's results); empty on the page itself.
    var query: String = ""

    var body: some View {
        HStack {
            AppIconArt.image(imageName, points: 50, scale: displayScale)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .cornerRadius(12)
                .frame(width: 50, height: 50)
                .padding(.trailing, 8)

            if let destination = URL(string: url) {
                Link(destination: destination) {
                    HighlightedSnippet(
                        source: title,
                        term: query,
                        font: .subheadline,
                        accent: settings.accentColor.color,
                        // The page's rows read in the accent, a Link's own colour; a result row goes
                        // primary so the accent-coloured match stands out.
                        fg: query.isEmpty ? settings.accentColor.color : .primary
                    )
                }
            }
        }
        .contextMenu {
            Text("Copy")
                .foregroundStyle(.secondary)

            Button {
                settings.hapticFeedback()
                AppClipboard.copy(url)
            } label: {
                Label("Copy Website", systemImage: "doc.on.doc")
            }
        }
    }
}

extension SettingsSearchEntry {
    /// The Credits page's rows in the Settings search: the page itself, then one row per credited source,
    /// each opening its part of the page on that credit - so "kfgqpc", "hijazi" or "sunnah.com" typed into
    /// the Settings search finds the credit that names it.
    static let creditEntries: [SettingsSearchEntry] =
        [.init(title: "Credits & Contact", path: "Credits",
               keywords: "about version website email review sources attribution licenses thanks", destination: .credits)]
        + CreditItem.all.map {
            .init(title: $0.title, path: "Credits \u{2192} \($0.part.rawValue)",
                  keywords: "\($0.detail) \($0.keywords)", destination: .credit($0.id))
        }
}

#Preview {
    AlIslamPreviewContainer(embedInNavigation: false) {
        CreditsView()
    }
}
#endif
