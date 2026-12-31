# Transliteration and Arabic vowels: handoff

Written 2026-12-23 and updated the same day, for whoever picks this work up next. It covers where the work stands, what is still open and how to continue safely. The rules themselves, and the reasons for them, are in [Transliteration Design](Transliteration%20Design.md); read that before changing any spelling.

## Where it stands

**The approved work is finished and committed** in `da27be45` (Version 4.7.0 - Save 4). A second pass on 2026-12-23 looked for mistakes and corrected them; **those corrections are not committed yet**. A qualified reader has not yet checked the new Arabic vowels or the Quran transliteration.

What changed in the app:

- **English spelling of Arabic words** uses Library of Congress letters everywhere: ḥ ṣ ḍ ṭ ẓ ʿ ʾ ā ī ū.
- **Prayer names stay plain**: Fajr, Shurooq, Dhuhr, Asr, Maghrib, Isha, Jumuah, Duha. **Transliteration Marks**, a switch on the Custom Prayer Names page, shows them as Ẓuhr, ʿAṣr and ʿIshāʾ (off by default; `prayerNameMarks`).
- **The tab is "Adhan"**, plain like Quran, Hadith and Islam beside it, wherever its name appears ("on the Adhan tab", Adhan Stats). The call itself keeps its marks: Adhān Sound, Play Adhān, the article. In code the tab's name is `AppLanguage.adhanTab`, because the key "Adhan" alone is the call.
- **The Quran has its own transliteration line**, made from the app's Hafs text.
- **Arabic titles, labels and duas have all their vowels**, with no sukoon added.
- **Hadith Arabic has the vowels its editions left out**, mainly in Riyāḍ aṣ-Ṣāliḥīn.
- **Search ignores the marks**, so saheeh, sahih and ṣaḥīḥ find the same things.

### What the second pass corrected

- **Wrong marks**, found by comparing the Latin with the Arabic beside it: Ḥāḍirīna, Iftar as Ifṭār, ibn Ṣurad, al-ʿAskarī, ʿaqib (heel) for ʿāqib, ḥasiba, irjiʿī, the roots of Anṣār (n-ṣ-r) and Ḥifẓ (ḥ-f-ẓ), and 20 narrators' names.
- **Names shown without marks in articles.** The tool took `ArticleChainLink("Ya‘qub"` for text the app looks up, because its pattern for `Link(` had no word boundary. It also did not count `SunnahContent.swift` and `RiwayatDifferencesView.swift` as articles, and skipped lesson readings that happen to be catalog keys. 157 texts were marked after the fix.
- **Titles of the Diagrams version of an article**: 48 of them showed the plain key ("How to Pray TaraaweeH").
- **Scholars' names in the qiraat notes** (al-Mahdawī, al-Ālūsī, Ibn ʿĀshūr), topic names in the Quran and hadith packs, and English typing slips in the same packs.
- **Two tajweed lesson paragraphs that showed English in all 14 other languages** since 4.6.8: the lesson's wording had changed and its catalog key had not.

### What the third pass corrected (2026-12-23, evening)

- **The Arabic of the duas.** Every dua was compared with the same words in the app's hadith books: about 90 corrections in `HisnDuas.json.xz` (wrong vowels, three missing letters, two words run together). The corrections are the `HISN_…` tables in `transliteration_packs.py`, and the audit now makes this comparison every time.
- **89 slips in the qiraat table's Latin and notes**, and At-Tawwāb's missing shaddah wherever the 99 Names are written.
- **Names drawn from data without their marks**: the source rows under every article (Al-Albānī, Riyāḍ aṣ-Ṣāliḥīn), the imams and narrators on the 10 Qirāʾāt pages and in the chain of transmission, the riwayah color key, and the reciters on the Storage page.
- **"Where it is recited today" fell back to English in the other 14 languages**, because marks had been written into sentences that are catalog keys.
- **Names no list knew**: Ibn Dīnār, Abū Shāh, Ibn Fīrruh, Umayyah ibn Abī aṣ-Ṣalt, al-ʿĪṣ, al-Ḥums.

**Left alone on purpose:** the Hadith section has its own copy of Fortress of the Muslim (`hisn_almuslim.hpk`) with the same slips in its Arabic. (The old chapter titles, like "Takbîr", were corrected on 2026-12-25; see below.)

## The grade line (2026-12-24)

The line under a hadith ("Grade: Ḥasan Ṣaḥīḥ (Al-Albānī) · Isnād Ḥasan (Zubayr ʿAlī Zaʾī)"), the card behind the grade chip, the shared text and the shared picture show the marks too. Abu said yes to it on 2026-12-24. (The hadith's own English followed a day later; see the next section.)

- **The packs did not change.** They keep "Hasan Sahih (Al-Albani)", and the search's grade filter, the counts, the grade colors and the Hadith Grades setting go on reading that. Never compare against a shown verdict.
- **`HadithGradeSpelling`** (`HadithNarrators.swift`) spells them as they are drawn. A grader's name comes from the catalog's English, the same entry the Hadith Grades setting shows, so the two cannot differ. A verdict's words come from a list in the code, read by hand: a few narrators' names had to be settled from the Arabic of their own hadith ("Najiz" is نَاجِذ, "Husain al-Mazani" is حُصَيْن المُزَنِيّ).
- A verdict is never reworded. A word the list does not have stays as sunnah.com wrote it, and two typing slips ("Saheel", "inuuqati'") were left.
- **After a rebuild of the hadith packs**, run `HadithGradeSpellingTests`: it reads all 2,458 verdicts and names any word still in an old spelling.
- Two graders' names were corrected in the catalog on the way: Muḥammad **Fuʾād** ʿAbd al-Bāqī and Muḥammad Muḥyī **ad-Dīn** ʿAbd al-Ḥamīd, as the Science of Hadith article has them.
- **A tap explains the words** (Abu, 2026-12-24: "Explain what lighayri means and all the other terms when I click on it"). `HadithGradeTerm` (`HadithGradeTerms.swift`) finds the terms in a verdict, in the packs' own letters, and has each one's Arabic and meaning. The grade card (`HadithTermCard`) lists the ones its hadith uses, and a tap on the line under a hadith or a dua opens that card (`HadithGradeExplainer`). The line used to open the chain of narrators; the chain icon at its end still does. The meanings follow the Science of Hadith article; "Jayyid" follows IslamQA 126978. `HadithGradeTermTests` fails if a rebuilt pack brings a term that is not explained.

## The hadiths' own English and their chapters (2026-12-25)

Abu: "Oh yeah fix chapter and Hadith with transliteration". This replaces the two earlier decisions that the titles and the translators' English stay as published. The marks came first; the same day Abu said yes to one spelling of each name in every book as well (the next section).

- **How much:** about 46,600 hadiths (211,000 words) and 5,000 of the 15,182 headings inside chapters.
- **How a word is read:** `Scripts/hadith_english_marks.py` lines each English name up with the Arabic of its own hadith and takes the marks from the vowels there. A word the Arabic does not settle takes its usual spelling (`hadith_english_marks.json`, learned from the hadiths with `--learn`) or a line read by hand (`FIXED`, `NAMES`). Last comes `LAST`, a short table for names with an apostrophe one letter off ("Raf'i") and for words whose neighbour decides ("in the Ḥaram", "it is Ḥarām"). `check` refuses a text whose letters or word count moved: this step adds marks and nothing else.
- **Never undone:** a mark the translator already wrote stays. Plain in every case: Allah, Islam, Muslim, Quran, hadith, Makkah, Madinah, and the prayers' names.
- **Chapter titles:** 38 that the source misspelled are written out in `CHAPTERS` (`Scripts/transliteration_packs.py`). One was wrong in meaning: an-Nasāʾī 34 is العمرى, a gift for life, and was named for the ʿUmrah. A search for "umrah" no longer finds it (`MISNAMED`).
- **Saved lines:** bookmarks, Last Read, History and past Hadiths of the Day keep a copy of a hadith's first words, so they would have stayed in the old spelling. `HadithStore.refreshSavedTexts` reads them again from the books, once after the update and after a restore.
- **The test:** `HadithEnglishMarksTests` reads the whole shelf.

## One spelling of a name in every book (2026-12-25)

Abu said yes to: "Want me to split those names next, and also spell each name the same way in every book ("Abū Hurayrah" everywhere)?"

- **What changed:** the books were translated by different people, so one man was Abū Huraira, Abu Hurairah and AbūHurayrah. Every book now follows the app's own spelling: Hurayrah, ʿĀʾishah, `ibn` for "bin" and "b.", a small article inside a sentence (ʿUmar ibn al-Khaṭṭāb), ʿAbd ar-Raḥmān and ʿAbd al-ʿAzīz in two words, Abū al-Qāsim, Dhul-Ḥijjah. The 800 names Sunan Abī Dāwūd had stuck together are apart.
- **How:** `Scripts/hadith_english_names.py` runs after the marks. It lines each name up with the Arabic of its own hadith; spellings the count settles are in `hadith_english_names.json` (`--learn`), the ones read by hand in `HAND` (one word), `SETTLED` (a neighbour decides), `STRAY` (a name behind an apostrophe), `SCANS` (letters a scan mistook: "Abū DawQd", "ibn Ibrahlm", each confirmed by its Arabic) and `KEEP` (left as it is). `--show <book> <number>` prints a hadith before and after. English words, recited lines and quotations keep their words.
- **Names behind an apostrophe.** "al-'As", "the 'Id prayer" and "ibn 'Amr" have their ʿ, "ibn 'Mālik" has none, and names the scan broke are repaired from the Arabic of the hadith: "'Abū ibn Zamʿah" is ʿAbd ibn Zamʿah, "Abū 'Elsa" is Abū ʿĪsā. A quotation's own mark stays ("He replied, 'Umm ad-Dardāʾ, …"), and so does "'As for him", which is English.
- **Words move.** Splitting a name changes a hadith's word count (4,474 hadiths) and the packs' search text. `transliteration_packs.hadith_books` says where each word went, and everything that points into a hadith by word number moves with it: the notes, the `english:` ranges in the Swift files and the quotations in `Scripts/theme_atlas/sentences`. New code that stores a word number has to be moved too.
- **Search takes any spelling.** The packs hold only the app's spelling, so what a reader types is looked up as the app writes it as well: "abu huraira", "abdur rahman bin auf", "al-zuhri", "aisha". The rules are in `LatinSpelling.names`, and `Scripts/build_marked_words.py` holds the same ones in Python (`Speller`): change both together. English words are listed apart in `MarkedWords.swift` and are never respelled.
- **Known and left:** recited lines keep the translator's way of joining words ("fitnatil-qabr"), and a few letters a scan got wrong stay where neither the Arabic nor the neighbour settles them. "Sai" typed alone does not find Saʿy, because "say" would match everything; "sai between Safa and Marwa" does.

## Capitals inside a word (2026-12-25)

Abu saw "Hamzatul-WaSl" and asked for every random capital in the middle of a word, in the whole app. The old way of typing ص as "S" and ح as "H" was still in the text the reader sees in other languages, and in captions no catalog key matched; the other capitals were slips of the typist or the scanner in the books ("GlorioUS", "nAllah's", "Prohi8bition"). The words beside them were read at the same time, so other slips of the same kind went too: words run together, a doubled word, "i. e.", a missing space before (ﷺ).

| Where | What was done | Kept in |
|---|---|---|
| The app's own words, 15 languages | the same spelling as the English, in each language's own way | `translation_marks.py` (`--check`) |
| The hadith books and their chapter titles | 5,025 of 78,318 hadiths, every change read before it was written; Arabic, grades and numbers untouched | `hadith_english_names.py`: `SLIPS` (a word), `LOOSE` (a few words), `TIDY` (a rule), `HEADING` (chapter titles); `hadith_english_misspelt.json` (plain misspellings) |
| Tafsir Ibn Kathir, Maarif-ul-Quran and Tazkirul Quran in English, the introductions to the surahs | about 3,100 passages and 103 introductions | `tafsir_english_slips.py`: `KATHIR`, `MAARIF`, `INTRO`, `INTROS` (`--check`); `tafsir_english_misspelt.json` (misspellings, names, words cut at an apostrophe, stretches said twice) |
| The duas' collections and chapters | captions that are now catalog keys, so every language finds them | `transliteration_packs.py`: `HISN_CAPTIONS`, `HISN_LABELS` |

- `Scripts/qa/inner_capitals.py` opens every file the app ships and exits 1 on a capital or a digit inside a word. A name that has one ("PubMed") goes in its `KEPT`, or in `OWN_NAMES` of `translation_marks.py`. `CapitalsInsideWordsTests` holds the same thing in the unit tests.
- **The plain English KEYS still say "Hamzatul-WaSl".** That is on purpose: a key is never shown, and changing it would lose 14 translations. Never quote a key to Abu; quote what the page shows ("Hamzat al-Waṣl").
- **The Hadith Encyclopedia (HadeethEnc.com) keeps four slips of its own**: its licence allows use only without a change to its text.
- A word added or removed in a hadith moves every word number after it. The numbers live in the articles' `.hadith(..., english: a...b)`, `DailyReminders.json.xz` (`enWords`, `shortWords`, and the table in `build_daily_reminders.py`), the theme quotations (`theme_atlas/sentences`), and `build_hadith_notes.py`, which stops by itself when a phrase it quotes has changed.
- **Plain misspellings went too (2026-12-26)**: "trjuble", "Mulhammad", "Holy Qu'ran", "Ibn Kathlr", a word cut in two ("Allah Ta’ ala", "who ever"), a zero for an O, and 31 tafsir pages that said a stretch twice. A guess by a program is often wrong here, so a new correction is read in its sentence first. Tirmidh is also a city, An-Nar and An-Nur are both words, and a real name can look like a slip.
- **Arabic typed on an Urdu keyboard, in Maarif-ul-Quran only (2026-12-26)**: 14,110 words had ی ک ہ ۃ for ي ك ه ة, and the Uthmani faces drew each of those letters, and the 3,863 signs ؓ after a companion's name, as one white disc. The words now have Arabic's letters (`arabic_letters` in `tafsir_english_slips.py`), the faces no longer claim what they cannot draw (`font_standins.py`), and the sign has room of its own (`ArabicInline.seatLoneSigns`). Some 110 lines of Urdu and Persian poetry keep their letters and the system's face.
- **A capital behind ʿ or ʾ (2026-12-26)**: "AwzāʿĪ", "SaʿĪd", "thisʿAbdullāh", "DĀwūd": some 90 in the hadith books, which the marks had hidden from the checker. `INNER` and `TWO` in `hadith_english_names.py` correct them, and `inner_capitals.py` now looks for them. The unit test that reads the app's own data (`CapitalsInsideWordsTests`) is what found them: run the tests after a text pass, not the scripts alone.
- **The blessing on the Prophet and his family (2026-12-26)**: in six books its words were misspelt, and in three of them آل was marked as the name ʿAlī ("ʿalā ʿalī Muḥammad"). `BLESSING` in the same script runs last of all, after everything that adds marks, or they would do it again.
- What is left is what no list of words can find: a wrong word that is spelt well ("our" for "right"). Fix one in the table of its book and run the scripts in the order of `Transliteration Design.md`, section 7.

## The typing slips: chapter titles, small packs, questions (2026-12-26)

A second sweep, of everything the first one did not read. Each fix is a rule in a script, so a pack built again keeps it.

- **Hadith chapter titles** (`Scripts/hadith_heading_shape.py`, run by `build_hadith_chapter_headings.py`): 559 titles and
  openings. Quotation marks read in the wrong alphabet ("â€™"), brackets never closed, a title run into the next word,
  "Those Angles" for "Those Angels". `build_hadith_notes.py` finds two footnotes by a phrase that was itself a slip, so its
  phrases moved with the text.
- **Rare names** (`Scripts/hadith_english_names_rare.json`): names that appear once or twice, spelled as the Arabic beside
  them says.
- **Duas of Hisn al-Muslim** (`hisn_english` in `transliteration_packs.py`): their English is marked as the hadiths are; no space
  before a comma; five quotations and brackets closed.
- **Miracles, topics, themes, word cards** (`MIRACLE_SLIPS`, `CORRECTED`, `GLOSSES` in the same file).
- **Ibn Kathir's questions** (`Scripts/tafsir_questions.py`): over 2,000 questions had lost their question mark in the print.
  The rule reads only headings and sentences that open as a question; what it could not be sure of is left.
- **After the hadith text moves**, the word ranges in the Islam tab's articles move with it (11 did), the Ask AI theme
  sentences that quote a hadith (`Scripts/theme_atlas/sentences`), and everything built from the packs: search parts and
  words, lexicon, quotes, theme atlas, article corpus, vocabulary and the Ask AI vectors.
- **Guard:** `TypingSlipsTests` in `UnitTests/TransliterationMarksTests.swift`.

## The two switches (2026-12-24)

Settings › **Tashkeel and Marks**, both on by default. Abu asked for them on 2026-12-23 ("one for Arabic and one for transliteration") and said yes to both on 2026-12-24.

**Transliteration Marks** (`hideTransliterationMarks`, in the app group) takes the marks off the English. It shows the next time the app opens, like the Language page, because two things have to change together:

- **The interface.** `Scripts/simple_english.py` writes a second English table, `en-UM.lproj`, into every target at each build, from the marked one. The app chooses it by putting `en-UM` first in its own `AppleLanguages` (`AppLanguage.preferences`, `applyMarksChoice`). There is no other way in: SwiftUI on iOS 27 does not look its texts up through `Bundle`.
- **Everything else** (article text in Swift, data packs) loses its marks as it is drawn. `Localization.swift` declares the app's own `Text(_:)`, `Text(verbatim:)`, `Label`, `Button` and `navigationTitle` for a `String`, and Swift prefers those to SwiftUI's. A new screen needs nothing special.

What to do in new code:

| Case | Write |
|---|---|
| A pronunciation that is the lesson (kitābun, māliki) | `Text(marked: word.reading)` |
| A name from data inside a sentence: `Text("Recited by \(name)")` | `\(name.shownMarks)`; the sentence is the catalog's, the name is not |
| Text that no `Text` draws: a text view, an image, the pasteboard, a width you measure | `text.shownMarks` |
| Ranges measured on the marked text | `LatinMarks.shown(ranges, of: text)`; ʿ and ʾ take no room once gone |
| Arabic in a view | read `@Environment(\.appearance)` and draw `appearance.tashkeel(arabic)`. `arabic.shownTashkeel` in a body reads the setting but does not make the view redraw, so an open page keeps its vowels until it is opened again |
| A notification, a widget card or a copy | `.shownTashkeel` on the Arabic, `.shownMarks` on the English. What is waiting to be sent is rewritten only if its signature says the setting changed (`ExtraRemindersStore.signature`, `Settings.notificationContentSignature`) |
| Arabic handed to a shared card or row as its title, caption or subtitle | strip it where you hand it over: `appearance.tashkeel(arabic)`. The card draws the text it is given and does not know it is Arabic |
| An English sentence with Arabic in it | `appearance.proseTashkeel(text)` in a view, `.shownProseTashkeel` elsewhere |
| A surah's name or a Quran topic in Arabic | `Surah.arabicLabel(name)`: it follows the Quran's own setting |
| The reader's own languages (a voice, a translation) | `AppLanguage.readerLanguages`, never `Locale.preferredLanguages`: with the marks off, that list starts with `en-UM` |

**Some marks stay when the switch is off**, because the mark is the point: a letter on its own (ṣ), the names of the dotted letters (ḥāʾ becomes ḥa), and two words in one text that would come out the same. A whole line of transliteration (an ayah, a dua: more than a third of its words marked) explains nothing, so its marks all go, and the article in "ṣ-ṣalāh" counts as part of its word. Two ayahs of 6,236 keep one mark (10:91 and 39:30). `LatinMarks` in Swift and `plain()` in the script hold the same rule. Change both together; `testTheBuiltTableAndTheAppAgree` runs every English text through both.

**Arabic Tashkeel** takes effect at once. It moves the three settings the app keeps one for each area: `cleanArabicText` (Quran), `hideHadithTashkeel` (Hadith) and `hideIslamTashkeel` (everything else; new). New Arabic text outside the Quran and the hadiths is drawn with `.shownTashkeel` or `Text.islamArabic`; a name on the Hadith tab with `HadithTashkeel.name`. In a view, `appearance.tashkeel(arabic)` is the one to use, because it respects `.keepsTashkeel()`. `HighlightedSnippet` strips nothing by itself: strip its `source`.

**Lessons on Arabic, grammar, tajweed and the readings always keep their vowels.** They draw with `Text.islamText`, which never strips, and their article pages carry `.keepsTashkeel()`. A new page of this kind needs that line too: without it, two readings that differ only in a vowel come out as the same word twice.

**An article's text stays a plain literal**, straight after `Text(verbatim:` or `ArticleParagraph(articleMarkdown:`. `Scripts/build_islam_corpus.py` reads it from the code, so a literal wrapped in a function call drops out of article search.

**iOS shows the second table as a language.** On the app's Language page in the Settings app it reads as English in the U.S. outlying islands, beside "English". A pick there moves the switch (`AppLanguage.marksPickedInSettingsApp`). iOS offers that page only on a phone that lists more than one language.

**When each place follows:** the Arabic at once, in the app, its widgets and the reminders waiting to be sent (`Settings.tashkeelDidChangeNotification`, posted from whichever page moved it). The English the next time the app opens, and the widgets with it. The Watch app when it is next opened.

**Not stripped:** the Arabic and Urdu interface itself.

**Why the table is called `en-UM`** (changed 2026-12-29 and again 2026-12-30). Apple refused `en-simple` (4.7.0 builds 295 to 298) and then `en-GS` (build 299), in all four targets: ITMS-90176, "Unrecognized Locale". It is a warning; each delivery went through.

- A real country is not enough: South Georgia (`GS`) has an official code. What the refused names share is that none is in the 2012 edition of CLDR, the standard list of locales (release 21): `en-GS` came in with release 47, `sq-XK` and `ca-VALENCIA` (refused in other apps) after 21, `sr-SP`, `cnr` and `es-formal` never. `en-UM` is in release 21 and in every one since.
- `en-UM` is English as in the U.S. outlying islands, where nobody lives. On iOS 27 only `en-UM` itself opens it (`testNoPhoneFallsIntoTheTable` tries every phone language on each run). `en-PN` and `en-IO` can catch British and European phones, `en-CX` Australian ones, `en-x-plain` every phone.
- Dates, numbers and units still follow the phone's region: compared for six regions, identical to `en-GS`.
- A phone whose marks are off has an old name saved in `AppleLanguages`. `AppLanguage.retiredTableMoved` renames it as the very first thing at launch, before any text is read, so the first start after the update already shows no marks. The build phase also deletes the old folders left in a build folder.
- `testEveryLanguageFolderHasANameAppleTakes` checks every language folder in the app, the widget and the Watch app.

**Not yet known:** that App Store Connect takes `en-UM`. Only the next upload can show it; `GET /v1/apps/6449729655/buildUploads?filter[cfBundleVersion]=N` gives Apple's warnings without waiting for the email. If it is refused as well, `en-MT` is the next to try: it is in that list and in Java's own short one, but phones in Malta use it, so they would need sending back to `en`.

## Open question: ẓ or ḍh

Without its dot, ẓ reads as a plain z, which is the wrong sound for ظ. The prayer name was settled by writing Dhuhr. Other words still use ẓ: about 446 in the app's text (mostly al-ʿAẓīm and iẓhār) and about 853 in the Quran line.

**It stays ẓ unless Abu says otherwise.** The first recommendation was ḍh (al-ʿAḍhīm). On 2026-12-23 Abu said what they like about this spelling is that each Arabic letter is one letter, and ḍh works against that. Five letters are already two (th, kh, dh, sh, gh), but every marked letter is one for one. ḍh would add a sixth pair, could be read as ḍ then h, and turns iẓhār into "iḍhhār".

**Do not change it without a yes.** If the answer is yes, these all have to change together:

1. The rule and word lists: `Scripts/transliteration_marks.py` and `.json`
2. The catalog's English values, the article text in Swift, and the data packs
3. The Quran line: `Scripts/quran_transliteration.py`, `quran.qpk`, and the packs tied to it (`build_word_alignment.py`, `export_precomputed_packs.sh`)
4. Search: `LatinSpelling.swift`, and `MarkedWords.swift` through `build_marked_words.py`. Typing z, dh or ẓ must still find the word
5. The letter pages (`LetterSpellings.swift`), the tests, the design doc and What's New

`--catalog` keeps English values that already exist, so it will not apply a changed rule to them. The one-off script used for that last time is `~/.claude/al-islam-translit/fix2b.py`, on Abu's Mac and not in the repo. Read it before using it.

## Before release

- **Have a qualified reader check the hadith vowels.** Start with Mishkāt al-Maṣābīḥ: its additions were only read in samples. Section 8 of the design doc lists the doubtful spots.
- **Have a qualified reader check the Quran transliteration line.**
- **Known gaps, left on purpose:** about 1,100 bare words in Mishkāt, about 200 misprinted words in Riyāḍ, and the modern editor's footnotes in Bulūgh al-Marām.

## Where things are

| What | Where |
|---|---|
| Main tool and its word lists | `Scripts/transliteration_marks.py`, `Scripts/transliteration_marks.json` |
| Compares the Latin with the Arabic beside it | `Scripts/transliteration_audit.py` |
| Data pack pass | `Scripts/transliteration_packs.py` (`CORRECTED` for names a pack misspells, `CHAPTERS` for hadith chapter titles, `NARRATORS` for narrators, by Arabic name) |
| Arabic marks for titles and labels | `Scripts/arabic_marks.py`, `Scripts/arabic_marks.json` |
| Hadith vowels, one text file per book | `Scripts/hadith_vowels.py`, `Scripts/hadith_vowels/` |
| Signs of the English hadiths (ʿ, ʾ, ’, “ ”), which came as backticks | `Scripts/hadith_english_signs.py` |
| Marks of the English hadiths and the headings inside chapters | `Scripts/hadith_english_marks.py`, `Scripts/hadith_english_marks.json` |
| One spelling of each name in the hadith books | `Scripts/hadith_english_names.py`, `Scripts/hadith_english_names.json` |
| Quran line | `Scripts/quran_transliteration.py` |
| Search | `iPhone/Helpers/System/LatinSpelling.swift`, `MarkedWords.swift` (generated) |
| "Ways to Write It" on letter pages | `iPhone/Islam/Arabic/LetterSpellings.swift` |
| The switches | `iPhone/Settings/Pages/TashkeelAndMarksView.swift`, `LatinMarks` and `AppLanguage` in `iPhone/Helpers/System/Localization.swift`, `IslamTashkeel` in `iPhone/Helpers/UI/Highlighted.swift`, `Scripts/simple_english.py` |
| Tests | `UnitTests/TransliterationMarksTests.swift` (`LatinMarksTests` for the switches, `HadithEnglishMarksTests` for the hadiths), `UnitTests/SimilarHadithsTests.swift` |
| Interface text | `Resources/Localizable.xcstrings` |

## Making a change

**New English text:** write the marks as you go, then run these three. `--check` finds missing marks. `--guesses` lists words spelled only from their letters, which `--check` cannot judge. The audit finds wrong marks, wherever the Arabic stands beside the word.

```
export PYTHONDONTWRITEBYTECODE=1
python3 Scripts/transliteration_marks.py --check
python3 Scripts/transliteration_marks.py --guesses
python3 Scripts/transliteration_audit.py
```

`--check` reads every data pack and takes several minutes on a busy Mac. `--check-text` skips the packs.

**What none of them see:** a wrong mark on a word with no Arabic beside it; a name no list knows; and a word that is also English (arid, ashur, sadr), which is marked only after an article or an apostrophe. Read new text yourself.

**A wrong hadith vowel:** correct it in that book's file in `Scripts/hadith_vowels/`, then run `--packs`. If any `.hpk` file changed size, also rebuild:

1. The search vocabulary: launch the app with `-exportHadithVocabulary`, then run `Scripts/build_hadith_vocabulary.py` on the exported file
2. The meaning-search vectors: launch with `-exportSemanticPacks`, then run `Scripts/compress_shipped.py`
3. Build again and launch with `-auditPacks` (expect VOCAB MATCH) and `-auditSemanticPacks` (expect VALID)

**A wrong mark in an English hadith or heading:** `python3 Scripts/hadith_english_marks.py --show <book> <number>` prints a hadith before and after. Correct the word in `FIXED` (the same everywhere) or `LAST` (this neighbour only), then run `--packs`, steps 1 to 3, and the list below. After a rebuild from the source, `--packs` writes all the marks again.

**A wrong name in an English hadith or heading:** correct it in `HAND` or `SETTLED` (`Scripts/hadith_english_names.py`), then do the same as for a wrong mark. If the correction adds or removes a word, also move what points into that hadith by word number (above), and run `build_hadith_notes.py`, `build_hadith_search_parts.py` and `build_hadith_lexicon.py`.

**A wrong sign in an English hadith** (`` `Umar `` came with one key for five signs): the lists in `Scripts/hadith_english_signs.py` name every word by hand. Correct the word there, run its `--report` (no unknown words), then `--packs`, then steps 1 to 3. Then rebuild what quotes the English:

1. `Scripts/build_hadith_search_words.py`, `Scripts/build_hadith_quotes_pack.py`, `Scripts/build_islam_corpus.py`
2. `Scripts/build_theme_answers.py`. It refuses when a passage quoted in `Scripts/theme_atlas/sentences/*.json` is no longer word for word in its hadith: change the quotation there too. (`` Jami` at-Tirmidhi 2398 `` in those files is a reference, not a quotation, and stays.)

**If `WordByWord.json.xz` changed** (a corrected word meaning is enough): run `Scripts/export_precomputed_packs.sh`. The word list for cross-language highlighting is tied to that exact file; without the export the app has to build its own, and `PrecomputedPackTests` fails.

**After article text changes:** run `Scripts/build_islam_corpus.py`, then `Scripts/verify_islam_corpus.py`, then `Scripts/build_marked_words.py` (what search knows).

**After changing a lesson's English:** its catalog key has to change with it, or the lesson falls back to English in every other language.

## Traps

- **Never respell a catalog key in Swift.** The plain English is the key, and changing it loses 14 translations. The marks go in the catalog's `en` value.
- **Rebuilding the hadith packs from Hadith-JSON-Engine removes the added vowels and brings the backticks back.** Run `--packs` afterwards.
- **Do not rerun `build_similar_hadiths.py` or `build_isnad_trees.py` as part of this work.** The first does not reproduce the shipped file. `--packs` already moves the character positions in `SimilarHadiths.qpk`.
- **Text that shows what to type, or names a wrong form on purpose,** needs its whole line in the `lines` section of the JSON. Otherwise the tool "corrects" it.
- **Two sessions must not save `Localizable.xcstrings` at once.** It corrupts the file.
- **`--check` believes a catalog key is looked up.** When the text is drawn as written instead, the page shows it plain and the check says nothing. `testSourceRowsAreWrittenWithTheirMarks` covers the source rows; look at the screen for anything else built from data.
- **Text drawn as written needs its marks in Swift.** A component that takes a `String` and draws `Text(name)` does not look it up, even when the same word is a catalog key. Draw a key with `localizedDisplay`, or with `englishDisplay` on a page that stays English.
- **Three checkers rebuild the pack they check** (`verify_tajweed_lessons.py`, `verify_quran_themes.py`, `verify_qul_packs.py`). They used to leave the rebuilt pack behind without its marks. They now put the shipped one back; `verify_similar_ayahs.py` still rebuilds in place, but its pack has no marks to lose.
- **The app reads the riwayah legends from `tajweed.solidpack`, not from the loose `Tajweed*.json.deflate` files.** Until 2026-12-24 only the loose files had voweled rule names. `--packs` now makes the pack again when it changes a legend; after any other change to those files, run `Scripts/build_solidpacks.py`. `testEveryRiwayahRuleNameIsVoweled` fails if a name in the pack loses its vowels.
- **Other sessions edit this project at the same time.** Do not discard changes or assume every modified file belongs here.
- **Do not commit or push** unless Abu asks for it.

## What was checked

On 2026-12-23, after the last correction:

- Unit tests: 1,822 passed, 7 skipped, 0 failed. `AdhanCatchUpOfferTests` was left out because it hangs.
- `--check` found nothing left to mark. The audit compared 53,473 words with their Arabic and none disagreed.
- The article, tajweed, theme and qiraat pack checks passed, and both in-app audits (`-auditPacks`: MATCH, `-auditSemanticPacks`: VALID).
- No hadith text changed on 2026-12-23. The day before, only marks were added to the hadiths: no letters or words changed.
- `QuranRevisionPlanTests` failed once in another session, most likely because the simulator had been left in another riwayah. The tests now set Hafs themselves, and pass with the simulator on Warsh.

On 2026-12-25, after the hadith books were given one spelling of each name:

- Unit tests: 2,022 run, 8 skipped, 0 failed. After the search fix below, the 17 suites that touch hadiths and search ran again: 238 run, 1 skipped, 0 failed. Two tap tests of the Hadith tab passed.
- `--check` and `--check-text` found nothing left to mark. The audit compared 53,484 words with their Arabic; the few it lists are in the qiraat table and the app's own strings, none in a hadith.
- `verify_tilawa_packs.py`, the theme, article and notes checks passed, and both in-app audits (`-auditPacks`: 30,603 words, MATCH; `-auditSemanticPacks`: VALID).
- Search order changed with the spelling: once every book wrote "Hurayrah", the word "abu" in the chapter "Musnad Abu Bakr" put that chapter's hadiths first. Words that only join a name (`nameParts` in `HadithRankedSearch`) no longer earn anything from a chapter's name; `testPartOfANameInAChapterNameEarnsNothing` holds it.
- The scanning slips left on that day ("AbduUah ibn Zayd", Muslim 1390) were corrected the same evening: see "Capitals inside a word" above.

Copies of the files from before each stage are in `~/.claude/al-islam-translit/` on Abu's Mac (`before/`, `before_prayers/`, `before_source/`, `before_fix2/`, `vowels/hadith_before/`). They predate other sessions' edits, so compare before restoring one. From Save 4 on, git has every stage.
