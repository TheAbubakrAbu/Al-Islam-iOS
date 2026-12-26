# Transliteration and Arabic marks

Written 2026-12-22. Abu: "For Arabic alphabet let's use diacritics English transliteration so for each letter show all the options like saad is S and then the diacritics version of S and we will stick to the diacritics version. Then go all over the whole app and use diacritics in English everywhere. Make sure all Arabic in the app diacritics except for Sukoon. Then let's try to find a Quran transliteration that matches with what we have so it's all consistent. If we can't find one should we make one?" The plan below was shown first and approved the same day ("Do what u think is best I trust u. I want all transliteration").

It replaces the plain style of 2026-11-26 (`Scripts/transliteration.py`), including two of its choices: ظ as Dh, and plain common names (Ibrahim, Sahih al-Bukhari).

## 1. The English spelling

Library of Congress letters.

| | |
|---|---|
| Marked letters | ح ḥ, ص ṣ, ض ḍ, ط ṭ, ظ ẓ, ع ʿ, ء ʾ |
| Long vowels | ā ī ū |
| As they were | ث th, ج j, خ kh, ذ dh, ش sh, غ gh, ق q |
| The article | written as it is said: al-Qamar, ash-Shams, ar-Raḥmān; joined after another word, wa-l-ḥamdu, fī l-arḍ |
| Taa marbutah | -ah (Sūrah, Ṣalāh), -at before a noun it belongs to (Āyat al-Kursī, Sūrat Al-Kahf) |
| Final hamza | written: duʿāʾ, wuḍūʾ, Juzʾ |
| Nisbah | -ī (Ḥanafī, al-Bukhārī); the Names of Allah keep -iyy (Al-ʿAliyy) |

**Seven words stay plain in a sentence**, with their English forms: Allah, Islam, Muslim, Quran, hadith, Makkah, Madinah. Words English made from Arabic stay too (Sufism, Uthmanic, Kufan).

**The prayers keep their everyday names too**: Fajr, Shurooq, Dhuhr, Asr, Maghrib, Isha, Jumuah, Duha, everywhere in the app. Abu, the same day: "I'm afraid people will read it with a z instead of a Dh ... for prayer times is the one place no transliterations". They are read at a glance, on widgets, the Watch and in notifications, by people who do not know the letters, and ẓ without its dot is another sound: ز. (ṣ, ṭ and ḍ lose far less: s, t and d are near them.) The rule is `everyday_prayers` in `transliteration_marks.py`. The people called Īshā (Jesse) and Īshāʿ (Elizabeth) are not the prayer.

Everything else has its marks: Ramaḍān, Ḥajj, ʿĪd, Muḥammad, every prophet, surah, book, scholar and reciter.

**Names people and products own stay theirs**: Saheeh International, The Clear Quran, Mustafa Khattab and every other translator, the app names, Tilawa.

**A line that is recited follows its Arabic** letter by letter, so the Name is Allāh there, and only a sentence's first letter is a capital. A phrase used inside an English sentence is written the way its line is (in shāʾa llāh, al-ḥamdu li-llāh).

## 2. The ayah's own line

No published line fits, so the app makes one, from its own Hafs text (`Scripts/quran_transliteration.py`).

- Tanzil's and quran-json's lines are written in other systems and break words where the mushaf does not, so they could never agree with the word card. quran-json is used as a checker only: 6,218 of 6,236 ayahs say the same thing, and the other 18 were settled by hand.
- **Spelled as written, not as recited**: "hudan min rabbihim", not "hudam mir rabbihim". The tajweed colors and the Legend teach what the tongue does.
- One Latin word for each Arabic word, so the reader's line and the word card are the same words from one source.
- The other riwayahs still have no line of their own.
- **A qualified reader should go over it before a release that advertises it.**

## 3. The letters

Tiles and pages use the marked name (Ṣād, Ḥāʾ, ʿAyn). Each letter's page has a small "Ways to Write It" card: every spelling a reader may meet elsewhere, then the one the app uses (`LetterSpellings.swift`). Vowel marks, tanween, numbers, the lessons and the Reading Test follow the same letters.

## 4. The Arabic marks

Every Arabic title, label, name and dua has every vowel, shaddah and tanween. No sukoon is added.

- A title ends in pause: كِتَابُ الصَّلَاة, with no case vowel on the last word, full endings before it.
- The Quran's text is never touched and keeps its sukoon, as do published hadiths and duas, and the lesson about sukoon.
- Marks come from the Quran or from an already voweled text where one has the same words, else from a hand-checked list (`Scripts/arabic_marks.json`). Only marks are added; a few misspelled source words are corrected and listed there.

- **The hadiths' own Arabic has its vowels as well**, put back where an edition was printed without them (`Scripts/hadith_vowels.py`, section 8). A vowel or a sukoon an edition does print is never changed.

**Left without marks on purpose**: the modern editor's footnotes in Bulugh al-Maram, about 200 misprinted words in Riyad as-Salihin and 1,100 in Mishkat al-Masabih, scholars' grading notes written as sentences, the Encyclopedia of Hadith's explanations, the Arabic interface, and words that searches or lookups match bare.

## 5. How it is stored

| What | Where its marks live |
|---|---|
| Interface text that is a catalog key | The key stays plain; the catalog gives it a marked **English value**. Saved settings, code that compares the word and fourteen translations are untouched |
| Article text | In the Swift source, which is not in the catalog |
| Data packs | In the pack. Ids, keywords, aliases, published translations and folded search copies stay plain |
| New strings | Written with marks from the start: the marked English is the key |

**Never respell a literal that is a catalog key**: its translations would be lost. Run the script instead. A name that has to exist both ways gets a second key with the same translations.

Two things follow. `InterfaceText.english` returns the marked English, so nothing may compare it with a plain literal. And surah names, hadith book titles in headers, rule names and article text come from one source, so readers in German, Turkish and the other Latin-script languages see them marked too.

## 6. Search

Marks never decide a search. Both sides are folded (`foldedForLatinSearch`: ḥ is h, ʿ and ʾ are dropped), and a typed word is also tried in the app's own spelling (`LatinSpelling`), so "saheeh", "sahih", "ṣaḥīḥ" and "Dhuhr", "Zuhr", "Thuhr" each find the same things. The words it knows are generated (`MarkedWords.swift`), with the English words that must never be read as Arabic ("moon", "food") listed apart. Siri phrases stay plain, because people say them.

## 7. The scripts

Every pass can be run again: text that has its marks is left alone.

```
python3 Scripts/transliteration_marks.py --check      # what is still written the old way, or lacks its marks
python3 Scripts/transliteration_marks.py --check-text # the same without the data packs, much quicker
python3 Scripts/transliteration_marks.py --source     # the articles in the Swift files
python3 Scripts/transliteration_marks.py --catalog    # the catalog's English
python3 Scripts/transliteration_marks.py --catalog <a build's Intermediates.noindex folder>   # and the strings only a build finds
python3 Scripts/transliteration_marks.py --packs      # the data packs, English and Arabic
python3 Scripts/build_reading_test.py                 # the Reading Test's words, after --packs
python3 Scripts/build_marked_words.py                 # the words search knows, after all of the above
python3 Scripts/translation_marks.py --check          # the same spelling in the other 14 languages
python3 Scripts/tafsir_english_slips.py --check       # slips of the scan in the English tafsirs and surah introductions
python3 Scripts/qa/inner_capitals.py                  # a capital or a digit inside a word, in any file the app ships
```

**After a slip is corrected in a hadith** (`hadith_english_names.py`, `hadith_english_misspelt.json`), in this order, because each reads what the one before it wrote:

```
python3 Scripts/transliteration_marks.py --packs      # the books; a word added or removed also moves the numbers in the articles, reminders and themes
python3 Scripts/build_hadith_notes.py                 # stops by itself if a phrase it quotes has changed
python3 Scripts/build_hadith_search_parts.py
python3 Scripts/build_hadith_search_words.py; python3 Scripts/build_hadith_lexicon.py; python3 Scripts/build_hadith_quotes_pack.py
python3 Scripts/build_islam_corpus.py; python3 Scripts/build_theme_answers.py; python3 Scripts/build_marked_words.py
```

Then build the app, and take its two exports: `-exportHadithVocabulary` (`build_hadith_vocabulary.py`) and `-exportSemanticPacks` (`hadith-all.svec`, then `compress_shipped.py`). Build again: `-auditPacks` must say VOCAB MATCH and `-auditSemanticPacks` VALID.

**After a slip is corrected in a tafsir** (`tafsir_english_slips.py`, `tafsir_english_misspelt.json`): the script itself, `tafsir_quran_words.py --check`, then `build_tafsir_keywords.py`.

**After new English text**: write the marks as you go, run `--check`, and add any word it does not know to `transliteration_marks.json` ("words": the marked form under its plain letters). Then read `--guesses`: a word no list knows is spelled from its own letters, and `--check` cannot tell when that is wrong ("Haatim" became Hātim, "fa’lala" became faʾlala). Text that shows what to type ("bukhari 5103", "saheeh, sahih or ṣaḥīḥ") and text that names a wrong form on purpose ("never al-shams") gets its whole line in "lines". **After a pack rebuild**: `--packs`, then the packs tied to quran.qpk (`build_word_alignment.py`, `export_precomputed_packs.sh`) and the meaning-search vectors when a `.hpk` changed size.

## 8. For a qualified reader to review

**The ayah line.** It is made from the app's own Hafs text by `quran_transliteration.py`. It agrees with an independent word-by-word source on 6,218 of the 6,236 ayahs, and the other 18 were settled by hand. No scholar has read it yet: have one do so before a release.

**Marks that are less certain.** فَسرُ ذَلِكَ; الدُّعَاءُ قَضَاءَ الدَّين; الذِّكرُ عِندَ الدُّخُولِ المَنزِل; أَتَي; حَافَةُ اللِّسَان; رَتَل; فِرَّ مِن لُبّ; the mnemonic يَرمَلُون (some print يَرمُلُون); الفُتُوَّة as the topic beside "Decree"; سَبْعِينَ مَرَّةٍ in dua 248; the doubled عَلَيهِ عَلَيهِ السَّلَام in one heading, kept as the source has it.

**Author lines that look wrong in the source.** Mishkat al-Masabih: الإِمَامُ الكَاتِبُ التَّبرِيزِيّ is probably الخَطِيب. Shah Waliullah: الشَّاهُ وَلِيُّ الدِّينِ الدِّهلَوِيّ should be وَلِيُّ اللَّه. The author line of ad-Darimi.

**Misprints in chapter headings, corrected.** Riyad as-Salihin: طيبب to طِيبِ, طلاقته to طَلَاقَةِ, الغزو الجنازة to وَالجَنَازَةِ, والخرود to وَالخُرُوجِ, ذك to ذَلِكَ, يسئ to يُسِيءُ, شئ to شَيءٍ, آيس to أَيِسَ, عن ما to عَمَّا, الآذان to الأَذَان. Mishkat: الأوقاف to الأَوقَات, الحرم يجتنب to المُحرِمِ يَجتَنِبُ, التعزيز to التَّعزِير, الاسراء to الأُسَرَاء, and الأَيمَانِ وَالنُّذُور. Bukhari: عز وج to عَزَّ وَجَلَّ. An-Nasa'i: الأَحبَاس. One cut-off title in at-Tirmidhi.

**Reciters whose vowels are a best reading.** Qunaywah, Daʿʿūb, Maḥmūd ash-Shīmī, Yūnus Uswayliṣ, Rashīd Balʿāliyah, ʿAbdullāh Muḥammad Ḥāmid, Muḥammad Sāyid, ʿUkāshah Kamīnī, Ibrāhīm Kushaydān, Marwān al-ʿAkrī, Miftāḥ as-Salṭanī, Nūrayn, Aḥmad Dībān; and the narrator Shihāb ibn Shurnufah.

**The hadiths' vowels.** No scholar has read these yet: have one do so before a release that advertises them. They live in `Scripts/hadith_vowels/`, one plain file for each book, and a vowel is corrected there and written with `--packs`. The same command moves the shared words of `SimilarHadiths.qpk`, the one file that points into a hadith by character; everything else counts whole words.

- **Riyad as-Salihin**, 1,896 hadiths and 104,122 words, came with almost none. Nearly all of it is found in books that do have theirs, so each word took its vowels from the same word in the same sentence there: about three words in four from a long match, most of the rest from the words on either side. About 4,700 words were settled by hand, and an-Nawawi's own notes (9,600 words) were read through from beginning to end. The Quran it quotes was compared with the app's Quran letter by letter. Tried on 700 hadiths whose vowels were known, the method gave the printed vowels for 96% to 99.8% of the words, depending on how close the match was, and about half of the differences were misprints in the printed text.
- **The blessings** (صَلَّى اللَّهُ عَلَيهِ وَسَلَّمَ, رَضِيَ اللَّهُ عَنهُ) were bare in nearly every book, about 57,000 times. One rule writes them.
- **The scattered bare words** of the other books came the same way as Riyad's. Those in the small books were read one by one; those of Mishkat al-Masabih (15,000, its text was typed in unevenly) were read in samples, so it is the book to check first.
- **Bulugh al-Maram**: its hadiths had their vowels all along. What has none is the modern editor's footnotes, about 48,000 words of references. They stay as he printed them: there is no voweled copy to take them from.
