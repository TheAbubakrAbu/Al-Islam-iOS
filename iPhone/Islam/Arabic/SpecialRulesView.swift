#if os(iOS)
import SwiftUI

// MARK: - The special rules

/// The places where Hafs does not do what its own rules would (Abu, 2026-12-08: "add a special rules
/// things like the ishmaam the imaalah and hamzatul wasl against the norm and that stuff. put it as an
/// arabic alphabet section"): a page each, all nine on the Special Rules page (`SpecialRulesView`), which
/// the last tile of the Arabic Alphabet's MARKS shelf opens.
///
/// Every page says what usually happens and what happens here instead, how to read it, the mark the
/// mushaf prints for it, and every place it comes, each one an example card of the Tajweed course's
/// (`TajweedExampleCard`: the reciter, the ayah in its tajweed colours, the way into the Quran).
///
/// Hafs by the tariq of ash-Shatibiyyah throughout, as the course (`special-words-hafs`, `sakta-hafs`)
/// and the word card's reading notes (`TajweedReadingNote`, `TajweedStore.noteSpecialWords`) teach it,
/// checked against the notes at the back of the Madinah mushaf. Where two ways are read, the page names
/// the one given first only where those sources do (ibdaal before tas-heel, the fatha of ضَعۡف, the
/// alif first when starting ٱلِٱسۡمُ). Every Quran word is the Hafs text's own spelling at its reference,
/// its waqf signs left off, and the word spans count tokens of that text (`TajweedLessonExample`).
enum SpecialRule: String, CaseIterable, Identifiable {
    case ishmaam, imaalah, tasheel, sakt, saadOrSeen, waslExceptions, stopOnly, fathaOrDamma, noonClear

    var id: String { rawValue }

    /// The Arabic Alphabet topic id, and the `-arabicTopic` debug route ("special.sakt").
    var topicID: String { "special." + rawValue }

    init?(topicID: String) {
        guard topicID.hasPrefix("special.") else { return nil }
        self.init(rawValue: String(topicID.dropFirst("special.".count)))
    }

    /// The shelf tile and the search row: one `ArabicTopic`, so the two never say different things.
    var topic: ArabicTopic {
        ArabicTopic(id: topicID, section: .specialRules, title: title, caption: caption,
                    specimen: specimen, face: .uthmani, aliases: aliases, keywords: keywords)
    }

    var title: String {
        switch self {
        case .ishmaam: return String(localized: "Ishmaam")
        case .imaalah: return String(localized: "Imaalah")
        case .tasheel: return String(localized: "Tas-heel")
        case .sakt: return String(localized: "Sakt")
        case .saadOrSeen: return String(localized: "Saad or Seen")
        case .waslExceptions: return String(localized: "Hamzatul WaSl Exceptions")
        case .stopOnly: return String(localized: "Read at a Stop")
        case .fathaOrDamma: return String(localized: "Fatha or Damma")
        case .noonClear: return String(localized: "Noon Kept Clear")
        }
    }

    var caption: String {
        switch self {
        case .ishmaam: return String(localized: "Lips rounded on a merged noon")
        case .imaalah: return String(localized: "The one tilted vowel in Hafs")
        case .tasheel: return String(localized: "A hamza eased, not said in full")
        case .sakt: return String(localized: "A short pause without a breath")
        case .saadOrSeen: return String(localized: "Written \u{0635}, read as a seen")
        case .waslExceptions: return String(localized: "Where it is not simply dropped")
        case .stopOnly: return String(localized: "Letters said only when you stop")
        case .fathaOrDamma: return String(localized: "One word read with either vowel")
        case .noonClear: return String(localized: "Two letter names that do not merge")
        }
    }

    /// The tile's and the page's specimen, in the mushaf's hand.
    var specimen: String {
        switch self {
        case .ishmaam: return "تَأۡمَ۬نَّا"
        case .imaalah: return "مَجۡر۪ىٰهَا"
        case .tasheel: return "ءَا۬عۡجَمِيّٞ"
        case .sakt: return "مَنۡۜ رَاقٖ"
        case .saadOrSeen: return "بَصۜۡطَةٗ"
        case .waslExceptions: return "ءَآللَّهُ"
        case .stopOnly: return "أَنَا۠"
        case .fathaOrDamma: return "ضَعۡفٖ"
        case .noonClear: return "نٓ وَٱلۡقَلَمِ"
        }
    }

    /// The rule's own name in Arabic, under the specimen; empty where it has none of its own.
    var arabicName: String {
        switch self {
        case .ishmaam: return "إِشۡمَام"
        case .imaalah: return "إِمَالَة"
        case .tasheel: return "تَسۡهِيل"
        case .sakt: return "سَكۡت"
        case .waslExceptions: return "هَمۡزَةُ ٱلۡوَصۡلِ"
        case .noonClear: return "إِظۡهَار"
        case .saadOrSeen, .stopOnly, .fathaOrDamma: return ""
        }
    }

    /// The name read out and what it means, the line under the Arabic.
    var nameLine: String {
        switch self {
        case .ishmaam: return String(localized: "ishmaam, giving \u{201C}a scent\u{201D} of a vowel")
        case .imaalah: return String(localized: "imaalah, \u{201C}leaning\u{201D}")
        case .tasheel: return String(localized: "tas-heel, \u{201C}easing\u{201D}")
        case .sakt: return String(localized: "sakt, \u{201C}silence\u{201D}")
        case .saadOrSeen: return String(localized: "four words written with a Saad where the root has a seen")
        case .waslExceptions: return String(localized: "hamzatul waSl against the norm")
        case .stopOnly: return String(localized: "letters said only at a stop")
        case .fathaOrDamma: return String(localized: "Da\u{2019}f or Du\u{2019}f, weakness")
        case .noonClear: return String(localized: "idhaar, \u{201C}making clear\u{201D}")
        }
    }

    var lead: String {
        switch self {
        case .ishmaam:
            return String(localized: "Once in Hafs, the lips round for a vowel you do not hear: in the brothers\u{2019} question to their father, why he will not trust them with Yusuf (Yusuf 12:11).")
        case .imaalah:
            return String(localized: "Once in the whole Quran, Hafs tilts a long aa toward ee: in the word for the ark\u{2019}s course, in Nuh\u{2019}s words to those boarding it (Hud 11:41).")
        case .tasheel:
            return String(localized: "Two hamzas meet at the start of the word for foreign, in the disbelievers\u{2019} question at Fussilat 41:44, and Hafs eases the second one.")
        case .sakt:
            return String(localized: "In four places Hafs cuts the sound for a moment in the middle of reading, takes no breath, and reads on.")
        case .saadOrSeen:
            return String(localized: "Four words are written with \u{0635} where the root has a \u{0633}. A small seen on the \u{0635} tells you which letter Hafs reads.")
        case .waslExceptions:
            return String(localized: "Reading on, hamzatul waSl is silent. In six words a question hamza comes before it, and dropping it would drop the question too, so Hafs keeps it: as a long alif, or eased.")
        case .stopOnly:
            return String(localized: "Some letters are written but said only when you stop on the word. A small upright zero over the letter marks them: the word for I is ana when you read on, and anaa when you stop.")
        case .fathaOrDamma:
            return String(localized: "In ar-Rum 30:54 the word for weakness comes three times, and Hafs reads its first letter with a fatha or a damma: Da\u{2019}f or Du\u{2019}f.")
        case .noonClear:
            return String(localized: "A noon with no vowel merges into a waaw after it. At the openings of Ya-Sin and al-Qalam, Hafs keeps it clear.")
        }
    }

    // MARK: Against the norm

    /// One side of the page's comparison: a Quran word, how it is read, and what it shows.
    struct Contrast {
        let arabic: String
        let reading: String
        let line: String
    }

    /// What usually happens, beside `here`. Nil where the rule has no plain counterpart.
    var usual: Contrast? {
        switch self {
        case .ishmaam:
            return Contrast(arabic: "وَإِنَّا", reading: String(localized: "wa innaa (12:11)"),
                            line: String(localized: "A doubled noon is said plainly."))
        case .imaalah:
            return Contrast(arabic: "يَرَىٰ", reading: String(localized: "yaraa (96:14)"),
                            line: String(localized: "A fatha and the alif after it are an open aa, and the raa is heavy."))
        case .tasheel:
            return Contrast(arabic: "ءَأَنذَرۡتَهُمۡ", reading: String(localized: "a-andhartahum (2:6)"),
                            line: String(localized: "Two hamzas in a row are both said in full."))
        case .sakt:
            return Contrast(arabic: "مِّن رَّبِّهِمۡ", reading: String(localized: "mir rabbihim (2:5)"),
                            line: String(localized: "A noon with no vowel merges into the raa after it."))
        case .saadOrSeen:
            return Contrast(arabic: "ٱلصَّلَوٰةَ", reading: String(localized: "aS-Salaata (2:3)"),
                            line: String(localized: "A word written with a \u{0635} is read with a \u{0635}."))
        case .waslExceptions:
            return Contrast(arabic: "وَٱللَّهُ", reading: String(localized: "wallaahu (2:245)"),
                            line: String(localized: "Reading on, hamzatul waSl is silent."))
        case .stopOnly:
            return Contrast(arabic: "قَالُواْ", reading: String(localized: "qaaloo (12:11)"),
                            line: String(localized: "A small rounded zero: never said, reading on or stopping."))
        case .noonClear:
            return Contrast(arabic: "مِن وَالٍ", reading: String(localized: "miw waal (13:11)"),
                            line: String(localized: "The noon merges into the waaw, with a ghunnah."))
        case .fathaOrDamma:
            return Contrast(arabic: "ضَعۡفٖ", reading: String(localized: "Da\u{2019}f"),
                            line: String(localized: "With a fatha: given first, and the vowel the mushaf prints."))
        }
    }

    var here: Contrast? {
        switch self {
        case .ishmaam:
            return Contrast(arabic: "تَأۡمَ۬نَّا", reading: String(localized: "ta\u{2019}mannaa (12:11)"),
                            line: String(localized: "The doubled noon keeps a trace of a damma that was dropped."))
        case .imaalah:
            return Contrast(arabic: "مَجۡر۪ىٰهَا", reading: String(localized: "a tilted aa (11:41)"),
                            line: String(localized: "The vowel leans toward ee, and the raa turns light."))
        case .tasheel:
            return Contrast(arabic: "ءَا۬عۡجَمِيّٞ", reading: String(localized: "an eased hamza (41:44)"),
                            line: String(localized: "The second is said between a hamza and an alif."))
        case .sakt:
            return Contrast(arabic: "مَنۡۜ رَاقٖ", reading: String(localized: "man, raaq (75:27)"),
                            line: String(localized: "A moment of silence keeps the noon clear."))
        case .saadOrSeen:
            return Contrast(arabic: "بَصۜۡطَةٗ", reading: String(localized: "basTatan (7:69)"),
                            line: String(localized: "A small seen on the \u{0635}: read a seen."))
        case .waslExceptions:
            return Contrast(arabic: "ءَآللَّهُ", reading: String(localized: "a question (10:59)"),
                            line: String(localized: "Kept as a long alif held six counts, or eased."))
        case .stopOnly:
            return Contrast(arabic: "أَنَا۠", reading: String(localized: "ana, anaa"),
                            line: String(localized: "A small upright zero: silent reading on, said at a stop."))
        case .noonClear:
            return Contrast(arabic: "نٓ وَٱلۡقَلَمِ", reading: String(localized: "noon, wal-qalam (68:1)"),
                            line: String(localized: "The noon of the letter\u{2019}s name is said clearly."))
        case .fathaOrDamma:
            return Contrast(arabic: "ضُعۡفٖ", reading: String(localized: "Du\u{2019}f"),
                            line: String(localized: "With a damma: read by Hafs as well."))
        }
    }

    /// The comparison's heading and its two labels. Where both sides are Hafs's own, they are two ways,
    /// not the norm and its exception.
    var contrastTitles: (header: String, first: String, second: String) {
        switch self {
        case .fathaOrDamma:
            return (String(localized: "THE TWO WAYS"), String(localized: "FIRST WAY"), String(localized: "SECOND WAY"))
        default:
            return (String(localized: "AGAINST THE NORM"), String(localized: "USUALLY"), String(localized: "HERE"))
        }
    }

    // MARK: How to read it

    /// The page's bullets, markdown: a bold lead-in, then the rest.
    var bullets: [String] {
        switch self {
        case .ishmaam:
            return [
                String(localized: "- **What happened:** the word was تَأۡمَنُنَا, ta\u{2019}manunaa. Its first noon had a damma; the damma was dropped and the two noons merged into one doubled noon."),
                String(localized: "- **The first way, ishmaam:** say the doubled noon in full, and round your lips toward a damma while you say it. Nothing is added to the sound: the rounding is seen, not heard."),
                String(localized: "- **The second way, ikhtilaas:** sound most of that damma, about two thirds of it, on the first noon, so the merge is only partial. Both ways are read in Hafs."),
                String(localized: "- **Not read:** a plain doubled noon with nothing else, as if it were وَإِنَّا."),
            ]
        case .imaalah:
            return [
                String(localized: "- **The sound:** the vowel after the raa sits between aa and ee. It is held two counts like any long vowel, and arrives at neither."),
                String(localized: "- **The raa is light:** a raa with a fatha is normally heavy, but the lean toward a kasra makes this one light."),
                String(localized: "- **Do not overshoot:** a full ee changes the vowel instead of tilting it."),
                String(localized: "- **Only here:** Hafs by ash-Shatibiyyah has no other imaalah, and no half tilt anywhere. Other readings tilt many words."),
            ]
        case .tasheel:
            return [
                String(localized: "- **What it is:** the first hamza asks the question. The second is the first letter of أَعۡجَمِيّ, foreign."),
                String(localized: "- **The sound:** say the first hamza in full. Say the second between a hamza and an alif: the throat does not close for a full catch, and the vowel is not lengthened."),
                String(localized: "- **The one place:** Hafs by ash-Shatibiyyah, the route this app follows, always eases a hamza here and nowhere else. A full second hamza is transmitted by other routes."),
                String(localized: "- **A second way elsewhere:** in the six words where a question comes before ٱلۡ, like ءَآللَّهُ, easing is one of two ways. See Hamzatul WaSl Exceptions."),
            ]
        case .sakt:
            return [
                String(localized: "- **How:** cut the sound for about two counts and hold your breath. A breath makes it a stop. It only happens when you read on: stop and breathe there, and there is no sakt to make."),
                String(localized: "- **عِوَجَاۜ قَيِّمٗا (18:1 and 2):** at the end of the first ayah, when you join it to the next. The tanween is read as an alif, as at a stop: \u{2019}iwajaa, the pause, then qayyiman."),
                String(localized: "- **مَّرۡقَدِنَاۜ هَٰذَا (36:52):** inside the ayah, between the sleepers\u{2019} question and the answer."),
                String(localized: "- **مَنۡۜ رَاقٖ (75:27) and بَلۡۜ رَانَ (83:14):** without the pause, the noon and the laam would merge into the raa after them and be lost."),
                String(localized: "- **مَالِيَهۡۜ هَلَكَ (69:28 and 29):** two ways. Pause between the two haas, as the mushaf marks and most reciters read, or merge them into one doubled haa."),
                String(localized: "- **From al-Anfal into at-Tawbah,** which has no basmalah, a pause like this is one of three ways across, with a full stop and joining straight on."),
            ]
        case .saadOrSeen:
            return [
                String(localized: "- **وَيَبۡصُۜطُ (2:245) and بَصۜۡطَةٗ (7:69):** the small seen over the \u{0635} means read a seen: wa yabsuTu, basTatan."),
                String(localized: "- **ٱلۡمُصَۜيۡطِرُونَ (52:37):** read with the \u{0635}, the better known way, or with a seen; both are sound. The Madinah mushaf prints the small seen under the \u{0635} here; this app\u{2019}s text draws it above."),
                String(localized: "- **بِمُصَيۡطِرٍ (88:22):** no small seen. Read the \u{0635} only."),
                String(localized: "- **Not a pause:** at the end of a word the same small seen marks a sakt. On a \u{0635} it names the letter, and you read straight through."),
            ]
        case .waslExceptions:
            return [
                String(localized: "- **The six words:** ءَآلذَّكَرَيۡنِ (6:143 and 144), ءَآلۡـَٰٔنَ (10:51 and 91) and ءَآللَّهُ (10:59, 27:59). Each is the question hamza ءَ on a word that starts with ٱلۡ."),
                String(localized: "- **Why it stays:** dropped, ءَآللَّهُ would be heard as ٱللَّهُ, a statement instead of a question."),
                String(localized: "- **The first way, given first:** turn hamzatul waSl into a long alif and hold it six counts, because the letter after it has no vowel of its own."),
                String(localized: "- **The second way:** ease it between a hamza and an alif, as in tas-heel, with no lengthening."),
                String(localized: "- **بِئۡسَ ٱلِٱسۡمُ (49:11):** reading on, bi\u{2019}sa lismu: the laam takes a kasra and the alif after it is silent. Starting on ٱلِٱسۡمُ, start on the first alif with a fatha and then the laam with its kasra, alismu, which is preferred; or leave that alif out and start on the laam, lismu."),
                String(localized: "- **Five verbs start on i though their third letter has a damma:** ٱمۡشُواْ and four more, on the Hamzatul WaSl page."),
            ]
        case .stopOnly:
            return [
                String(localized: "- **Where:** every أَنَا۠ (I), 62 in all, and لَّٰكِنَّا۠ (18:38), ٱلظُّنُونَا۠ (33:10), ٱلرَّسُولَا۠ (33:66), ٱلسَّبِيلَا۠ (33:67) and قَوَارِيرَا۠ (76:15)."),
                String(localized: "- **One ayah apart:** قَوَارِيرَا۠ at 76:15 has the upright zero and is said at a stop. قَوَارِيرَاْ at 76:16 has the rounded zero and is never said. Read the mark in front of you."),
                String(localized: "- **Two ways at a stop:** سَلَٰسِلَاْ (76:4) carries the rounded zero, yet stopping on it with the alif is also transmitted. Reading on, its alif is silent."),
                String(localized: "- **ءَاتَىٰنِۦَ (27:36):** reading on, the yaa takes a fatha: aataaniya. Stopping, keep it as a long ee, or drop it and stop on the noon."),
            ]
        case .fathaOrDamma:
            return [
                String(localized: "- **Both are read,** in all three places in the ayah. The fatha is given first, and it is the vowel the mushaf prints."),
                String(localized: "- **Why two:** the fatha is what Hafs read from his teacher Aasim. The damma comes from a hadith of Ibn Umar, who said the Prophet ﷺ taught him the word with a damma (Abu Dawud 3978, at-Tirmidhi 2936), and Hafs is reported to have said this word is the only place he left his teacher\u{2019}s reading."),
            ]
        case .noonClear:
            return [
                String(localized: "- **The two places:** يسٓ (36:1) when you read on into وَٱلۡقُرۡءَانِ (36:2), and نٓ before وَٱلۡقَلَمِ (68:1). The names of both letters, seen and noon, end on a noon."),
                String(localized: "- **How:** hold the letter name\u{2019}s long vowel six counts, as in every opening letter with a three-letter name, say its noon clearly, then go on to the waaw with no merge."),
                String(localized: "- **Other letter names do merge:** in طسٓمٓ the noon at the end of seen merges into the meem that follows, as any noon would."),
            ]
        }
    }

    // MARK: The mark

    /// The mushaf's sign for the rule, drawn on its letter, and what it says.
    struct Mark {
        let glyph: String
        let text: String
    }

    var mark: Mark? {
        switch self {
        case .ishmaam: return Mark(glyph: "مَ۬", text: String(localized: "The dot over the meem marks the damma that was dropped."))
        case .imaalah: return Mark(glyph: "ر۪", text: String(localized: "The mark under the raa is the mushaf\u{2019}s sign for the tilt."))
        case .tasheel: return Mark(glyph: "ءَا۬", text: String(localized: "The dot over the alif marks the eased hamza."))
        case .sakt: return Mark(glyph: "نَاۜ", text: String(localized: "A small seen at the end of a word marks the pause. Over a \u{0635}, the same small seen means something else: see Saad or Seen."))
        case .saadOrSeen: return Mark(glyph: "صۜ", text: String(localized: "The small seen over the \u{0635}: read a seen."))
        case .waslExceptions: return Mark(glyph: "ءَآ", text: String(localized: "The madd sign over the alif: hold it six counts."))
        case .stopOnly: return Mark(glyph: "ا۠", text: String(localized: "The small upright zero over the alif: said only when you stop."))
        case .fathaOrDamma, .noonClear: return nil
        }
    }

    // MARK: In the Quran

    /// Every place the rule comes (one card a word where a word repeats), each with what to listen for.
    var places: [TajweedLessonExample] {
        func at(_ surah: Int, _ ayah: Int, _ span: ClosedRange<Int>, _ focus: String) -> TajweedLessonExample {
            TajweedLessonExample(surahId: surah, ayahNumber: ayah, wordSpan: span, focus: focus)
        }
        switch self {
        case .ishmaam:
            return [at(12, 11, 5...5, String(localized: "Round the lips on the doubled noon with no sound added, or sound about two thirds of the dropped damma."))]
        case .imaalah:
            return [at(11, 41, 6...6, String(localized: "Listen for the vowel after the raa, between aa and ee, and the raa said light."))]
        case .tasheel:
            return [at(41, 44, 8...8, String(localized: "The second hamza is eased into a sound between a hamza and an alif."))]
        case .sakt:
            return [
                at(18, 1, 10...10, String(localized: "Joining this ayah to the next, read the tanween as an alif, pause without a breath, then go on to قَيِّمٗا.")),
                at(36, 52, 5...5, String(localized: "Pause for a moment after مَّرۡقَدِنَا without taking a breath, then read on.")),
                at(75, 27, 1...2, String(localized: "The pause keeps the noon clear: man, a moment of silence, then raaq.")),
                at(83, 14, 1...2, String(localized: "The pause keeps the laam clear: bal, a moment of silence, then raana.")),
                at(69, 28, 3...3, String(localized: "Pause after مَالِيَهۡ without a breath, or merge its haa into the haa of the next ayah. Both are read.")),
            ]
        case .saadOrSeen:
            return [
                at(2, 245, 13...13, String(localized: "The small seen over the \u{0635}: read a seen, wa yabsuTu.")),
                at(7, 69, 21...21, String(localized: "The small س over the ص means Hafs reads a س here, not a ص.")),
                at(52, 37, 6...6, String(localized: "Here the ص is the better known reading, and the س is read as well.")),
                at(88, 22, 2...2, String(localized: "No small seen here: read the \u{0635}.")),
            ]
        case .waslExceptions:
            return [
                at(6, 143, 9...9, String(localized: "The question hamza, then hamzatul waSl held as a long alif for six counts, or eased.")),
                at(10, 51, 6...6, String(localized: "The question hamza, then hamzatul waSl held as a long alif for six counts, or eased.")),
                at(10, 59, 13...13, String(localized: "The question hamza, then hamzatul waSl held as a long alif for six counts, or eased.")),
                at(49, 11, 28...29, String(localized: "Reading on: bi\u{2019}sa lismu. The laam takes a kasra, and the alif after it is silent.")),
            ]
        case .stopOnly:
            return [
                at(33, 10, 15...15, String(localized: "The ayah ends here: stopping on it, say the alif, aZ-Zunoonaa.")),
                at(76, 15, 7...7, String(localized: "Upright zero: the alif is silent when you join, and sounded if you stop.")),
                at(76, 16, 0...0, String(localized: "Rounded zero one ayah later: this alif is never sounded, stopping or joining.")),
                at(76, 4, 3...3, String(localized: "Reading on, the alif is silent. Stopping, say it as a long aa, or stop on the laam.")),
                at(27, 36, 7...7, String(localized: "Reading on, the yaa takes a fatha. Stopping, keep it as a long ee, or stop on the noon.")),
            ]
        case .fathaOrDamma:
            return [at(30, 54, 5...5, String(localized: "Read the Daad with a fatha or a damma, here and twice more in this ayah."))]
        case .noonClear:
            return [
                at(68, 1, 0...1, String(localized: "The noon at the end of نٓ is said clearly before the waaw.")),
                at(36, 1, 0...0, String(localized: "Reading on into the next ayah, say the noon at the end of يسٓ clearly before the waaw.")),
            ]
        }
    }

    // MARK: Learn more

    /// The Tajweed course lesson that teaches it, where one does.
    var lessonID: String? {
        switch self {
        case .ishmaam, .imaalah, .tasheel, .saadOrSeen, .stopOnly: return "special-words-hafs"
        case .sakt: return "sakta-hafs"
        case .waslExceptions: return "hamzat-al-wasl"
        case .noonClear: return "idgham-with-ghunnah"
        case .fathaOrDamma: return nil
        }
    }

    enum Related: Hashable {
        case rule(SpecialRule)
        case wasl
        case quranSigns
    }

    var related: [Related] {
        switch self {
        case .tasheel: return [.rule(.waslExceptions)]
        case .sakt: return [.rule(.saadOrSeen), .quranSigns]
        case .saadOrSeen: return [.rule(.sakt)]
        case .waslExceptions: return [.wasl, .rule(.tasheel)]
        case .ishmaam, .imaalah, .stopOnly, .fathaOrDamma, .noonClear: return []
        }
    }

    // MARK: Search

    /// Other names for the rule and its words, ranked like the title.
    private var aliases: [String] {
        switch self {
        case .ishmaam: return ["Ishmam", "Ishmaam", "إشمام", "Taʾmannā", "تأمنا"]
        case .imaalah: return ["Imalah", "Imālah", "Imālah", "إمالة", "Majraha", "مجراها"]
        case .tasheel: return ["Tashīl", "Tashīl", "Tas-hīl", "تسهيل", "Aʿjamiyy", "أعجمي"]
        case .sakt: return ["Saktah", "Saktah", "سكت", "سكتة"]
        case .saadOrSeen: return ["Sad or Sin", "Ṣād or Sin", "Sad or Sīn", "بصطة", "يبصط", "المصيطرون"]
        case .waslExceptions: return ["Waṣl Exceptions", "Hamzat al-Waṣl Exceptions", "Against the Norm", "آلله", "آلآن", "آلذكرين"]
        case .stopOnly: return ["Read at a Stop", "Upright Zero", "Rectangular Zero", "أنا", "قواريرا", "سلاسلا"]
        case .fathaOrDamma: return ["Ḍaʿf", "Ḍuʿf", "ضعف"]
        case .noonClear: return ["Iẓhār", "Iẓhār", "Idhhar", "يس والقرآن", "ن والقلم"]
        }
    }

    /// Words a searcher types for what the page is about.
    private var keywords: [String] {
        let shared = ["special rules", "hafs", "exception", "exceptions"]
        switch self {
        case .ishmaam: return shared + ["lips", "rounding", "damma", "ikhtilaas", "ikhtilas", "rawm", "12:11", "yusuf", "noon"]
        case .imaalah: return shared + ["tilt", "lean", "kasra", "11:41", "hud", "ark", "raa", "taqleel", "taqlil"]
        case .tasheel: return shared + ["ease", "eased", "hamza", "hamzah", "two hamzas", "41:44", "fussilat"]
        case .sakt: return shared + ["pause", "breath", "silence", "18:1", "36:52", "75:27", "83:14", "69:28", "anfal", "tawbah"]
        case .saadOrSeen: return shared + ["small seen", "small sin", "2:245", "7:69", "52:37", "88:22"]
        case .waslExceptions: return shared + ["hamzatul wasl", "hamzat al-wasl", "wasl", "question", "ibdal", "ibdaal",
                                               "madd lazim", "6:143", "10:51", "10:59", "27:59", "49:11", "lismu"]
        case .stopOnly: return shared + ["stop", "waqf", "alif", "silent", "zero", "33:10", "76:15", "76:4", "27:36", "18:38"]
        case .fathaOrDamma: return shared + ["weakness", "30:54", "rum", "two vowels", "fatha", "damma"]
        case .noonClear: return shared + ["noon", "nun", "clear", "idgham", "merge", "36:1", "68:1", "qalam", "letter names", "muqatta'at"]
        }
    }
}

// MARK: - All of them

/// The nine on one page, behind the one Special Rules tile at the end of the alphabet's MARKS shelf
/// (Abu, 2026-12-08: "put speical rules all in one navigation detail or have it be at the bottom"):
/// as a shelf of their own, their three rows pushed the shapes and the numbers off the screen. The
/// alphabet's tiles, three across as they were there (two at the accessibility sizes).
struct SpecialRulesView: View {
    /// One push for every tile: the tiles of a row share a List row (see `ArabicDoor`).
    @State private var door: ArabicDoor?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        List {
            Group {
                Section {
                    ArticleLead(String(localized: "The places where Hafs does not read a word the way its own rules would. Each page shows what usually happens, what Hafs does instead, how to read it, and every place it comes in the Quran."),
                                eyebrow: String(localized: "IN SHORT"))
                }

                Section {
                    ArabicShelfRows(topics: ArabicTopicCatalog.specialRuleTopics,
                                    columns: dynamicTypeSize.isAccessibilitySize ? 2 : 3) { open($0) }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar()
        .navigationTitle(ArabicTopic.Section.specialRules.title)
        .arabicDoorDestination($door)
    }

    /// A second tap before the first push settles is dropped (the hazard `ArabicView.anyDoorOpen` names).
    private func open(_ topic: ArabicTopic) {
        guard door == nil else { return }
        door = .topic(topic.id)
    }
}

// MARK: - The page

struct SpecialRuleView: View {
    let rule: SpecialRule

    /// Apple Music-style bar minimization: true while scrolling down.
    @State private var barsCollapsed = false
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared

    private func uthmani(_ base: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        Font.arabic(Settings.hafsUthmaniFontName, size: base, relativeTo: style)
    }

    private var accent: Color { settings.accentColor.color }

    @Environment(\.layoutDirection) private var layoutDirection

    /// Keeps an ayah reference on the far side of the Arabic word it follows. In left-to-right prose,
    /// "مَنۡۜ رَاقٖ (75:27)" was drawn "(75:27) مَنۡۜ رَاقٖ": a bracket holding only digits takes the
    /// direction of the Arabic before it, so it joined the word's right-to-left run. A left-to-right mark
    /// after the word ends that run. Done here, on the shown text, so every translation gets it too.
    private func anchoringReferences(_ text: String) -> String {
        guard layoutDirection == .leftToRight else { return text }
        return text.replacingOccurrences(of: "([\\u0600-\\u06FF\\u0750-\\u077F\\u08A0-\\u08FF])(\\s*\\()",
                                         with: "$1\u{200E}$2", options: .regularExpression)
    }

    var body: some View {
        List {
            Group {
                heroSection
                contrastSection
                howSection
                markSection
                placesSection
                moreSection
            }
            .themedListRowBackground()
        }
        .selectableArticleList()
        .navigationTitle(rule.title)
        .openScreen(.specialRule, id: rule.rawValue)
        .collapseBarsOnScroll($barsCollapsed)
        .adaptiveSafeArea(edge: .bottom) {
            VStack(spacing: SafeAreaInsetVStackSpacing.standard) {
                ArabicSizeBar(topicID: rule.topicID)
            }
            .minimizedBarStyle(barsCollapsed)
            .padding(.horizontal, 24)
            .padding(.bottom, BottomBarCushion.standard)
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                HideEnglishToolbarButton()
            }
        }
    }

    // MARK: The rule

    private var heroSection: some View {
        Section {
            VStack(spacing: 4) {
                Text(rule.specimen)
                    .font(uthmani(48, relativeTo: .largeTitle))
                    .arabicFontDesign(custom: true)
                    .arabicLetterTypeFloor(steps: settings.arabicLetterSizeIndex)
                    .foregroundColor(accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(height: 84)

                if !rule.arabicName.isEmpty {
                    Text(verbatim: rule.arabicName)
                        .font(uthmani(24, relativeTo: .title2))
                        .arabicFontDesign(custom: true)
                }

                if !settings.hideEnglishInArabicLetters {
                    Text(rule.nameLine)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)

            ArticleLead(rule.lead, eyebrow: String(localized: "IN SHORT"))
        }
    }

    @ViewBuilder
    private var contrastSection: some View {
        if let usual = rule.usual, let here = rule.here {
            let titles = rule.contrastTitles
            Section {
                HStack(alignment: .top, spacing: 8) {
                    contrastCard(titles.first, usual, highlighted: false)
                    // HERE is tinted as the way to read this place; the two ways of ضَعۡف are both
                    // right, so neither is (Abu, 2026-12-20: a coloured side "generally means that one
                    // is correct and the other isn't").
                    contrastCard(titles.second, here, highlighted: rule != .fathaOrDamma)
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 4)
            } header: {
                Text(titles.header)
            }
        }
    }

    private func contrastCard(_ label: String, _ side: SpecialRule.Contrast, highlighted: Bool) -> some View {
        VStack(spacing: 4) {
            Text(label)
                .font(.caption2.weight(.bold))
                .tracking(0.6)
                .foregroundColor(highlighted ? accent : .secondary)

            Text(side.arabic)
                .font(uthmani(26, relativeTo: .title2))
                .arabicFontDesign(custom: true)
                .arabicLetterTypeFloor(steps: settings.arabicLetterSizeIndex)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(height: 44)

            if !settings.hideEnglishInArabicLetters {
                Text(marked: side.reading.localizedDigits)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }

            Text(side.line)
                .font(.caption)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(accent.opacity(highlighted ? 0.14 : 0.06))
        )
        .accessibilityElement(children: .combine)
    }

    // MARK: How to read it

    private var howSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(rule.bullets, id: \.self) { ArticleBullet(anchoringReferences($0)) }
            }
            .font(.body)
        } header: {
            Text("HOW TO READ IT")
        }
    }

    @ViewBuilder
    private var markSection: some View {
        if let mark = rule.mark {
            Section {
                HStack(alignment: .center, spacing: 14) {
                    Text(mark.glyph)
                        .font(uthmani(38, relativeTo: .largeTitle))
                        .arabicFontDesign(custom: true)
                        .foregroundColor(accent)
                        .lineLimit(1)
                        .frame(minWidth: 64, minHeight: 64)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(accent.opacity(0.10)))

                    Text(mark.text)
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 4)
                .accessibilityElement(children: .combine)
            } header: {
                Text("THE MARK")
            }
        }
    }

    // MARK: In the Quran

    private var placesSection: some View {
        Section {
            ForEach(rule.places.filter { TajweedExampleCard.hasAyah($0) }) { example in
                OneRow { TajweedExampleCard(example: example, accent: accent) }
            }
        } header: {
            Text("IN THE QURAN")
        } footer: {
            Text("Press play to hear the ayah recited.")
        }
    }

    // MARK: Learn more

    @ViewBuilder
    private var moreSection: some View {
        if rule.lessonID != nil || !rule.related.isEmpty {
            Section {
                if let lessonID = rule.lessonID {
                    TajweedLessonLink(lessonID: lessonID) {
                        Label("The Tajweed Course Lesson", systemImage: "graduationcap")
                            .font(.body)
                            .foregroundColor(accent)
                    }
                }

                ForEach(rule.related, id: \.self) { related in
                    OneRow { relatedRow(related) }
                }
            } header: {
                Text("LEARN MORE")
            }
        }
    }

    @ViewBuilder
    private func relatedRow(_ related: SpecialRule.Related) -> some View {
        switch related {
        case .rule(let other):
            GuardedScreenLink(screen: .specialRule, id: other.rawValue) {
                SpecialRuleView(rule: other)
            } label: {
                Label(other.title, systemImage: "asterisk")
                    .font(.body)
                    .foregroundColor(accent)
            }
        case .wasl:
            NavigationLink(destination: LazyDestination { HamzatulWaslView() }) {
                Label("Hamzatul WaSl", systemImage: "book")
                    .font(.body)
                    .foregroundColor(accent)
            }
        case .quranSigns:
            NavigationLink(destination: LazyDestination { QuranSignsView() }) {
                Label("Quran Signs", systemImage: "book")
                    .font(.body)
                    .foregroundColor(accent)
            }
        }
    }
}
#endif
