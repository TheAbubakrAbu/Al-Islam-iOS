import SwiftUI

/// One book on a scholar's shelf (Abu, 2026-11-28: "For the scholars page mention all their books in
/// Arabic transliteration and English and make it decorative"): its name as the house style writes it,
/// its Arabic title, what the title means in English, the field it serves (the colour of its spine) and,
/// where a page has room, a line on what it is. The corpus builder (Scripts/build_islam_corpus.py) reads
/// these literals for search and Ask AI, so the arguments stay in this order.
struct ScholarBook: Hashable {
    enum Subject: Hashable {
        case tafsir, hadith, narrators, creed, fiqh, history, heart

        var label: String {
            switch self {
            case .tafsir: return "TAFSĪR"
            case .hadith: return "HADITH"
            case .narrators: return "NARRATORS"
            case .creed: return "CREED"
            case .fiqh: return "FIQH"
            case .history: return "HISTORY"
            case .heart: return "THE HEART"
            }
        }

        var color: Color {
            switch self {
            case .tafsir: return .green
            case .hadith: return .teal
            case .narrators: return .cyan
            case .creed: return .indigo
            case .fiqh: return .orange
            case .history: return .brown
            case .heart: return .pink
            }
        }
    }

    let title: String
    let arabic: String
    let english: String
    let subject: Subject
    /// Whose book, where one entry names several scholars.
    var by: String? = nil
    var note: String? = nil

    init(_ title: String, _ arabic: String, _ english: String, _ subject: Subject, by: String? = nil, note: String? = nil) {
        self.title = title
        self.arabic = arabic
        self.english = english
        self.subject = subject
        self.by = by
        self.note = note
    }
}

/// A scholar's books as a shelf: each one a row with a cloth spine in its field's colour (two gilt
/// bands across it), the Arabic title set large, the transliteration and the English under it.
struct ScholarBookshelf: View {
    @Environment(\.appearance) private var appearance

    let books: [ScholarBook]
    var title = "HIS BOOKS"

    init(_ books: [ScholarBook], title: String = "HIS BOOKS") {
        self.books = books
        self.title = title
    }

    var body: some View {
        let accent = appearance.accent
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "books.vertical.fill")
                    .font(.caption.weight(.bold))
                Text(verbatim: title)
                    .font(.caption.weight(.bold))
                    .tracking(AppLanguage.letterSpacing(1.1))
                Spacer(minLength: 8)
                Text(verbatim: "\(books.count)")
                    .font(.caption2.weight(.heavy))
                    .monospacedDigit()
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(ChipShape(.caption2).fill(accent.opacity(0.18)))
            }
            .foregroundColor(accent)
            .padding(.bottom, 8)
            .accessibilityElement(children: .combine)

            ForEach(Array(books.enumerated()), id: \.offset) { index, book in
                if index > 0 {
                    Rectangle()
                        .fill(accent.opacity(0.14))
                        .frame(height: 1)
                        .padding(.leading, 18)
                }
                row(book)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ArticleCardGround(accent: accent, strength: 0.45, radius: 14))
        .padding(.vertical, 4)
    }

    private func row(_ book: ScholarBook) -> some View {
        HStack(alignment: .top, spacing: 12) {
            spine(book.subject.color)

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(verbatim: book.subject.label)
                        .font(.system(size: 9, weight: .heavy))
                        .tracking(AppLanguage.letterSpacing(0.8))
                        .foregroundColor(book.subject.color)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Capsule().strokeBorder(book.subject.color.opacity(0.55), lineWidth: 1))
                        .fixedSize()
                    Text.islamArabic(book.arabic, highlightAllah: appearance.highlightAllahIslam)
                        .font(appearance.islamArabicFont(base: 21, relativeTo: .title3))
                        .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }

                Text(verbatim: book.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(verbatim: book.by.map { "\(book.english) · by \($0)" } ?? book.english)
                    .font(.footnote.italic())
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if let note = book.note {
                    Text(verbatim: note)
                        .font(.footnote)
                        .foregroundColor(.primary.opacity(0.8))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 1)
                }
            }
        }
        .padding(.vertical, 9)
        .accessibilityElement(children: .combine)
    }

    /// A book's spine: the cloth in its colour, with a gilt band near each end.
    private func spine(_ color: Color) -> some View {
        RoundedRectangle(cornerRadius: 2, style: .continuous)
            .fill(LinearGradient(colors: [color.opacity(0.95), color.opacity(0.6)],
                                 startPoint: .leading, endPoint: .trailing))
            .overlay(
                VStack {
                    band
                    Spacer(minLength: 0)
                    band
                }
                .padding(.vertical, 5)
            )
            .frame(width: 8)
            .frame(minHeight: 44, maxHeight: .infinity)
            .accessibilityHidden(true)
    }

    private var band: some View {
        Rectangle()
            .fill(Color.yellow.opacity(0.75))
            .frame(height: 1.5)
            .padding(.horizontal, 1)
    }
}

/// One scholar's entry: his name with the Arabic set large beside it, a line of dates and place, a
/// description, and his books on a shelf under it when he wrote any.
struct ScholarEntry: View {
    @Environment(\.appearance) private var appearance

    let name: String
    let arabic: String
    let meta: String
    let description: String
    var books: [ScholarBook] = []

    init(name: String, arabic: String, meta: String, description: String, books: [ScholarBook] = []) {
        self.name = name
        self.arabic = arabic
        self.meta = meta
        self.description = description
        self.books = books
    }

    var body: some View {
        let accent = appearance.accent
        VStack(alignment: .leading, spacing: 6) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    nameText
                    Spacer(minLength: 8)
                    arabicText(accent)
                }
                VStack(alignment: .leading, spacing: 2) {
                    nameText
                    arabicText(accent)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "calendar")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(accent)
                Text(verbatim: meta)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(verbatim: description)
                .font(.prose)
                .fixedSize(horizontal: false, vertical: true)

            if !books.isEmpty {
                // An entry that names several scholars ("Abu Dawud, at-Tirmidhi, ...") shelves their books.
                ScholarBookshelf(books, title: name.contains(",") || name.contains(" and ") ? "THEIR BOOKS" : "HIS BOOKS")
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var nameText: some View {
        Text(verbatim: name)
            .font(.headline)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func arabicText(_ accent: Color) -> some View {
        Text.islamArabic(arabic, highlightAllah: appearance.highlightAllahIslam)
            .font(appearance.islamArabicFont(base: 22, relativeTo: .title3))
            .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
            .foregroundColor(accent)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }
}

struct SahabahScholarsView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: the first scholars of Islam were the Companions, taught directly by the Prophet. Every chain of knowledge in the religion passes through them.")
                    ArticleRootCard("sahabah")
                    #if os(iOS)
                    ArticleFigureCard("narratorBars").articleCardRow()
                    #endif
                }

                Section(header: ArticleHeader("WHY SCHOLARS MATTER")) {
                    ArticleParagraph(verbatim: "Allah (Glorified and Exalted be He) raised the people of knowledge above others and made asking them an obligation on the one who does not know:")
                    ScriptureQuote(quran: "58:11", words: 17...25)

                    ScriptureQuote(quran: "39:9", words: 12...23)

                    ScriptureQuote(quran: "35:28", words: 7...12)

                    ScriptureQuote(quran: "16:43", words: 8...14)

                    ArticleParagraph(verbatim: "The Prophet (peace be upon him) said:")
                    ScriptureQuote(hadith: "bukhari:71", cite: "Ṣaḥīḥ al-Bukhārī 71, Ṣaḥīḥ Muslim 1037", arabic: 32...39, english: 6...20)

                    ScriptureQuote(hadith: "bukhari:100", cite: "Ṣaḥīḥ al-Bukhārī 100", arabic: 32...60, english: 6...71)

                    ArticleParagraph(verbatim: "Knowledge in Islam is not opinion; it is transmission. A scholar is one who carries the Quran and the Sunnah with understanding, from a teacher who carried it from his, back to the Companions and the Prophet (peace be upon him). This is why the scholars of Ahl as-Sunnah are known by their chains and their teachers.")
                    ArticleChainDiagram([
                        ArticleChainLink("The scholar", "carries the Quran and the Sunnah with understanding"),
                        ArticleChainLink("His teacher", "who carried it from his own teacher"),
                        ArticleChainLink("The Companions", "taught directly by the Prophet ﷺ"),
                        ArticleChainLink("The Prophet ﷺ", "the chain goes back to him"),
                    ], caption: "Knowledge is transmission, not opinion")

                    // Abu, 2026-12-07 (a quote from Abu's screenshots). Same report as the Bid'ah article's
                    // "Why it is so serious": Ibn WaDDaaH 4, chain not connected to Ibn Mas'ud, said so.
                    ArticleParagraph(verbatim: "And in every age, those who carry it also defend it. Ibn Masʿūd (may Allah be pleased with him) is reported to have said:")
                    ScriptureQuote(text: "“At every innovation by which Islam is plotted against, Allah has a friend from among His friends who defends the religion against it and makes its signs known. So make the most of being present at those places, and put your trust in Allah” (Ibn Waḍḍāḥ, al-Bidaʿ wa-n-Nahy ʿanhā 4, through Ibn al-Mubārak, without a connected chain to Ibn Masʿūd).", arabic: "إِنَّ لِلَّهِ عِندَ كُلِّ بِدعَةٍ كِيدَ بِهَا الإِسلَامُ وَلِيًّا مِن أَولِيَائِهِ يَذُبُّ عَنهَا وَيَنطِقُ بِعَلَامَتِهَا، فَاغتَنِمُوا حُضُورَ تِلكَ المَوَاطِنِ، وَتَوَكَّلُوا عَلَى اللَّهِ", dimmed: true)
                }

                Section(header: ArticleHeader("THE FIRST SCHOLARS")) {
                    ArticleParagraph(verbatim: "The Companions (may Allah be pleased with them) learned the Quran as it came down and the Sunnah from the one who lived it. Among them some were singled out for knowledge. The Prophet (peace be upon him) said:")
                    ScriptureQuote(hadith: "tirmidhi:3790", cite: "Jāmiʿ at-Tirmidhī 3790; graded Ṣaḥīḥ by al-Albānī", arabic: 31...67, english: 7...101)

                    ScriptureQuote(hadith: "bukhari:4999", cite: "Ṣaḥīḥ al-Bukhārī 4999", arabic: 34...47, english: 22...36)
                    ArticleTableCard("Singled out for knowledge", columns: ["Field", "Companion"], rows: [
                        ["Quran recitation", "Ubayy ibn Kaʿb, the master of the reciters"],
                        ["Tafsīr", "ʿAbdullāh ibn ʿAbbās, “the Interpreter of the Quran”"],
                        ["Hadith narration", "Abū Hurayrah, its most prolific narrator"],
                        ["Lawful and unlawful", "Muʿādh ibn Jabal, the most knowledgeable in it"],
                        ["Inheritance law", "Zayd ibn Thābit, the most knowledgeable in it"],
                        ["Judging", "ʿAlī ibn Abī Ṭālib, a judge of the highest rank"],
                    ])
                }

                Section(header: ArticleHeader("THE RIGHTLY GUIDED CALIPHS")) {
                    ScholarEntry(name: "Abū Bakr aṣ-Ṣiddīq", arabic: "أَبُو بَكر الصِّدِّيق", meta: "d. 13 AH / 634 CE · Madinah", description: "The most knowledgeable of the Companions. When the Prophet (peace be upon him) hinted from the pulpit that a servant had been given the choice to meet his Lord, Abū Bakr alone understood and wept, and the narrator says, “Abū Bakr was the most knowledgeable of us” (Ṣaḥīḥ al-Bukhārī 3654). He led the prayer in the Prophet’s final illness by his command (Ṣaḥīḥ al-Bukhārī 664), fought the apostates, and ordered the first collection of the Quran.")
                    ScriptureQuote(hadith: "bukhari:3654", cite: "Ṣaḥīḥ al-Bukhārī 3654, Ṣaḥīḥ Muslim 2382", arabic: 29...84, english: 0...86)
                    ScriptureQuote(hadith: "bukhari:664", cite: "Ṣaḥīḥ al-Bukhārī 664, Ṣaḥīḥ Muslim 418", arabic: 32...53, english: 16...48)

                    ScholarEntry(name: "ʿUmar ibn al-Khaṭṭāb", arabic: "عُمَرُ بنُ الخَطَّابِ", meta: "d. 23 AH / 644 CE · Madinah", description: "Of whom the Prophet (peace be upon him) said, “If there were to be a muḥaddath (one inspired with the truth) in my nation, it would be ʿUmar” (Ṣaḥīḥ al-Bukhārī 3689). The Quran came down agreeing with his view more than once. He organised the Hijrī calendar, the Tarāwīḥ congregation, the courts, and the provinces, and sent scholars such as Ibn Masʿūd to teach the new cities.")
                    ScriptureQuote(hadith: "bukhari:3689", cite: "Ṣaḥīḥ al-Bukhārī 3689, Ṣaḥīḥ Muslim 2398", arabic: 30...43, english: 4...36)

                    ScholarEntry(name: "ʿUthmān ibn ʿAffān", arabic: "عُثمَانُ بنُ عَفَّانَ", meta: "d. 35 AH / 656 CE · Madinah", description: "Married to two daughters of the Prophet (peace be upon him), one after the other, hence “Dhun-Nūrayn.” He gathered the nation upon one written Quran, sending official copies to the great cities, the muṣḥaf every Muslim reads today.")

                    ScholarEntry(name: "ʿAlī ibn Abī Ṭālib", arabic: "عَلِيُّ بنُ أَبِي طَالِبٍ", meta: "d. 40 AH / 661 CE · Kūfah", description: "Raised in the Prophet’s house and among the first to believe. The Prophet (peace be upon him) gave him the banner at Khaybar, saying Allah would grant victory at his hands (Ṣaḥīḥ al-Bukhārī 3701). A judge of the highest rank, the teacher of the scholars of Kūfah, and the narrator of the hadith on the Khawārij, whom he fought.")
                    ScriptureQuote(hadith: "bukhari:3701", cite: "Ṣaḥīḥ al-Bukhārī 3701, Ṣaḥīḥ Muslim 2406", arabic: 28...35, english: 4...21)
                    ArticleTimelineCard([
                        ArticleMoment("To 11 AH (632 CE) · The Prophet ﷺ", "Zayd ibn Thābit was his scribe of revelation"),
                        ArticleMoment("12 AH (633 CE) · Abū Bakr", "Ordered the first collection of the Quran", "He chose Zayd ibn Thābit to collect it."),
                        ArticleMoment("c. 25 AH (645 CE) · ʿUthmān", "Gathered the nation upon one written Quran", "He chose Zayd to head its transcription and sent official copies to the great cities."),
                        ArticleMoment("Today", "The muṣḥaf every Muslim reads"),
                    ], title: "How the Quran was gathered")
                }

                Section(header: ArticleHeader("THE SCHOLARS AMONG THE COMPANIONS")) {
                    ScholarEntry(name: "ʿAbdullāh ibn Masʿūd", arabic: "عَبدُ اللَّهِ بنُ مَسعُودٍ", meta: "d. 32 AH / 653 CE · Madinah, taught in Kūfah", description: "The sixth person to accept Islam and the first to recite the Quran aloud in Makkah. The Prophet (peace be upon him) named him first among those to take the Quran from. Sent by ʿUmar to Kūfah, his students (ʿAlqamah, al-Aswad, Masrūq, then Ibrāhīm an-Nakhaʿī, then Ḥammād, then Abū Ḥanīfah) became the Iraqi school of fiqh.")

                    ScholarEntry(name: "ʿAbdullāh ibn ʿAbbās", arabic: "عَبدُ اللَّهِ بنُ عَبَّاسٍ", meta: "d. 68 AH / 687 CE · Ṭāʾif", description: "The Prophet’s cousin, for whom he prayed, “O Allah, teach him the Book” (Ṣaḥīḥ al-Bukhārī 75) and “give him understanding of the religion” (Ṣaḥīḥ al-Bukhārī 143). He became “the Interpreter of the Quran” and “the Scholar of the Nation,” the teacher of Mujāhid, ʿIkrimah, Saʿīd ibn Jubayr, and ʿAṭāʾ, and the root of the Makkan school of tafsīr.")
                    ScriptureQuote(hadith: "bukhari:75", cite: "Ṣaḥīḥ al-Bukhārī 75", arabic: 16...28, english: 0...18)
                    ScriptureQuote(hadith: "bukhari:143", cite: "Ṣaḥīḥ al-Bukhārī 143, Ṣaḥīḥ Muslim 2477", arabic: 28...45, english: 0...38)

                    ScholarEntry(name: "ʿĀʾishah bint Abī Bakr", arabic: "عَائِشَة بِنت أَبِي بَكر", meta: "d. 58 AH / 678 CE · Madinah", description: "The Mother of the Believers and the most knowledgeable woman of the nation; the Prophet (peace be upon him) said her superiority over women is like that of tharīd over other food (Ṣaḥīḥ al-Bukhārī 3770). The senior Companions asked her about inheritance, the Prophet’s worship, and his private life, and she corrected scholars from the Quran and Sunnah. Over two thousand hadith are narrated from her.")
                    ScriptureQuote(hadith: "bukhari:3770", cite: "Ṣaḥīḥ al-Bukhārī 3770, Ṣaḥīḥ Muslim 2446", arabic: 37...44, english: 4...19)

                    ScholarEntry(name: "Zayd ibn Thābit", arabic: "زَيدُ بنُ ثَابِتٍ", meta: "d. 45 AH / 665 CE · Madinah", description: "The Prophet’s scribe of revelation, who learned the script of the Jews at his command in about half a month (Sunan Abī Dāwūd 3645; Jāmiʿ at-Tirmidhī 2715; graded ḥasan ṣaḥīḥ by al-Albānī). The most knowledgeable in inheritance law (Jāmiʿ at-Tirmidhī 3790), he was chosen by Abū Bakr to collect the Quran and by ʿUthmān to head its transcription.")
                    ScriptureQuote(hadith: "abudawud:3645", cite: "Sunan Abī Dāwūd 3645; graded ḥasan ṣaḥīḥ by al-Albānī", arabic: 24...55, english: 0...53)
                    ScriptureQuote(hadith: "tirmidhi:2715", cite: "Jāmiʿ at-Tirmidhī 2715; graded ḥasan ṣaḥīḥ by al-Albānī", arabic: 24...74, english: 0...73)

                    ScholarEntry(name: "Muʿādh ibn Jabal", arabic: "مُعَاذُ بنُ جَبَلٍ", meta: "d. 18 AH / 639 CE · Syria", description: "The most knowledgeable in the lawful and the unlawful (Jāmiʿ at-Tirmidhī 3790). The Prophet (peace be upon him) sent him to Yemen as teacher and judge with the words, “let the first thing you call them to be the tawḥīd of Allah” (Ṣaḥīḥ al-Bukhārī 7372), and rode with him while teaching him the right of Allah upon His servants (Ṣaḥīḥ al-Bukhārī 2856).")
                    ScriptureQuote(hadith: "bukhari:7372", cite: "Ṣaḥīḥ al-Bukhārī 7372, Ṣaḥīḥ Muslim 19a", arabic: 49...64, english: 0...39)
                    ScriptureQuote(hadith: "bukhari:2856", cite: "Ṣaḥīḥ al-Bukhārī 2856, Ṣaḥīḥ Muslim 30a", arabic: 26...82, english: 0...85)

                    ScholarEntry(name: "Ubayy ibn Kaʿb", arabic: "أُبَيُّ بنُ كَعبٍ", meta: "d. c. 22 AH / 643 CE · Madinah", description: "The master of the reciters. Allah commanded the Prophet (peace be upon him) to recite Sūrat al-Bayyinah to him by name, and Ubayy wept (Ṣaḥīḥ al-Bukhārī 4959). ʿUmar chose him to lead the Tarāwīḥ prayer.")
                    ScriptureQuote(hadith: "bukhari:4959", cite: "Ṣaḥīḥ al-Bukhārī 4959, Ṣaḥīḥ Muslim 799", arabic: 19...44, english: 0...54)

                    ScholarEntry(name: "Abū Hurayrah", arabic: "أَبُو هُرَيرَة", meta: "d. 59 AH / 679 CE · Madinah", description: "The most prolific narrator of hadith, having devoted himself to the Prophet’s company for the last years of his life and, by the Prophet’s prayer, forgotten nothing he heard. He narrated because the Quran condemns concealing knowledge (Ṣaḥīḥ al-Bukhārī 118), and over five thousand hadith reached the nation through him.")
                    ScriptureQuote(hadith: "bukhari:118", cite: "Ṣaḥīḥ al-Bukhārī 118", arabic: 18...81, english: 0...126)

                    ScholarEntry(name: "ʿAbdullāh ibn ʿUmar", arabic: "عَبدُ اللَّهِ بنُ عُمَرَ", meta: "d. 73 AH / 693 CE · Makkah", description: "Of whom the Prophet (peace be upon him) said, “What an excellent man ʿAbdullāh is, if only he prayed at night,” after which he hardly slept (Ṣaḥīḥ al-Bukhārī 3738). The most careful follower of the Prophet’s every action, the teacher of Nāfiʿ and Sālim, and a root of the Madinan school of Imām Mālik.")
                    ScriptureQuote(hadith: "bukhari:3738", cite: "Ṣaḥīḥ al-Bukhārī 3738, Ṣaḥīḥ Muslim 2479", arabic: 122...141, english: 148...178)

                    ScholarEntry(name: "Ḥudhayfah ibn al-Yamān", arabic: "حُذَيفَةُ بنُ اليَمَانِ", meta: "d. 36 AH / 656 CE · Madāʾin", description: "The keeper of the Prophet’s secret, who asked him about evil while others asked about good, and preserved his guidance for times of trial: “Hold to the community of the Muslims and their leader” (Ṣaḥīḥ al-Bukhārī 7084).")
                    ScriptureQuote(hadith: "bukhari:7084", cite: "Ṣaḥīḥ al-Bukhārī 7084, Ṣaḥīḥ Muslim 1847", arabic: 129...140, english: 188...218)

                    ScholarEntry(name: "Abū ad-Dardāʾ, Abū Mūsā al-Ashʿarī, Abū Dharr, Jābir, Anas", arabic: "وَغَيرُهُم", meta: "the teachers of the cities", description: "Abū ad-Dardāʾ taught in Damascus; Abū Mūsā al-Ashʿarī, given “one of the flutes of the family of Dāwūd” (Ṣaḥīḥ al-Bukhārī 5048), governed and taught Baṣrah and Kūfah; Abū Dharr, than whom “the sky has not shaded nor the earth carried anyone more truthful” (Jāmiʿ at-Tirmidhī 3801; graded Ṣaḥīḥ by al-Albānī), was the voice of ascetic honesty; Jābir ibn ʿAbdullāh had a circle in the Prophet’s mosque; and Anas ibn Mālik, the Prophet’s servant for ten years, blessed with wealth and children by his prayer (Ṣaḥīḥ al-Bukhārī 6334) and with long life (al-Adab al-Mufrad 653; graded Ṣaḥīḥ by al-Albānī), taught in Baṣrah until 93 AH.")
                    ScriptureQuote(hadith: "bukhari:5048", cite: "Ṣaḥīḥ al-Bukhārī 5048, Ṣaḥīḥ Muslim 793", arabic: 40...49, english: 7...25)
                    ScriptureQuote(hadith: "tirmidhi:3801", cite: "Jāmiʿ at-Tirmidhī 3801; graded Ṣaḥīḥ by al-Albānī", arabic: 40...49, english: 7...25)
                    ScriptureQuote(hadith: "bukhari:6334", cite: "Ṣaḥīḥ al-Bukhārī 6334, Ṣaḥīḥ Muslim 2480", arabic: 25...32, english: 0...29)
                    ArticleTableCard("Schools rooted in a Companion", columns: ["Companion", "His students", "The school"], rows: [
                        ["ʿAbdullāh ibn Masʿūd", "ʿAlqamah, al-Aswad, Masrūq", "The Iraqi school of fiqh"],
                        ["ʿAbdullāh ibn ʿAbbās", "Mujāhid, ʿIkrimah, Saʿīd ibn Jubayr, ʿAṭāʾ", "The Makkan school of tafsīr"],
                        ["ʿAbdullāh ibn ʿUmar", "Nāfiʿ and Sālim", "A root of Imām Mālik’s Madinan school"],
                    ], note: "Ibn Masʿūd’s line ran on through Ibrāhīm an-Nakhaʿī and Ḥammād to Abū Ḥanīfah.")
                    ArticleStatGrid([
                        ArticleStat("6th", "to accept Islam: Ibn Masʿūd"),
                        ArticleStat("2,000+", "hadith narrated from ʿĀʾishah"),
                        ArticleStat("5,000+", "hadith through Abū Hurayrah"),
                        ArticleStat("10 yrs", "Anas served the Prophet ﷺ"),
                    ])
                    #if os(iOS)
                    ArticleFigureCard("companionCities")
                    #endif
                    #if os(iOS)
                    ArticleFigureCard("teachersAfter")
                    #endif
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("The Companions were the first scholars and the first teachers. Every madhhab of fiqh, every school of tafsīr, and every chain of hadith goes back to one of these men and women sitting before the Prophet.")
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("KEY TERMS")) {
                        ArticleParagraph(articleMarkdown: "**Ṣaḥābī (صَحَابِيّ)**: a Companion, from the root ص-ح-ب, “to accompany.” Ibn Hājar (may Allah have mercy on him) gives the accepted definition in al-Iṣābah:")
                        ScriptureQuote(text: "“The Ṣaḥābī is one who met the Prophet (peace be upon him) believing in him, and died upon Islam” (Ibn Ḥajar, al-Iṣābah fī Tamyīz aṣ-Ṣaḥābah 1/158).", arabic: "الصَّحَابِيُّ: مَن لَقِيَ النَّبِيَّ صَلَّى اللَّهُ عَلَيهِ وَسَلَّمَ مُؤمِنًا بِهِ، وَمَاتَ عَلَى الإِسلَامِ", dimmed: true)
                        ArticleParagraph(verbatim: "So a Companion is not only one who kept his company for years; whoever met him as a believer, even once, and died a Muslim is a Ṣaḥābī. Allah declared Himself pleased with them, and so Ahl as-Sunnah hold that every Companion is trustworthy in what he narrates; a chain is examined below the Companion, never at him:")
                        ScriptureQuote(quran: "9:100", words: 0...12)
                        ArticleParagraph(verbatim: "The Prophet (peace be upon him) forbade abusing them:")
                        ScriptureQuote(hadith: "bukhari:3673", cite: "Ṣaḥīḥ al-Bukhārī 3673, Ṣaḥīḥ Muslim 2541", arabic: 31...46, english: 4...40)

                        ArticleParagraph(articleMarkdown: "**Ahlul Bayt (أَهل البَيت)**: “the People of the House,” from bayt (بَيت), “house”: the household of the Prophet (peace be upon him). They are his wives, whom the verse of purification addresses in its context, and his relatives for whom zakāh is forbidden, the families of ʿAlī, ʿAqīl, Jaʿfar, and al-ʿAbbās, as Zayd ibn Arqam explained (Ṣaḥīḥ Muslim 2408). Allah says:")
                        ScriptureQuote(quran: "33:33", words: 15...24)
                        ArticleParagraph(verbatim: "The Prophet (peace be upon him) wrapped ʿAlī, Fāṭimah, al-Ḥasan, and al-Ḥusayn in his cloak and recited this verse over them (Ṣaḥīḥ Muslim 2424).")
                        ScriptureQuote(hadith: "muslim:2424", cite: "Ṣaḥīḥ Muslim 2424", arabic: 35...78, english: 0...19)
                        ArticleParagraph(verbatim: "And at the pool of Khumm, between Makkah and Madinah, he said:")
                        ScriptureQuote(hadith: "muslim:2408a", cite: "Ṣaḥīḥ Muslim 2408", arabic: 179...185, english: 226...245)
                        ArticleParagraph(verbatim: "Ahl as-Sunnah love them, honour them, and keep this will, without raising them above the rank Allah gave them; see the page “The People of the House.”")

                        ArticleParagraph(articleMarkdown: "**The Ten Promised Paradise (العَشَرَة المُبَشَّرُون بِالجَنَّة)**: “the ten given glad tidings of Paradise,” from bushrā (بُشرَى), “glad tidings”: ten Companions named together as people of Paradise in one hadith. The Prophet (peace be upon him) said:")
                        ScriptureQuote(hadith: "tirmidhi:3747", cite: "Jāmiʿ at-Tirmidhī 3747; graded Ṣaḥīḥ by al-Albānī", arabic: 30...66, english: 7...59)
                        ArticleParagraph(verbatim: "Saʿd is Saʿd ibn Abī Waqqāṣ and Saʿīd is Saʿīd ibn Zayd, as Saʿīd ibn Zayd himself narrated (Sunan Abī Dāwūd 4649; graded Ṣaḥīḥ by al-Albānī). Others were given the glad tidings individually, among them Fāṭimah (Ṣaḥīḥ al-Bukhārī 3623), al-Ḥasan and al-Ḥusayn (Jāmiʿ at-Tirmidhī 3768; graded Ṣaḥīḥ by al-Albānī), and ʿAbdullāh ibn Salām (Ṣaḥīḥ al-Bukhārī 3812); the ten are singled out because they were named in one breath.")
                        ScriptureQuote(hadith: "abudawud:4649", cite: "Sunan Abī Dāwūd 4649; graded Ṣaḥīḥ by al-Albānī", arabic: 44...102, english: 44...136)
                        ScriptureQuote(hadith: "bukhari:3623", cite: "Ṣaḥīḥ al-Bukhārī 3623, Ṣaḥīḥ Muslim 2450", arabic: 122...133, english: 157...184)
                        ScriptureQuote(hadith: "tirmidhi:3768", cite: "Jāmiʿ at-Tirmidhī 3768; graded Ṣaḥīḥ by al-Albānī", arabic: 37...42, english: 7...17)
                        ScriptureQuote(hadith: "bukhari:3812", cite: "Ṣaḥīḥ al-Bukhārī 3812", arabic: 27...47, english: 0...25)

                        ArticleParagraph(articleMarkdown: "**The Rightly Guided Caliphs (الخُلَفَاء الرَّاشِدُون)**: Abū Bakr, ʿUmar, ʿUthmān, and ʿAlī (may Allah be pleased with them), in that order of caliphate and of excellence. Khalīfah (خَلِيفَة) is from the root خ-ل-ف, “to come after, to succeed,” and rāshid (رَاشِد) from ر-ش-د, “to be rightly guided.” The Prophet (peace be upon him) commanded the nation to hold to “my Sunnah and the Sunnah of the rightly guided caliphs after me” (Sunan Abī Dāwūd 4607; graded Ṣaḥīḥ by al-Albānī), a hadith quoted in full on the pages “Salafiyyah” and “Ahl As-Sunnah” in this app. Their practice is therefore a guided pattern for the nation, not personal opinion. ʿUmar ibn ʿAbd al-ʿAzīz is often counted with them for his justice.")
                        ScriptureQuote(hadith: "abudawud:4607", cite: "Sunan Abī Dāwūd 4607; graded Ṣaḥīḥ by al-Albānī", arabic: 96...132, english: 130...193)

                        ArticleParagraph(articleMarkdown: "**The Four ʿAbdullāhs (العَبَادِلَة الأَربَعَة)**: ʿAbādilah is the plural of ʿAbdullāh. Four young Companions who each bore the name, outlived most of the others, and became the teachers of the following generation: ʿAbdullāh ibn ʿAbbās, ʿAbdullāh ibn ʿUmar, ʿAbdullāh ibn az-Zubayr, and ʿAbdullāh ibn ʿAmr ibn al-ʿĀṣ (may Allah be pleased with them). Imām Aḥmad named these four as the ʿAbādilah and did not count ʿAbdullāh ibn Masʿūd, for all his knowledge; al-Bayhaqī explained that he died early, in 32 AH, while the four lived until their knowledge was needed, so that when they agreed on a ruling it was said, “this is the saying of the ʿAbādilah” (Ibn aṣ-Ṣalāh, ʿUlūm al-Hadith, type 39, p. 296).")

                        ArticleParagraph(articleMarkdown: "**The Mothers of the Believers (أُمَّهَات المُؤمِنِين)**: from umm (أُمّ), “mother”: the wives of the Prophet (peace be upon him), given this title by Allah Himself. They are forbidden in marriage to the nation forever (Quran 33:53), honoured as mothers are honoured, and were teachers of the religion, above all ʿĀʾishah and Umm Salamah:")
                        ScriptureQuote(quran: "33:53", words: 49...62)
                        ScriptureQuote(quran: "33:6", words: 0...6)

                        ArticleParagraph(articleMarkdown: "**Tābiʿī (تَابِعِيّ)** and **Tābiʿ at-Tābiʿīn (تَابِع التَّابِعِين)**: from the root ت-ب-ع, “to follow.” A Tābiʿī (Successor) is one who met a Companion as a Muslim and died as a Muslim; a Tābiʿ at-Tābiʿīn is one who likewise met a Tābiʿī. They are the second and third of the three generations the Prophet (peace be upon him) called the best of people (Ṣaḥīḥ al-Bukhārī 2652), and they are “those who followed them with good conduct” of the verse above. Saʿīd ibn al-Musayyib, al-Ḥasan al-Baṣrī, and Mujāhid are of the first; Mālik, Sufyān ath-Thawrī, and al-Awzāʿī are of the second. See the page “The Salaf and the Imāms.”")
                        ScriptureQuote(hadith: "bukhari:2652", cite: "Ṣaḥīḥ al-Bukhārī 2652, Ṣaḥīḥ Muslim 2533", arabic: 29...37, english: 4...23)

                        ArticleParagraph(articleMarkdown: "**The Seven Jurists of Madinah (الفُقَهَاء السَّبعَة)**: seven Tābiʿūn of Madinah whose fatāwā formed the school inherited by Imām Mālik: Saʿīd ibn al-Musayyib, ʿUrwah ibn az-Zubayr, al-Qāsim ibn Muḥammad ibn Abī Bakr, Khārijah ibn Zayd ibn Thābit, Sulaymān ibn Yasār, ʿUbaydullāh ibn ʿAbdullāh ibn ʿUtbah, and Abū Bakr ibn ʿAbd ar-Raḥmān ibn al-Ḥārith, though some name Abū Salamah ibn ʿAbd ar-Raḥmān or Sālim ibn ʿAbdullāh ibn ʿUmar as the seventh. ʿUrwah was the son of az-Zubayr, al-Qāsim the grandson of Abū Bakr, and Khārijah the son of Zayd ibn Thābit, which shows how knowledge passed within the households of the Companions.")

                        ArticleParagraph(articleMarkdown: "**Salaf (سَلَف)**: “those who came before,” from the root س-ل-ف, “to precede.” In the usage of the scholars it means the Companions, the Tābiʿūn, and the Tābiʿ at-Tābiʿīn, the three best generations, and then those who followed their way. The Prophet (peace be upon him) used the word of himself when he told Fāṭimah of his approaching death:")
                        ScriptureQuote(hadith: "bukhari:6285", cite: "Ṣaḥīḥ al-Bukhārī 6285", arabic: 168...175, english: 241...259)
                        ArticleParagraph(verbatim: "“Salafī” therefore means nothing more than one who follows the Salaf in creed and practice, as explained on the page “Salafiyyah.”")

                        ArticleParagraph(articleMarkdown: "**ʿĀlim (عَالِم)**, plural **ʿulamāʾ (عُلَمَاء)**: “one who knows,” from the root ع-ل-م. In the Quran the ʿulamāʾ are those who fear Allah because they know Him (Quran 35:28, quoted above), so knowledge that does not produce fear is not the knowledge Allah praised, and the sign that Allah wants good for a person is that He gives him understanding of the religion (Ṣaḥīḥ al-Bukhārī 71, quoted above). Ibn Masʿūd (may Allah be pleased with him) said that knowledge is not abundance of narration; knowledge is fear of Allah (Aḥmad, az-Zuhd; cited by Ibn Kathīr in his Tafsīr under Quran 35:28).")

                        ArticleParagraph(articleMarkdown: "**Rabbānī (رَبَّانِيّ)**: from Rabb (رَبّ), “Lord”: one devoted to his Lord who nurtures the people upon His religion. Allah says that the prophets commanded their followers:")
                        ScriptureQuote(quran: "3:79", words: 19...27)
                        ArticleParagraph(verbatim: "Ibn ʿAbbās explained the Rabbāniyyūn as the forbearing and the jurists, and al-Bukhārī adds in the chapter headings of his Ṣaḥīḥ, “it is said that the Rabbānī is the one who nurtures the people with the small matters of knowledge before the great ones” (Ṣaḥīḥ al-Bukhārī, Kitāb al-ʿIlm, chapter 10, “Knowledge before speech and action”).")

                        ArticleParagraph(articleMarkdown: "**Ahl adh-Dhikr (أَهل الذِّكر)**: “the people of the Reminder,” dhikr (ذِكر) being the revelation Allah sent down: those who know it, whom Allah commands the one who does not know to ask (Quran 16:43, quoted above). The verse speaks first of the people of the earlier Scriptures, and its ruling covers the scholars of the Quran and Sunnah in every age, as the scholars of tafsīr explain.")

                        ArticleParagraph(articleMarkdown: "**Imām (إِمَام)**: “one who is followed,” from the root أ-م-م, the same word as the leader of the prayer. In scholarship it is the title of a scholar whose knowledge made him a reference for others, as in “Imām Mālik” and “Imām Aḥmad.” Allah says of the leaders of the Children of Israel:")
                        ScriptureQuote(quran: "32:24")
                        ArticleParagraph(verbatim: "Ibn al-Qayyim relates in Madārij as-Sālikīn that he heard his teacher Ibn Taymiyyah say that by patience and certainty leadership in the religion is attained. In Ahl as-Sunnah the title carries no infallibility; an imām is followed for his evidence.")

                        ArticleParagraph(articleMarkdown: "**Ḥāfiẓ (حَافِظ)**: “preserver,” from the root ح-ف-ظ. Among the hadith scholars it is the rank of one who has memorised a great body of hadith with their chains and knows their narrators, above the ordinary muḥaddith; Ibn Ḥajar and adh-Dhahabī are called al-Ḥāfiẓ. In common speech it is also used for one who has memorised the whole Quran. The Prophet (peace be upon him) prayed for those who preserve his words:")
                        ScriptureQuote(hadith: "tirmidhi:2657", cite: "Jāmiʿ at-Tirmidhī 2657; graded Ṣaḥīḥ by al-Albānī", arabic: 36...49, english: 22...55)

                        ArticleParagraph(articleMarkdown: "**Muḥaddith (مُحَدِّث)**: from hadith (حَدِيث), “speech, report”: a scholar who transmits and examines the narrations of the Prophet (peace be upon him): their chains, their narrators, their wordings, and their hidden defects. Al-Bukhārī, Muslim, Abū Dāwūd, and in our time al-Albānī are muḥaddithūn. Not every muḥaddith is a jurist; as the Prophet (peace be upon him) said in the hadith narrated by Zayd ibn Thābit, “many a bearer of knowledge conveys it to one who is more versed than he is, and many a bearer of knowledge is not versed in it” (Sunan Abī Dāwūd 3660; graded Ṣaḥīḥ by al-Albānī).")
                        ScriptureQuote(hadith: "abudawud:3660", cite: "Sunan Abī Dāwūd 3660; graded Ṣaḥīḥ by al-Albānī", arabic: 39...60, english: 8...55)

                        ArticleParagraph(articleMarkdown: "**Faqīh (فَقِيه)**: from fiqh (فِقه), “understanding”: a scholar who derives the rulings of the lawful and the unlawful from the texts. The Prophet (peace be upon him) prayed that Ibn ʿAbbās be given fiqh (Ṣaḥīḥ al-Bukhārī 143), and Muʿādh was the most knowledgeable of the Companions in the lawful and the unlawful (Jāmiʿ at-Tirmidhī 3790, quoted above).")

                        ArticleParagraph(articleMarkdown: "**Mufassir (مُفَسِّر)**: from tafsīr (تَفسِير), “explanation,” from the root ف-س-ر, “to uncover”: a scholar who explains the Quran by the Quran, the Sunnah, the statements of the Companions and the Tābiʿūn, and the Arabic language. Ibn ʿAbbās was the first great mufassir, by the prayer of the Prophet (peace be upon him) that he be taught the Book (Ṣaḥīḥ al-Bukhārī 75); aṭ-Ṭabarī, Ibn Kathīr, and as-Saʿdī are among his heirs. See the page “Tafsīr.”")

                        ArticleParagraph(articleMarkdown: "**Mujtahid (مُجتَهِد)**: from ijtihād (إِجتِهَاد), “exerting effort,” from the root ج-ه-د: a scholar qualified to derive rulings directly from the Quran and Sunnah on questions the texts do not settle by their plain wording. The Prophet (peace be upon him) promised the judge who strives and is correct two rewards and the one who strives and errs one reward (Ṣaḥīḥ al-Bukhārī 7352), so ijtihād is honoured even when it misses, and its error is forgiven, not followed.")
                        ScriptureQuote(hadith: "bukhari:7352", cite: "Ṣaḥīḥ al-Bukhārī 7352, Ṣaḥīḥ Muslim 1716", arabic: 46...60, english: 7...71)

                        ArticleParagraph(articleMarkdown: "**Qāḍī (قَاضِي)**: “judge,” from the root ق-ض-ي, “to decide”: the scholar appointed to judge between people by the Sharīʿah. ʿAlī and Muʿādh judged in Yemen in the Prophet’s lifetime, Shurayḥ judged Kūfah for ʿUmar and ʿAlī, and later scholars such as Abū Yūsuf, the chief judge of the Abbasids, and Ibn Ḥajar, the chief Shāfiʿī judge of Egypt, held the office.")

                        ArticleParagraph(articleMarkdown: "**Shaykh al-Islam (شَيخ الإِسلَام)**: shaykh (شَيخ) is “elder” or “master”: a title of honour given by the scholars to one to whom the people of an age turned in creed and law. It was given to Abū Ismāʿīl al-Harawī in the fifth century, to Ibn Taymiyyah above all, and to Ibn Ḥajar; Ibn Nāṣir ad-Dīn ad-Dimashqī wrote ar-Radd al-Wāfir to show how many imāms had used it for Ibn Taymiyyah.")

                        ArticleParagraph(articleMarkdown: "**Amīr al-Muʾminīn fī l-Hadith (أَمِير المُؤمِنِين فِي الحَدِيث)**: “the Commander of the Believers in hadith,” the highest title of the hadith scholars, given to a handful of masters in each age, among them Shuʿbah and Sufyān ath-Thawrī, as adh-Dhahabī records in Siyar Aʿlām an-Nubalāʾ, then al-Bukhārī, and in later times Ibn Ḥajar.")

                        ArticleParagraph(articleMarkdown: "**Mujaddid (مُجَدِّد)**: “renewer,” from the root ج-د-د: one who renews the religion after it has been neglected, by teaching the Sunnah and removing innovation. The Prophet (peace be upon him) said:")
                        ScriptureQuote(hadith: "abudawud:4291", cite: "Sunan Abī Dāwūd 4291; graded Ṣaḥīḥ by al-Albānī", arabic: 36...49, english: 4...25)
                        ArticleParagraph(verbatim: "The scholars counted ʿUmar ibn ʿAbd al-ʿAzīz as the renewer of the first century and ash-Shāfiʿī of the second, and later scholars counted Ibn Taymiyyah and Muḥammad ibn ʿAbd al-Wahhāb among the renewers of their centuries. The hadith does not say the renewer must be one man; Ibn Kathīr wrote in al-Bidāyah wa-n-Nihāyah that it includes the carriers of knowledge of every field.")

                        ArticleParagraph(articleMarkdown: "**Isnād (إِسنَاد)**: “chain of support,” from the root س-ن-د, “to lean upon”: the chain of narrators by which a hadith reaches us: “so-and-so told me, from so-and-so, from the Prophet.” ʿAbdullāh ibn al-Mubārak’s words that the isnād is part of the religion are quoted on the page “The Salaf and the Imāms.” Muḥammad ibn Sīrīn described how the demand for it began:")
                        ScriptureQuote(text: "“They did not use to ask about the isnād, but when the fitnah occurred they said: name your men to us. So the people of the Sunnah were looked at and their hadith taken, and the people of innovation were looked at and their hadith not taken” (Muḥammad ibn Sīrīn, Ṣaḥīḥ Muslim Introduction 27).", arabic: "لَم يَكُونُوا يَسأَلُونَ عَنِ الإِسنَادِ، فَلَمَّا وَقَعَتِ الفِتنَةُ قَالُوا: سَمُّوا لَنَا رِجَالَكُم، فَيُنظَرُ إِلَى أَهلِ السُّنَّةِ فَيُؤخَذُ حَدِيثُهُم، وَيُنظَرُ إِلَى أَهلِ البِدَعِ فَلاَ يُؤخَذُ حَدِيثُهُم", dimmed: true)

                        ArticleParagraph(articleMarkdown: "**Jarḥ wa-Taʿdīl (الجَرح وَالتَّعدِيل)**: “criticism and declaring trustworthy”; jarḥ (جَرح) is literally “wounding” and taʿdīl is from ʿadl (عَدل), “uprightness”: the science of judging narrators, so that a hadith is accepted only from the truthful and the accurate. It is founded on the Quranic command to verify reports:")
                        ScriptureQuote(quran: "49:6", words: 0...7)
                        ArticleParagraph(verbatim: "Its imāms were Shuʿbah, Yaḥyā ibn Saʿīd al-Qaṭṭān, Ibn Maʿīn, ʿAlī ibn al-Madīnī, Aḥmad, al-Bukhārī, Abū Ḥātim, and an-Nasāʾī, and its rulings fill the books of narrators such as Tahdhīb al-Kamāl of al-Mizzī and Tahdhīb at-Tahdhīb of Ibn Ḥajar.")

                        ArticleParagraph(articleMarkdown: "**Siyar (سِيَر)**: plural of sīrah (سِيرَة), “way of life,” from the root س-ي-ر, “to travel”: biographies. The greatest work of the kind is Siyar Aʿlām an-Nubalāʾ of adh-Dhahabī, the lives of the notable figures of the nation from the Companions to his own day, and the source of much on these pages.")

                        ArticleParagraph(articleMarkdown: "**Ṭabaqāt (طَبَقَات)**: “layers” or “generations,” from the root ط-ب-ق. The scholars arranged the narrators and the jurists in generations, the Companions, then the Tābiʿūn, and so on, in books such as aṭ-Ṭabaqāt al-Kubrā of Ibn Saʿd, Ṭabaqāt al-Ḥanābilah of Ibn Abī Yaʿlā, and Ṭabaqāt ash-Shāfiʿiyyah of as-Subkī, so that a chain can be checked: each narrator must have lived in the generation that could meet the one above him.")
                    }
                }

                ArticleSourcesSection(article: "SahabahScholarsView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("Scholars of the SaHaabah")
        .englishArticle().selectableArticleList(article: "SahabahScholarsView")
    }
}

struct SalafScholarsView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: the Tābiʿūn learned from the Companions, their students became the imāms of fiqh and hadith, and together these three generations are the Salaf whose understanding defines Ahl as-Sunnah.")
                    ArticleRootCard("salaf")
                    #if os(iOS)
                    ArticleFigureCard("scholarAges").articleCardRow()
                    #endif
                }

                Section(header: ArticleHeader("THE TĀBIʿŪN (SUCCESSORS)")) {
                    ArticleRootCard("tabiun")
                    ArticleParagraph(articleMarkdown: "The **Tābiʿūn (التَّابِعُون)** met the Companions and took the religion from them. The Prophet (peace be upon him) called them the second best generation (Ṣaḥīḥ al-Bukhārī 2652).")
                    ScriptureQuote(hadith: "bukhari:2652", cite: "Ṣaḥīḥ al-Bukhārī 2652, Ṣaḥīḥ Muslim 2533", arabic: 29...37, english: 4...23)
                    ArticleParagraph(verbatim: "Among the greatest:")

                    ScholarEntry(name: "Saʿīd ibn al-Musayyib", arabic: "سَعِيدُ بنُ المُسَيَّبِ", meta: "d. 94 AH / 713 CE · Madinah", description: "The master of the Tābiʿūn and chief of the seven jurists of Madinah, married to the daughter of Abū Hurayrah and the most knowledgeable of the people in the judgements of ʿUmar.")

                    ScholarEntry(name: "Al-Ḥasan al-Baṣrī", arabic: "الحَسَن البَصرِي", meta: "d. 110 AH / 728 CE · Baṣrah", description: "Raised in the house of Umm Salamah, the preacher of Baṣrah whose sermons on the Hereafter, sincerity, and the decree are the pattern of every later reminder. It was from his circle that Wāṣil ibn ʿAṭāʾ withdrew to found the Muʿtazilah, and al-Ḥasan remained upon the Sunnah.")

                    ScholarEntry(name: "Mujāhid ibn Jabr", arabic: "مُجَاهِدُ بنُ جَبرٍ", meta: "d. 104 AH / 722 CE · Makkah", description: "Who said he read the Quran to Ibn ʿAbbās three times, stopping at every verse to ask about it. His explanations fill the tafsīr of aṭ-Ṭabarī.", books: [
                        ScholarBook("Tafsīr Mujāhid", "تَفسِيرُ مُجَاهِد", "The Tafsīr of Mujāhid", .tafsir, note: "His explanations of the Quran as his student Ibn Abī Najīḥ carried them, later gathered into one book."),
                    ])

                    ScholarEntry(name: "Saʿīd ibn Jubayr, ʿIkrimah, ʿAṭāʾ ibn Abī Rabāḥ", arabic: "تَلَامِيذُ ابنِ عَبَّاسٍ", meta: "d. 95, 105, 114 AH · Kūfah and Makkah", description: "The three other great students of Ibn ʿAbbās. Saʿīd ibn Jubayr was killed by al-Ḥajjāj in 95 AH after the revolt of Ibn al-Ashʿath, and his death is counted a martyrdom; ʿIkrimah carried his master’s tafsīr; ʿAṭāʾ was the muftī of Makkah in the Ḥajj season.")

                    ScholarEntry(name: "Muḥammad ibn Sīrīn", arabic: "مُحَمَّدُ بنُ سِيرِينَ", meta: "d. 110 AH / 728 CE · Baṣrah", description: "The scrupulous jurist who said, “This knowledge is religion, so look from whom you take your religion” (Ṣaḥīḥ Muslim Introduction 26). His caution about narrators is the seed of the science of hadith criticism.")

                    ScholarEntry(name: "Ibrāhīm an-Nakhaʿī and ʿAlqamah", arabic: "إِبرَاهِيم النَّخَعِي وَعَلقَمَة", meta: "d. 96 and 62 AH · Kūfah", description: "The heirs of Ibn Masʿūd in Kūfah. ʿAlqamah resembled his teacher in manner and knowledge; an-Nakhaʿī was the jurist of Iraq whose student Ḥammād taught Abū Ḥanīfah.")

                    ScholarEntry(name: "ʿUmar ibn ʿAbd al-ʿAzīz", arabic: "عُمَرُ بنُ عَبدِ العَزِيزِ", meta: "d. 101 AH / 720 CE · Syria", description: "The just caliph counted among the rightly guided, who ordered the first official writing down of the hadith and returned the wealth of the state to the people.")

                    ScholarEntry(name: "Ibn Shihāb az-Zuhrī", arabic: "ابنُ شِهَابٍ الزُّهرِيُّ", meta: "d. 124 AH / 742 CE · Madinah", description: "The first to systematically record the hadith of Madinah, the teacher of Mālik, and a narrator in the chains of a huge part of the Sunnah.")

                    ArticleParagraph(verbatim: "The Tābiʿūn taught by narration more than by writing books, so most of them left no book of their own. What they said reached us in the books of those who came after them: the tafsīr of aṭ-Ṭabarī is full of Mujāhid, and the Muwaṭṭaʾ of Mālik of az-Zuhrī.")
                }

                Section(header: ArticleHeader("THE IMĀMS OF FIQH")) {
                    ArticleParagraph(articleMarkdown: "The students of the Tābiʿūn, the **Atbāʿ at-Tābiʿīn**, were the third generation. From them and from the students they taught came the four imāms of the schools of fiqh (see “The Madhāhib of Fiqh”): **Abū Ḥanīfah** (80–150 AH), **Mālik** (93–179 AH), **ash-Shāfiʿī** (150–204 AH), and **Aḥmad ibn Ḥanbal** (164–241 AH).")
                    ArticleTimelineCard([
                        ArticleMoment("80–150 AH", "Abū Ḥanīfah", "Taught by Ḥammād, the student of Ibrāhīm an-Nakhaʿī, the jurist of Iraq."),
                        ArticleMoment("93–179 AH", "Mālik", "Taught by Ibn Shihāb az-Zuhrī of Madinah."),
                        ArticleMoment("150–204 AH", "Ash-Shāfiʿī", "Taught by Sufyān ibn ʿUyaynah, the hadith master of Makkah, and by Wakīʿ in Kūfah."),
                        ArticleMoment("164–241 AH", "Aḥmad ibn Ḥanbal", "Also taught by Sufyān ibn ʿUyaynah and Wakīʿ. His companions were the teachers of al-Bukhārī."),
                    ], title: "The four imāms and their teachers")

                    ScholarBookshelf([
                        ScholarBook("Al-Fiqh al-Akbar", "الفِقهُ الأَكبَر", "The Greater Understanding", .creed, by: "Abū Ḥanīfah", note: "A short creed narrated from him; the scholars differ over how reliably its wording reaches him. His fiqh itself was written down by his students Abū Yūsuf and Muḥammad ibn al-Ḥasan."),
                        ScholarBook("Al-Muwaṭṭaʾ", "المُوَطَّأ", "The Well-Trodden Path", .hadith, by: "Mālik", note: "The hadith and the practice of Madinah with his own rulings. Before the two Ṣaḥīḥs were written, ash-Shāfiʿī counted it the most authentic book after the Book of Allah."),
                        ScholarBook("Ar-Risālah", "الرِّسَالَة", "The Treatise", .fiqh, by: "ash-Shāfiʿī", note: "The first book written on the principles of fiqh."),
                        ScholarBook("Al-Umm", "الأُمّ", "The Mother Book", .fiqh, by: "ash-Shāfiʿī", note: "His fiqh, chapter by chapter, as he taught it in Egypt."),
                        ScholarBook("Al-Musnad", "المُسنَد", "The Musnad", .hadith, by: "Aḥmad ibn Ḥanbal", note: "Some 27,000 narrations, arranged by the Companion who narrated each."),
                        ScholarBook("Uṣūl as-Sunnah", "أُصُولُ السُّنَّة", "The Foundations of the Sunnah", .creed, by: "Aḥmad ibn Ḥanbal", note: "The creed of Ahl as-Sunnah in short lines, narrated from him by ʿAbdūs ibn Mālik."),
                        ScholarBook("Az-Zuhd", "الزُّهد", "Detachment from the World", .heart, by: "Aḥmad ibn Ḥanbal"),
                        ScholarBook("Faḍāʾil aṣ-Ṣaḥābah", "فَضَائِلُ الصَّحَابَة", "The Virtues of the Companions", .hadith, by: "Aḥmad ibn Ḥanbal"),
                    ], title: "THE FOUR IMĀMS’ BOOKS")

                    ArticleParagraph(verbatim: "Beside them stood imāms of equal rank whose schools did not survive as madhāhib but whose knowledge did:")

                    ScholarEntry(name: "Al-Awzāʿī", arabic: "الأَوزَاعِي", meta: "88–157 AH · Beirut, Syria", description: "The imām of Syria, whose school was followed in Syria for about two centuries and in Andalusia until the Mālikī school replaced it, and who said, “Hold to the narrations of those who came before, even if the people reject you” (al-Khaṭīb al-Baghdādī, Sharaf Aṣḥāb al-Hadith 6; al-Ājurrī, ash-Sharīʿah 127).")

                    ScholarEntry(name: "Sufyān ath-Thawrī", arabic: "سُفيَان الثَّورِي", meta: "97–161 AH · Kūfah", description: "Called “the Commander of the Believers in hadith,” a jurist with his own school, and the ascetic who said innovation is more beloved to Iblīs than sin, for sin is repented of and innovation is not (al-Lālakāʾī, Sharḥ Uṣūl Iʿtiqād Ahl as-Sunnah 238).", books: [
                        ScholarBook("Tafsīr ath-Thawrī", "تَفسِيرُ الثَّورِي", "The Tafsīr of ath-Thawrī", .tafsir, note: "His explanations of the Quran, a part of which survives."),
                    ])

                    ScholarEntry(name: "Al-Layth ibn Saʿd", arabic: "اللَّيثُ بنُ سَعدٍ", meta: "94–175 AH · Egypt", description: "The imām of Egypt, of whom ash-Shāfiʿī said he was a greater jurist than Mālik but his students did not preserve his school (adh-Dhahabī, Siyar Aʿlām an-Nubalāʾ, vol. 8, in his biography).")

                    ScholarEntry(name: "ʿAbdullāh ibn al-Mubārak", arabic: "عَبدُ اللَّهِ بنُ المُبَارَكِ", meta: "118–181 AH · Marw, Khurāsān", description: "Scholar, merchant, warrior, and ascetic in one; the author of az-Zuhd and al-Jihād, and the man who said, “The isnād is part of the religion; were it not for the isnād, anyone would say whatever he wished” (Ṣaḥīḥ Muslim Introduction 32).", books: [
                        ScholarBook("Az-Zuhd wa-r-Raqāʾiq", "الزُّهدُ وَالرَّقَائِق", "Detachment from the World and the Softening of Hearts", .heart),
                        ScholarBook("Kitāb al-Jihād", "كِتَابُ الجِهَاد", "The Book of Jihād", .hadith),
                        ScholarBook("Al-Birr wa-ṣ-Ṣilah", "البِرُّ وَالصِّلَة", "Goodness and Keeping Family Ties", .heart),
                        ScholarBook("Musnad Ibn al-Mubārak", "مُسنَدُ ابنِ المُبَارَك", "The Musnad of Ibn al-Mubārak", .hadith),
                    ])

                    ScholarEntry(name: "Sufyān ibn ʿUyaynah, Wakīʿ, al-Fuḍayl ibn ʿIyāḍ", arabic: "ابنُ عُيَينَةَ، وَكِيعٌ، الفُضَيلُ", meta: "d. 198, 197, 187 AH · Makkah and Kūfah", description: "Sufyān ibn ʿUyaynah, the hadith master of Makkah and teacher of ash-Shāfiʿī and Aḥmad; Wakīʿ ibn al-Jarrāḥ, the teacher of ash-Shāfiʿī and Aḥmad in Kūfah; and al-Fuḍayl ibn ʿIyāḍ, the repentant highwayman who became the worshipper of the Ḥaram, whose words on sincerity the Salaf passed down.", books: [
                        ScholarBook("Az-Zuhd", "الزُّهد", "Detachment from the World", .heart, by: "Wakīʿ"),
                    ])
                    #if os(iOS)
                    ArticleFigureCard("imamsMap")
                    #endif
                }

                Section(header: ArticleHeader("THE IMĀMS OF HADITH")) {
                    ArticleParagraph(verbatim: "The generation after the four imāms gave the nation the collections in which the Sunnah is preserved:")

                    ScholarEntry(name: "Yaḥyā ibn Maʿīn, ʿAlī ibn al-Madīnī, Isḥāq ibn Rāhawayh", arabic: "أَئِمَّة الجَرح وَالتَّعدِيل", meta: "d. 233, 234, 238 AH · Baghdād, Baṣrah, Nishapur", description: "The masters of narrator criticism, the companions of Imām Aḥmad, and the teachers of al-Bukhārī.", books: [
                        ScholarBook("At-Tārīkh", "تَارِيخُ ابنِ مَعِين", "The History of Ibn Maʿīn", .narrators, by: "Yaḥyā ibn Maʿīn", note: "His verdicts on narrators, as his student ad-Dūrī recorded them."),
                        ScholarBook("Al-ʿIlal", "العِلَل", "The Hidden Defects", .narrators, by: "ʿAlī ibn al-Madīnī", note: "The faults hidden in chains that look sound."),
                        ScholarBook("Musnad Isḥāq ibn Rāhawayh", "مُسنَدُ إِسحَاقَ بنِ رَاهَوَيه", "The Musnad of Isḥāq ibn Rāhawayh", .hadith, by: "Isḥāq ibn Rāhawayh"),
                    ])

                    ScholarEntry(name: "Muḥammad ibn Ismāʿīl al-Bukhārī", arabic: "البُخَارِي", meta: "194–256 AH / 810–870 CE · Bukhara", description: "Who chose about 7,300 hadith from six hundred thousand for his Ṣaḥīḥ, the most authentic book after the Quran, praying two units before entering each one.", books: [
                        ScholarBook("Al-Jāmiʿ aṣ-Ṣaḥīḥ", "الجَامِعُ الصَّحِيح", "The Authentic Collection", .hadith, note: "Known as Ṣaḥīḥ al-Bukhārī: the most authentic book after the Quran, its chapter headings carrying his fiqh."),
                        ScholarBook("Al-Adab al-Mufrad", "الأَدَبُ المُفرَد", "Manners, in a Book of Their Own", .hadith, note: "The Prophet’s guidance on manners, with the sayings of the Companions."),
                        ScholarBook("At-Tārīkh al-Kabīr", "التَّارِيخُ الكَبِير", "The Great History", .narrators, note: "The narrators of hadith, one by one."),
                        ScholarBook("Khalq Afʿāl al-ʿIbād", "خَلقُ أَفعَالِ العِبَاد", "The Creation of the Servants’ Deeds", .creed, note: "Against the Jahmiyyah: the Quran is the speech of Allah, uncreated, while our reciting of it is our own deed."),
                        ScholarBook("Rafʿ al-Yadayn", "جُزءُ رَفعِ اليَدَين", "Raising the Hands in the Prayer", .fiqh),
                    ])

                    ScholarEntry(name: "Muslim ibn al-Ḥajjāj", arabic: "مُسلِم", meta: "204–261 AH / 821–875 CE · Nishapur", description: "Al-Bukhārī’s student, whose Ṣaḥīḥ is second to his master’s in authenticity and first in arrangement.", books: [
                        ScholarBook("Al-Musnad aṣ-Ṣaḥīḥ", "المُسنَدُ الصَّحِيح", "The Authentic Musnad", .hadith, note: "Known as Ṣaḥīḥ Muslim, with every route of a hadith gathered in one place."),
                        ScholarBook("At-Tamyīz", "التَّميِيز", "Telling Them Apart", .narrators, note: "How the critics tell a narrator’s slip from his sound report."),
                        ScholarBook("Al-Kunā wa-l-Asmāʾ", "الكُنَى وَالأَسمَاء", "Kunyahs and Names", .narrators),
                    ])

                    ScholarEntry(name: "Abū Dāwūd, at-Tirmidhī, an-Nasāʾī, Ibn Mājah", arabic: "أَصحَاب السُّنَن", meta: "d. 275, 279, 303, 273 AH", description: "The authors of the four Sunan, completing the six books. At-Tirmidhī (a student of al-Bukhārī) recorded the grade of each hadith and the opinions of the jurists; an-Nasāʾī was the strictest of them in narrators.", books: [
                        ScholarBook("Sunan Abī Dāwūd", "سُنَنُ أَبِي دَاوُد", "The Sunan of Abū Dāwūd", .hadith, by: "Abū Dāwūd", note: "The hadith of rulings, with his remarks on their chains."),
                        ScholarBook("Masāʾil al-Imām Aḥmad", "مَسَائِلُ الإِمَامِ أَحمَد", "Questions to Imām Aḥmad", .fiqh, by: "Abū Dāwūd"),
                        ScholarBook("Al-Jāmiʿ", "الجَامِع", "The Comprehensive Collection", .hadith, by: "at-Tirmidhī", note: "Known as Jāmiʿ at-Tirmidhī: each hadith with its grade and the jurists who acted on it."),
                        ScholarBook("Ash-Shamāʾil al-Muḥammadiyyah", "الشَّمَائِلُ المُحَمَّدِيَّة", "The Description of Muḥammad", .history, by: "at-Tirmidhī", note: "His appearance, his clothing, his food and his manners, hadith by hadith."),
                        ScholarBook("Al-Mujtabā", "المُجتَبَى", "The Chosen", .hadith, by: "an-Nasāʾī", note: "Known as Sunan an-Nasāʾī, the shorter Sunan, drawn from his as-Sunan al-Kubrā."),
                        ScholarBook("Aḍ-Ḍuʿafāʾ wa-l-Matrūkūn", "الضُّعَفَاءُ وَالمَترُوكُون", "The Weak and Abandoned Narrators", .narrators, by: "an-Nasāʾī"),
                        ScholarBook("Sunan Ibn Mājah", "سُنَنُ ابنِ مَاجَه", "The Sunan of Ibn Mājah", .hadith, by: "Ibn Mājah", note: "The sixth of the six books."),
                    ])
                    ArticleTableCard("The authors of the six books", columns: ["Author", "Died", "Known for"], rows: [
                        ["Al-Bukhārī", "256 AH", "His Ṣaḥīḥ, the most authentic book after the Quran"],
                        ["Muslim", "261 AH", "His Ṣaḥīḥ, second in authenticity, first in arrangement"],
                        ["Abū Dāwūd", "275 AH", "His Sunan, the hadith of rulings"],
                        ["At-Tirmidhī", "279 AH", "Recorded each hadith’s grade and the jurists’ opinions"],
                        ["An-Nasāʾī", "303 AH", "The strictest of the Sunan authors in narrators"],
                        ["Ibn Mājah", "273 AH", "His Sunan, the sixth of the six books"],
                    ])

                    ScholarEntry(name: "Ad-Dārimī, Ibn Khuzaymah, Ibn Ḥibbān, ad-Dāraquṭnī, al-Ḥākim, al-Bayhaqī", arabic: "الحُفَّاظ", meta: "3rd to 5th century AH", description: "The hadith masters whose Sunan, Ṣaḥīḥs, and Mustadrak preserved what the six left, and whose books on creed (al-Bukhārī’s Khalq Afʿāl al-ʿIbād, the reply to the Jahmiyyah of ʿUthmān ibn Saʿīd ad-Dārimī (d. 280 AH), a different man from the Dārimī of the Sunan, Ibn Khuzaymah’s Kitāb at-Tawḥīd) recorded the Atharī creed with its evidences; al-Bayhaqī, though Ashʿarī in creed, preserved in al-Asmāʾ wa-ṣ-Ṣifāt the narrations of the Salaf on the attributes.", books: [
                        ScholarBook("Sunan ad-Dārimī", "سُنَنُ الدَّارِمِيّ", "The Sunan of ad-Dārimī", .hadith, by: "ʿAbdullāh ad-Dārimī"),
                        ScholarBook("Ar-Radd ʿalā al-Jahmiyyah", "الرَّدُّ عَلَى الجَهمِيَّة", "The Reply to the Jahmiyyah", .creed, by: "ʿUthmān ibn Saʿīd ad-Dārimī"),
                        ScholarBook("Naqḍ ad-Dārimī ʿalā al-Marīsī", "نَقضُ الدَّارِمِيِّ عَلَى المَرِيسِيّ", "Ad-Dārimī’s Refutation of al-Marīsī", .creed, by: "ʿUthmān ibn Saʿīd ad-Dārimī"),
                        ScholarBook("Kitāb at-Tawḥīd", "كِتَابُ التَّوحِيد", "The Book of Tawḥīd", .creed, by: "Ibn Khuzaymah", note: "The attributes of Allah affirmed, each with its chain."),
                        ScholarBook("Ṣaḥīḥ Ibn Khuzaymah", "صَحِيحُ ابنِ خُزَيمَة", "The Ṣaḥīḥ of Ibn Khuzaymah", .hadith, by: "Ibn Khuzaymah"),
                        ScholarBook("Ṣaḥīḥ Ibn Ḥibbān", "صَحِيحُ ابنِ حِبَّان", "The Ṣaḥīḥ of Ibn Ḥibbān", .hadith, by: "Ibn Ḥibbān"),
                        ScholarBook("Ath-Thiqāt", "الثِّقَات", "The Trustworthy Narrators", .narrators, by: "Ibn Ḥibbān"),
                        ScholarBook("Sunan ad-Dāraquṭnī", "سُنَنُ الدَّارَقُطنِيّ", "The Sunan of ad-Dāraquṭnī", .hadith, by: "ad-Dāraquṭnī"),
                        ScholarBook("Al-ʿIlal", "العِلَل", "The Hidden Defects", .narrators, by: "ad-Dāraquṭnī"),
                        ScholarBook("Al-Mustadrak ʿalā aṣ-Ṣaḥīḥayn", "المُستَدرَكُ عَلَى الصَّحِيحَين", "What the Two Ṣaḥīḥs Left Out", .hadith, by: "al-Ḥākim", note: "Hadith he judged to meet their conditions; adh-Dhahabī checked his verdicts."),
                        ScholarBook("As-Sunan al-Kubrā", "السُّنَنُ الكُبرَى", "The Great Sunan", .hadith, by: "al-Bayhaqī"),
                        ScholarBook("Shuʿab al-Īmān", "شُعَبُ الإِيمَان", "The Branches of Faith", .heart, by: "al-Bayhaqī"),
                        ScholarBook("Dalāʾil an-Nubuwwah", "دَلَائِلُ النُّبُوَّة", "The Proofs of Prophethood", .history, by: "al-Bayhaqī"),
                        ScholarBook("Al-Asmāʾ wa-ṣ-Ṣifāt", "الأَسمَاءُ وَالصِّفَات", "The Names and Attributes", .creed, by: "al-Bayhaqī"),
                    ])

                    ScholarEntry(name: "Al-Barbahārī, Ibn Baṭṭah, al-Lālakāʾī, Ibn ʿAbd al-Barr, al-Khaṭīb al-Baghdādī", arabic: "أَئِمَّة السُّنَّة", meta: "d. 329, 387, 418, 463, 463 AH", description: "Al-Barbahārī and Ibn Baṭṭah, the Ḥanbalī imāms of Iraq, and the Shāfiʿī al-Lālakāʾī, who wrote the creed of the Salaf down sect by sect (Sharḥ as-Sunnah, al-Ibānah, Sharḥ Uṣūl Iʿtiqād Ahl as-Sunnah); the Mālikī Ibn ʿAbd al-Barr of Andalusia, the hadith master of the West; and al-Khaṭīb, the historian of Baghdād and author of Sharaf Aṣḥāb al-Hadith.", books: [
                        ScholarBook("Sharḥ as-Sunnah", "شَرحُ السُّنَّة", "Explaining the Sunnah", .creed, by: "al-Barbahārī"),
                        ScholarBook("Al-Ibānah", "الإِبَانَة", "The Clear Statement", .creed, by: "Ibn Baṭṭah", note: "The creed of the saved group, each point with its narrations."),
                        ScholarBook("Sharḥ Uṣūl Iʿtiqād Ahl as-Sunnah", "شَرحُ أُصُولِ اعتِقَادِ أَهلِ السُّنَّةِ وَالجَمَاعَة", "Explaining the Foundations of the Creed of Ahl as-Sunnah", .creed, by: "al-Lālakāʾī"),
                        ScholarBook("At-Tamhīd", "التَّمهِيد", "The Groundwork", .hadith, by: "Ibn ʿAbd al-Barr", note: "The meanings and the chains of the Muwaṭṭaʾ of Mālik."),
                        ScholarBook("Jāmiʿ Bayān al-ʿIlm wa-Faḍlih", "جَامِعُ بَيَانِ العِلمِ وَفَضلِه", "Knowledge and Its Virtue", .heart, by: "Ibn ʿAbd al-Barr"),
                        ScholarBook("Al-Istīʿāb", "الِاستِيعَاب", "The Full Account", .history, by: "Ibn ʿAbd al-Barr", note: "The lives of the Companions."),
                        ScholarBook("Tārīkh Baghdād", "تَارِيخُ بَغدَاد", "The History of Baghdād", .history, by: "al-Khaṭīb"),
                        ScholarBook("Al-Kifāyah fī ʿIlm ar-Riwāyah", "الكِفَايَةُ فِي عِلمِ الرِّوَايَة", "What Suffices in the Science of Narration", .narrators, by: "al-Khaṭīb"),
                        ScholarBook("Sharaf Aṣḥāb al-Hadith", "شَرَفُ أَصحَابِ الحَدِيث", "The Honour of the People of Hadith", .creed, by: "al-Khaṭīb"),
                        ScholarBook("Iqtiḍāʾ al-ʿIlm al-ʿAmal", "اقتِضَاءُ العِلمِ العَمَلَ", "Knowledge Demands Action", .heart, by: "al-Khaṭīb"),
                    ])
                    #if os(iOS)
                    ArticleFigureCard("sixMap")
                    #endif
                }

                Section(header: ArticleHeader("WHAT MADE THEM THE SALAF")) {
                    ArticleParagraph(verbatim: "The Prophet (peace be upon him) said:")
                    ScriptureQuote(hadith: "muslim:2699a", cite: "Ṣaḥīḥ Muslim 2699", arabic: 101...125, english: 111...166)

                    ArticleParagraph(verbatim: "The Salaf were such gatherings: men who sat before the Companions and passed on what they heard, word for word, with the names of those they heard it from. They did not philosophise the creed, and they did not invent worship. Their agreement is a proof, because the Prophet (peace be upon him) guaranteed their goodness.")
                    ArticleChainDiagram([
                        ArticleChainLink("The imāms of hadith", "the generation after the four imāms, whose collections preserve the Sunnah"),
                        ArticleChainLink("The four imāms of fiqh", "from the third generation and the students they taught"),
                        ArticleChainLink("Atbāʿ at-Tābiʿīn", "the third generation, the students of the Tābiʿūn"),
                        ArticleChainLink("The Tābiʿūn", "met the Companions and took the religion from them"),
                        ArticleChainLink("The Companions", "the teachers of the Tābiʿūn"),
                    ], caption: "The religion carried by chains of teacher and student")
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("From Ibn al-Musayyib and al-Ḥasan al-Baṣrī to the four imāms and the authors of the six books, the Salaf carried the religion by chains of teacher and student. The understanding of these generations is the measure of every later scholar.")
                }

                ArticleSourcesSection(article: "SalafScholarsView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("The Salaf and the Imams")
        .englishArticle().selectableArticleList(article: "SalafScholarsView")
    }
}

struct TabariView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Ibn Jarīr aṭ-Ṭabarī (224–310 AH) wrote the greatest early tafsīr and the great early history of Islam, gathering the explanations of the Companions and Tābiʿūn with their chains.")
                    #if os(iOS)
                    ArticleFigureCard("tabariMap").articleCardRow()
                    #endif
                }

                Section(header: ArticleHeader("HIS LIFE")) {
                    ArticleParagraph(articleMarkdown: "**Abū Jaʿfar Muḥammad ibn Jarīr aṭ-Ṭabarī (مُحَمَّدُ بنُ جَرِيرٍ الطَّبَرِيُّ)** was born in 224 AH / 839 CE in Āmul in Tabaristan, on the southern shore of the Caspian Sea. He memorised the Quran at seven, led the prayer at eight, and wrote hadith at nine. He travelled to Rayy, Baghdād, Baṣrah, Kūfah, Syria, and Egypt in search of knowledge, then settled in Baghdād, where he taught until his death in 310 AH / 923 CE.")
                    ArticleTimelineCard([
                        ArticleMoment("224 AH / 839 CE", "Born in Āmul in Tabaristan", "On the southern shore of the Caspian Sea."),
                        ArticleMoment("Age seven", "Memorised the Quran"),
                        ArticleMoment("Age eight", "Led the prayer"),
                        ArticleMoment("Age nine", "Wrote hadith"),
                        ArticleMoment("In search of knowledge", "Travelled to Rayy, Baghdād, Baṣrah, Kūfah, Syria, and Egypt"),
                        ArticleMoment("310 AH / 923 CE", "His death", "He had settled in Baghdād, where he taught until he died."),
                    ], title: "The life of aṭ-Ṭabarī")

                    ArticleParagraph(verbatim: "He never married, ate little, and is said to have written forty pages a day for forty years. He refused gifts from rulers and the office of judge, living from a small income sent by his father from Tabaristan.")
                    ArticleStatGrid([
                        ArticleStat("40", "pages a day, it is said"),
                        ArticleStat("40 yrs", "at that pace, it is said"),
                    ])
                }

                Section(header: ArticleHeader("HIS WORKS")) {
                    ScholarBookshelf([
                        ScholarBook("Jāmiʿ al-Bayān ʿan Taʾwīl Āy al-Qurʾān", "جَامِعُ البَيَانِ عَن تَأوِيلِ آيِ القُرآن", "The Comprehensive Exposition of the Interpretation of the Verses of the Quran", .tafsir, note: "Known as Tafsīr aṭ-Ṭabarī: the mother of all books of tafsīr. For each verse he gathers the explanations of the Companions and the Tābiʿūn with their chains, weighs them, and gives his judgement from the Arabic language. Later works of tafsīr by narration, Ibn Kathīr’s among them, draw on it."),
                        ScholarBook("Tārīkh ar-Rusul wa-l-Mulūk", "تَارِيخُ الرُّسُلِ وَالمُلُوك", "The History of the Messengers and Kings", .history, note: "The great chronicle from the creation to the year 302 AH. He gave each report with its chain so the reader could judge it, warning in his introduction that he was a transmitter of what he collected, not its guarantor."),
                        ScholarBook("Tahdhīb al-Āthār", "تَهذِيبُ الآثَار", "The Refinement of the Narrations", .hadith, note: "A hadith work with the fiqh drawn from each narration, left unfinished."),
                        ScholarBook("Ikhtilāf al-Fuqahāʾ", "اختِلَافُ الفُقَهَاء", "The Differences of the Jurists", .fiqh),
                        ScholarBook("Ṣarīḥ as-Sunnah", "صَرِيحُ السُّنَّة", "The Plain Sunnah", .creed, note: "His short statement of the creed of Ahl as-Sunnah."),
                        ScholarBook("At-Tabṣīr fī Maʿālim ad-Dīn", "التَّبصِيرُ فِي مَعَالِمِ الدِّين", "Insight into the Landmarks of the Religion", .creed, note: "A letter on creed to the people of his homeland, Tabaristan."),
                    ])
                    #if os(iOS)
                    ArticleFigureCard("tabariBooks")
                    #endif
                }

                Section(header: ArticleHeader("HIS CREED")) {
                    ArticleParagraph(verbatim: "In Ṣarīḥ as-Sunnah he laid out the belief of Ahl as-Sunnah: that the Quran is the speech of Allah, uncreated; that the believers will see their Lord on the Day of Resurrection; that faith is word and deed and increases and decreases; that the decree, good and bad, is from Allah; and that the best of the nation after its Prophet are Abū Bakr, ʿUmar, ʿUthmān, and ʿAlī. He affirmed the attributes as they came, and his tafsīr on the verse of the Throne affirms Allah’s rising without asking how.")
                    ArticleChecklist([
                        "The **Quran** is the speech of Allah, uncreated",
                        "The believers will **see their Lord** on the Day of Resurrection",
                        "**Faith** is word and deed, and it increases and decreases",
                        "The **decree**, good and bad, is from Allah",
                        "The best of the nation after its Prophet: **Abū Bakr, ʿUmar, ʿUthmān, and ʿAlī**",
                    ], title: "The creed in Ṣarīḥ as-Sunnah")

                    ArticleParagraph(verbatim: "He was a mujtahid whose own school of fiqh, the Jarīriyyah, was followed for a time and then faded, which shows that a man can be an imām of the nation without leaving behind a madhhab.")
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Aṭ-Ṭabarī gathered what the first generations said about every verse and every year of history, with the chains that let the nation check it. He is the imām of the mufassirūn and the historians.")
                }

                ArticleSourcesSection(article: "TabariView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("At-Tabari")
        .englishArticle().selectableArticleList(article: "TabariView")
    }
}

struct IbnTaymiyyahView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Ibn Taymiyyah (661–728 AH) is Shaykh al-Islam, the reviver who defended the creed of the Salaf against the sects and the philosophers, fought the Mongols, and died in prison for the truth. His students carried his knowledge to the whole nation.")
                    #if os(iOS)
                    ArticleFigureCard("taymiyyahMap").articleCardRow()
                    #endif
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("HIS LIFE")) {
                        ArticleParagraph(articleMarkdown: "**Taqī ad-Dīn Aḥmad ibn ʿAbd al-Ḥalīm ibn ʿAbd as-Salām ibn Taymiyyah (أَحمَدُ بنُ عَبدِ الحَلِيمِ بنِ تَيمِيَّةَ)** was born on 10 Rabīʿ al-Awwal 661 AH / 22 January 1263 CE in Ḥarrān, in a family of Ḥanbalī scholars. When the Mongols advanced, the family fled to Damascus in 667 AH, carrying their books on a cart. His father taught at the Umayyad Mosque, and when he died in 682 AH the son, at twenty-one, took his teaching post.")
                        ArticleTimelineCard([
                            ArticleMoment("661 AH / 1263 CE", "Born in Ḥarrān", "On 10 Rabīʿ al-Awwal (22 January), in a family of Ḥanbalī scholars."),
                            ArticleMoment("667 AH", "The family fled to Damascus", "The Mongols were advancing. They carried their books on a cart."),
                            ArticleMoment("682 AH", "Took his father’s teaching post", "His father, who taught at the Umayyad Mosque, died. The son was twenty-one."),
                        ], title: "His early years")

                        ArticleParagraph(verbatim: "He memorised the Quran as a child and mastered hadith, fiqh, Arabic, tafsīr, and the books of the sects and the philosophers, so that he could refute them from their own words. He never married, lived simply, and gave away what he had.")
                    }

                    Section(header: ArticleHeader("THE MONGOLS AND THE TRIALS")) {
                        ArticleParagraph(verbatim: "When the Mongols under Ghazan took Damascus in 699 AH, he went to the Mongol camp himself and demanded the release of the prisoners. In 702 AH, at the battle of Shaqḥab, he stood among the soldiers, gave the fatwā that fighting the Mongols was obligatory although they professed Islam, since they ruled by the Yasa of Genghis Khan, and swore to the hesitant that Allah would give victory. The Mongols were defeated.")

                        ArticleParagraph(verbatim: "His refutations of grave-worship, of the philosophers, and of the theologians made him enemies among the rulers’ scholars. He was imprisoned in Cairo (705–707 AH) over his creed, in Alexandria in 709 AH, in the citadel of Damascus in 720 AH over a fatwā on divorce, and finally in 726 AH over his ruling that travelling to visit graves is not legislated. Denied ink and paper in the end, he died in the citadel on 20 Dhul-Qaʿdah 728 AH / 26 September 1328 CE. Ibn Kathīr records that the crowd at his funeral was beyond counting, the largest Damascus had seen.")
                        ArticleTimelineCard([
                            ArticleMoment("699 AH", "Went to the Mongol camp", "The Mongols under Ghazan had taken Damascus. He demanded the release of the prisoners."),
                            ArticleMoment("702 AH", "The battle of Shaqḥab", "He stood among the soldiers and gave the fatwā that fighting the Mongols was obligatory. The Mongols were defeated."),
                            ArticleMoment("705–707 AH", "Imprisoned in Cairo", "Over his creed."),
                            ArticleMoment("709 AH", "Imprisoned in Alexandria"),
                            ArticleMoment("720 AH", "Imprisoned in the citadel of Damascus", "Over a fatwā on divorce."),
                            ArticleMoment("726 AH", "Imprisoned for the last time", "Over his ruling that travelling to visit graves is not legislated."),
                            ArticleMoment("728 AH / 1328 CE", "Died in the citadel", "On 20 Dhul-Qaʿdah (26 September), denied ink and paper in the end. The crowd at his funeral was beyond counting."),
                        ], title: "The Mongols and the trials")

                        ArticleParagraph(verbatim: "Ibn al-Qayyim heard him say in prison:")
                        ScriptureQuote(text: "“What can my enemies do to me? My paradise and my garden are in my breast; wherever I go they go with me and never leave me. My imprisonment is seclusion, my killing is martyrdom, and my expulsion from my land is travel” (Ibn al-Qayyim, al-Wābil aṣ-Ṣayyib, p. 48).", arabic: "مَا يَصنَعُ أَعدَائِي بِي؟ أَنَا جَنَّتِي وَبُستَانِي فِي صَدرِي، أَينَ رُحتُ فَهِيَ مَعِي لَا تُفَارِقُنِي، إِنَّ حَبسِي خَلوَةٌ، وَقَتلِي شَهَادَةٌ، وَإِخرَاجِي مِن بَلَدِي سِيَاحَةٌ", dimmed: true)
                    }

                    Section(header: ArticleHeader("HIS WORKS")) {
                        ScholarBookshelf([
                            ScholarBook("Al-ʿAqīdah al-Wāsiṭiyyah", "العَقِيدَةُ الوَاسِطِيَّة", "The Creed for the People of Wāsiṭ", .creed, note: "The creed of the Salaf in a few pages, written in one sitting for a judge from Wāsiṭ, and examined and approved in three public debates in Damascus in 705 AH."),
                            ScholarBook("Al-Fatwā al-Ḥamawiyyah al-Kubrā", "الفَتوَى الحَمَوِيَّةُ الكُبرَى", "The Great Answer to the People of Ḥamāh", .creed, note: "On the attributes of Allah, with the words of the Salaf generation by generation."),
                            ScholarBook("At-Tadmuriyyah", "الرِّسَالَةُ التَّدمُرِيَّة", "The Letter to the People of Tadmur", .creed, note: "The principles of the Names and Attributes and of the decree."),
                            ScholarBook("Kitāb al-Īmān", "كِتَابُ الإِيمَان", "The Book of Faith", .creed),
                            ScholarBook("Minhāj as-Sunnah an-Nabawiyyah", "مِنهَاجُ السُّنَّةِ النَّبَوِيَّة", "The Way of the Prophetic Sunnah", .creed, note: "The reply to the Rāfiḍī Ibn al-Muṭahhar al-Ḥillī, and the most complete defence of the Companions and the caliphate ever written."),
                            ScholarBook("Darʾ Taʿāruḍ al-ʿAql wa-n-Naql", "دَرءُ تَعَارُضِ العَقلِ وَالنَّقل", "Averting Conflict between Reason and Revelation", .creed, note: "Showing that sound reason never contradicts authentic revelation, and answering the kalām theologians on their own ground."),
                            ScholarBook("Al-Jawāb aṣ-Ṣaḥīḥ", "الجَوَابُ الصَّحِيحُ لِمَن بَدَّلَ دِينَ المَسِيح", "The Correct Answer to Those Who Changed the Religion of the Messiah", .creed, note: "His reply to Christianity."),
                            ScholarBook("Ar-Radd ʿalā al-Manṭiqiyyīn", "الرَّدُّ عَلَى المَنطِقِيِّين", "The Refutation of the Logicians", .creed, note: "Against Greek logic."),
                            ScholarBook("Iqtiḍāʾ aṣ-Ṣirāṭ al-Mustaqīm", "اقتِضَاءُ الصِّرَاطِ المُستَقِيم", "What the Straight Path Requires", .creed, note: "On innovations, and on imitating the disbelievers in their festivals."),
                            ScholarBook("Al-Furqān", "الفُرقَانُ بَينَ أَولِيَاءِ الرَّحمَنِ وَأَولِيَاءِ الشَّيطَان", "The Criterion between the Allies of the Most Merciful and the Allies of Shayṭān", .heart),
                            ScholarBook("Al-ʿUbūdiyyah", "العُبُودِيَّة", "Servitude to Allah", .heart),
                            ScholarBook("Muqaddimah fī Uṣūl at-Tafsīr", "مُقَدِّمَةٌ فِي أُصُولِ التَّفسِير", "An Introduction to the Principles of Tafsīr", .tafsir),
                            ScholarBook("As-Siyāsah ash-Sharʿiyyah", "السِّيَاسَةُ الشَّرعِيَّة", "Governance by the Sharīʿah", .fiqh),
                            ScholarBook("Aṣ-Ṣārim al-Maslūl", "الصَّارِمُ المَسلُولُ عَلَى شَاتِمِ الرَّسُول", "The Drawn Sword against Whoever Reviles the Messenger", .fiqh),
                            ScholarBook("Majmūʿ al-Fatāwā", "مَجمُوعُ الفَتَاوَى", "The Collected Fatwās", .fiqh, note: "Hundreds of his treatises and answers, gathered in thirty-seven volumes."),
                        ])
                        #if os(iOS)
                        ArticleFigureCard("taymiyyahLetters")
                        #endif
                    }

                    Section(header: ArticleHeader("HIS STUDENTS")) {
                        ArticleParagraph(articleMarkdown: "His greatest legacy is the men he taught and who kept his company: **Ibn al-Qayyim**, who never left him from 712 AH and was imprisoned with him; **adh-Dhahabī**, the historian of Islam; **Ibn Kathīr**, the mufassir and historian; **al-Mizzī**, his older companion and the master of the narrators of the six books; **Ibn ʿAbd al-Hādī**, who wrote his biography; **Ibn Mufliḥ**, the Ḥanbalī jurist; and **al-Bazzār**, who recorded his manners. Ibn al-Qayyim, adh-Dhahabī, and Ibn Kathīr have their own articles here.")
                        ArticleTableCard("His students and companions", columns: ["Name", "Who he was"], rows: [
                            ["Ibn al-Qayyim", "Never left him from 712 AH; imprisoned with him"],
                            ["Adh-Dhahabī", "The historian of Islam"],
                            ["Ibn Kathīr", "The mufassir and historian"],
                            ["Al-Mizzī", "His older companion; master of the six books’ narrators"],
                            ["Ibn ʿAbd al-Hādī", "Wrote his biography"],
                            ["Ibn Mufliḥ", "The Ḥanbalī jurist"],
                            ["Al-Bazzār", "Recorded his manners"],
                        ])

                        ArticleParagraph(verbatim: "Adh-Dhahabī wrote that he had not seen anyone like him, and Ibn Ḥajar al-ʿAsqalānī, who differed with him on some matters, endorsed the book defending him and wrote that his fame needs no description. Like every scholar after the Prophet (peace be upon him), he could err, and the scholars of the Sunnah accepted from him what agreed with the evidence and left what did not, which is exactly what he asked of them.")
                        #if os(iOS)
                        ArticleFigureCard("damascusCircle")
                        #endif
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("HIS LIFE")) {
                        ArticleParagraph(articleMarkdown: "**Taqī ad-Dīn Aḥmad ibn ʿAbd al-Ḥalīm ibn Taymiyyah (أَحمَدُ بنُ عَبدِ الحَلِيمِ بنِ تَيمِيَّةَ)** was born in 661 AH / 1263 CE in Ḥarrān, in a family of Ḥanbalī scholars who fled the Mongols to Damascus, where at twenty-one he took his late father’s teaching post. He mastered hadith, fiqh, Arabic, tafsīr, and the books of the sects and the philosophers, so that he could refute them from their own words.")
                    }

                    Section(header: ArticleHeader("THE MONGOLS AND THE TRIALS")) {
                        ArticleParagraph(verbatim: "When the Mongols took Damascus in 699 AH, he went to their camp himself and demanded the release of the prisoners, and at Shaqḥab in 702 AH he stood among the soldiers until the Mongols were defeated.")
                        ArticleParagraph(verbatim: "His refutations of grave-worship, of the philosophers, and of the theologians made him enemies, and he was imprisoned again and again, until he died in the citadel of Damascus in 728 AH / 1328 CE. Ibn Kathīr records that the crowd at his funeral was beyond counting.")
                    }

                    Section(header: ArticleHeader("HIS WORKS")) {
                        ScholarBookshelf([
                            ScholarBook("Al-ʿAqīdah al-Wāsiṭiyyah", "العَقِيدَةُ الوَاسِطِيَّة", "The Creed for the People of Wāsiṭ", .creed),
                            ScholarBook("Minhāj as-Sunnah an-Nabawiyyah", "مِنهَاجُ السُّنَّةِ النَّبَوِيَّة", "The Way of the Prophetic Sunnah", .creed),
                            ScholarBook("Darʾ Taʿāruḍ al-ʿAql wa-n-Naql", "دَرءُ تَعَارُضِ العَقلِ وَالنَّقل", "Averting Conflict between Reason and Revelation", .creed),
                            ScholarBook("Al-Jawāb aṣ-Ṣaḥīḥ", "الجَوَابُ الصَّحِيحُ لِمَن بَدَّلَ دِينَ المَسِيح", "The Correct Answer to Those Who Changed the Religion of the Messiah", .creed),
                            ScholarBook("Iqtiḍāʾ aṣ-Ṣirāṭ al-Mustaqīm", "اقتِضَاءُ الصِّرَاطِ المُستَقِيم", "What the Straight Path Requires", .creed),
                            ScholarBook("Majmūʿ al-Fatāwā", "مَجمُوعُ الفَتَاوَى", "The Collected Fatwās", .fiqh),
                        ])
                        #if os(iOS)
                        ArticleFigureCard("taymiyyahLetters")
                        #endif
                    }

                    Section(header: ArticleHeader("HIS STUDENTS")) {
                        ArticleParagraph(articleMarkdown: "His greatest legacy is the men he taught and who kept his company: **Ibn al-Qayyim**, **adh-Dhahabī**, **Ibn Kathīr**, and **al-Mizzī**. Like every scholar after the Prophet (peace be upon him), he could err, and the scholars of the Sunnah took from him what agreed with the evidence, as he asked of them.")
                        #if os(iOS)
                        ArticleFigureCard("damascusCircle")
                        #endif
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Ibn Taymiyyah revived the creed of the Salaf when it had been buried under kalām and grave-worship, answered every sect from the Quran and Sunnah, and paid for it with his freedom and his life. The title Shaykh al-Islam is his by the agreement of those who came after.")
                }

                ArticleSourcesSection(article: "IbnTaymiyyahView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("Ibn Taymiyyah")
        .englishArticle().selectableArticleList(article: "IbnTaymiyyahView")
    }
}

struct IbnQayyimView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Ibn al-Qayyim (691–751 AH) was the closest student of Ibn Taymiyyah and the scholar who turned the creed of the Salaf into books on the heart, worship, and law that Muslims still read every day.")
                    #if os(iOS)
                    ArticleFigureCard("damascusCircle").articleCardRow()
                    #endif
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("HIS LIFE")) {
                        ArticleParagraph(articleMarkdown: "**Shams ad-Dīn Muḥammad ibn Abī Bakr ibn Ayyūb (مُحَمَّدُ بنُ أَبِي بَكرٍ ابنُ قَيِّمِ الجَوزِيَّةِ)** was born in 691 AH / 1292 CE in Damascus. His father was the **qayyim**, the caretaker, of the Jawziyyah school, hence the name Ibn Qayyim al-Jawziyyah. He studied every science of the religion with the scholars of Damascus and, from 712 AH, devoted himself to Ibn Taymiyyah, staying with him until the shaykh died in 728 AH.")
                        ArticleTermCard("Ibn al-Qayyim", arabic: "ابنُ قَيِّمِ الجَوزِيَّةِ", meaning: "His father was the **qayyim**, the caretaker, of the Jawziyyah school, and he takes his name from him.")

                        ArticleParagraph(verbatim: "He was imprisoned with his teacher in the citadel for holding that travelling to visit graves is not legislated, and was released after the shaykh’s death. He spent the prison reading the Quran and in reflection, and later said it opened to him what he could not have gained outside. He taught at the Ṣadriyyah school, led prayer at the Jawziyyah, performed Ḥajj many times, and died on 13 Rajab 751 AH / 1350 CE.")
                        ArticleTimelineCard([
                            ArticleMoment("691 AH / 1292 CE", "Born in Damascus", "He studied every science of the religion with the scholars of the city."),
                            ArticleMoment("712 AH", "Devoted himself to Ibn Taymiyyah", "He stayed with him until the shaykh died."),
                            ArticleMoment("In the citadel", "Imprisoned with his teacher", "For holding that travelling to visit graves is not legislated. He spent the prison reading the Quran and in reflection."),
                            ArticleMoment("728 AH", "Ibn Taymiyyah died", "He was released after the shaykh’s death."),
                            ArticleMoment("751 AH / 1350 CE", "Died on 13 Rajab", "He had taught at the Ṣadriyyah school, led prayer at the Jawziyyah, and performed Ḥajj many times."),
                        ], title: "The life of Ibn al-Qayyim")
                    }

                    Section(header: ArticleHeader("HIS WORKS")) {
                        ScholarBookshelf([
                            ScholarBook("Zād al-Maʿād fī Hady Khayr al-ʿIbād", "زَادُ المَعَادِ فِي هَديِ خَيرِ العِبَاد", "Provisions for the Hereafter from the Guidance of the Best of Servants", .fiqh, note: "The guidance of the Prophet (peace be upon him) in every part of life, from worship to medicine, drawn from the sīrah and the hadith."),
                            ScholarBook("Madārij as-Sālikīn", "مَدَارِجُ السَّالِكِين", "The Ranks of the Wayfarers", .heart, note: "The stations of the journey to Allah, taking the language of the Ṣūfīs and correcting it by the Quran and the Sunnah; his masterpiece on the purification of the heart."),
                            ScholarBook("Iʿlām al-Muwaqqiʿīn", "إِعلَامُ المُوَقِّعِينَ عَن رَبِّ العَالَمِين", "Informing Those Who Sign on Behalf of the Lord of the Worlds", .fiqh, note: "The principles of law and fatwā, and the danger of blind following."),
                            ScholarBook("Ad-Dāʾ wa-d-Dawāʾ", "الدَّاءُ وَالدَّوَاء", "The Disease and the Cure", .heart, note: "Also called al-Jawāb al-Kāfī: on sin and its cure."),
                            ScholarBook("Al-Wābil aṣ-Ṣayyib", "الوَابِلُ الصَّيِّب", "The Abundant Rain", .heart, note: "On dhikr."),
                            ScholarBook("Ighāthat al-Lahfān", "إِغَاثَةُ اللَّهفَان", "Rescuing the Distressed", .heart, note: "On the snares of Shayṭān and the shirk of the grave-worshippers."),
                            ScholarBook("Ar-Rūḥ", "الرُّوح", "The Soul", .creed),
                            ScholarBook("Shifāʾ al-ʿAlīl", "شِفَاءُ العَلِيل", "Healing the Sick", .creed, note: "On the decree and wisdom of Allah."),
                            ScholarBook("Aṣ-Ṣawāʿiq al-Mursalah", "الصَّوَاعِقُ المُرسَلَة", "The Unleashed Thunderbolts", .creed, note: "Against the Jahmiyyah and those who empty the attributes of their meaning."),
                            ScholarBook("Ijtimāʿ al-Juyūsh al-Islāmiyyah", "اجتِمَاعُ الجُيُوشِ الإِسلَامِيَّة", "The Gathering of the Armies of Islam", .creed, note: "The sayings of the Salaf that Allah is above His Throne."),
                            ScholarBook("Miftāḥ Dār as-Saʿādah", "مِفتَاحُ دَارِ السَّعَادَة", "The Key to the Abode of Happiness", .heart, note: "On knowledge and its virtue."),
                            ScholarBook("Hādī al-Arwāḥ", "حَادِي الأَروَاحِ إِلَى بِلَادِ الأَفرَاح", "Spurring Souls on to the Lands of Joy", .creed, note: "On Paradise."),
                            ScholarBook("Jalāʾ al-Afhām", "جَلَاءُ الأَفهَام", "Clearing the Understanding", .hadith, note: "On sending blessings upon the Prophet (peace be upon him)."),
                            ScholarBook("ʿUddat aṣ-Ṣābirīn", "عُدَّةُ الصَّابِرِين", "The Provisions of the Patient", .heart),
                            ScholarBook("Al-Fawāʾid", "الفَوَائِد", "The Benefits", .heart),
                            ScholarBook("Al-Kāfiyah ash-Shāfiyah", "الكَافِيَةُ الشَّافِيَة", "The Sufficient and Healing Poem", .creed, note: "Known as an-Nūniyyah: some six thousand lines on the creed of the Salaf."),
                        ])
                        #if os(iOS)
                        ArticleFigureCard("qayyimBooks")
                        #endif
                    }

                    Section(header: ArticleHeader("HIS WORDS")) {
                        ScriptureQuote(text: "“In the heart is a disorder that nothing gathers except turning to Allah; in it is a loneliness that nothing removes except intimacy with Him in solitude; in it is a sorrow that nothing takes away except the joy of knowing Him and the truthfulness of dealing with Him” (Madārij as-Sālikīn 3/156).", arabic: "فِي القَلبِ شَعَثٌ لَا يَلُمُّهُ إِلَّا الإِقبَالُ عَلَى اللَّهِ، وَفِيهِ وَحشَةٌ لَا يُزِيلُهَا إِلَّا الأُنسُ بِهِ فِي خَلوَتِهِ، وَفِيهِ حُزنٌ لَا يُذهِبُهُ إِلَّا السُّرُورُ بِمَعرِفَتِهِ وَصِدقِ مُعَامَلَتِهِ", dimmed: true)
                        ArticleTableCard("His words on the heart", columns: ["In the heart", "Nothing ends it except"], rows: [
                            ["A disorder", "Turning to Allah"],
                            ["A loneliness", "Intimacy with Him in solitude"],
                            ["A sorrow", "The joy of knowing Him and truthfulness in dealing with Him"],
                        ], note: "Madārij as-Sālikīn 3/156")

                        ArticleParagraph(articleMarkdown: "His students included **Ibn Kathīr**, who said he had not seen anyone who worshipped more than him, and **Ibn Rajab al-Ḥanbalī**, the author of Jāmiʿ al-ʿUlūm wa-l-Ḥikam, who studied with him in his last years.")
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("HIS LIFE")) {
                        ArticleParagraph(articleMarkdown: "**Shams ad-Dīn Muḥammad ibn Abī Bakr (مُحَمَّدُ بنُ أَبِي بَكرٍ ابنُ قَيِّمِ الجَوزِيَّةِ)**, born in Damascus in 691 AH / 1292 CE, takes his name from his father, the **qayyim** (caretaker) of the Jawziyyah school. From 712 AH he kept the company of Ibn Taymiyyah until the shaykh died, and he died in 751 AH / 1350 CE.")
                        ArticleTermCard("Ibn al-Qayyim", arabic: "ابنُ قَيِّمِ الجَوزِيَّةِ", meaning: "His father was the **qayyim**, the caretaker, of the Jawziyyah school, and he takes his name from him.")
                    }

                    Section(header: ArticleHeader("HIS WORKS")) {
                        ScholarBookshelf([
                            ScholarBook("Zād al-Maʿād fī Hady Khayr al-ʿIbād", "زَادُ المَعَادِ فِي هَديِ خَيرِ العِبَاد", "Provisions for the Hereafter from the Guidance of the Best of Servants", .history),
                            ScholarBook("Madārij as-Sālikīn", "مَدَارِجُ السَّالِكِين", "The Ranks of the Wayfarers", .heart),
                            ScholarBook("Iʿlām al-Muwaqqiʿīn", "إِعلَامُ المُوَقِّعِينَ عَن رَبِّ العَالَمِين", "Informing Those Who Sign on Behalf of the Lord of the Worlds", .fiqh),
                            ScholarBook("Ad-Dāʾ wa-d-Dawāʾ", "الدَّاءُ وَالدَّوَاء", "The Disease and the Cure", .heart),
                            ScholarBook("Al-Wābil aṣ-Ṣayyib", "الوَابِلُ الصَّيِّب", "The Abundant Rain", .heart),
                            ScholarBook("Al-Kāfiyah ash-Shāfiyah", "الكَافِيَةُ الشَّافِيَة", "The Sufficient and Healing Poem", .creed),
                        ])
                        #if os(iOS)
                        ArticleFigureCard("qayyimBooks")
                        #endif
                    }

                    Section(header: ArticleHeader("HIS WORDS")) {
                        ScriptureQuote(text: "“In the heart is a disorder that nothing gathers except turning to Allah; in it is a loneliness that nothing removes except intimacy with Him in solitude; in it is a sorrow that nothing takes away except the joy of knowing Him and the truthfulness of dealing with Him” (Madārij as-Sālikīn 3/156).", arabic: "فِي القَلبِ شَعَثٌ لَا يَلُمُّهُ إِلَّا الإِقبَالُ عَلَى اللَّهِ، وَفِيهِ وَحشَةٌ لَا يُزِيلُهَا إِلَّا الأُنسُ بِهِ فِي خَلوَتِهِ، وَفِيهِ حُزنٌ لَا يُذهِبُهُ إِلَّا السُّرُورُ بِمَعرِفَتِهِ وَصِدقِ مُعَامَلَتِهِ", dimmed: true)
                        ArticleTableCard("His words on the heart", columns: ["In the heart", "Nothing ends it except"], rows: [
                            ["A disorder", "Turning to Allah"],
                            ["A loneliness", "Intimacy with Him in solitude"],
                            ["A sorrow", "The joy of knowing Him and truthfulness in dealing with Him"],
                        ], note: "Madārij as-Sālikīn 3/156")
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Ibn al-Qayyim took the knowledge of his teacher and wrote it for the heart. On dhikr, repentance, sin, love of Allah, and the way of the Prophet, his books are the most read of any scholar of the Salaf after the imāms themselves.")
                }

                ArticleSourcesSection(article: "IbnQayyimView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("Ibn al-Qayyim")
        .englishArticle().selectableArticleList(article: "IbnQayyimView")
    }
}

struct DhahabiView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: adh-Dhahabī (673–748 AH) was the hadith master and historian who wrote the biographies of the whole nation, judging every narrator and scholar by the standard of the Salaf.")
                    #if os(iOS)
                    ArticleFigureCard("damascusCircle").articleCardRow()
                    #endif
                }

                Section(header: ArticleHeader("HIS LIFE")) {
                    ArticleParagraph(articleMarkdown: "**Shams ad-Dīn Muḥammad ibn Aḥmad ibn ʿUthmān adh-Dhahabī (مُحَمَّدُ بنُ أَحمَدَ الذَّهَبِيُّ)** was born in 673 AH / 1274 CE in Damascus to a family of Turkmen origin; his name comes from his father’s trade in gold. He began with the Quran and its readings, then gave himself to hadith, travelling to Baʿlabakk, Aleppo, Cairo, Alexandria, Makkah, and Madinah and hearing from more than a thousand teachers.")

                    ArticleParagraph(verbatim: "In Damascus he studied with Ibn Taymiyyah and al-Mizzī, and was appointed to teach hadith at several schools, including Turbat Umm aṣ-Ṣāliḥ, an-Nafīsiyyah, and at-Tankiziyyah. He lost his sight in his last years and died in 748 AH / 1348 CE.")
                    ArticleTimelineCard([
                        ArticleMoment("673 AH / 1274 CE", "Born in Damascus", "To a family of Turkmen origin. His name comes from his father’s trade in gold."),
                        ArticleMoment("His first studies", "The Quran and its readings", "Then he gave himself to hadith."),
                        ArticleMoment("His travels", "Heard from more than a thousand teachers", "He travelled to Baʿlabakk, Aleppo, Cairo, Alexandria, Makkah, and Madinah."),
                        ArticleMoment("In Damascus", "Studied with Ibn Taymiyyah and al-Mizzī", "He was appointed to teach hadith at several schools."),
                        ArticleMoment("His last years", "Lost his sight"),
                        ArticleMoment("748 AH / 1348 CE", "His death"),
                    ], title: "The life of adh-Dhahabī")
                    #if os(iOS)
                    ArticleFigureCard("dhahabiMap")
                    #endif
                }

                Section(header: ArticleHeader("HIS WORKS")) {
                    ScholarBookshelf([
                        ScholarBook("Siyar Aʿlām an-Nubalāʾ", "سِيَرُ أَعلَامِ النُّبَلَاء", "The Lives of the Noble Figures", .history, note: "The biographies of the notable figures of Islam from the Companions to his own time, in some twenty-five volumes, with his own judgements on their knowledge, creed and character."),
                        ScholarBook("Tārīkh al-Islam", "تَارِيخُ الإِسلَام", "The History of Islam", .history, note: "The history of Islam decade by decade, with the deaths of the notable men of each: the largest work of its kind."),
                        ScholarBook("Mīzān al-Iʿtidāl", "مِيزَانُ الِاعتِدَال", "The Balance of Moderation", .narrators, note: "The criticised narrators of hadith, one by one, with the verdicts of the imāms."),
                        ScholarBook("Tadhkirat al-Ḥuffāẓ", "تَذكِرَةُ الحُفَّاظ", "The Memorial of the Hadith Masters", .narrators, note: "The generations of the hadith masters."),
                        ScholarBook("Al-Kāshif", "الكَاشِف", "The Revealer", .narrators, note: "On the narrators of the six books."),
                        ScholarBook("Talkhīṣ al-Mustadrak", "تَلخِيصُ المُستَدرَك", "The Mustadrak Abridged", .hadith, note: "His check on al-Ḥākim’s claims of authenticity."),
                        ScholarBook("Maʿrifat al-Qurrāʾ al-Kibār", "مَعرِفَةُ القُرَّاءِ الكِبَار", "Knowing the Great Reciters", .tafsir, note: "The lives of the masters of the Qirāʾāt."),
                        ScholarBook("Al-ʿUluww li-l-ʿAliyy al-Ghaffār", "العُلُوُّ لِلعَلِيِّ الغَفَّار", "The Highness of the Most High, the Forgiving", .creed, note: "The sayings of the Salaf affirming that Allah is above His creation, gathered generation by generation."),
                        ScholarBook("Al-Kabāʾir", "الكَبَائِر", "The Major Sins", .heart, note: "The major sins, with their evidences."),
                        ScholarBook("Al-Mūqiẓah", "المُوقِظَة", "The Awakener", .narrators, note: "The terms of the science of hadith in a few pages."),
                    ])
                }

                Section(header: ArticleHeader("HIS STANDARD")) {
                    ArticleParagraph(articleMarkdown: "Describing the qualities a hadith master needs, he wrote that he must be pious, intelligent, learned in grammar and language, upright, modest, and **Salafī** (Siyar Aʿlām an-Nubalāʾ 13/380), and throughout his biographies he praises scholars for being upon the creed of the Salaf and records where others fell into kalām. Of his teacher Ibn Taymiyyah he wrote that his like had not been seen, while noting his own reservations with fairness; this balance is why his verdicts are trusted by all.")
                    ArticleChecklist([
                        "Pious",
                        "Intelligent",
                        "Learned in grammar and language",
                        "Upright",
                        "Modest",
                        "**Salafī**",
                    ], title: "What a hadith master must be")

                    ArticleParagraph(verbatim: "He warned the scholars of his time against pride in knowledge, and his short treatises of advice, such as Bayān Zaghal al-ʿIlm wa-ṭ-Ṭalab, show the humility the Salaf demanded of the learned.")
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Through adh-Dhahabī the nation knows who its scholars and narrators were, what they believed, and how far they can be trusted. He measured every one of them by the Sunnah, and he asked to be measured the same way.")
                }

                ArticleSourcesSection(article: "DhahabiView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("Adh-Dhahabi")
        .englishArticle().selectableArticleList(article: "DhahabiView")
    }
}

struct IbnKathirView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: Ibn Kathīr (701–774 AH) wrote the most widely read tafsīr of the Quran and the great history al-Bidāyah wa-n-Nihāyah, following the method of his teacher Ibn Taymiyyah: the Quran by the Quran, then the Sunnah, then the Salaf.")
                    #if os(iOS)
                    ArticleFigureCard("damascusCircle").articleCardRow()
                    #endif
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("HIS LIFE")) {
                        ArticleParagraph(articleMarkdown: "**ʿImād ad-Dīn Ismāʿīl ibn ʿUmar ibn Kathīr (إِسمَاعِيلُ بنُ عُمَرَ بنِ كَثِيرٍ)** was born in 701 AH / 1301 CE in a village near Buṣrā in Syria. His father, a preacher, died when he was a small child, and his elder brother brought him to Damascus in 706 AH, where he memorised the Quran and studied with the great scholars of the city.")

                        ArticleParagraph(articleMarkdown: "He was the student of **al-Mizzī**, whose daughter he married, of **Ibn Taymiyyah**, whom he loved and defended, and of **adh-Dhahabī**. A Shāfiʿī in fiqh, he taught at the Umayyad Mosque and several schools and succeeded adh-Dhahabī at the Umm aṣ-Ṣāliḥ school. He lost his sight at the end of his life and died in Shaʿbān 774 AH / 1373 CE. By his own wish he was buried beside his teacher Ibn Taymiyyah in the Ṣūfī cemetery of Damascus.")
                        ArticleTimelineCard([
                            ArticleMoment("701 AH / 1301 CE", "Born in a village near Buṣrā in Syria", "His father, a preacher, died when he was a small child."),
                            ArticleMoment("706 AH", "Brought to Damascus by his elder brother", "There he memorised the Quran and studied with the great scholars of the city."),
                            ArticleMoment("His teachers", "Al-Mizzī, Ibn Taymiyyah and adh-Dhahabī", "He married al-Mizzī’s daughter, and he loved and defended Ibn Taymiyyah."),
                            ArticleMoment("His teaching", "The Umayyad Mosque and several schools", "He succeeded adh-Dhahabī at the Umm aṣ-Ṣāliḥ school."),
                            ArticleMoment("End of his life", "Lost his sight"),
                            ArticleMoment("774 AH / 1373 CE", "Died in Shaʿbān", "By his own wish he was buried beside Ibn Taymiyyah in the Ṣūfī cemetery of Damascus."),
                        ], title: "The life of Ibn Kathīr")
                        #if os(iOS)
                        ArticleFigureCard("kathirTeachers")
                        #endif
                    }

                    Section(header: ArticleHeader("HIS WORKS")) {
                        ScholarBookshelf([
                            ScholarBook("Tafsīr al-Qurʾān al-ʿAẓīm", "تَفسِيرُ القُرآنِ العَظِيم", "Explaining the Mighty Quran", .tafsir, note: "The tafsīr most read by Muslims today."),
                            ScholarBook("Al-Bidāyah wa-n-Nihāyah", "البِدَايَةُ وَالنِّهَايَة", "The Beginning and the End", .history, note: "The history of the world from the creation, through the prophets, the sīrah in great detail, the caliphates and the events of every year to 768 AH, ending with the signs of the Hour and the Hereafter."),
                            ScholarBook("Qaṣaṣ al-Anbiyāʾ", "قَصَصُ الأَنبِيَاء", "The Stories of the Prophets", .history, note: "Drawn from al-Bidāyah wa-n-Nihāyah."),
                            ScholarBook("As-Sīrah an-Nabawiyyah", "السِّيرَةُ النَّبَوِيَّة", "The Life of the Prophet", .history, note: "Drawn from al-Bidāyah wa-n-Nihāyah."),
                            ScholarBook("Faḍāʾil al-Qurʾān", "فَضَائِلُ القُرآن", "The Virtues of the Quran", .tafsir),
                            ScholarBook("Jāmiʿ al-Masānīd wa-s-Sunan", "جَامِعُ المَسَانِيدِ وَالسُّنَن", "The Compilation of the Musnads and Sunans", .hadith, note: "The hadith of the ten books arranged by Companion."),
                            ScholarBook("Ikhtiṣār ʿUlūm al-Hadith", "اختِصَارُ عُلُومِ الحَدِيث", "The Sciences of Hadith Abridged", .narrators),
                            ScholarBook("Musnad al-Fārūq", "مُسنَدُ الفَارُوق", "The Narrations of ʿUmar", .hadith, note: "The hadith and sayings of ʿUmar ibn al-Khaṭṭāb."),
                            ScholarBook("Ṭabaqāt ash-Shāfiʿiyyah", "طَبَقَاتُ الشَّافِعِيَّة", "The Generations of the Shāfiʿī Scholars", .history),
                        ])

                        ArticleParagraph(verbatim: "In his tafsīr he explains each verse by other verses, then by the hadith with its grade, then by the Companions and Tābiʿūn, and warns against the Israelite reports and weak narrations. He set out the method in his introduction, quoting his teacher Ibn Taymiyyah’s Muqaddimah fī Uṣūl at-Tafsīr:")
                        ScriptureQuote(text: "“If someone asks: what is the best method of tafsīr? The answer is that the soundest method is that the Quran be explained by the Quran; what is left general in one place is explained in another. If that defeats you, then by the Sunnah, for it explains the Quran and clarifies it” (Ibn Taymiyyah, Muqaddimah fī Uṣūl at-Tafsīr, p. 39, quoted in the introduction of Tafsīr Ibn Kathīr 1/7).", arabic: "فَإِن قَالَ قَائِلٌ: فَمَا أَحسَنُ طُرُقِ التَّفسِيرِ؟ فَالجَوَابُ: إِنَّ أَصَحَّ الطُّرُقِ فِي ذَلِكَ أَن يُفَسَّرَ القُرآنُ بِالقُرآنِ، فَمَا أُجمِلَ فِي مَكَانٍ فَإِنَّهُ قَد فُسِّرَ فِي مَوضِعٍ آخَرَ، فَإِن أَعيَاكَ ذَلِكَ فَعَلَيكَ بِالسُّنَّةِ فَإِنَّهَا شَارِحَةٌ لِلقُرآنِ وَمُوَضِّحَةٌ لَهُ", dimmed: true)
                        ArticleTableCard("His method of tafsīr", columns: ["Order", "He explains the verse by"], rows: [
                            ["First", "Other verses of the Quran"],
                            ["Second", "The hadith, with its grade"],
                            ["Third", "The Companions and the Tābiʿūn"],
                        ], note: "He warns against the Israelite reports and weak narrations.")
                    }

                    Section(header: ArticleHeader("HIS PLACE")) {
                        ArticleParagraph(verbatim: "Ibn Kathīr carried the knowledge of Ibn Taymiyyah and adh-Dhahabī into the two books that every later generation opened first: the tafsīr and the history. In his tafsīr the creed of the Salaf is stated at every verse of the attributes, and in his history the Companions are defended and the sects are exposed.")
                        ArticleTreeCard("His two books", note: "The two that every later generation opened first", branches: [
                            ArticleBranch("The tafsīr", "The creed of the Salaf is stated at every verse of the attributes."),
                            ArticleBranch("The history", "The Companions are defended and the sects are exposed."),
                        ])
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("HIS LIFE")) {
                        ArticleParagraph(articleMarkdown: "**ʿImād ad-Dīn Ismāʿīl ibn ʿUmar ibn Kathīr (إِسمَاعِيلُ بنُ عُمَرَ بنِ كَثِيرٍ)** was born in 701 AH / 1301 CE near Buṣrā in Syria and grew up in Damascus, the student of **al-Mizzī**, whose daughter he married, of **Ibn Taymiyyah**, and of **adh-Dhahabī**. A Shāfiʿī in fiqh, he taught at the Umayyad Mosque, died in 774 AH / 1373 CE, and was buried by his own wish beside Ibn Taymiyyah.")
                        #if os(iOS)
                        ArticleFigureCard("kathirTeachers")
                        #endif
                    }

                    Section(header: ArticleHeader("HIS WORKS")) {
                        ScholarBookshelf([
                            ScholarBook("Tafsīr al-Qurʾān al-ʿAẓīm", "تَفسِيرُ القُرآنِ العَظِيم", "Explaining the Mighty Quran", .tafsir),
                            ScholarBook("Al-Bidāyah wa-n-Nihāyah", "البِدَايَةُ وَالنِّهَايَة", "The Beginning and the End", .history),
                            ScholarBook("Qaṣaṣ al-Anbiyāʾ", "قَصَصُ الأَنبِيَاء", "The Stories of the Prophets", .history),
                            ScholarBook("As-Sīrah an-Nabawiyyah", "السِّيرَةُ النَّبَوِيَّة", "The Life of the Prophet", .history),
                        ])
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("Ibn Kathīr explained the Quran by the Quran, the Sunnah, and the Salaf, and told the history of the nation from the beginning to the end. No student of the Quran and no reader of the sīrah is without his books.")
                }

                ArticleSourcesSection(article: "IbnKathirView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("Ibn Kathir")
        .englishArticle().selectableArticleList(article: "IbnKathirView")
    }
}

struct LaterScholarsView: View {
    var body: some View {
        List {
            Group {
                ArticleLengthSection()

                Section(header: ArticleHeader("SUMMARY")) {
                    ArticleLead("In short: after Ibn Taymiyyah's circle, the creed and the hadith of the Salaf were carried by scholars such as Ibn Rajab, Ibn Ḥajar, Muḥammad ibn ʿAbd al-Wahhāb, and, in our own era, Ibn Bāz, al-Albānī, and Ibn al-ʿUthaymīn.")
                    #if os(iOS)
                    ArticleFigureCard("scholarAges").articleCardRow()
                    #endif
                }

                Section(header: ArticleHeader("THE EIGHTH AND NINTH CENTURIES")) {
                    ScholarEntry(name: "Ibn Rajab al-Ḥanbalī", arabic: "ابنُ رَجَبٍ الحَنبَلِيُّ", meta: "736–795 AH / 1335–1393 CE · Baghdād and Damascus", description: "The student of Ibn al-Qayyim, whose Jāmiʿ al-ʿUlūm wa-l-Ḥikam explains fifty foundational hadith, whose Fatḥ al-Bārī on Ṣaḥīḥ al-Bukhārī was left unfinished, and whose Laṭāʾif al-Maʿārif and Dhayl Ṭabaqāt al-Ḥanābilah are read to this day. In Faḍl ʿIlm as-Salaf ʿalā ʿIlm al-Khalaf he wrote that beneficial knowledge is to master the texts of the Quran and the Sunnah and their meanings, bound by what is reported from the Companions, the Tābiʿūn, and those who followed them.", books: [
                        ScholarBook("Jāmiʿ al-ʿUlūm wa-l-Ḥikam", "جَامِعُ العُلُومِ وَالحِكَم", "The Compendium of Knowledge and Wisdom", .hadith, note: "Fifty foundational hadith explained: an-Nawawī’s forty, and ten he added."),
                        ScholarBook("Fatḥ al-Bārī", "فَتحُ البَارِي", "The Opening from the Creator", .hadith, note: "His commentary on Ṣaḥīḥ al-Bukhārī, which he did not live to finish."),
                        ScholarBook("Laṭāʾif al-Maʿārif", "لَطَائِفُ المَعَارِف", "Subtle Insights", .heart, note: "The months and seasons of the year, and the worship that belongs to each."),
                        ScholarBook("Sharḥ ʿIlal at-Tirmidhī", "شَرحُ عِلَلِ التِّرمِذِيّ", "Explaining the Hidden Defects of at-Tirmidhī", .narrators),
                        ScholarBook("Adh-Dhayl ʿalā Ṭabaqāt al-Ḥanābilah", "الذَّيلُ عَلَى طَبَقَاتِ الحَنَابِلَة", "The Ḥanbalī Scholars, Continued", .history),
                        ScholarBook("Faḍl ʿIlm as-Salaf ʿalā ʿIlm al-Khalaf", "فَضلُ عِلمِ السَّلَفِ عَلَى عِلمِ الخَلَف", "The Excellence of the Salaf’s Knowledge over the Later Generations’", .creed),
                    ])

                    ScholarEntry(name: "Ibn Ḥajar al-ʿAsqalānī", arabic: "ابنُ حَجَرٍ العَسقَلَانِيُّ", meta: "773–852 AH / 1372–1449 CE · Cairo", description: "The Commander of the Believers in hadith of his age, whose Fatḥ al-Bārī on Ṣaḥīḥ al-Bukhārī is the greatest commentary on any hadith book, with Bulūgh al-Marām, Tahdhīb at-Tahdhīb, al-Iṣābah on the Companions, and Nukhbat al-Fikar. A Shāfiʿī who leaned toward the Ashʿarī school in some matters, he is honoured by all of Ahl as-Sunnah for his service to the Sunnah, and he endorsed the defence of Ibn Taymiyyah.", books: [
                        ScholarBook("Fatḥ al-Bārī", "فَتحُ البَارِي بِشَرحِ صَحِيحِ البُخَارِيّ", "The Opening from the Creator: Explaining Ṣaḥīḥ al-Bukhārī", .hadith, note: "The greatest commentary on any book of hadith, written over some twenty-five years."),
                        ScholarBook("Bulūgh al-Marām", "بُلُوغُ المَرَامِ مِن أَدِلَّةِ الأَحكَام", "Reaching the Goal: The Evidences of the Rulings", .fiqh, note: "The hadith of fiqh, chapter by chapter, with their grades."),
                        ScholarBook("Nukhbat al-Fikar", "نُخبَةُ الفِكَر", "The Choicest Thoughts", .narrators, note: "The terms of the science of hadith in a few pages, with his own explanation, Nuzhat an-Naẓar."),
                        ScholarBook("Tahdhīb at-Tahdhīb", "تَهذِيبُ التَّهذِيب", "The Refinement of the Refinement", .narrators, note: "The narrators of the six books, with what the critics said of each."),
                        ScholarBook("Taqrīb at-Tahdhīb", "تَقرِيبُ التَّهذِيب", "The Refinement Brought Near", .narrators, note: "A verdict on each of those narrators in a single line."),
                        ScholarBook("Lisān al-Mīzān", "لِسَانُ المِيزَان", "The Pointer of the Balance", .narrators),
                        ScholarBook("Al-Iṣābah fī Tamyīz aṣ-Ṣaḥābah", "الإِصَابَةُ فِي تَميِيزِ الصَّحَابَة", "Hitting the Mark in Knowing the Companions", .history),
                    ])
                    ArticleVersus(ArticleVersus.Side("Ibn Rajab’s Fatḥ al-Bārī", caption: "His commentary on Ṣaḥīḥ al-Bukhārī, left unfinished."),
                                  ArticleVersus.Side("Ibn Ḥajar’s Fatḥ al-Bārī", caption: "On Ṣaḥīḥ al-Bukhārī too: the greatest commentary on any hadith book."), quranic: false)
                }

                Section(header: ArticleHeader("THE REVIVAL IN NAJD")) {
                    ScholarEntry(name: "Muḥammad ibn ʿAbd al-Wahhāb", arabic: "مُحَمَّدُ بنُ عَبدِ الوَهَّابِ", meta: "1115–1206 AH / 1703–1792 CE · Najd, Arabia", description: "A Ḥanbalī scholar who found the people of Arabia calling upon the dead at graves and trees and returned them to tawḥīd with the Quran and Sunnah, in Kitāb at-Tawḥīd, al-Uṣūl ath-Thalāthah, Kashf ash-Shubuhāt, and the Nawāqiḍ al-Islam. He wrote that he followed Imām Aḥmad in fiqh and called to nothing but what the four imāms called to. His call, supported by Muḥammad ibn Saʿūd, made the creed of the Salaf the creed of a state and spread its books through the nation.", books: [
                        ScholarBook("Kitāb at-Tawḥīd", "كِتَابُ التَّوحِيد", "The Book of Tawḥīd", .creed, note: "In full, the Book of Tawḥīd, Which Is the Right of Allah over His Servants: chapter by chapter, an āyah, a hadith, and the lessons drawn from them."),
                        ScholarBook("Al-Uṣūl ath-Thalāthah", "الأُصُولُ الثَّلَاثَة", "The Three Foundations", .creed, note: "The three questions of the grave: who is your Lord, what is your religion, and who is your Prophet."),
                        ScholarBook("Al-Qawāʿid al-Arbaʿ", "القَوَاعِدُ الأَربَع", "The Four Principles", .creed),
                        ScholarBook("Kashf ash-Shubuhāt", "كَشفُ الشُّبُهَات", "Clearing Away the Doubts", .creed),
                        ScholarBook("Nawāqiḍ al-Islam", "نَوَاقِضُ الإِسلَام", "The Nullifiers of Islam", .creed),
                        ScholarBook("Masāʾil al-Jāhiliyyah", "مَسَائِلُ الجَاهِلِيَّة", "The Ways of the Days of Ignorance", .creed),
                        ScholarBook("Ādāb al-Mashy ilā aṣ-Ṣalāh", "آدَابُ المَشيِ إِلَى الصَّلَاة", "The Manners of Walking to the Prayer", .fiqh),
                        ScholarBook("Mukhtaṣar Sīrat ar-Rasūl", "مُختَصَرُ سِيرَةِ الرَّسُول", "The Messenger’s Life in Brief", .history),
                    ])
                    ArticleChainDiagram([
                        ArticleChainLink("What he found", "the people of Arabia calling upon the dead at graves and trees"),
                        ArticleChainLink("What he did", "returned them to tawḥīd with the Quran and Sunnah"),
                        ArticleChainLink("Who supported him", "Muḥammad ibn Saʿūd"),
                        ArticleChainLink("What came of it", "the creed of the Salaf became the creed of a state, and its books spread through the nation"),
                    ], caption: "The call of Muḥammad ibn ʿAbd al-Wahhāb in Najd")

                    ScholarEntry(name: "Muḥammad ibn ʿAlī ash-Shawkānī", arabic: "الشَّوكَانِي", meta: "1173–1250 AH / 1759–1834 CE · Ṣanʿāʾ, Yemen", description: "The judge of Yemen who left the Zaydī school for the Sunnah, and wrote Nayl al-Awṭār on the hadith of rulings, Fatḥ al-Qadīr in tafsīr, and Irshād al-Fuḥūl on the principles of law.", books: [
                        ScholarBook("Nayl al-Awṭār", "نَيلُ الأَوطَار", "Attaining the Goals", .fiqh, note: "The hadith of rulings in al-Muntaqā, explained."),
                        ScholarBook("Fatḥ al-Qadīr", "فَتحُ القَدِير", "The Opening from the All-Powerful", .tafsir),
                        ScholarBook("Irshād al-Fuḥūl", "إِرشَادُ الفُحُول", "Guiding the Masters", .fiqh, note: "On the principles of fiqh."),
                        ScholarBook("As-Sayl al-Jarrār", "السَّيلُ الجَرَّار", "The Overwhelming Torrent", .fiqh),
                        ScholarBook("Ad-Durr an-Naḍīd", "الدُّرُّ النَّضِيد", "The Strung Pearls", .creed, note: "On making the word of tawḥīd purely for Allah."),
                        ScholarBook("Al-Fawāʾid al-Majmūʿah", "الفَوَائِدُ المَجمُوعَة", "The Gathered Benefits", .narrators, note: "On fabricated hadith."),
                        ScholarBook("Al-Badr aṭ-Ṭāliʿ", "البَدرُ الطَّالِع", "The Rising Full Moon", .history, note: "The lives of the scholars after the seventh century."),
                    ])
                    #if os(iOS)
                    ArticleFigureCard("najdMap")
                    #endif
                }

                Section(header: ArticleHeader("THE SCHOLARS OF OUR ERA")) {
                    ScholarEntry(name: "ʿAbd al-ʿAzīz ibn Bāz", arabic: "عَبدُ العَزِيزِ بنُ بَازٍ", meta: "1330–1420 AH / 1912–1999 CE · Riyadh", description: "Blind from the age of twenty, the Grand Muftī of Saudi Arabia, known for his gentleness, his charity, and his fatāwā, which were spread across the world, and for his patience in answering every questioner.", books: [
                        ScholarBook("Majmūʿ Fatāwā wa-Maqālāt Mutanawwiʿah", "مَجمُوعُ فَتَاوَى وَمَقَالَاتٍ مُتَنَوِّعَة", "Collected Fatwās and Various Articles", .fiqh, note: "His rulings, letters and articles, gathered in some thirty volumes."),
                        ScholarBook("Fatāwā Nūr ʿalā ad-Darb", "فَتَاوَى نُورٌ عَلَى الدَّرب", "Light on the Path", .fiqh, note: "His answers on the radio programme of that name."),
                        ScholarBook("At-Taḥqīq wa-l-Īḍāḥ", "التَّحقِيقُ وَالإِيضَاح", "Verification and Clarification", .fiqh, note: "His guide to the rites of Ḥajj and ʿUmrah."),
                        ScholarBook("Al-ʿAqīdah aṣ-Ṣaḥīḥah wa-mā Yuḍāddhuhā", "العَقِيدَةُ الصَّحِيحَةُ وَمَا يُضَادُّهَا", "The Correct Creed and What Opposes It", .creed),
                        ScholarBook("Ad-Durūs al-Muhimmah li-ʿĀmmat al-Ummah", "الدُّرُوسُ المُهِمَّةُ لِعَامَّةِ الأُمَّة", "Important Lessons for the Whole Nation", .creed),
                    ])

                    ScholarEntry(name: "Muḥammad Nāṣir ad-Dīn al-Albānī", arabic: "مُحَمَّد نَاصِر الدِّين الأَلبَانِي", meta: "1332–1420 AH / 1914–1999 CE · Damascus and Amman", description: "The hadith master of the age, a watchmaker who taught himself in the Ẓāhiriyyah library of Damascus and then graded the hadith of the Sunan and hundreds of other works: as-Silsilah aṣ-Ṣaḥīḥah, as-Silsilah aḍ-Ḍaʿīfah, Irwāʾ al-Ghalīl, and Ṣifat Ṣalāt an-Nabī. The grades “Ṣaḥīḥ by al-Albānī” cited in these pages are his.", books: [
                        ScholarBook("Silsilat al-Aḥādīth aṣ-Ṣaḥīḥah", "سِلسِلَةُ الأَحَادِيثِ الصَّحِيحَة", "The Series of Authentic Hadith", .hadith),
                        ScholarBook("Silsilat al-Aḥādīth aḍ-Ḍaʿīfah", "سِلسِلَةُ الأَحَادِيثِ الضَّعِيفَةِ وَالمَوضُوعَة", "The Series of Weak and Fabricated Hadith", .hadith),
                        ScholarBook("Irwāʾ al-Ghalīl", "إِروَاءُ الغَلِيل", "Quenching the Thirst", .hadith, note: "The hadith of the Ḥanbalī manual Manār as-Sabīl, graded one by one."),
                        ScholarBook("Ṣaḥīḥ wa-Ḍaʿīf as-Sunan", "صَحِيحُ وَضَعِيفُ السُّنَن", "The Authentic and the Weak of the Sunan", .hadith, note: "The four Sunan graded hadith by hadith."),
                        ScholarBook("Ṣaḥīḥ al-Jāmiʿ aṣ-Ṣaghīr", "صَحِيحُ الجَامِعِ الصَّغِير", "The Authentic of al-Jāmiʿ aṣ-Ṣaghīr", .hadith),
                        ScholarBook("Ṣifat Ṣalāt an-Nabī", "صِفَةُ صَلَاةِ النَّبِيِّ", "The Description of the Prophet’s Prayer", .fiqh, note: "From the opening takbīr to the taslīm, each step with its evidence."),
                        ScholarBook("Aḥkām al-Janāʾiz", "أَحكَامُ الجَنَائِز", "The Rulings on Funerals", .fiqh),
                        ScholarBook("Taḥdhīr as-Sājid", "تَحذِيرُ السَّاجِد", "Warning the One Who Prostrates", .creed, note: "Against taking graves as places of prayer."),
                    ])

                    ScholarEntry(name: "Muḥammad ibn Ṣāliḥ al-ʿUthaymīn", arabic: "مُحَمَّدُ بنُ صَالِحٍ العُثَيمِينَ", meta: "1347–1421 AH / 1929–2001 CE · ʿUnayzah", description: "The teacher of the Qāsim, whose explanations of al-Wāsiṭiyyah, Kitāb at-Tawḥīd, Riyāḍ aṣ-Ṣāliḥīn, and Bulūgh al-Marām, and whose ash-Sharḥ al-Mumtiʿ in fiqh, are the textbooks of students of knowledge today, taught with clarity and with an ease of manner remembered by all who sat with him.", books: [
                        ScholarBook("Ash-Sharḥ al-Mumtiʿ", "الشَّرحُ المُمتِع", "The Delightful Explanation", .fiqh, note: "Of Zād al-Mustaqniʿ, the Ḥanbalī manual, ruling by ruling."),
                        ScholarBook("Al-Qawl al-Mufīd ʿalā Kitāb at-Tawḥīd", "القَولُ المُفِيدُ عَلَى كِتَابِ التَّوحِيد", "The Beneficial Word on the Book of Tawḥīd", .creed),
                        ScholarBook("Sharḥ al-ʿAqīdah al-Wāsiṭiyyah", "شَرحُ العَقِيدَةِ الوَاسِطِيَّة", "Explaining al-ʿAqīdah al-Wāsiṭiyyah", .creed),
                        ScholarBook("Al-Qawāʿid al-Muthlā", "القَوَاعِدُ المُثلَى", "The Exemplary Principles", .creed, note: "On the Names and Attributes of Allah."),
                        ScholarBook("Sharḥ Riyāḍ aṣ-Ṣāliḥīn", "شَرحُ رِيَاضِ الصَّالِحِين", "Explaining Riyāḍ aṣ-Ṣāliḥīn", .hadith),
                        ScholarBook("Fatḥ Dhil-Jalāli wa-l-Ikrām", "فَتحُ ذِي الجَلَالِ وَالإِكرَام", "The Opening from the Lord of Majesty and Honour", .hadith, note: "Explaining Bulūgh al-Marām."),
                        ScholarBook("Tafsīr al-Qurʾān al-Karīm", "تَفسِيرُ القُرآنِ الكَرِيم", "Explaining the Noble Quran", .tafsir, note: "His tafsīr of many sūrahs, from his lessons."),
                        ScholarBook("Majmūʿ Fatāwā wa-Rasāʾil", "مَجمُوعُ فَتَاوَى وَرَسَائِل", "Collected Fatwās and Treatises", .fiqh),
                    ])

                    ArticleParagraph(articleMarkdown: "Beside these three stood **Muqbil ibn Hādī al-Wādiʿī** in Yemen, **Muḥammad Amān al-Jāmiʿ** in Madinah and **Aḥmad an-Najmī** in Jāzān, and their teachers and students. They differed at times in fiqh and in judgement, as scholars do, and were one in creed: the creed of the Salaf.")
                    ArticleVersus(ArticleVersus.Side("Where they differed", caption: "At times in fiqh and in judgement, as scholars do."),
                                  ArticleVersus.Side("Where they were one", caption: "In creed: the creed of the Salaf."), quranic: false)
                    ArticleTimelineCard([
                        ArticleMoment("736–795 AH", "Ibn Rajab al-Ḥanbalī", "The student of Ibn al-Qayyim."),
                        ArticleMoment("773–852 AH", "Ibn Ḥajar al-ʿAsqalānī", "The Commander of the Believers in hadith of his age."),
                        ArticleMoment("1115–1206 AH", "Muḥammad ibn ʿAbd al-Wahhāb", "Returned the people of Arabia to tawḥīd."),
                        ArticleMoment("1173–1250 AH", "Ash-Shawkānī", "The judge of Yemen, who left the Zaydī school for the Sunnah."),
                        ArticleMoment("1330–1420 AH", "Ibn Bāz", "The Grand Muftī of Saudi Arabia."),
                        ArticleMoment("1332–1420 AH", "Al-Albānī", "The hadith master of the age."),
                        ArticleMoment("1347–1421 AH", "Ibn al-ʿUthaymīn", "The teacher of the Qāsim."),
                    ], title: "From Ibn Rajab to our era")
                }

                Section(header: ArticleHeader("HOW TO TAKE FROM THE SCHOLARS")) {
                    ArticleParagraph(verbatim: "A scholar is followed for his evidence, not for himself. A saying famous from Imām Mālik, and reported with an authentic chain from the Tābiʿī Mujāhid before him, is that everyone’s words may be accepted or rejected except those of the Prophet (peace be upon him), and every imām said the same. So the Muslim learns from the scholars of the Sunnah with respect, asks them what he does not know, and keeps the Quran and Sunnah as the final word for all of them:")
                    ScriptureQuote(quran: "9:122")
                    ArticleChecklist([
                        "Follow a scholar for his **evidence**, not for himself",
                        "Everyone’s words may be accepted or rejected, except the Prophet’s ﷺ",
                        "Learn from the scholars of the Sunnah with **respect**",
                        "**Ask** them what you do not know",
                        "Keep the **Quran and Sunnah** as the final word for all of them",
                    ], title: "How to take from the scholars")

                    // Abu, 2026-12-07 (a quote from Abu's screenshots); also in the Domino article's
                    // "When you do not know".
                    ArticleParagraph(verbatim: "And a scholar is not lessened by saying he does not know. ʿAbdullāh ibn ʿUmar (may Allah be pleased with them both) said:")
                    ScriptureQuote(text: "“Knowledge is three things: a Book that speaks, an established Sunnah, and ‘I do not know’” (aṭ-Ṭabarānī, al-Muʿjam al-Awsaṭ 1005; Ibn ʿAbd al-Barr, Jāmiʿ Bayān al-ʿIlm wa-Faḍlih 1387; Ibn Ḥajar graded it ḥasan as Ibn ʿUmar’s own words).", arabic: "العِلمُ ثَلَاثَةٌ: كِتَابٌ نَاطِقٌ، وَسُنَّةٌ مَاضِيَةٌ، وَلَا أَدرِي", dimmed: true)
                }

                ArticleOnly(.long) {
                    Section(header: ArticleHeader("COMMON QUESTIONS")) {
                        ArticleParagraph(articleMarkdown: "**Are the scholars infallible?**")
                        ArticleParagraph(verbatim: "No. Only the Prophet (peace be upon him) is protected from error in what he conveys from Allah; every scholar after him is right at times and wrong at times, and is followed only as far as he follows the evidence. Allah made the Quran and the Sunnah, not any man, the court of appeal:")
                        ScriptureQuote(quran: "4:59", words: 10...23)
                        ArticleParagraph(verbatim: "The Companions said this first. When the caliph ʿUthmān forbade combining ʿUmrah with Ḥajj, ʿAlī (may Allah be pleased with them both) entered iḥrām for the two together and said:")
                        ScriptureQuote(hadith: "bukhari:1563", cite: "Ṣaḥīḥ al-Bukhārī 1563", arabic: 43...53, english: 44...58)
                        ArticleParagraph(verbatim: "The imāms said the same of themselves. The saying given above, that everyone’s words may be accepted or rejected except the Prophet’s, is famous from Mālik without a known chain; it is authentic from Mujāhid (al-Bukhārī, Rafʿ al-Yadayn 103) and from al-Ḥakam ibn ʿUtaybah (Ibn ʿAbd al-Barr, Jāmiʿ Bayān al-ʿIlm wa-Faḍlih 2/925). Ash-Shāfiʿī (may Allah have mercy on him) said:")
                        ScriptureQuote(text: "“The Muslims are agreed that whoever has the Sunnah of the Messenger of Allah (peace be upon him) made clear to him may not leave it for the saying of anyone among the people” (ash-Shāfiʿī, related by Ibn al-Qayyim in Iʿlām al-Muwaqqiʿīn 1/6).", arabic: "أَجمَعَ المُسلِمُونَ عَلَى أَنَّ مَنِ استَبَانَت لَهُ سُنَّةُ رَسُولِ اللَّهِ صَلَّى اللَّهُ عَلَيهِ وَسَلَّمَ لَم يَكُن لَهُ أَن يَدَعَهَا لِقَولِ أَحَدٍ مِنَ النَّاسِ", dimmed: true)
                        ArticleParagraph(verbatim: "And Aḥmad (may Allah have mercy on him) said:")
                        ScriptureQuote(text: "“Do not imitate me, nor Mālik, nor ath-Thawrī, nor al-Awzāʿī; take from where they took” (Aḥmad, related by Ibn al-Qayyim in Iʿlām al-Muwaqqiʿīn 2/139).", arabic: "لَا تُقَلِّدنِي وَلَا تُقَلِّد مَالِكًا وَلَا الثَّورِيَّ وَلَا الأَوزَاعِيَّ، وَخُذ مِن حَيثُ أَخَذُوا", dimmed: true)
                        ArticleParagraph(verbatim: "Ibn Taymiyyah devoted a treatise, Rafʿ al-Malām ʿan al-Aʾimmat al-Aʿlām, to explaining why the imāms sometimes ruled against a hadith: it had not reached them, or they did not judge it authentic, or they understood it differently, or they held it abrogated. Their error is excused and rewarded, but it is not followed once the evidence is known.")

                        ArticleParagraph(articleMarkdown: "**Whom do I follow when the scholars differ?**")
                        ArticleParagraph(verbatim: "The evidence, and the scholar who shows it to you. Allah commanded that matters be returned to those able to draw conclusions from the texts:")
                        ScriptureQuote(quran: "4:83", words: 9...20)
                        ArticleParagraph(verbatim: "A layman is not asked to weigh the proofs himself; he asks the most knowledgeable and God-fearing scholar he can reach, and when he can understand the evidence he follows what it supports, even against his own teacher. Difference among scholars is not a licence to pick the easiest opinion: Sulaymān at-Taymī (may Allah have mercy on him) said that if you take the concession of every scholar, all evil gathers in you (Ibn ʿAbd al-Barr, Jāmiʿ Bayān al-ʿIlm wa-Faḍlih 1766). And the scholar who errs after striving is not sinning. The Prophet (peace be upon him) said:")
                        ScriptureQuote(hadith: "bukhari:7352", cite: "Ṣaḥīḥ al-Bukhārī 7352", arabic: 46...60, english: 7...71)
                        ArticleParagraph(verbatim: "So difference among the scholars is not a reason to abandon all of them, nor to follow desire under the name of choice. Ask the best you can reach, follow the proof when it is clear, and do not make the differences of the scholars a religion of your own.")

                        ArticleParagraph(articleMarkdown: "**Was Ibn Taymiyyah an anthropomorphist (mujassim)?**")
                        ArticleParagraph(verbatim: "No. The charge was made by his opponents in his lifetime and answered in his lifetime. His own creed, al-ʿAqīdah al-Wāsiṭiyyah, lays down at its beginning:")
                        ScriptureQuote(text: "“Part of faith in Allah is faith in what He has described Himself with in His Book and in what His Messenger Muḥammad (peace be upon him) has described Him with, without distortion (taḥrīf) or denial (taʿṭīl), and without asking how (takyīf) or likening (tamthīl)” (Ibn Taymiyyah, al-ʿAqīdah al-Wāsiṭiyyah, p. 57).", arabic: "وَمِنَ الإِيمَانِ بِاللَّهِ: الإِيمَانُ بِمَا وَصَفَ بِهِ نَفسَهُ فِي كِتَابِهِ، وَبِمَا وَصَفَهُ بِهِ رَسُولُهُ مُحَمَّدٌ صَلَّى اللَّهُ عَلَيهِ وَسَلَّمَ، مِن غَيرِ تَحرِيفٍ وَلَا تَعطِيلٍ، وَمِن غَيرِ تَكيِيفٍ وَلَا تَمثِيلٍ", dimmed: true)
                        ArticleParagraph(verbatim: "He then cites the verse that is the foundation of the whole creed:")
                        ScriptureQuote(quran: "42:11", words: 13...18)
                        ArticleParagraph(verbatim: "A mujassim (مُجَسِّم), from jism (جِسم), “body,” is one who likens Allah to the bodies of His creation. A man who affirms the attributes exactly as Allah affirmed them and denies any likeness exactly as Allah denied it is not a mujassim; he is on the way of the Salaf. In 705 AH al-Wāsiṭiyyah was examined in three public sessions in Damascus before the judges and scholars of the city, and nothing against the Sunnah was found in it; Ibn ʿAbd al-Hādī records the sessions in al-ʿUqūd ad-Durriyyah and Ibn Kathīr in al-Bidāyah wa-n-Nihāyah. When a later writer claimed that whoever called him Shaykh al-Islam was a disbeliever, Ibn Nāṣir ad-Dīn ad-Dimashqī replied with ar-Radd al-Wāfir, gathering the words of more than eighty scholars of every school who had given him that title, and Ibn Ḥajar wrote an endorsement of the book. Adh-Dhahabī, who knew him for years, wrote that he had not seen his like (see the page “Ibn Taymiyyah”).")

                        ArticleParagraph(articleMarkdown: "**Did Ibn Taymiyyah hate ʿAlī or the Ahlul Bayt?**")
                        ArticleParagraph(verbatim: "No. Minhāj as-Sunnah is a reply to a Rāfiḍī book, and it refutes the exaggeration about ʿAlī, not ʿAlī. In it Ibn Taymiyyah affirms ʿAlī’s virtues, his caliphate as the fourth of the rightly guided, and that he was nearer to the truth than those who fought him, citing the Prophet’s words about ʿAmmār, who was killed in ʿAlī’s army at Ṣiffīn:")
                        ScriptureQuote(hadith: "muslim:2916c", cite: "Ṣaḥīḥ Muslim 2916", arabic: 30...33, english: 0...6)
                        ArticleParagraph(verbatim: "In al-Wāsiṭiyyah he writes that Ahl as-Sunnah:")
                        ScriptureQuote(text: "“love the People of the House of the Messenger of Allah (peace be upon him), take them as allies, and keep the will of the Messenger of Allah (peace be upon him) concerning them” (Ibn Taymiyyah, al-ʿAqīdah al-Wāsiṭiyyah, p. 118).", arabic: "وَيُحِبُّونَ أَهلَ بَيتِ رَسُولِ اللَّهِ صَلَّى اللَّهُ عَلَيهِ وَسَلَّمَ وَيَتَوَلَّونَهُم، وَيَحفَظُونَ فِيهِم وَصِيَّةَ رَسُولِ اللَّهِ صَلَّى اللَّهُ عَلَيهِ وَسَلَّمَ", dimmed: true)
                        ArticleParagraph(verbatim: "This is the creed of every Sunnī, for ʿAlī (may Allah be pleased with him) reported the Prophet’s promise:")
                        ScriptureQuote(hadith: "muslim:#146", cite: "Ṣaḥīḥ Muslim 78", arabic: 40...57, english: 13...44)
                        ArticleParagraph(verbatim: "Imām Aḥmad said that whoever does not affirm the caliphate of ʿAlī is more astray than his family’s donkey (Ibn al-Jawzī, Manāqib al-Imām Aḥmad p. 220; Ibn Taymiyyah relates it in Minhāj as-Sunnah 1/537), and Ibn Taymiyyah, a Ḥanbalī, followed him in this. He was called an enemy of ʿAlī by those whose claims against the other Companions he refused to accept; refusing to curse the Companions is a mark of the Sunnah, not of hatred.")

                        ArticleParagraph(articleMarkdown: "**Why do Salafīs respect an-Nawawī and Ibn Ḥajar although they interpreted some attributes?**")
                        ArticleParagraph(verbatim: "Because justice is a command, and a man is judged by the whole of his work. An-Nawawī and Ibn Hājar (may Allah have mercy on them) gave the nation Sharḥ Ṣaḥīḥ Muslim, Riyāḍ aṣ-Ṣāliḥīn, the Forty Hadith, Fatḥ al-Bārī, and Bulūgh al-Marām; their service to the Sunnah is beyond calculation. In some matters of the divine attributes they followed the interpretation (taʾwīl) of the Ashʿarī school that dominated their time, and in this they erred; the Salafī does not follow them in it, and says so openly. But he does not throw away the imām because of a mistake. Allah says:")
                        ScriptureQuote(quran: "5:8", words: 8...18)
                        ArticleParagraph(verbatim: "Adh-Dhahabī wrote in Siyar Aʿlām an-Nubalāʾ, in the biography of the imām Muḥammad ibn Naṣr al-Marwazī:")
                        ScriptureQuote(text: "“If every time an imām erred in his ijtihād in a single matter, with an error that is forgiven him, we rose against him, called him an innovator, and abandoned him, then neither Ibn Naṣr nor Ibn Mandah nor those greater than them would be safe with us” (adh-Dhahabī, Siyar Aʿlām an-Nubalāʾ 14/40).", arabic: "وَلَو أَنَّا كُلَّمَا أَخطَأَ إِمَامٌ فِي اجتِهَادِهِ فِي آحَادِ المَسَائِلِ خَطَأً مَغفُورًا لَهُ، قُمنَا عَلَيهِ وَبَدَّعنَاهُ وَهَجَرنَاهُ، لَمَا سَلِمَ مَعَنَا لَا ابنُ نَصرٍ وَلَا ابنُ مَندَه وَلَا مَن هُوَ أَكبَرُ مِنهُمَا", dimmed: true)
                        ArticleParagraph(verbatim: "Ibn Bāz and Ibn al-ʿUthaymīn (may Allah have mercy on them), when asked about the two, answered in the same spirit: they are imāms of Ahl as-Sunnah whose good is immense, who erred in the interpretation of some attributes, and whose error is not followed. The rule is that of Ahl as-Sunnah in every age: take the truth from whoever brings it, leave the error of whoever falls into it, and ask Allah’s mercy for the scholars.")

                        ArticleParagraph(articleMarkdown: "**How do I know a scholar is trustworthy?**")
                        ArticleParagraph(verbatim: "By the same test the Salaf applied to narrators. Muḥammad ibn Sīrīn (may Allah have mercy on him) said:")
                        ScriptureQuote(text: "“This knowledge is religion, so look from whom you take your religion” (Muḥammad ibn Sīrīn, Ṣaḥīḥ Muslim Introduction 26).", arabic: "إِنَّ هَذَا العِلمَ دِينٌ، فَانظُرُوا عَمَّن تَأخُذُونَ دِينَكُم", dimmed: true)
                        ArticleParagraph(verbatim: "Look for four things. Sound creed: he affirms the names and attributes as they came, honours the Companions, and does not call to any sect. Knowledge of the texts: he speaks from the Quran and the Sunnah with their evidences, not from stories and opinions. A chain of teachers: he sat before known scholars of the Sunnah and they know him, for knowledge is transmission, and the Prophet (peace be upon him) warned that when the scholars are gone people take ignorant heads who give verdicts without knowledge (Ṣaḥīḥ al-Bukhārī 100). And practice: his fear of Allah shows in his conduct, for Allah says that the knowledgeable are the ones who fear Him (Quran 35:28). A man with a title, a following, or eloquence but without these is not a scholar, however many listen to him.")
                        ScriptureQuote(hadith: "bukhari:100", cite: "Ṣaḥīḥ al-Bukhārī 100, Ṣaḥīḥ Muslim 2673", arabic: 32...60, english: 6...71)
                        ScriptureQuote(quran: "35:28", words: 7...12)

                        ArticleParagraph(articleMarkdown: "**Is taking from the scholars blind imitation (taqlīd)?**")
                        ArticleParagraph(verbatim: "No, when it is done as Allah commanded. Taqlīd (تَقلِيد) is to accept a ruling without knowing its evidence, and the one who does not know is ordered to do exactly that: ask the one who knows:")
                        ScriptureQuote(quran: "16:43", words: 8...14)
                        ArticleParagraph(verbatim: "The command is repeated in Sūrat al-Anbiyāʾ (Quran 21:7).")
                        ScriptureQuote(quran: "21:7", words: 7...13)
                        ArticleParagraph(verbatim: "Ibn ʿAbd al-Barr writes in Jāmiʿ Bayān al-ʿIlm that the scholars do not differ that the common people must follow their scholars in what befalls them, since they cannot see where the proof lies, and Ibn al-Qayyim discusses in Iʿlām al-Muwaqqiʿīn the saying that the layman’s madhhab is the madhhab of his muftī. Blameworthy taqlīd is something else: clinging to a man’s opinion after the proof against it is known, or taking a scholar as the measure of truth instead of the texts. Allah condemned the People of the Book for exactly this:")
                        ScriptureQuote(quran: "9:31", words: 0...6)
                        ArticleParagraph(verbatim: "Ibn Kathīr explains in his tafsīr that they did not worship them, but obeyed them when they made the unlawful lawful and the lawful unlawful. So the Salafī asks the scholars, accepts their answer, and asks for the evidence when he can understand it, and the scholars of the Sunnah are the first to give it.")

                        ArticleParagraph(articleMarkdown: "**Were the four imāms upon the creed of the Salaf?**")
                        ArticleParagraph(verbatim: "Yes, and their own words prove it. The creed of Abū Ḥanīfah is preserved in the creed of aṭ-Ṭaḥāwī, who wrote it as the belief of Abū Ḥanīfah and his two companions Abū Yūsuf and Muḥammad ibn al-Ḥasan, and in al-Fiqh al-Akbar, which the Ḥanafīs attribute to him by a weak chain. Mālik was asked how Allah rose over the Throne and replied:")
                        ScriptureQuote(text: "“The rising is not unknown, the how of it is beyond reason, belief in it is obligatory, and asking about it is innovation” (al-Lālakāʾī, Sharḥ Uṣūl Iʿtiqād Ahl as-Sunnah 664; al-Bayhaqī, al-Asmāʾ wa-ṣ-Ṣifāt 867).", arabic: "الِاستِوَاءُ غَيرُ مَجهُولٍ، وَالكَيفُ غَيرُ مَعقُولٍ، وَالإِيمَانُ بِهِ وَاجِبٌ، وَالسُّؤَالُ عَنهُ بِدعَةٌ", dimmed: true)
                        ArticleParagraph(verbatim: "Ash-Shāfiʿī is reported to have said:")
                        ScriptureQuote(text: "“I believe in Allah and in what came from Allah as Allah intended it, and I believe in the Messenger of Allah and in what came from the Messenger of Allah as the Messenger of Allah intended it” (Ibn Qudāmah, Lumʿat al-Iʿtiqād, without a chain; Ibn Taymiyyah: “what ash-Shāfiʿī said is true,” Majmūʿ al-Fatāwā 6/354).", arabic: "آمَنتُ بِاللَّهِ وَبِمَا جَاءَ عَنِ اللَّهِ عَلَى مُرَادِ اللَّهِ، وَآمَنتُ بِرَسُولِ اللَّهِ وَبِمَا جَاءَ عَن رَسُولِ اللَّهِ عَلَى مُرَادِ رَسُولِ اللَّهِ", dimmed: true)
                        ArticleParagraph(verbatim: "And Aḥmad’s Uṣūl as-Sunnah, quoted on the page “Madhāhib of ʿAqīdah,” is the creed of the Salaf set down line by line. All four affirmed the attributes without asking how, held that the Quran is the speech of Allah and not created, and honoured all the Companions. Mālik, ash-Shāfiʿī, and Aḥmad held that faith is speech and action, increasing and decreasing; Abū Ḥanīfah expressed the matter differently, and Ibn Taymiyyah explains in Kitāb al-Īmān that much of that dispute was one of wording, since he too held that the disobedient believer is under the threat of punishment. The kalām schools that later attached themselves to the names of the imāms came after them and differed from them.")

                        ArticleParagraph(articleMarkdown: "**Which books should a beginner start with?**")
                        ArticleParagraph(verbatim: "Begin with creed, then the Sunnah, then rulings, and take each with a teacher or a reliable explanation. In creed: al-Uṣūl ath-Thalāthah (the three fundamentals: who is your Lord, what is your religion, who is your Prophet) and Kitāb at-Tawḥīd of Muḥammad ibn ʿAbd al-Wahhāb, then al-ʿAqīdah al-Wāsiṭiyyah of Ibn Taymiyyah, with the explanations of Ibn al-ʿUthaymīn. In hadith: the Forty of an-Nawawī, then Riyāḍ aṣ-Ṣāliḥīn, then ʿUmdat al-Aḥkām and Bulūgh al-Marām for the hadith of rulings. In tafsīr: Tafsīr Ibn Kathīr, or the short tafsīr of as-Saʿdī. Read a little every day, memorise what you can, act on what you learn, and make the Prophet’s supplication your own:")
                        ScriptureQuote(quran: "20:114", words: 13...16)

                        ArticleParagraph(articleMarkdown: "**Why were Aḥmad and Ibn Taymiyyah imprisoned if they were upon the truth?**")
                        ArticleParagraph(verbatim: "Because trial is the lot of those who hold to the truth, not a sign against it. Allah says:")
                        ScriptureQuote(quran: "29:2-3")
                        ArticleParagraph(verbatim: "The Prophet (peace be upon him) was asked which people are tried most severely and said:")
                        ScriptureQuote(hadith: "tirmidhi:2398", cite: "Jāmiʿ at-Tirmidhī 2398; graded ḥasan ṣaḥīḥ by al-Albānī", arabic: 28...42, english: 15...47)
                        ArticleParagraph(verbatim: "Aḥmad was imprisoned and flogged in the Miḥnah, the inquisition of 218 to 234 AH in which the caliphs al-Maʾmūn, al-Muʿtaṣim, and al-Wāthiq forced the Muʿtazilī doctrine that the Quran is created upon the scholars; he refused, and when al-Mutawakkil ended the trial the nation called him the Imām of Ahl as-Sunnah. Ibn Taymiyyah’s al-Wāsiṭiyyah was cleared by the councils of Damascus in 705 AH, yet his opponents had him summoned to Cairo, where he was imprisoned over his creed from 705 to 707 AH; he was imprisoned in Damascus in 720 AH over his ruling that a triple divorce pronounced at once counts as one, and finally in 726 AH over his ruling that setting out on a journey only to visit graves is not legislated; he died in the citadel in 728 AH. Before them Abū Ḥanīfah was imprisoned for refusing the judgeship and Mālik was flogged, and the Prophet (peace be upon him) himself was driven from Makkah. Allah says that the believers before us were shaken until the Messenger and those with him said, “When is the help of Allah?” (Quran 2:214).")
                        ScriptureQuote(quran: "2:214", words: 15...24)
                        ArticleParagraph(verbatim: "Prison did not harm the truth they carried; it is the books of their opponents that are forgotten.")

                        ArticleParagraph(articleMarkdown: "**Is knowledge only for scholars?**")
                        ArticleParagraph(verbatim: "No. Every Muslim must learn what his worship requires: the meaning of the testimony of faith, how to purify and pray, what to fast and give, and the rulings of whatever trade or situation he is in; this is obligatory on each individual, as Ibn ʿAbd al-Barr explains in Jāmiʿ Bayān al-ʿIlm. Beyond that, becoming a scholar is a communal obligation which some must fulfil for all, as the verse of Sūrat at-Tawbah above lays down. And every Muslim carries what he has learned to others. The Prophet (peace be upon him) said:")
                        ScriptureQuote(hadith: "bukhari:3461", cite: "Ṣaḥīḥ al-Bukhārī 3461", arabic: 29...32, english: 4...16)
                        ArticleParagraph(verbatim: "Every step on the road is rewarded:")
                        ScriptureQuote(hadith: "muslim:2699a", cite: "Ṣaḥīḥ Muslim 2699", arabic: 88...100, english: 90...109)
                        ArticleParagraph(verbatim: "The Companions were farmers, traders, and soldiers, and they were the most knowledgeable of the nation, because they learned a little and acted on it before they learned more. Knowledge is for everyone who seeks it; the rank of scholar is for those who give their lives to it.")

                        ArticleParagraph(articleMarkdown: "**Who are the scholars of our time we can rely on?**")
                        ArticleParagraph(verbatim: "This page names three whose knowledge, creed, and character the scholars of the Sunnah have agreed upon and who have gone to their Lord: Ibn Bāz, al-Albānī, and Ibn al-ʿUthaymīn (may Allah have mercy on them), with those named beside them. Their books, fatāwā, and recorded lessons remain, and they are the safest starting point for a student today, together with the scholars of the Sunnah who learned from them. A saying reported from ʿAbdullāh ibn Masʿūd and from ʿAbdullāh ibn ʿUmar (may Allah be pleased with them) gives the principle:")
                        ScriptureQuote(text: "“Whoever of you would follow an example, let him follow the example of the Companions of the Messenger of Allah, for they were the most righteous of this nation in heart, the deepest in knowledge, and the least in affectation” (Ibn ʿAbd al-Barr, Jāmiʿ Bayān al-ʿIlm wa-Faḍlih 1810, from Ibn Masʿūd through Qatādah, who did not meet him; Abū Nuʿaym, Ḥilyat al-Awliyāʾ 1/305, from Ibn ʿUmar).", arabic: "مَن كَانَ مِنكُم مُتَأَسِّيًا فَليَتَأَسَّ بِأَصحَابِ رَسُولِ اللَّهِ صَلَّى اللَّهُ عَلَيهِ وَسَلَّمَ، فَإِنَّهُم كَانُوا أَبَرَّ هَذِهِ الأُمَّةِ قُلُوبًا، وَأَعمَقَهَا عِلمًا، وَأَقَلَّهَا تَكَلُّفًا", dimmed: true)
                        ArticleParagraph(verbatim: "For the living, apply the test given above: sound creed, knowledge of the texts, a known chain of teachers, and practice, and ask the people of the Reminder when you do not know, as Allah commanded in the verse of Sūrat an-Naḥl quoted above. The names change from age to age; the test does not.")
                        #if os(iOS)
                        ArticleFigureCard("whomToAsk")
                        #endif
                    }
                }

                ArticleOnly(.short) {
                    Section(header: ArticleHeader("COMMON QUESTIONS")) {
                        ArticleParagraph(articleMarkdown: "**Are the scholars infallible?**")
                        ArticleParagraph(verbatim: "No. Only the Prophet (peace be upon him) is protected from error in what he conveys from Allah; every scholar after him is right at times and wrong at times, and is followed only as far as he follows the evidence. Allah made the Quran and the Sunnah, not any man, the court of appeal:")
                        ScriptureQuote(quran: "4:59", words: 10...23)

                        ArticleParagraph(articleMarkdown: "**How do I know a scholar is trustworthy?**")
                        ArticleParagraph(verbatim: "By the same test the Salaf applied to narrators. Muḥammad ibn Sīrīn (may Allah have mercy on him) said:")
                        ScriptureQuote(text: "“This knowledge is religion, so look from whom you take your religion” (Muḥammad ibn Sīrīn, Ṣaḥīḥ Muslim Introduction 26).", arabic: "إِنَّ هَذَا العِلمَ دِينٌ، فَانظُرُوا عَمَّن تَأخُذُونَ دِينَكُم", dimmed: true)
                        ArticleParagraph(verbatim: "Look for four things: sound creed, knowledge of the texts, a chain of known teachers of the Sunnah, and practice in which his fear of Allah shows. A man with a title, a following, or eloquence but without these is not a scholar, however many listen to him.")
                        #if os(iOS)
                        ArticleFigureCard("whomToAsk")
                        #endif
                    }
                }

                Section(header: ArticleHeader("IN SUMMARY")) {
                    ArticleClosing("The chain never broke. From Ibn Rajab and Ibn Ḥajar to the revival in Najd and the scholars of the last century, the creed of the Salaf and the science of hadith were handed down teacher to student, and the same is asked of the student today: take the evidence, honour the scholars, and follow the Prophet.")
                }

                ArticleSourcesSection(article: "LaterScholarsView")
            }
            .themedListRowBackground()
        }
        .navigationTitle("Later Scholars")
        .englishArticle().selectableArticleList(article: "LaterScholarsView")
    }
}
