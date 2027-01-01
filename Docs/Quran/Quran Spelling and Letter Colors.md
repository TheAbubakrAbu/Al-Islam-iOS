# Quran Spelling and Letter Colors

From the pass of 2026-12-23 and 24. It began with two remarks: in ٱلۡأٓخِرَةِ the whole laam alif was gold,
and Surah Ali Imran's name was typed آل though the Quran never writes آ that way.

## 1. One glyph takes one color

The fonts draw some letters as a single shape: laam and alif in لَأٓ, two letters stacked on each other. A
shape can only take one color, so either the color spills onto a letter that has no rule, or a rule's color
is hidden. Nothing in the Swift painting code can fix that. The shape has to be cut into its letters in the font.

| Script | What it does |
| --- | --- |
| `Scripts/patch_word_ligature_colors.py` | cuts the joined shapes of the Hafs face (`Uthmani.ttf`, and `UthmaniProse.ttf` built from it) |
| `Scripts/patch_warsh_joined_letters.py` | the same for `Warsh.ttf`, which draws Warsh and Qaloon |
| `Scripts/patch_indopak_kufi_joined_letters.py` (`--check`) | the same for `Indopak.ttf` (71 joined shapes) and `Kufi.ttf` (10) |
| `Scripts/patch_quran_signs.py` | not colors: the signs these faces drew as another sign (section 3) |
| `Scripts/patch_dotless_glyphs.py` | not colors: the letters Hide Dots shows, and where their vowels stand |
| `Scripts/patch_crowded_marks.py` (`--check`) | not colors: moves a sign that lies on another one or beside its letter (section 4). Run it after every script above and below |
| `Scripts/build_uthmani_prose_font.py` (`--check`) | the default face with dots under a last yaa, for the hadiths, duas and articles, and for readers who turn the dots on. Made from `Uthmani.ttf`: run it after everything above |
| `Scripts/build_uthmani_apart_fonts.py` (`--check`) | those two faces again with no letter on top of another, for Letters Side by Side (`UthmaniApart.ttf`, `UthmaniProseApart.ttf`; section 3). Run it last of all |
| `Scripts/font_standins.py` (`--check`) | not colors: takes 161 characters out of both Uthmani faces' tables that the face cannot draw (the Urdu ک ی ہ, the companions' sign ؓ) and showed as one white disc, so that the system's font draws them. Run it after anything that writes either file |
| `Scripts/build_hijazi_font.py` | draws the three Hijazi faces, their letters apart from the start |
| `Scripts/patch_sajdah_overline.py` | the four sajdah words whose overline was part of the word's shape |
| `Scripts/patch_small_waw_glyph.py` | the small waw of Abu Amr's وَأَكُـۥنَ (63:10), set above the join as his printed copies have it |
| `Scripts/patch_riwayah_marks.py` (`--check`) | the order and encoding of marks in the riwayah texts, so the font finds the cut shapes |

`Warsh.ttf` is on screen only when Script Style is Maghribi, or Automatic for Warsh and Qaloon. In the default Madani
style those two are drawn with `Uthmani.ttf` like the rest, so look at both styles when checking them.

Measured over every word of every text, colors hidden or spilled, before: Warsh 1,763, Qaloon 261, Khalaf 202,
Khallad 201, and Hafs 6,845 hidden and 6,144 spilled in Indopak, 3,070 hidden in Kufi. After: 0 in every text and face.

- **Measure every text in every face and every mode.** The first pass measured each text in the face it opens in. The
  largest numbers were in the faces a reader has to choose.

- **The word must look the same after a cut.** Render every word of the mushaf before and after and compare.
- **Reboot the simulator after changing a font in place.** The old one stays in its cache.

## 2. Whose spelling a text takes

- **Words of the Quran, and everything that teaches the Quran, take the mushaf's spelling:** ءَا and not آ, ٱ at a
  connecting hamza, the small alif of مَٰلِكِ, the silent alif's circle, and ۡ for a letter with no vowel.
- **Everything else is stored in ordinary Arabic:** hadiths, duas, book and article titles, names of people, the
  Arabic and Urdu interface, a scholar's own words. الآخِرَة as a topic's title is right as it is. On the screen those
  texts take the mushaf's sukoon and madd as they are drawn, which is a reader's choice (section 6).
- **An ayah quoted inside a dua or a scholar's words is still an ayah** (﴿ٱلۡيَوۡمَ أَكۡمَلۡتُ لَكُمۡ دِينَكُمۡ﴾). Sixteen entries of Hisn al-Muslim quote the Quran, and the import wrote
  those passages the ordinary way (one without the وَ of 112:4). `Scripts/hisn_quran_words.py` puts the mushaf's words in
  and keeps the ordinary spelling beside them, as `typed`, for the search; every passage stands in ﴿ ﴾. `--runs` lists what
  every entry shares with the Quran: read it after a new import. Words a hadith only borrows
  (لا إله إلا أنت سبحانك) stay as the hadith is written.
- **The ayahs the tafsirs quote** are respelled the same way, about 109,000 of them: `Scripts/tafsir_quran_words.py` (section 8).
- Arabic labels and titles carry their vowels and no sukoon at all (rule of 2026-12-22).

**The two marks are not two styles of one mark.** In this mushaf ۡ (U+06E1) says the letter has no vowel, and ْ
(U+0652) says the letter is not read. A lesson that writes مِنْ in the mushaf's face says "skip the noon". So a text is
never respelled by swapping one for the other: `ArabicWriting` looks at the letter first.

| Text | Where the spelling comes from |
| --- | --- |
| Surah names | `Scripts/patch_surah_names.py`; `QuranShortcuts.spokenName` keeps what a voice should say |
| Juz names | typed in `QuranData.juzList`, and written like the surah names: every vowel, no sukoon, no madd sign, no آ. `JuzTableTests` holds all thirty to the words each juz opens with. Six were off until 2026-12-25 |
| Differences between the qiraat (`QiraatVariants.json.xz`) | `Scripts/qiraat_variant_spellings.json`, ayah by ayah, applied by `build_qiraat_variants.py` |
| Dictionary forms on the word card (`Morphology.json.xz`) | `dictionary_form` in `Scripts/build_qul_packs.py` |
| Word parts (`WordGrammar.json.xz`) | `MUSHAF_FORMS` in `Scripts/build_word_grammar.py` |
| Ayahs quoted in five tafsirs (`Resources/Data/Tafsir/*.tpk`) | `Scripts/tafsir_quran_words.py` (`--check`), section 8 |
| Tajweed course and the string catalog's values | `Scripts/teaching_sukoon.py` (`--check`) |
| The twenty riwayah texts | `Scripts/sukoon.py` |

## 3. Signs that mean something else in Unicode

The texts are typed the way the King Fahd Complex types them, and in that way three characters are the open tanweens:

| Sign | In the Quran's texts | In Unicode, and so in most fonts | Unicode's own character for it |
| --- | --- | --- | --- |
| U+0657 | open tanween fath (هُدٗى) | a damma turned over | U+08F0 |
| U+065E | open tanween damm (غَفُورٞ) | a fatha with two dots | U+08F1 |
| U+0656 | open tanween kasr (عَظِيمٖ) | a small alif under the letter | U+08F2 |

Hafs has them 6,643 times. A font not made for these texts shows a word with another ending than the one that is read, and
so did the Indopak, Hijazi and Kufi faces, the system's face, and every other app an ayah was copied or shared to.

- **Our own faces draw the sign the text means** (`patch_quran_signs.py`, `build_hijazi_font.py`), for both characters.
- **Every face has both shapes** (2026-12-30, Abu: "basic and indopak ... only supported one type of tanween instead of
  both so can we have it support both"). Indopak drew the open ones as the plain ones until then, as mushafs printed in
  South Asia do. No print has them in that hand, so `open_tanweens` sets the face's own strokes apart, in the
  proportions of the Madinah mushaf.
- **A picture is not a `Text`.** The share card of an ayah painted its own words and missed the change, so in Basic
  ظُلُمَٰتٞ went out with a fatha and two dots. All share cards now paint with `ShareCardInks.inked`; use it in a new one.
- **The system's face and other apps get Unicode's character.** `QuranSigns.standard` changes the three. `Text(marked:)`
  and `shownMarks` do it when the Basic face is on, and `String.sentText` does it for everything copied, shared, or put in
  a notification. A new share or copy button uses `sentText`.
- **Urdu really writes U+0656 and U+0657** (بعینہٖ), so a word with an Urdu letter in it is left alone.
- **81:24, for the readers who say بِظَنِينٖ:** their prints keep the ض and set a small ظ over it. The texts type ضظ, our
  faces draw the second letter small and above, and the system's face gets a plain ظ.
  With the dots hidden the text keeps that one ظ (`ArabicRasm.dotless(_:after:)`), and the faces draw it small and
  without its dot.

`UnitTests/QuranSignTests` holds all of this.

### Our faces beside the originals (2026-12-30)

Abu: "i might've messed up some things by editing the font itself so compare it with an online one check all fonts also
check sukoons and tiny letters too like alif sagheera". Each original was downloaded again, every glyph and rule was
compared, and all 44,070 words of the twenty texts were drawn in both. No letter differs by accident.

| Face | Its original | Edited by hand (May 2026) | Changed by our scripts, on purpose |
| --- | --- | --- | --- |
| Uthmani | King Fahd Complex, Hafs 2.2 | only the name | punctuation, wasl dots and imaalah marks that were black discs; dotless letters; words cut into parts for colours; stop signs lifted |
| Warsh | King Fahd Complex, Warsh 2.1 | nothing | five signs Hafs needs; stop signs lifted; joined shapes cut for colours |
| Indopak | IndoPak by QuranWBW | the two sukoons changed places; U+06E5 from the stopping sign وقفة to the small waaw; U+06E7 to a standing kasra; three open tanweens as copies of the plain ones | dotless letters, the signs of the other riwayat, digits, crowded marks, both tanweens |
| Kufi | Noto Kufi Arabic | nothing | open tanweens, four signs, dotless letters |
| Hijazi | hijazifont by Khalid Alabdullah | nothing | all of its marks are ours |

- The tanweens, sukoons, dagger alif, small waaw, yaa, meem and noon of Uthmani and Warsh are the Complex's own.
- The hand edits of Indopak were right, for the texts type those signs the Complex's way. Two things were left over: the
  open tanweens looked like the plain ones, and a space after the small waaw was as wide as after a stopping sign, for
  the sign it had been. Both are mended (`open_tanweens`, `no_stop`).
- One slip, mended 2026-12-31: since 2026-08-26 `Uthmani.ttf` knew U+0622, so CoreText set an alif and its madd as the
  one ready-made آ, with the madd a hair closer and the word 0.06 em wider. The face now takes that letter apart before it
  joins anything (`part_alef_madda` in `patch_quran_font_coverage.py`), so 1,758 words are the Complex's own drawing again
  and a typed آ is still drawn. The pages were fitted again (`MushafReader.fitterVersion` 28).
- All ten faces were then read once more over the 44,070 words: no letter is missing or borrowed from another font, no
  sign is empty, and the two tanweens, the two sukoons, the dagger alif and the small letters each have a shape of their own.

### Joined shapes

Only `Uthmani.ttf` stands one letter on top of the next: 2,592 of the 77,629 words of Hafs. `calt` 93 and 94 set a tooth
or a meem over ج ح خ (بِحَمۡدِ, يُحِبُّ, نَحۡنُ, مُخۡلِصِينَ: 1,374 times), 95 and 96 a laam (ٱلۡجِنِّ, ٱلۡحَمۡدُ: 890), 97 and 98 a meem
under them (رَحۡمَةٗ, جَمِيعٗا: 328). Without those six rules the face joins the letters side by side, with shapes it already
has. **Letters Side by Side** (Quran Settings, Arabic Text, More Options; off, as the mushaf is) does that with two twins
of the face, one with the dots of a last yaa and one without: both switches live in the font's name, so the reader, the
cards, the widgets and the Watch have them without asking. Compare names with `Settings.isHafsUthmaniFontName`,
`hasLastYaaDots` and `hasLettersApart`, never with one of the four. The duas and hadiths follow the switch when their face
is Uthmani; the pages that teach the stacked shape (Baa on Haa) keep it. In all 746,888 words the app holds, the twins draw
the stacked ones anew and every other word the same. Warsh and Indopak only join a letter into the next at its top. Kufi and Basic join on the line and have one shared
shape, laam with alif; Hijazi has none.

## 4. Signs on top of each other, or beside their letter

A face has a place for the signs its own mushaf writes together. Our faces draw twenty texts, and where a text wrote two
signs its face had never met, the second one fell on the first, on the letter, or beside another letter. A font check
does not see that: every glyph is there. Found by shaping every word of every text in every face:

| Face | What a reader saw |
| --- | --- |
| Maghribi (`Warsh.ttf`) | no madd in ٱلَّٰٓيِٕ (58:2, 65:4), the dot of سِيٓءَ by the yaa (11:76, 29:33), the dot of أَرَٰ۬يۡتَ on the line, the tanween of ضُحٗى beside the word |
| Uthmani | the small meem of عُتُلِّۢ (68:13) on its shaddah, a stop sign on the tanween of جَآنّٞ |
| Kufi | ٱلۡغَفّٰرِ (40:42) and سَحّٰرٍ broken in two: one glyph held the shaddah and the small alif, and took a place on the line |
| Uthmani, Maghribi, with Hide Dots | the vowel of every ق, ف and last ن inside its letter: the dotless letters had no places for marks |

- `Scripts/patch_crowded_marks.py` measures the ink of every mark in every word and moves the ones that are covered, by
  as little as clears them. Signs that touch nothing but stand in the wrong place cannot be measured that way: they are
  named in its `MISPLACED`.
- **A move belongs to its exact run of glyphs, from the letter the other mark stands on.** A rule that named only the mark
  also moved 1,500 words that were fine.
- **After a new text or a new face, run it again.** Then compare every word with how it was: no letter moves, no
  word changes its width, and only words that had an overlap change at all.
- Left on purpose: the small alif that crosses its laam in the Maghribi face, and the lightest touches in Hijazi, whose
  letters lean over one another.
- **`Hijazi3.ttf` moves whole words only** (`WHOLE_WORD`, 2026-12-25). An early letter pushes a later sign aside there (the
  sukoon of اسۡتَفۡتَيۡتُهُ, by its faa), so a move keyed on the letters next to it also shifted the damma of 399 words that were
  fine, ءَاتَيۡتُكُم among them. Keyed on the word from its first letter it changes 12 words, all from hadiths, none from the Quran.
- **The faces also draw 247,000 words that are not the Quran's** (hadiths, duas, articles). Those have ordinary tanweens and
  sukoons, and yaas with dots: the kasra of أَيِّ and النَّبِيِّ lay on the dots, 45,000 times in the hadiths alone, and nobody had
  measured it (found on the reader's own phone, 2026-12-24). The script reads those words too, and the face with dots hangs
  a kasra under them (`hang_under_dots`).
- **Measure the words as Hide Dots writes them too.** They use other glyphs.

## 5. Traps

- **Texts that show the round mark itself must keep it.** The first run of `teaching_sukoon.py` turned "بۡ in this
  mushaf, or بْ in other prints" into the same mark twice, and changed the round zero's own cell in the table of
  the four signs. `ROUND` and `SILENT_CELLS` hold those texts. After any change to the script, look for a text
  in which two different marks became one.
- **A correction keyed on the source's spelling stops matching once the text is respelled,** or matches the wrong
  half. Two in `VARIANT_SPELLED` (`transliteration_packs.py`) did, at 33:26 and 13:5. Places where the source types
  the same word for two readings are fixed by position, in `SOURCE_SLIPS` of `build_qiraat_variants.py`.
- **Code that sorts or counts these texts must know the mushaf's signs.** `QiraatChangeKind` (the "what changes"
  picture of Qiraat in Numbers) was written for the source's modern spelling. After the respelling it took the mushaf's
  tanween signs for letters and a madd for a hamzah. It now also knows that a small alif over ى is no extra letter, that
  a circled alif is silent, and that a shaddah joining two words doubles nothing. `QiraatNumbersTests` holds the cases.
- **A tanween before ب carries a small meem** (بُشۡرَۢا بَيۡنَ), and the table of differences writes it so too, since its words
  stand beside the ayah.
- **A shaddah typed after its vowel looks the same and matches nothing.** The mushaf's order is shaddah, then vowel.
- **`build_quran_mentions.py` writes English labels without their diacritics.** Put those back after a run.
- `Scripts/verify_qul_packs.py` compares every one of these packs with a fresh build. It must say OK.
- **In the Arabic and Urdu interface only the Quran's words take the mushaf's face.** `QuranicInline` used to hand it a whole
  sentence, so an ordinary في lost its dots and a page number turned into an ayah's ring.
- **Foundation's folding does not take the vowels off Arabic.** `foldedForLatinSearch` leaves them, so an Arabic search typed
  without vowels found no dua at all. A list of duas or remembrances is searched through `RemembranceSearch`.
- **The Arabic values of the string catalog are quotes too.** After a respelling, look for ayahs in them.

## 6. Hadiths, duas and articles, as they are drawn

Asked for on 2026-12-25: "Punctuation is weird for Hadith and islam", "normal sukoon becomes Quranic sukoon for Hadith
and Islam", "Same thing with madd signs outside of Quran آ", "by default Quranic sukoon and no madd so it matches Quran".

`ArabicWriting` (`iPhone/Helpers/UI/ArabicWriting.swift`) writes these texts out in one pass. **It is for the screen only.**
The stored texts stay as their books have them, because the chains, the quotations and the search all point into them by
position. What is copied, shared as text or sent as a notification keeps ordinary spelling (`sentTashkeel`, `sentName`).

| Part | What it does | Who has it |
| --- | --- | --- |
| Punctuation | no space before ، . : ؟, none inside ( ) and quotes, one after a sign; , ; ? become ، ؛ ؟; paired " " become « »; al-Bukhari's lone ـ becomes a dash | everyone, no switch |
| Slips of the typing | لاَ and رَجُلاً are drawn لَا and رَجُلًا; مُسْلِم ٌ joins up; عَلَيهِ gets its sukoon; الـمُنْقَلَب closes up; قَوْلِهِِ has one kasra; رَضِىَ gets its dots | everyone, no switch |
| Quranic Sukoon | عَنْهُ is drawn عَنۡهُ | on, Settings > Tashkeel and Marks |
| Quranic Madd | آمَنَ is drawn ءَامَنَ, الآخِرَة is drawn الأٓخِرَة, بِآيَة takes its hamza on the stroke | on, the same page |

**The vowel, by the letter it belongs to**

- Seven of the books (al-Bukhari, Muslim, Abu Dawud, at-Tirmidhi, an-Nasai, Ibn Majah, Malik) and al-Adab al-Mufrad type the
  vowel of a laam after the alif that follows it, so it is drawn on the alif. The other books and the mushaf have it on the laam.
- A tanween typed after its alif goes back too, on any letter: the same seven type كِتَابًا the mushaf's way and رَجُلاً the other,
  and Riyad as-Salihin has شَيئاً and شَيئًا side by side.
- Only a letter with no vowel of its own is given one. In خَطَايَاىَ the fatha is the yaa's and stays there, and so does a waw before a
  fatha (ادْعُواَ), which is a long vowel.
- A word with a sign only the mushaf has is left: Warsh, Qaloon and Abu Jafar write سَبِيلاَۢ on purpose.
- It has no switch: لَا is the ordinary modern spelling too. It is a part of its own (`typing`) and not one of the `signs`,
  because the Arabic inside an English sentence is written without those (`shownProseTashkeel`).
- The letter, its vowel and its alif are one `Change`, so a highlight that ends between a laam and its alif takes both.

**The other slips (`typing` too)**

- *A vowel after a space.* مُسْلِم ٌ, about 400 times, most of them in Bulugh al-Maram before a footnote's number: the vowel floats by itself.
  It joins its word. Where that letter has its vowel already, or the mark follows a comma and has no letter, it goes.
- *The blessings.* `Scripts/hadith_vowels.py` gave the bare ones their vowels and no sukoon (Abu's rule for the app's own
  Arabic), so عَلَيهِ stood 57,000 times among words that have theirs. عَلَيهِ and عَنهُ, with any ending, get it in a text that
  writes its other sukoons. Riyad as-Salihin writes none, and gets none. The other 6,400 letters an edition left bare are in
  3,600 different words and stay as they are printed.
- *A stroke that only stretches a word*, about 50 in what the app shows. It goes before a letter and in a word with vowels only:
  the mushaf's كـَلَّا and لِّـجِبۡرِيلَ have one too, and a bare بـبـب shows the shapes of a letter.
- *A yaa typed without its dots*, 17,500 times (رَضِىَ, شَىْءٍ, عَلَىَّ, أَبِى, فِى), as Egypt prints it. The mushaf's text and the
  other books have the dots. A ى is a yaa when it has a vowel of its own, or lengthens a kasra, or stands before a hamza;
  the ى of هُدَى has none of these. Left alone: a slip on a real alif maqsurah (عَلَىَ, يَحْيَىِ, حَتَّىَّ), هُدىً, whose tanween is the
  letter's before it, and the ى that only carries a hamza (امرىء, هَانِىءٍ). This is the one slip that changes a letter.
  The searches read it the same way, section 7.
- *A mark typed twice* (قَوْلِهِِ, نَزَلَتْْ), about 150. Two different vowels on one letter (يَعْمَُرَ) are two readings, and stay.

**The sukoon, by the letter under it**

- A letter that is not read keeps ْ: كَفَرُواْ, أُوْلَئِكَ, أُوْلُو, أُوْلِي. الأُوْلَى ("the first") is another word, and its waw is read.
- On a long vowel (فِيْ, قُوْلُوا) the mushaf writes nothing, so the mark goes.
- A letter standing by itself with its mark is the mark being shown, and stays.

**The madd, by what stands around it**

- The mushaf has no آ, and it does have a madd sign over an alif (مَآ, جَآءَ, ٱلضَّآلِّينَ), typed with the same two characters as
  an آ taken apart. At the end of a word, before a hamza and before a doubled letter it is that sign, and stays.
- At the start of a word that asks a question it is both: آللَّهِ is ءَآللَّهِ (10:59), آلْآنَ is ءَآلۡأٓنَ.
- It changes letters, so it waits wherever a search paints its term, as Hide Dots does.

**The quotes**

- They become « » only where they pair. In about 1 text in 56 one is missing or stands the wrong way round. Guessing
  where it belongs would end a saying in the wrong place, so those keep their marks and only their spaces are set right.
- { } stays as it is. Most books hold ayahs in it, Bulugh al-Maram holds the Prophet's words.
- The cut between a chain and its hadith moves back over an opening quote (`HadithChainCut`), so the quote stays with
  the words it opens.

**An editor's notes (Bulugh al-Maram)**

- 1,728 of its 1,767 hadiths hold two texts in one: the hadith, with a number after a word, and the modern editor's notes run
  on behind it ("أَحْمَدُ 2 .1 - صحيح. رواه ..."). The number is raised (أَحۡمَدُ²) and each note begins a line.
- Both are told by the marks of direction they were typed with (`ArabicWriting.Notes`). A number in brackets, a year and a
  reference have none of those marks and stay. The one text outside that book with such a number is Abu Dawud 286.
- The reading row keeps the notes under the hadith behind the Footnotes button, smaller and secondary (`HadithNotes`; the
  look is Design Grammar's, under the translations). A search that found its words in them opens them. Where a text is drawn
  in one piece (a shared picture) the notes follow on lines of their own.

**Lessons about the marks keep both signs.** `keepsTashkeel()` turns every part off on its page. A new page that
sets ْ beside ۡ needs it. A page that only needs its vowels never to be hidden takes `keepsTashkeel(asTyped: false)`: its
hadiths and poems are then written as everywhere else (Heavy and Light, Hamzatul WaSl and Overview in the Tajweed
foundations, and Do the Qiraat Contradict?). The page on the four sukoons shows a hadith with ْ on purpose, and says
under it that the app draws hadiths with ۡ.

**To look for what was missed,** read what the catalog shows and not the text in the code: many keys keep an old spelling
that their English and their translations no longer have. On 2026-12-25, 210 keys had a ْ and four of the texts shown
still had one that these rules would change.

**Checked over everything, 2026-12-25:** all 124,480 ayahs of the twenty readings come out as they went in
(`ArabicWritingTests`). Of the 78,050 hadiths on the Hadith tab, 37,041 had a space before a sign and 40 still do (34 of them
beside a stray Latin letter in ad-Darimi), and none loses a letter. With the 268 duas of Hisn al-Muslim, 76,251 texts had a
round sukoon and 25 still do; 12,580 had a آ and 153 still have a madd over an alif, which is the true madd sign or the ءَآ of
ءَآللَّهِ. A hadith takes about 20 microseconds, the longest 13 milliseconds.

The vowels were checked the same way that afternoon: 62,501 words in 24,372 hadiths and 8,759 in the articles, duas and
explanations change, none loses or gains a letter or a mark, and the readings come out as they went in. The other slips the
same evening: 35,101 hadiths and 2,047 other texts change (and 10,830 and 1,032 for the yaa), no other letter does, and no ayah.

**The faces needed signs too.** The Uthmani face had no full stop, no colon and no « », and the Indopak face held brackets
and dashes that drew nothing. `Scripts/prose_signs.py` has them: `build_uthmani_prose_font.py` puts them into the face with
dots, and run by itself after that it fills Indopak's. Indopak's ١ to ٩ drew nothing either, and now have the face's own
numerals, the ۱ to ۹ its mushafs print. The reader never needed them: an ayah's number is always set in the Hafs face.
`patch_crowded_marks.py` measures every word as `ArabicWriting` writes it (`written_words.swift` asks the app's own code).
Order after a change to these rules: `patch_crowded_marks.py`, `build_uthmani_prose_font.py`, then `build_uthmani_apart_fonts.py`.

## 7. The same yaa in the searches (2026-12-25)

Every search fold makes a ى an alif, so that هدى and هدا meet. For a yaa typed without its dots that was wrong: شَىْءٍ stood in
the hadith index as شا, and رَضِىَ as رضا. A search for رضي الله found 5,103 hadiths and missed 5,821; now it finds 10,924. شيء went
from 15,377 to 16,519, and الهدي from 133 to 263.

- **The rule is written twice**: `ArabicWriting.isYaa` (the page, the highlights, Exact Letters, the articles and the
  explanations) and `HadithFold.dottingYaas` (the packs and the hadith search), because the packs are built with
  HadithFold.swift alone. `DotlessYaaTests` holds the two together over whole books. The Python copy is
  `Scripts/dotless_yaa.py`. It never fires in the text of any of the twenty readings.
- **One character for one, of the same size**, so no position in a text or in an index moves.
- **Typed without its dots** a word may be meant either way: رضى looks for رضا and رضي (`ArabicWriting.yaaSpellings`). The words
  that only ever end in an alif (على, صلى, موسى) are read one way, so على does not bring up every ʿAlī.
- **After any change to HadithFold.swift** run `Scripts/refold_hadith_packs.py`: it folds every pack again with that very
  file, renews the fingerprint the app checks, and stamps the typo list and the AI search's vectors, which name the packs'
  sizes. Then `build_hadith_search_parts.py`, `build_hadith_lexicon.py` and `verify_tilawa_packs.py`. HadithFold.swift is
  a copy: the original is in Hadith-JSON-Engine/tools/pack, with `tools/fold.py` and the fingerprint in
  `conformance/vectors.json` beside it.
- The same run set right the search text of 47 chapter names that had been corrected on the page and not in the index
  (بدء الوحي, المغازي, the chapters of ash-Shamāʾil that begin ما جاء في).

## 8. The tafsirs and the surah introductions (2026-12-25)

Three Arabic editions and two English ones quote the Quran in ordinary Arabic, and the English Ibn Kathir in the letters of an
old font (السَّمَـوَتِ, يأَيُّهَا). The page also drew their Arabic as it was typed, when the hadiths already followed Tashkeel and Marks.

**The packs.** `python3 Scripts/tafsir_quran_words.py [--check | --report folder] [slug ...]` puts the mushaf's own words in place
of a quoted ayah. Run it after a new pack is built. It never writes a word that is not already in the app's Hafs text, and only
when **every** word of the quote agrees with it: the letters, the alifs, the hamzas, and each vowel the book has typed.

| Edition | How it marks an ayah | Quotes | Respelled |
| --- | --- | --- | --- |
| Ibn Kathir (Arabic) | ﴿ ﴾ | 26,686 | 25,679 |
| al-Tabari | ﴿ ﴾ | 49,979 | 44,847 |
| as-Saadi | { } | 17,240 | 14,704 |
| Ibn Kathir (English) | a run of Arabic, not in « » | 22,307 | 19,766 |
| Maarif ul-Quran | the same | 7,687 | 5,248 |
| Surah introductions (Ibn Ashur, `surahinfos.qpk`) | ﴿ ﴾ or { } | 639 | 512 |
| Hadith Encyclopedia (`HadeethEnc.henc`) | { }, ( ), « » or quotation marks | 693 | 673 |

- **Another reading is not Hafs misspelled.** Where the ten differ (`QiraatVariants`), or the words around the quote speak of a
  reading, the quote has to carry the vowels that decide. ﴿مَلِك يَوْمِ الدِّينِ﴾ stays as Ibn Kathir's page has it.
- The passage's own ayahs are tried first. Elsewhere all the places that match have to be spelled alike.
- A run in an English edition needs three words, or a line of its own and a place in the passage's own ayahs.
- What is left is another reading, a slip of the edition, a hadith, Urdu (Maarif), or the scholar's own words. It is not guessed at.
- Tazkirul Quran quotes no Arabic.
- An editor's note in the middle of an ayah (`[[ ]]`) is lifted out before the words are matched, and put back after the same word.
- **The Hadith Encyclopedia** (2026-12-26, permission to edit it given to Abu). It has 471 ayahs in { } and 205 more in ( ) or quotation
  marks, which it uses for hadiths too: those count only where the words before them say it is the Quran, or no hadith has them
  (`HENC_AYAH`, `HENC_SAID`). A quote that is matched is written in ﴿ ﴾. Its own slips in an ayah are listed by hand (`HENC_PLACES`).
  The hadiths themselves are never touched. After `Scripts/build_hadeethenc_pack.py`, run `Scripts/tafsir_quran_words.py hadeethenc`.

**The page.** `TafsirMarkdownBlock.written` draws the rest with `ArabicWriting`, and shows no marks when Tashkeel is off.
`ArabicPassage` sets a quoted ayah whole in the mushaf's face and the prose in the reader's. It used to take each word with a
Quranic sign for the Quran's, which would now set one sentence in two faces. The mushaf's face has no ﴿ ﴾, so the brackets take the
reader's face where it has them (IndoPak, Kufi) and the face with dots elsewhere; left alone, one of a pair could be another shape.
A quoted ayah is in the accent color, brackets and all (`.quotedAyah`), until something is searched for: the color is then for what
the search found. as-Saadi's { } are drawn as ﴿ ﴾. The Hadith Encyclopedia's explanation, lessons and sources are drawn the same way
(`ArabicPassageText`), at the hadith's font and size.

**The find bar.** `ArabicFind` finds a word typed the everyday way in either spelling: الصلاة finds ٱلصَّلَوٰةَ, يا أيها finds يَٰٓأَيُّهَا,
الليل finds ٱلَّيۡلِ, and رضي finds رَضِىَ. The longest page (84,000 characters) takes about 3 milliseconds.

**Checked:** the writer read all 151,588 paragraphs of the Arabic editions: no letter changes, and the 34,505 respelled ayahs it
met come out as they went in, but for a space before the closing bracket. `TafsirArabicTests` holds the find, the other readings
and the faces. `patch_crowded_marks.py` shapes the tafsirs' words too (350,000 more), which found about 40 rare ones to clear in
Uthmani (وَكَأِيِّن), and fewer in the others (مرئيٍّ in IndoPak, التَّبتُّل in Hijazi).
