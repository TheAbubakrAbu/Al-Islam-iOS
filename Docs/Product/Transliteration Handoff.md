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

**Left alone on purpose:** the Hadith section has its own copy of Fortress of the Muslim (`hisn_almuslim.hpk`) with the same slips in its Arabic, and a few hadith chapter titles keep an older spelling ("Takbîr"). Both need the hadith search data rebuilt; Abu said on 2026-12-23 that the titles can stay.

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
| Data pack pass | `Scripts/transliteration_packs.py` (`CORRECTED` for names a pack misspells, `NARRATORS` for narrators, by Arabic name) |
| Arabic marks for titles and labels | `Scripts/arabic_marks.py`, `Scripts/arabic_marks.json` |
| Hadith vowels, one text file per book | `Scripts/hadith_vowels.py`, `Scripts/hadith_vowels/` |
| Quran line | `Scripts/quran_transliteration.py` |
| Search | `iPhone/Helpers/System/LatinSpelling.swift`, `MarkedWords.swift` (generated) |
| "Ways to Write It" on letter pages | `iPhone/Islam/Arabic/LetterSpellings.swift` |
| Tests | `UnitTests/TransliterationMarksTests.swift`, `UnitTests/SimilarHadithsTests.swift` |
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

**If `WordByWord.json.xz` changed** (a corrected word meaning is enough): run `Scripts/export_precomputed_packs.sh`. The word list for cross-language highlighting is tied to that exact file; without the export the app has to build its own, and `PrecomputedPackTests` fails.

**After article text changes:** run `Scripts/build_islam_corpus.py`, then `Scripts/verify_islam_corpus.py`, then `Scripts/build_marked_words.py` (what search knows).

**After changing a lesson's English:** its catalog key has to change with it, or the lesson falls back to English in every other language.

## Traps

- **Never respell a catalog key in Swift.** The plain English is the key, and changing it loses 14 translations. The marks go in the catalog's `en` value.
- **Rebuilding the hadith packs from Hadith-JSON-Engine removes the added vowels.** Run `--packs` afterwards.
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

Copies of the files from before each stage are in `~/.claude/al-islam-translit/` on Abu's Mac (`before/`, `before_prayers/`, `before_source/`, `before_fix2/`, `vowels/hadith_before/`). They predate other sessions' edits, so compare before restoring one. From Save 4 on, git has every stage.
