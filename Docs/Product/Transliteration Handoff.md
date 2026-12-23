# Transliteration and Arabic vowels: handoff

Written 2026-12-23, for whoever picks this work up next. It covers where the work stands, what is still open and how to continue safely. The rules themselves, and the reasons for them, are in [Transliteration Design](Transliteration%20Design.md); read that before changing any spelling.

## Where it stands

**The approved work is finished, but nothing is committed.** It is part of 4.7.0. One spelling question is waiting for Abu, and a qualified reader has not yet checked the new Arabic vowels or the Quran transliteration.

What changed in the app:

- **English spelling of Arabic words** uses Library of Congress letters everywhere: ḥ ṣ ḍ ṭ ẓ ʿ ʾ ā ī ū.
- **Prayer names stay plain**: Fajr, Shurooq, Dhuhr, Asr, Maghrib, Isha, Jumuah, Duha.
- **The Quran has its own transliteration line**, made from the app's Hafs text.
- **Arabic titles, labels and duas have all their vowels**, with no sukoon added.
- **Hadith Arabic has the vowels its editions left out**, mainly in Riyāḍ aṣ-Ṣāliḥīn.
- **Search ignores the marks**, so saheeh, sahih and ṣaḥīḥ find the same things.

## Open question: ẓ or ḍh

Without its dot, ẓ reads as a plain z, which is the wrong sound for ظ. The prayer name was settled by writing Dhuhr. Other words still use ẓ: about 446 in the app's text (mostly al-ʿAẓīm and iẓhār) and about 853 in the Quran line.

The recommendation given to Abu was **ḍh** (al-ʿAḍhīm, ḥāfiḍh). Its costs: academic books and most Quran sites use ẓ, and iẓhār becomes "iḍhhār".

**Abu has not answered. Do not change it without a yes.** If the answer is yes, these all have to change together:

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
| Data pack pass | `Scripts/transliteration_packs.py` |
| Arabic marks for titles and labels | `Scripts/arabic_marks.py`, `Scripts/arabic_marks.json` |
| Hadith vowels, one text file per book | `Scripts/hadith_vowels.py`, `Scripts/hadith_vowels/` |
| Quran line | `Scripts/quran_transliteration.py` |
| Search | `iPhone/Helpers/System/LatinSpelling.swift`, `MarkedWords.swift` (generated) |
| "Ways to Write It" on letter pages | `iPhone/Islam/Arabic/LetterSpellings.swift` |
| Tests | `UnitTests/TransliterationMarksTests.swift`, `UnitTests/SimilarHadithsTests.swift` |
| Interface text | `Resources/Localizable.xcstrings` |

## Making a change

**New English text:** write the marks as you go, then run both of these. `--check` finds missing marks. `--guesses` lists words spelled only from their letters, which `--check` cannot judge.

```
export PYTHONDONTWRITEBYTECODE=1
python3 Scripts/transliteration_marks.py --check
python3 Scripts/transliteration_marks.py --guesses
```

`--check` reads every data pack and takes several minutes on a busy Mac. `--check-text` skips the packs.

**A wrong hadith vowel:** correct it in that book's file in `Scripts/hadith_vowels/`, then run `--packs`. If any `.hpk` file changed size, also rebuild:

1. The search vocabulary: launch the app with `-exportHadithVocabulary`, then run `Scripts/build_hadith_vocabulary.py` on the exported file
2. The meaning-search vectors: launch with `-exportSemanticPacks`, then run `Scripts/compress_shipped.py`
3. Build again and launch with `-auditPacks` (expect VOCAB MATCH) and `-auditSemanticPacks` (expect VALID)

**After article text changes:** run `Scripts/build_islam_corpus.py`, then `Scripts/verify_islam_corpus.py`.

## Traps

- **Never respell a catalog key in Swift.** The plain English is the key, and changing it loses 14 translations. The marks go in the catalog's `en` value.
- **Rebuilding the hadith packs from Hadith-JSON-Engine removes the added vowels.** Run `--packs` afterwards.
- **Do not rerun `build_similar_hadiths.py` or `build_isnad_trees.py` as part of this work.** The first does not reproduce the shipped file. `--packs` already moves the character positions in `SimilarHadiths.qpk`.
- **Text that shows what to type, or names a wrong form on purpose,** needs its whole line in the `lines` section of the JSON. Otherwise the tool "corrects" it.
- **Two sessions must not save `Localizable.xcstrings` at once.** It corrupts the file.
- **The uncommitted changes are mixed.** The working tree also holds other sessions' work (Ask AI themes, charts, the screen redesign and more), sometimes in the same files. Do not discard changes or assume every modified file belongs here.
- **Do not commit or push** unless Abu asks for it.

## What was checked

On 2026-12-22, after the last change to this work:

- Unit tests: 1,705 passed, 43 skipped, 0 failed. `AdhanCatchUpOfferTests` was left out because it hangs.
- `--check` found nothing left to mark. The article and Tilawa pack checks passed, and so did both in-app audits.
- Only marks were added to the hadiths: no letters or words changed.

`--check` was run again on 2026-12-23 and still found nothing left to mark. The unit tests were not rerun, and other sessions have kept editing, so **run the tests again before relying on these results.**

Copies of the files from before each stage are in `~/.claude/al-islam-translit/` on Abu's Mac (`before/`, `before_prayers/`, `before_source/`, `before_fix2/`, `vowels/hadith_before/`). They are the only way back to the earlier stages, because none of this is in git yet. They also predate other sessions' edits, so compare before restoring one.
