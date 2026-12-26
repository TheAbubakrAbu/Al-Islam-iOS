# Qiraat Sources Audit (2026-09-12)

What the three qiraat sources hold, how they were checked against each other, and what came of it.
The three: this app's own corpus, Tilawa's qiraat work (Jamil Hammoudeh, shared both ways), and the
Quran.com qiraat matrix (Quran Foundation), kept at `Quran-Tajweed-Engine/sources/Qiraat/quran-com-qiraat.json.xz`.

## 1. Who has what

| Layer | Al-Islam | Tilawa | Quran.com matrix |
|---|---|---|---|
| Riwayah texts | 20: Hafs + 7 KFGQPC-verified + 12 beta (Islamweb extraction) | 8: Hafs + 5 official KFGQPC v2.x + Bazzi/Qunbul copied from this app; the 12 beta only feed its examples | none (word forms only) |
| Printed mushafs | 20 facsimiles, per-riwayah page and line tables | KFGQPC page and line data for its 5 | none |
| Who reads what | the matrix pack (1,409 ayahs, 1,634 junctures, 3,503 readings) | none | the source of it |
| Meanings and notes | from the matrix | none | yes |
| Where a riwayah differs | place index for all 19 non-Hafs riwayat, word- and letter-level | word-level index for its 7 | none |
| Hear both readings | 4 riwayat (Tilawa's table) | 4 riwayat | none |
| Worked examples per narrator | added today (see section 5) | 20 per rawi for 18 rawis, with up to 2 clips | none |
| Ayah alignment across counts | runtime count walk + content check | build-time DP table, verified | n/a |
| Narrator and imam profiles | written for this app | ported from this app | ten short reader bios |
| Statistics against Hafs | yes (Riwayah Statistics) | none | none |

Tilawa's qiraat features are otherwise a subset of ours. The one thing it shows that we did not was the
per-narrator "where he differs" list; that is now on every narrator page here, computed from our own texts.

## 2. The Quran.com matrix: what the builder keeps and what it does not

Every field that carries information is already in `QiraatVariants.json.xz`: the word, its category
code, the segments, each reading's text, transliteration, English, explanation, and the reader and
transmitter cells. Fields checked and found empty or redundant across all 1,409 records: `combinedTranslation`
(identical to `commentary` everywhere), `crossVerse` (always false), `verseRange` (always equals `verseKey`),
`translations[]` and `explanations[]` (never differ from the singular fields), `grammaticalForm`, `rootLetters`,
`textImlaei` (always null), `color` (the source's own row tint). Ten reader bios exist; the app's profiles are
written for it, so they are not used.

### The category code, decoded

The source publishes `category` without a legend. The matrix itself fixes it:

| Code | Junctures | Readings render differently in English |
|---|---:|---|
| A | 630 | 630 of 630 |
| B | 900 | 36 of 900 (the rest render alike) |
| AM | 41 | 41 of 41 |
| BM | 43 | 1 of 43 |
| none | 20 | 0 of 20 |

So A marks a difference of sense, B a difference of form or pronunciation only, and the M suffix marks a word
the early codices themselves spell differently (the commentary at those junctures says so: 63 to 93 percent
mention the codices, against 4 to 6 percent elsewhere). The app now shows this as a caption on each juncture
("Differs in sense", "Same sense, another form", "The early codices spell it differently").

### Attribution errors in the matrix

Method: at every juncture whose readings differ in skeleton, and which Hafs's own text passes (507 of 647), each
transmitter's own text was checked for the form the matrix gives him. The verified KFGQPC texts agree with the
matrix at 96 to 97 percent of junctures; what remains is mostly orthography (hamzah seats, dagger alef, a small
seen over the sad for Qunbul's and Ruways's سراط). Eight sites survive every check and are matrix errors:

| Ayah | Matrix says | Texts and the classical record say |
|---|---|---|
| 18:86 حَمِئَةٍ / حَامِيَةٍ | lists swapped | حَمِئَةٍ: Nafi, Ibn Kathir, Abu Amr, Hafs, Yaqub; حَامِيَةٍ: Ibn Amir, Hamzah, al-Kisai, Shubah, Abu Jafar, Khalaf |
| 12:109 تَعْقِلُونَ / يَعْقِلُونَ | Nafi, Ibn Amir on the ya; Hamzah, al-Kisai, Khalaf on the ta | ta: Nafi, Ibn Amir, Asim, Abu Jafar, Yaqub; ya: Ibn Kathir, Abu Amr, Hamzah, al-Kisai, Khalaf (KFGQPC Warsh and Qalun print تعقلون) |
| 31:30 يَدْعُونَ / تَدْعُونَ | Ibn Kathir and Abu Amr swapped | ta: Nafi, Ibn Kathir, Ibn Amir, Shubah, Abu Jafar; ya: the rest (the matrix's own 22:62 has it right) |
| 36:70 لِيُنذِرَ / لِتُنذِرَ | لتنذر for eight imams | لتنذر: Nafi, Ibn Amir, Abu Jafar, Yaqub only (KFGQPC Bazzi, Qunbul, Duri, Susi print لينذر) |
| 30:39 لِيَرْبُوَ / لِتُرْبُوا | Ibn Amir and Yaqub swapped | لتربوا: Nafi, Abu Jafar, Yaqub |
| 57:15 لَا يُؤْخَذُ / لَا تُؤْخَذُ | ta for Abu Jafar alone | ta: Ibn Amir, Abu Jafar, Yaqub |
| 4:162 سَنُؤْتِيهِمْ / سَيُؤْتِيهِمْ | Khalaf on the nun | Khalaf follows Hamzah; the printed Islamweb Khalaf mushaf marks the ya as its reading |
| 46:12 and 48:10 | Ibn Kathir and Yaqub listed whole | al-Bazzi alone reads لِتُنذِرَ at 46:12; Ruways reads فَسَنُؤْتِيهِ and Rawh فَسَيُؤْتِيهِ at 48:10 (the matrix has them the other way round) |

The first seven are reader-level and fit the builder's `VARIANT_READER_ERRATA` table as it stands; the last two
need transmitter cells, which that table cannot yet express. The ready-to-paste block was prepared with this
audit; applying it means editing `Scripts/build_qiraat_variants.py`, rebuilding the pack, and re-running
`Scripts/verify_qul_packs.py`, which was left for a separate go-ahead.

Two more disagreements are turuq, not errors, and the printed mushafs decide them: the Islamweb Qunbul
mushaf reads تَقُولُونَ at 25:19 where the matrix gives Qunbul يَقُولُونَ, and the Islamweb Shubah mushaf reads
وَتَكُونَ at 10:78 where the matrix gives Shubah وَيَكُونَ (its own note says Shubah has another narration).

## 3. Our texts against KFGQPC v2.x

Tilawa holds the official KFGQPC releases (Warsh v2.1, Qalun v2.1, ad-Duri v2.0, as-Susi v2.0, Shubah v2.0).
Compared with this app's copies ayah by ayah, base letters and the multiset of marks per word, after folding the
two editions' encoding conventions (U+06E1 against U+0652, yeh barree, tatweel, zero-width marks):

| Riwayah | Same | Word division only | Marks differ | Letters differ |
|---|---:|---:|---:|---:|
| Warsh | 6,185 | 5 | 22 | 2 (hamzah seat convention) |
| Qalun | 5,964 | 240 | 4 | 6 (hamzah seat convention, and one ۞ missing in v2.1) |
| ad-Duri | 4,999 | 4 | 1,213 (the imalah dot moved codepoint, U+065C to U+06EA, U+06EA to U+06ED) | 1 (hamzah seat) |
| as-Susi | 5,092 | 40 | 1,077 (same codepoint change) | 8 (all word division plus the same marks) |
| Shubah | 6,231 | 3 | 0 | 2 (hamzah seat; v2.0 has a stray ٢٨٦ in 2:286) |

No consonantal difference anywhere. The Duri and Susi "marks" rows are one systematic codepoint change and
mean nothing for the reading. The real list is short and worth taking: v2.1 corrects marks on 22 Warsh words and
4 Qalun words that our copies lack or misplace (in the riwayah's own numbering):

Warsh: 3:60 فَنَجْعَل (missing fatha), 4:19 تَرِثُواْ, 4:76 اُ۬لصَّلَوٰةَ (wasl vowel), 5:59 اُ۬لْكِتَٰبَ, 6:70 مِنْهَآ, 7:153 وَءَامَنُوٓاْ,
8:32 عِندِكَ, 8:55 وَأَغْرَقْنَآ, 9:100 اَ۬لَاعْرَابِ, 10:23 اُ۬لْحَيَوٰةِ, 16:2 اَنذِرُوٓاْ, 18:31 وَحَسُنَتْ, 18:52 أَنَّهُم, 19:88, 20:106
and 34:23 الشَّفَٰعَة (missing shaddah), 27:66 بُرْهَٰنَكُمُ, 33:37 وَاللَّهُ, 33:72 وَأَشْفَقْنَ, 50:2 مُّنذِرٞ, 51:47 بِأَيَيْدٖ, 58:10 وَعَلَى.
Qalun: 9:110 ه۪ارٖ, 33:37 وَاللَّهُ (and v2.1 drops the ۞ there), 34:23 اُ۬لشَّفَٰعَةُ, 51:47 بِأَيَيْدٖ, 58:10 وَعَلَى.

Taking them means editing `Quran-Tajweed-Engine/sources/Qiraat/QiraahWarsh.json` and `QiraahQaloon.json` and
rebuilding everything downstream (`qiraat.qpk`, the solid packs, the tajweed and line packs), so it was not done
here; the word list above is the whole job.

## 4. The beta texts, graded by an independent source

The same cross-check grades the twelve machine-read texts at the farsh level, which no earlier check could:
after the orthographic noise floor is removed they agree with the matrix at 94 to 97 percent, the same band as
the KFGQPC texts, and every one of their "strong" disagreements turned out to be a matrix error (section 2),
not a text error. Ruways and Qunbul read lower (87 percent) only because the print conveys their سراط with a
small seen over the sad, which a skeleton comparison cannot see.

Sites where a beta text disagrees with the matrix and no verified text can arbitrate were taken to the print
where it was quick: Hisham's 23:72 and Khallad's 22:23 and 35:33 are both right (the print marks the rasm's alef
silent, فَخَرَاجُ and وَلُؤْلُؤٍا۠, and the extraction kept the mark). Still to look at: Ruways 2:164 (الرياح), 17:43,
18:89, 4:90 and 53:55, all places where Yaqub's reading sits on the same rasm and only the marks can tell.

## 5. What changed in the app

- Every narrator page in the Qiraat guide gained "WHERE X DIFFERS FROM HAFS": the count of differing ayahs,
  the classical teaching sites first and then the riwayah's own places, each as a Hafs-reads / he-reads pair
  with the reference's meaning where it has one, a same-reciter recording where one exists, a link into the
  Qiraat Explorer at that place, and the walk of a whole surah. Beta narrators show the gate note until beta
  text is unlocked. (`iPhone/Quran/QiraatNarratorDifferences.swift`, iPhone target only.)
- The category caption on every juncture: the ayah actions sheet, the Readings page, and the explorer.
- Credits: the narrator-page examples follow Tilawa's reference screen, and say so.
- DEBUG launch hooks for headless screenshots: `-openQiraatNarrator "<tag>"` and `-scrollToDifferences`.

## 6. Reconciling the matrix with our texts: the review packet (later on 2026-09-12)

The skeleton cross-check of section 2 could only test the 647 junctures whose readings differ in
letters. A second pass now judges all 1,634 junctures for all 20 texts: each word is reduced to what it
sounds like (letters, short and long vowels, tanween, shaddah), with the Uthmani conventions folded in
(dagger alef, silent-letter circles, tashil dots, small letters, the KFGQPC tanween code points, the small
seen over the sad), the transmitter's ayah is found by a monotonic alignment of the whole surah rather
than by word overlap, and the reading closest to the text at the juncture is compared with the reading
the matrix gives him. Every text agrees with the matrix at 98.7 to 99.7 percent of junctures.

What is left is 108 junctures and 391 narrator rows, laid out for review with the printed line of each
narrator's mushaf beside the claim (page from the Madani division, line from the print-line pack,
band from the page's ink profile; 347 of the 391 lines were found exactly, the rest are placed by
proportion and say so):

| Bin | Sites | Rows | Meaning |
|---|---:|---:|---|
| Whole-imam disagreements | 41 | 186 | both narrators of an imam carry the same form against the matrix; where several imams line up it is the matrix's attribution |
| Single-narrator splits | 40 | 117 | one narrator disagrees while the other matches the matrix: a transmitter-level cell the matrix lacks, or a slip in that one text |
| No exact match | 27 | 88 | the text matches none of the listed forms exactly: notation, a merged juncture, or a real slip |

The packet is `~/Downloads/Islam/qiraat-review/index.html` (the crops in `sprites/`, the data in
`items.json`, the scripts in `work/`), also published as a private artifact at
<https://claude.ai/code/artifact/79148be1-3e13-4554-b7c6-c7f0c55eda27>. Verdicts are kept in the
browser and exported as JSON keyed by `surah:ayah|juncture|transmitter id`, which is what the fixes will
be applied from.

What the packet already shows, before the eye check:

- The whole-imam bin is the matrix's error list. Beyond the eight sites of section 2 it holds, among
  others, 24:6 أَرۡبَعُ (Hafs, Hamzah, al-Kisai, Khalaf on the raf'; the matrix has the lists swapped),
  25:62 يَذۡكُرَ (Hamzah and Khalaf only), 25:49 and 43:11 مَيِّتٗا (Abu Jafar alone), 21:35 and 2:281
  تَرۡجِعُونَ (Yaqub, and Abu Amr at 2:281), 36:55 شُغۡلٖ (Nafi, Ibn Kathir, Abu Amr), 47:26 إِسۡرَارَهُمۡ (Hafs,
  Hamzah, al-Kisai, Khalaf), 19:97 لِتَبۡشُرَ (Hamzah alone), 67:11 فَسُحُقٗا (al-Kisai, Abu Jafar), 73:9 رَبِّ,
  3:188 and 3:169 the تحسبن verbs, 22:15 لِيَقۡطَعۡ, 6:83, 7:25, 35:9, 55:35, 57:15, 59:2, 72:5 to 72:13.
- Two text slips are already visible in the crops: Khallad 29:28 (our أِنَّكُمۡ; the print أَئِنَّكُمۡ)
  and Hisham and Ibn Dhakwan 18:18 (our رُعبُا; the print رُعُبٗا). Candidates the print must settle:
  Ibn Wardan and Ibn Jammaz at 106:1, the two Abu Jafar narrators at 11:116, Khallad 24:35,
  Shubah 10:35 (KFGQPC v2.0 reads as we do), the first word of 6:54, Hisham and Ibn Dhakwan at 3:169,
  the Yaqub pair at 7:25, and 19:19 for Nafi, Abu Amr and Yaqub.
- Three matrix records are wrong in their reading text rather than their attribution: 21:96 (its
  فُتِّحَتۡ يَأۡجُوجُ should be فُتِّحَتۡ يَاجُوجُ), 11:68 (two sites merged, with tanween on لِثَمُودَ for seven
  imams where al-Kisai alone has it) and 7:40 (a stray tatweel).
- Transmitter-level cells the matrix lacks, with our texts and the classical record together:
  Qalun بِيُوت (16:68, 16:80) and وَرِيّٗا (19:74), Ibn Dhakwan تَخۡرُجُونَ (30:19) and تَتَّبِعَانِ
  (10:89), al-Bazzi لِتُنذِرَ (46:12), Ruways and Rawh at 48:10.

Corrections to the notes above: the Qunbul and Ruways texts do carry the small seen on all 38 صراط words,
so the 87 percent figure in section 4 was an artefact of the skeleton comparison, not a text gap. Two
data facts learned on the way: the print-line packs (`Lines<Riwayah>`) store packed integers, `value >> 1`
the word offset at which a printed line starts and `value & 1` whether that line is full; and the
per-riwayah `pages` tables in the tajweed packs (exported to the engine as `data/mushaf/pages/*.json`)
drift by an ayah at page edges (the Shubah table puts 2:94 on page 14; the print has it on page 15), while
the Madani page reached through the Hafs alignment, the route the app's PDF page mode takes, is right.

Applying the verdicts is the same Scripts/ job as before: matrix errata into `Scripts/build_qiraat_variants.py`
and the engine's import script, text slips into the riwayah JSONs with the downstream packs rebuilt.

### 6.1 Second pass (2026-09-13): verdicts in the page store, and a random spot check

Abu reviewed the packet in the artifact and reported that our text is right at almost every flagged row,
with a couple of exceptions. The first version kept his verdicts only in the browser (localStorage), so
they could not be read from here. The artifact was republished at the same address with the `db`
capability: on load the page merges its browser copy with the collection `verdicts` (one document per
row, id = the row id with `|` replaced by `~`, fields `id, narrator, kind, key, verdict, note, t`),
uploads anything newer, and saves every later click to both. Opening the link once is enough to
upload what he already marked; `read_db list verdicts` on the artifact reads them back. `Export` still
works as text.

The same republish added a **spot check** section at the top: 30 rows drawn with seed 20260913 from the
1,479 junctures where every text agrees with the matrix (sirat junctures set aside), one row per narrator
other than Hafs and eleven more; 25 are places where the narrator reads against Hafs (our text must
carry the variant), 5 where the narrator reads like Hafs while other imams differ. Each row shows the
narrator's printed line and asks one question, does the print show what our text shows. Built by
`work/spot_check.py` into `spot.json` and `sprites/spot-check.jpg`; `make_html.py` now merges both files.
The spot verdicts use the values `ok`, `differs`, `other`.

### 6.2 Verdicts read back (2026-09-13), and two false-alarm classes

63 verdict documents were in the store when read: 60 disagreement rows over 13 sites and 3 spot rows.
Tally: 55 "print = our text (matrix wrong)", 0 "print = matrix (our text wrong)", 5 "other / unclear"
(the five non-Qalun rows of 19:19), 3 spot rows "ok" (2:10 ad-Duri, 2:249 Idris, 2:280 Qalun). Sites:
12:109 juncture 1 and 18:86 (12 rows each, disagreements in both directions: the matrix has the two
reader groups swapped, and the prints side with our texts each way), 19:97 (6), 21:35 (4), 8:66 (4),
3:49 (4), 19:19 (6: Qalun "text", the other five "other"), and the two-row sites 2:191, 2:281, 3:169,
4:162, 6:83, 7:25.

Two classes of false alarm surfaced while answering Abu's questions on 3:49 and 19:19:

1. **Wrong occurrence.** When the juncture word repeats inside the ayah, the aligner takes the first
   occurrence. 3:49 has أَنِّي twice; the variant (Nafi, Abu Jafar: إِنِّي) is the second one, before
   أَخْلُقُ. Our Qalun, Warsh, Ibn Wardan and Ibn Jammaz texts carry إِنِّيَ there (word 15 of their ayah
   48), the prints show it in pink, the matrix is right, and the four packet rows compared the first
   أَنِّي, which everyone reads alike. Same at 10:35 (يَهْدِي five times; the variant لَا يَهِدِّي is the
   fourth, the packet looked at the first). 26 of the 1,634 junctures have a repeated span; only these
   two are in the packet, and none of the 30 spot rows. Tool fix: prefer the occurrence at which the
   twenty texts differ from one another.

2. **The Madinah dot on an alif seat.** At 19:19 the Warsh, ad-Duri, as-Susi, Ruways and Rawh prints
   show لِاَ۬هَبَ: lam-alif in pink (the page legend reads "الحرف المخالف لحفص"), a fatha, and a filled
   dot on the alif, no hamza. The same dot marks the lightened hamza at 2:6 ءَٰا۬نذَرۡتَهُمۡ in the ad-Duri
   print. The literature writes this reading as a ya (لِيَهَبَ), which is the matrix's spelling; the
   mushaf keeps the rasm alif and marks the change with the dot. Our ad-Duri and as-Susi texts carry the
   print's spelling with the dot (U+06EC); our Warsh, Ruways and Rawh texts carry it without the dot,
   exactly as KFGQPC's own digital Warsh text (Tilawa's copy) does. No text error: the judge scored the
   dotted alif as a hamza (d = 0.3). Qalun's print has a black لِأَهَبَ with the hamza, as do our text
   and KFGQPC's digital Qalun; the matrix's reader-level Nafi cell does not split Qalun, whose
   transmission is recorded with a khilaf here and whose Madinah print takes the hamza. Candidate
   erratum, not applied: 19:19 R0 gains transmitter 3 (Qalun). Other packet rows on the same notation,
   still to be eye-checked: 36:49 Qalun, ad-Duri, as-Susi يَخ۬صِّمُونَ; 7:98 Warsh أَوَاَمِنَ.

Nothing applied; the packet page was left as it is so the spot check in progress is not disturbed. Next,
after the 30 spot rows: repair the locator, teach the judge the dot, rerun the pipeline, republish.

### 6.3 The packet repaired (2026-09-14)

Abu asked for the packet to be repaired before he went on. Three false-alarm classes had been found by
then (6.2); the rebuild found and fixed several more. Nothing in Al-Islam changed: all of this is in
`qiraat-review/work/` (qlib.py, judge.py, build_packet.py, make_html.py; the old outputs are kept in
`work/prev_v1/`). The page at the same link now carries the rebuilt packet.

**Locator.** A repeated word (أَنِّي twice in 3:49, يَهْدِي five times in 10:35) now resolves to the
occurrence at which the twenty texts differ from one another; a segment that carries a context word
(لَّا يَهِدِّىٓ) is narrowed to the reading's own words. Two-word readings (أَنَّهُ…فَأَنَّهُ) are located
part by part on distinct words, the later part may sit in the next ayah (the second half of 8:65 and
8:66 is one khilaf that the source lists under both ayahs, now one row set), and a Hafs ayah that a
print splits in two (18:86, where the six Ibn Kathir, Abu Amr and Abu Jafar texts had been "unlocated")
is searched across the neighbouring own ayah. A window more than three edits from every form is
unlocated rather than shown as nonsense (11:41 had matched ٱثۡنَيۡنِ).

**Judge.** The small waw and small ya of the silah (كُمُۥ, هُۥ, بِهِۦ) are letters in Unicode, not marks,
so every span containing one had cost a point against the source's plain spelling; that alone made most
of the old "neither" section. The KFGQPC alif notation was decoded from a survey of the texts themselves
(every wasl alif in the Qalun, Warsh, ad-Duri, Ruways and Abu Jafar texts carries a dot or a rounded zero
with its start vowel): an initial alif with vowel and dot is wasl and its start vowel is ignored; with a
vowel and no mark it is a hamzat qat' written without its sign (Warsh's naql: قَرۡيَةً اَمَرۡنَا,
قُرَيۡشٍ اِيلَٰفِهِمۡ); with a dot and no vowel, or plain before a vowelled letter, it is a lightened
hamza (Ruways ا۬مۡوَٰلَكُمُ after ٱلسُّفَهَآءَ); a small waw on an alif is a waw (Abu Amr's اۥُقِّتَتۡ). Inside
a word, a vowelled bare alif is a lightened hamza seat spelt ya or hamza by the books (19:19), a dotted
alif without a vowel, or a second alif after a dagger, is a hamza present but lightened (Abu Jafar's
ءَٰا۬ذۡهَبۡتُمۡ at 46:20, Qalun's هَٰا۬نتُمۡ at 3:66), and a dot on a consonant is a shortened vowel
(يَه۬دِّي, يَخ۬صِّمُونَ). The alif wasla and the silent-letter marks (U+0652, which all twenty texts use only
on silent letters, and the zeros) are honoured, so Ibn Amir's لِإِيْلَٰفِ reads لِإِلَٰفِ. On the source
side: لاَ is normalised, a missing shadda is forgiven only where no shadda khilaf is among the forms
(أَئِن for أَئِنَّ, but not لَوَّوۡا against لَوَوۡا), a dropped final vowel is cheap, اللّٰه with a dagger
matches the prints' fatha, U+0622 is a hamza plus madd except before a hamza, before a doubled letter or
at the end of a word, and cheap variants cover the ibdal of Warsh, as-Susi and Abu Jafar (مُومِنٗا,
يَٰلِتۡكُم), Warsh's naql (أَوَاَمِنَ at 7:98) and a wasl spelt as a hamza (إِصۡطَفَى). A two-word juncture
where the text follows one reading on one word and another on the other is a new status, "mixed"
(3:169: Hisham and Ibn Dhakwan carry تَحۡسَبَنَّ with قُتِّلُواْ).

**Numbers.** Over the 32,000 transmitter-junctures: agreements 31,363 to 31,934, ties 694 to 259,
unlocated 160 to 81, "neither" 97 to 6 (plus 16 mixed). Packet: 391 rows over 108 sites to 334 rows
over 93 sites (40 split sites with 101 rows, 43 whole-imam sites with 212 rows, 10 "no exact match"
sites with 21 rows), every row with a crop. 76 old rows left the list (3:49, the five at 19:19, 8:65
and 8:66, 3:66, 4:94, 7:40, 7:113, 10:35, 18:85, 21:96, 36:49, 37:153, 39:64, 43:68, 106:2 and a few
more); 19 rows are new, all real questions: the six at 18:86 (the swap already known), seven at 6:63
where the texts keep the shadda of the second يُنَجِّيكُم (6:64) that the source lightens for Nafi, Ibn
Kathir, Abu Amr and Ibn Dhakwan, Abu Jafar's mixed 106:1-2, Ibn Dhakwan's ءَان at 68:14, and Rawh's
لَوَوۡاْ at 63:5 (the source has Ruways and Rawh the other way round). 6:54 now reads cleanly and
shows the same shape as 12:109: our Nafi and Abu Jafar texts carry أَنَّهُ…فَإِنَّهُ and our Ibn Kathir,
Abu Amr, Hamzah, al-Kisai and Khalaf texts إِنَّهُ…فَإِنَّهُ, which is al-Tabari's account of the Madinan
and Basran readings, so the source's R1 and R2 attributions look swapped. 1,369 agreements sit at a
phonemic distance of one or more (the source's spelling granularity, e.g. Shubah's يِهِدِّيٓ against the
source's يَهِدِّي); they are not in the packet.

**Verdicts.** Of the 63 stored verdicts, 50 attach to rows that still exist (47 "print = our text", 3
spot rows "ok"); the 13 orphans are exactly the false alarms (3:49 four, 19:19 five, 8:66 four). Five
rows whose located span changed were re-keyed so no old verdict answers a new question (10:78, 11:68,
59:2 j1, 73:9, 81:12). The 30 spot rows are untouched.

**Page.** Sections run spot check, single-narrator splits, whole-imam disagreements, no exact match;
"hide reviewed" is on by default and remembered; each site has a button that marks every row "print =
our text" after one look at one print (and one that clears the site); compound rows show both words
and both print lines; the source's readings are set in Scheherazade New (the KFGQPC faces stack the
hamza of لِأَهَبَ oddly and draw a dotless final ya for modern spelling), the Warsh face is used for
Warsh's own text only.

Nothing applied to Al-Islam; Scripts/ untouched; nothing committed.

## 2026-12-16: which word a reading is set on

The source marks each reading's words by number, and 71 entries sat on the wrong word or on none. The builder
now sets a single-word entry on the word Hafs reads there (`stands_at` in `Scripts/build_qiraat_variants.py`),
with one correction by hand (`PLACE_ERRATA`, 3:49), and fails if a correction stops applying. Only positions
changed: no reading and no reader list did. 29 entries that span several ayahs and name no word stay unplaced.

Found on the way and still open, beyond the block below: reader lists that disagree with the printed mushafs at
24:6, 47:26, 25:49, 43:11, 36:55, 59:2, 25:62, 73:9, 21:35, 22:15 and 19:97, and no Hafs among the readers of
25:38, 25:75, 27:93 and 104:9. At 55:35 the table gives وَنُحَاسٍ to Hamzah, al-Kisai, Khalaf and Ibn Amir; the texts
have it for Ibn Kathir, Abu Amr and Rawh. `QiraatNumbersTests` pins the places where the table and the texts disagree.

Slips in the riwayah texts themselves, found the same way and still open (each to be read against its printed mushaf):

- a letter with a shaddah and no vowel: تّخۡرُجُونَ 7:25 (Khalaf, Abu al-Harith, Ishaq, Idris), تّحۡسَبَنَّ 3:178 and 3:180
  (Khallad), جّآءَهُمۡ 44:13 (Abu al-Harith, ad-Duri al-Kisai), جّآءَتۡ 7:43 (Khallad, Ishaq, Idris), لّيُبَطِّيَنَّ 4:71 (Ibn
  Wardan, Ibn Jammaz), تَوَلّىٰ 88:23 (Ishaq, Idris), حَظّ 28:79 and 41:34 (both of Abu Jafar), ٱلضّأۡنِ 6:143 (eight riwayat)
- a tanween lost at 2:246, 24:40, 75:37, 3:146 and 43:6; كُلَّۢا split in two at 7:46 (Khalaf)
- 106:1 لِإِيلَٰفِ spelled as Hafs has it for Ibn Amir (لِإِلَٰفِ) and Abu Jafar (لِيلَٰفِ)
- 75:1 and 10:16 for Ibn Kathir's two; and 11:116, 55:74 and 10:78, where the texts write one way and the table lists two

## 2026-12-23: the lists corrected, and what is left

Abu: "im assuming the differences aren't from the app and are from Quran.com? Why not work backwards to make
sure everything else is also good?" The table was compared with all twenty texts again, and each flagged place was
read on the printed lines (one narrator for each imam, 81 lines, with the ones settled in September).

**Applied.** 62 places, in `VARIANT_READER_ERRATA` of `Scripts/build_qiraat_variants.py`, whole attributions with
narrators. The appendix below is superseded: its seven whole-imam lines and 46:12 are in the table now; its 48:10
line is not (see below). Eight more places had left somebody out: nobody was named for Hafs at 25:38, 25:75, 27:93
and 104:9, for Qalun at 2:189 and 29:41, for Hamzah and Khalaf al-Ashir at 5:107, or for Ibn Kathir's two at 7:44.
The builder now stops if any place does not name each of the twenty once.
`python3 Scripts/build_qiraat_variants.py --readers` sets only these lists on the table as it stands; a full build
from the source would undo the transliteration pass over its notes.

**What moved.** Flagged places went from 90 to 36, and agreement from 98.6 to 99.3 percent up to 99.6 to 100. The
Explorer's index reads the table too, so it was exported again: 122 entries at 38 ayahs had been filed as a
letter's difference, and 1,763 ayahs now hold a real difference (it was 1,754). The Quran-Tajweed-Engine copies
(`data/qiraat-variants.json`, `data/qiraat-places.json` and its import script) still have the old lists.

**Left alone, because the print and the books of the ten do not say the same, or two routes are both sound:**
48:10 (the print of Ruways has the nun, the table the ya), 30:11 (the print of Rawh has the ta, the table the ya),
7:58 (the print of Ibn Jammaz has نَكِدٗا), 10:71, 10:78, 17:43, 19:19, 19:66, 25:19, 55:56, 55:74, 80:25, 8:59, 9:19,
3:188, 4:11, 4:12, 6:63, 6:64, 7:123, 7:85, 11:68, 27:25, 38:33, 43:19, 37:16, 3:169, 4:154.

**Slips in our own texts.** This pass listed 186 words of the twelve newer texts with a lost or shifted mark, and
a few different readings (31:13, 31:16 and 31:17 for Ishaq and Idris, 18:18 for Ibn Amir's two). They were corrected
later the same day, with many more: see the next section. What it left open is listed there.

## 2026-12-23, later: the twelve newer texts corrected against the printed page

Abu: "check the qiraat stuff could be good to find problems and fix stuff even more." The twelve newer texts
(`Resources/Data/Quran/Qiraah*.json.deflate`, the ones still marked beta) were read against their printed volumes
again, this time by the shapes the page draws and not by the letters the extraction made of them.

**Applied: 2,063 words.** The list is `Scripts/riwayah_errata.json`: one row a word, with the surah, the text's
OWN ayah number, the word's place in the ayah, the word as it was, the word as it should be, and why.
`python3 Scripts/patch_riwayah_errata.py` applies it (`--dry-run` lists, `--check` confirms), stops before writing
anything if a word is neither the old form nor the new one, and rebuilds `qiraah.solidpack`, the file the app reads.

| Riwayah | Words |
|---|---|
| Hisham | 72 |
| Ibn Dhakwan | 72 |
| Khalaf | 104 |
| Khallad | 68 |
| ad-Duri (al-Kisai) | 88 |
| Abu al-Harith | 92 |
| Ibn Wardan | 203 |
| Ibn Jammaz | 204 |
| Ruways | 565 |
| Rawh | 469 |
| Ishaq | 63 |
| Idris | 63 |

**What they were.**

| Kind | Words | Example |
|---|---|---|
| A shaddah lost | 757 | لِلَّهِ after a joined word → لِّلَّهِ; إِلَا → إِلَّا (Yaqub's two, 369 of them); تَكُونَنَ → تَكُونَنَّ |
| A hamza's long a written short | 409 | ٱلۡأَخِرَةِ → ٱلۡأٓخِرَةِ (Yaqub's two, 404 of them) |
| The dot of a softened hamza lost | 294 | إِسۡرَآيلَ → إِسۡرَآ۟يلَ (Abu Jafar's two, 43 places each); see below |
| A vowel, a sukun, a tanween or a small alef lost or on the wrong letter | 271 | وَتَفۡرِيقا → وَتَفۡرِيقَۢا |
| A shaddah that is not on the page | 123 | لِّأُنذِرَكُم → لِأُنذِرَكُم |
| A shaddah without its vowel | 74 | لِنَبِيّ → لِنَبِيّٖ |
| Other marks on the wrong letter or word | 91 | |
| An imalah dot lost | 18 | |
| Stray or lost letters | 18 | كامَا → كَمَا; اَ۬لرَّسُولَالۡإِ → اَ۬لرَّسُولَاْ |
| A different reading | 8 | يَٰبُنَيَّ → يَٰبُنَيِّ (Ishaq and Idris, 31:13, 31:16, 31:17); رُعبُا → رُعُبٗا (Ibn Amir's two, their 18:17) |

**How each was made certain.** The engine's extraction pipeline
(`Quran-Tajweed-Engine/sources/Qiraat/_staging-riwayat/`, read only) keeps every glyph of every printed word. The
shaddah is one fixed outline in all three font families, so counting it in a word settles every shaddah row: of the
935 rows that change a count, 873 agree with the page outright and the other 62 are explained (labelled print
slips; Abu Jafar's لِّلهِ, where the page also draws the article's shaddah that the digital convention leaves bare;
a stray glyph at 55:19). After the list was applied the whole of each text was swept the same way. Words still
disagreeing with the page: Hisham 0, Ibn Dhakwan 0, Khalaf 5, Khallad 7, ad-Duri (al-Kisai) 7, Abu al-Harith 20,
Ruways 9, Rawh 9, Ishaq 3, Idris 3, every one a known artefact (كَلَّا drawn with a doubled outline; pages set with
the other family's glyph numbers: Abu al-Harith 4:7 to 4:11 and 9:14 to 9:20, ad-Duri 89:27 to 90:18) or a labelled
print slip. Abu Jafar's two show about 2,394 each, all convention (the article's lam left bare, the shaddah on a
ya or waw after a nun). Abu al-Harith was also compared word by word with ad-Duri, and Khalaf with Khallad on
20:125 to 20:135: only true differences are left.

**The softened hamza.** The page marks a hamza read softly (tashil) with a dot and no hamza sign; the extraction
kept the letter and lost the dot. The glyphs were drawn one by one to learn which is which:

| Glyph | What it draws | Written as |
|---|---|---|
| `Hamd2#116`, madani `Hamd2#3` | alif, dot below | ا۪ |
| `Hamd2#127` | alif, dot below, kasra | اِ۪ |
| `Hamd2#10` | alif, dot above, fatha | اَ۬ |
| `Hamd2#4` | the tooth of a ya, dot below (for ئِ) | ى۪ |
| `Hamd2#6` (basri), `Hamd2#84` (madani) | waw, dot above | و۬ |
| `Hamd2#8`, `Hamd2#9`, `MSH-Quraan1#40` | alif, dot above | ا۬ |
| `Hamd2#7` | a dot alone on the line, after a long alif | آ۟ as the verified هَٰؤُلَآ۟ |
| madani `Hamd2#76` | hamza, small alif, dotted alif | ءَٰا۬ |

Ruways gained 30 ا۪, 23 اِ۪, 25 اَ۬, 13 ى۪, ءَا۬عۡجَمِيّٞ at 41:44 and أَو۬نَبِّئُكُم at 3:15. Ibn Wardan and Ibn Jammaz each gained
11 ا۪, 2 اِ۪, 24 اَ۬, 13 ى۪ (أَٰى۪مَّةٗ), 3 ا۬ where a circle stood (4:5, 23:44, 40:78), 5 lone dots (هَٰا۬نتُمُۥ four times,
ا۬حَدٞ at 4:43), ا۬حَدٞ at 5:6, ءَٰا۬يْن at 36:19 and the 43 إِسۡرَآ۟يلَ (at 7:137 the dot had been read as an alif). Every
row but Israel and Abu Jafar's 6:19 is spelled as a verified text spells the same place, Qunbul mostly. The app
already reads these signs: `QiraatLetterTable.swift` takes a dot after a hamza with a vowel, or after a long alif
that does not open a word, as a softened hamza, and `WaslSigns.swift` takes a bare alif with a vowel and a dot as a
joined start.

**Print slips: 48 rows.** A reason ending "(print slip: the page itself sets this word wrong)" marks a word the
volume sets wrong. It was corrected only where three things agree: the narrator's partner under the same imam, the
same word elsewhere in the same text, and the family's verified text.

**True readings kept out of the list**, so nobody "corrects" them later: تَلُوٓاْ 4:135; the ٱلرِّيحِ family; ٱلۡأَوَّلِينَ 5:107;
عَٰلِيهِمۡ 76:21; Hamzah's joined 37:1 to 37:3 and 51:1; Abu Jafar's light ya; Ruways at 47:31; أَلَا يَسۡجُدُواْ 27:25, light
for al-Kisai's two, Abu Jafar's two and Ruways; Yaqub's إِلَا أَن at 9:110; ءَامَنتُمۡ as a statement for Ruways at 7:123,
20:71 and 26:49; and Abu Jafar joins the plural meem (مُۥ), so no shaddah follows it (26:173, 40:67).

**Left as printed, with a doubt noted.** Ruways and Rawh 33:10: the page ends ٱلظُّنُونَا with the stop-only sign, the
same glyph (`HQPB5#50`) as on all 44 أَنَا۠, while the books say Yaqub never reads that alif. 33:66 and 33:67, which
held stray letters, were set to اْ as Abu Amr's verified text has them. Ruways 18:102 إِنَّا (a full hamza where the
rule says softened). Ibn Wardan and Ibn Jammaz 24:45 ا۪نَّ and 24:46 ا۪لَىٰ (no kasra glyph). Ruways 21:99 and 26:4,
اَ۬ where Qunbul writes اَ۟. Ibn Wardan and Ibn Jammaz 3:15 أَٰوۡ۟, as the verified Qalun.

**Still open, not changed.** (All three groups were taken up on 2026-12-24: see the next section.)

- Words split or glued, which change an ayah's word count, and the printed-line tables (`Lines*.json.deflate`)
  and the pinned print flags are keyed by word: Khalaf 7:46 كُ لَّۢا, 2:224 وَ تُصۡلِحُواْ, 39:69 وَجِاْيٓءَ; Abu al-Harith 81:24
  بِضظَ نِينٖ; Rawh 2:114 لَهُمۡفِي and his 36:27 جُندٖمِن; Abu Jafar 20:133 and 72:16 وَأَنلَّوِ; Hisham 43:68; Hisham and Ibn
  Dhakwan 3:188 لَايَحۡسَبَنَّ. `Scripts/fix_beta_spaces.py` is the tool that re-keys the flags when a space goes in.
- A reading or a mark still to settle: Abu Jafar 106:1 (print لِيلَٰفِ without the hamza, ours لِإِيلَٰفِ), 67:27 سۡيٓـَٔتۡ,
  33:51 and 70:13 تُـُوِي; Yaqub 31:13, 12:21, 12:11; Khallad's clear noon at 8:48, 33:10 and 46:29, and his 12:24; Ibn
  Dhakwan 7:43 and 38:23.
- The seven older texts were not part of this pass: Qunbul 10:16 (print وَلَأَدۡرَىٰكُمُۥ, ours وَلَا أَدۡرَىٰكُمُۥ) and 13:33, 13:34;
  Warsh 3:60 فنَجۡعَل, 18:52 أَنَّهم, 27:66 بُرهَٰنَكُمُۥٓ, 43:58 جَدَلاَ; ad-Duri 43:78; Qalun and Warsh 14:5.

**What follows the texts.** `WaslSigns.json.xz` and `UnitTests/WaslSignSamples.swift` were made again with the
engine's `scripts/al-islam/build_wasl_signs.py --app`: one code changed (Ruways and Rawh 33:4 اُ۬لَّٰٓيِٕ is now seen as
a joined start), and every softened hamza keeps its "no start here" code. The Explorer's index
(`QiraatPlaces.json.xz`) was exported again. It compares readings, not every mark, so only 62 of its entries
moved: 32,351 ayah places (it was 32,360), and 1,750 ayahs with a real difference (it was 1,763). Fifteen entries
went, all slips that had looked like a reading (Ruways 2:114, Abu al-Harith, Ishaq and Idris 5:68, Ibn Amir's two
98:5); six came (Ishaq and Idris 31:13, 31:16, 31:17); and in Ruways thirteen softened hamzas that had been filed
as a letter's difference are now filed as the reading the table lists (21:73, 28:5, 36:19 and others). Not
touched, because no row joins or splits a word: `lines.solidpack`, `Scripts/tajweed-extraction/print-flags.json`,
`QiraatVariants.json.xz`, and `tajweed.solidpack`. (That last one was wrong: `tajweed.solidpack` holds the colour
tables of all nineteen texts, and 19 ayahs of it were left stale by this pass. The next section rebuilt them.)

**Two cautions.** The engine's pipeline still holds the texts as extracted, so emitting the twelve from it again
would undo every row: run `patch_riwayah_errata.py` after any such emit (`--check` says whether it is needed). And
the patch script rebuilds the qiraah pack alone, on purpose: on the day of this pass the loose
`Tajweed*.json.deflate` files were newer than the committed `tajweed.solidpack` (their legends' Arabic rule names
had gained their vowels on 2026-12-22), so `build_solidpacks.py` run whole changed that pack too. The
transliteration work rebuilt `tajweed.solidpack` from the loose files the same night, and its script now remakes
the pack whenever it changes a legend.

## 2026-12-24: split and joined words, the open marks, and the seven older texts

Abu: "yes go very careful and try to fix it. Take as long as u need just lets try fixing it. Compare with what we
have and compare online and look at PDFs and look at Quran.com." This pass took up everything the section above
left open.

**Applied: 84 more words in the twelve (2,147 now), and 25 in the seven older texts**, the first corrections those
seven have had (Warsh 13, Qalun 3, ad-Duri 3, as-Susi 3, Qunbul 2, Shubah 1). `Scripts/riwayah_errata.json` grew two
parts: `boundaries`, the rows that set apart two words the extraction ran together or join the two halves of one
word (applied before an ayah's word rows, so a word row's index is its place after them), and `verified`, the same
two lists for the seven older texts. `Scripts/patch_riwayah_errata.py` now writes all nineteen: the twelve deflates,
`qiraat.qpk` (one block, in the pack's own reading order) and the seven sources in the engine checkout
(`Quran-Tajweed-Engine/sources/Qiraat/Qiraah*.json`), and its `--check` also confirms the pack and those sources
are the same text.

**Words set apart or joined (26 rows in the twelve, 7 in the older texts).**

| Text | Place (the text's own ayah) | Was | Now |
|---|---|---|---|
| Hisham, Ibn Dhakwan | 3:188 | لَايَحۡسَبَنَّ | لَا يَحۡسَبَنَّ |
| Hisham | 43:67 | لَاخَوۡفٌ | لَا خَوۡفٌ |
| Hisham, Ibn Dhakwan | 7:97 | أَوۡأَمِنَ | أَوۡ أَمِنَ |
| Ibn Dhakwan 56:50; Ibn Wardan, Ibn Jammaz 37:17 and 56:51 | | أَوۡءَابَآؤُنَا | أَوۡ ءَابَآؤُنَا |
| Khalaf, ad-Duri (al-Kisai), Abu al-Harith, Ishaq, Idris | 2:224 | وَ تُصۡلِحُواْ | وَتُصۡلِحُواْ |
| Khalaf | 7:46 | كُ لَّۢا | كُلَّۢا |
| ad-Duri (al-Kisai), Abu al-Harith 39:69; Ruways 39:66 | | وَ جِاْيٓءَ | وَجِاْيٓءَ |
| Abu al-Harith | 81:24 | بِضظَ نِينٖ | بِضظَنِينٖ (see the open list) |
| Ibn Wardan, Ibn Jammaz | 20:132 | يَاتِهِمُۥبَيِّنَةُ, تَاتِهِمُۥبَيِّنَةُ | two words |
| Ibn Wardan, Ibn Jammaz | 72:16 | وَأَنلَّوِ | وَأَن لَّوِ |
| Rawh | 2:114 | لَهُمۡفِي | لَهُمۡ فِي |
| Rawh | 36:27 | جُندٖمِن | مِن جُندٖ (the page prints the two in the wrong order) |
| Warsh, ad-Duri, as-Susi 41:50; Shubah 41:51 | | وَنَـَٔابِجَانِبِهِۦ and its like | two words |
| Warsh | 7:97 | أَوَاَمِنَ | أَوَ اَمِنَ |
| Qalun 15:32; as-Susi 12:11 | | مَالَكَ | مَا لَكَ |

**Marks and readings (58 rows in the twelve, 18 in the older texts).**

- Abu Jafar's two: 106:1 لِإِيلَٰفِ → لِاْيلَٰفِ (he reads it without the hamza); 67:27 سۡيٓـَٔتۡ → سِيٓـَٔتۡ; 2:71 فَادَّٰرَأۡتُمُۥ →
  فَادَّٰرَٰتُمُۥ (the page sets a small alif, not a hamza).
- Yaqub's two: the lam of 31:12 and 12:21 takes a kasra; 12:11 تَأۡمَنَّا → تَأۡمَ۬نَّا (the ishmam dot).
- Khallad: وَإِذۡ before ز, ص, ت at 8:48, 33:10 and 46:29 is merged, as Khalaf's text and the books have it; 3:145
  يُرِدۡ ثُوَابَ → يُرِد ثَّوَابَ; 34:37 ٱلۡغُرُفَتِ → ٱلۡغُرۡفَتِ; 17:83 and 2:258, the imalah dot moved to the letter that
  carries it in his other 1,368 imalah words.
- Ibn Dhakwan: the small alif after the first hamza taken off twelve أَءِ words (7:80, 7:112, 12:90, 13:5, 17:49,
  17:98, 23:83, 32:9, 37:16, 37:52, 37:53, 79:10). It marks Hisham's inserted alif, and Ibn Dhakwan does not insert
  one; his page has none. The same on أَٰنَّكَ at 44:49 for al-Kisai's two.
- Khalaf, al-Kisai's two, Ishaq, Idris 47:4: قَتَٰلُواْ → قَٰتَلُواْ (the small alif stood one letter late).
- Thirteen joining waws that had lost their fatha (Hisham 3:47; Khallad 2:271, 8:19, 13:4, 50:40; Abu Jafar's two
  at 2:270, 7:186, 19:35, 23:53) and four in Warsh, one in Qalun.
- Rawh 18:99 دَكٗاۖ → دَكّٗاۖ; Hisham and Ibn Dhakwan 19:45, the madd sign after يَٰ that their other 184 places carry.
- Warsh: 3:60 فَنَجۡعَل, 18:52 أَنَّهُم, 27:66 بُرۡهَٰنَكُمُۥٓ, 43:58 جَدَلاَۢۖ, 8:32 عِندِكَ, 16:2 اَنذِرُوٓاْ, 50:2 مُّنذِرٞ. Qalun 2:70
  اُ۬لۡـَٰٔنَ. ad-Duri 43:78 لَقَد (merged into the next word). Qunbul 10:16 وَلَاْ and 4:135 أُنزِلَ. ad-Duri and as-Susi
  63:10 وَأَكُـۥنَ: the page sets a small waw between the kaf and the nun (he reads وَأَكُونَ). No bundled font has the
  small waw that sits on a join (U+08F3), so it is typed as a kashida carrying U+06E5; with a bare U+06E5 the kaf
  broke.

**How each was made certain.** Every row was looked at as a picture of the printed page, cut out by the text's own
ayah and word (not by the letters the extraction made), beside the same place in the partner narrator's volume.
Then three scans over whole texts, so a fix is never one of a kind: every word that opens أَٰ (Ibn Dhakwan had
exactly the twelve, al-Kisai's two one each, Hisham's 33 are his reading), every مَالَكَ, every one of Khallad's
1,369 imalah words, and every يَٰ before a hamza in Ibn Amir's two. The rows that are a reading and not a lost mark
were also read online, in nquran.com's per-ayah lists and the books it quotes, and against Quran.com's table:
Khallad's merged وَإِذ, Abu Jafar 106:1 and 2:71, Qunbul 10:16, Yaqub 12:11, and the ones that then stayed as they
are (Abu Jafar 33:51 and 70:13, al-Bazzi 10:16 and 75:1). After the words were written, the print's own word counts agreed with
ours in nine more ayahs of the older texts and of Khalaf and Abu al-Harith (`print-lines.json` lists them no
longer), which is the print confirming those spacing rows by itself.

**Print slips: 77 rows now** (48 before). New ones: Rawh 2:114, 36:27 and 18:99; Ruways 39:66 (the alif's circle);
Khallad's three وَإِذ, his 3:145, 34:37 and 2:258; the thirteen bare waws; Hisham and Ibn Dhakwan 19:45. The rule did
not change: the partner narrator, the same word elsewhere in the text, and the family's verified text all agree.

**Left alone on purpose.** Abu Jafar 33:51 وَتُـُوِي and 70:13; Khallad 12:24; al-Bazzi 10:16 and 75:1; Qalun and Warsh
14:5; Qunbul's words with a ya kept for the pause; بَعۡدَمَا, لَّوۡ مَا, مَا لِي, written both ways across the verified
texts with no change of reading.

**Still open.** (All four were taken up later the same day: see the next section.)

- 81:24 for the readers of ظ (al-Bazzi, Qunbul, ad-Duri, as-Susi, al-Kisai's two, Ruways): the texts hold بِضظَنِينٖ,
  the print's ض with a small ظ over it typed as two full letters. No font here has the small ظ, so it draws as two
  letters. Writing بِظَنِينٖ as it is read would change four verified texts by a spelling choice: Abu decides.
- Yaqub's two carry a madd sign on يَٰ before a hamza in 180 places and not in 5. Not touched.
- The verified texts space أَوَ ءَابَآؤُنَا three different ways (Shubah, Warsh, as-Susi). A space only.
- 63:10: in the app's default face the word draws as the page sets it (the kashida joins the nun and carries the
  small waw). Another face may break the join; a face with U+08F3 would need no kashida.

**What follows the texts.** Three tables count an ayah's words, so each was built again, none patched by hand.

- *Printed lines* (`Lines*.json.deflate`, `lines.solidpack`): the engine's
  `sources/Qiraat/_staging-riwayat/pipeline/printlines_build.py`, which reads the app's texts. It now reads the
  `boundaries` rows too: the print's word stream was cut the way the extraction was, so inside a corrected ayah
  each print word is walked through the correction onto its word (`lift_words`) and nothing is placed by
  proportion. Ten line starts in seven ayahs moved by one word (Hisham and Ibn Dhakwan 3:188, Khalaf 7:46, Abu
  Jafar's two 72:16, Ruways 39:66, Rawh 36:27); every other row of all twenty tables is the same.
- *Colours* (`Tajweed*.json.deflate`, `tajweed.solidpack`): `Scripts/build_tajweed_v2.py --write`. Its live path
  is `print_rules`, which lays each volume's own colour layer (the engine's `<slug>.colorlayer.json`) onto the
  shipped text by the surah's word stream; `Scripts/tajweed-extraction/print-flags.json` and
  `Scripts/fix_beta_spaces.py` are not part of a build any more, so no flag needs re-keying. Three things were
  added to it. It keeps the vowel marks the shipped legends carry on their Arabic names (`keep_shipped_vowels`),
  and leaves a pack's bytes alone when nothing in it changed. Where the print and the text cut the same letters
  into a different number of words, the ink follows the letters (`_recut`); paired word for word, the second half
  of such a pair lost its colour. And an inked letter that a correction replaced inks what stands in its place
  (2:71 in Abu Jafar's two). The result against the packs as they were: legends, page tables and khilaf markers
  identical; colours changed in 62 ayahs. 19 of those were stale from the day before (Khalaf 16:96, 24:61, 26:49,
  37:47, 42:16; Khallad 16:96, 33:66; Abu Jafar's two 5:7, 26:48, 27:41, 36:18; Yaqub's two 33:66, 33:67), 15
  follow this pass's words, and 28 are older-text ayahs that regain a colour their print inks and the word-for-word
  pairing had dropped: al-Bazzi 16 (the first ayah of eleven surahs, where his print runs the words together, and
  five more), Warsh 7, Qunbul 3, ad-Duri 27:20, as-Susi 40:26.
- *Wasl signs* (`WaslSigns.json.xz`): the engine's `build_wasl_signs.py --app`. 33 ayahs' code strings changed,
  every one an ayah whose word count changed, plus Qalun 2:70 (اُ۬لۡـَٰٔنَ is a joined start now).
  `UnitTests/WaslSignSamples.swift` came out the same.
- *The Explorer's index* (`QiraatPlaces.json.xz`): exported again from the built app. 32,360 ayah places (it was
  32,351). Four went: Ibn Dhakwan 12:90, 37:52 and 79:10 (his أَءِ words read as Hafs reads them now) and Rawh
  36:28. Thirteen came: 39:69 for al-Kisai's two and Ruways (the ishmam the print inks on the jeem), Abu Jafar's
  two at 106:1, and eight older-text places whose print colour came back (al-Bazzi's قُرَان at 15:1, 36:2, 38:1,
  50:1, 55:2 and 72:1; Warsh 4:165; ad-Duri 27:20). Twenty-eight name other words than before: this pass's ayahs,
  and three kinds that follow the readings table and not the texts. `QiraatVariants.json.xz` was retyped in the
  mushaf's spelling after the last export, and the index asks it which words are another reading, so 2:102 for
  the seven who read وَلَٰكِنِ ٱلشَّيَٰطِينُ, Ruways 47:31 and Abu Amr's two at 57:23 are graded differently now. The index
  is a cache of what the app computes: export it again whenever the texts, the colour packs or that table change
  (`QiraatPlaceTests.testTheBundledPlaceIndexMatchesTheTexts` checks surahs 1, 2, 36 and 112 only).

**Typing.** The same day the orthography pass retyped 80 of the corrected words with the shaddah before its vowel
(`Scripts/patch_riwayah_marks.py`; no letter, vowel or reading changes). The 80 rows of the errata file were
retyped with the same rule first, so `patch_riwayah_errata.py --check` still passes.

## 2026-12-24, later: the rule pass, the Complex's two releases, and signs typed on the wrong letter

Abu, after the section above: "How are there errors in the older non beta ones?? ... do another pass I want it to be
close to 100% as we can do what u think is best." This pass did not read pages first. It asked three other
witnesses where to look, and then read the page at each place they named.

**Applied: 708 more words in the twelve (2,855 now) and 333 more in the seven older texts (358 now).** By text, the
twelve: Ruways 763, Rawh 666, Ibn Jammaz 350, Ibn Wardan 349, Khalaf 121, Abu al-Harith 104, ad-Duri (al-Kisai) 98,
Ibn Dhakwan 90, Khallad 90, Hisham 80, Ishaq 72, Idris 72. The seven: Qalun 137, Warsh 136, as-Susi 51, Qunbul 16,
al-Bazzi 9, ad-Duri 7, Shubah 2. `Scripts/riwayah_errata.json` holds 229 reasons; a reason is named by its place in
that list, so none is ever deleted (197 is kept and says no row uses it).

**Where the rows came from.**

1. *Rule scans.* Every word of all nineteen texts was held to the notation its own text keeps everywhere else: the
   shape of a tanween for the letter after it, a nun or a meem with no vowel, the long-vowel sign before a hamza,
   the vowel a joined alef carries, a pronoun's ha and the plural meem, a letter with no mark at all. A hit is a
   word that breaks a rule the rest of its text keeps hundreds or thousands of times; each kind was then read on
   the page before its rows were written.
2. *The Complex's two releases.* The seven older texts were typed from the King Fahd Complex's old release
   (`warshData_v10`, `QaloonData_v10`, `DooriData_v09`, `SoosiData09`, `ShoubaData08`, `BazziData_v07`,
   `QumbulData_v07`). Its 2.0 and 2.1 release exists for five of them (not al-Bazzi, not Qunbul) and corrects some
   of its own slips. The three were compared word for word with the encodings folded away.
3. *The shaping scan.* The orthography chat drew every distinct word of the nineteen and listed the ones where a
   sign lands on the wrong letter. Each kind was drawn again here, and read on the page, before it was applied.

**The twelve newer texts, by reason (708 rows).**

| Rows | What | Where |
|---|---|---|
| 361 | يَٰ or هَٰ before a hamza carried a long-vowel sign; Yaqub does not lengthen there and the page sets none | Rawh 181, Ruways 180 |
| 154 | a hamza on the line typed onto the letter before it (شَيۡـٔٗا 77 times a text) | Ibn Wardan, Ibn Jammaz |
| 53 | tanween in the wrong one of its two shapes for the letter after it | ten texts, Abu Jafar's two 16 each |
| 32 | the small ya typed with no line under it | Ibn Wardan, Ibn Jammaz |
| 28 | a nun merged into ي or و: the nun takes a sukun and the next letter a shaddah, as the text's other 700 | Ibn Wardan, Ibn Jammaz |
| 19 | a stray long-vowel sign before a hamza in the next word | Ruways 8, Rawh 5, Abu Jafar's two 3 each |
| 18 | the small noon typed with no line under it (12:110, 21:87 or 21:88) | ten texts |
| 12 | a ya under a kasra typed as the dotless letter (letter code only) | one in each |
| 5 | long-vowel sign left off before a hamza in the next word | Khallad, al-Kisai's two, Khalaf al-Ashir's two |
| 3 | imalah dot on the wrong letter | Khalaf, Khallad, Abu al-Harith |
| 23 | thirteen smaller kinds, one or two rows each: a fatha left off مِنَ before a joined alef, the vowel a joined alef carries, a stray fatha on a long alef, the plural meem, the eased hamza's dot, a tanween before ب, مِن دُونِ in Ruways, أُمَّة in Rawh, وَرَبَـَٔتۡ at 22:5 in Abu Jafar's two, and the invisible joiner at 17:7 in Yaqub's two | |

**The seven older texts, by reason (333 rows).**

| Rows | What | Where |
|---|---|---|
| 162 | a hamza on the line typed onto the letter before it: شَيۡـٔٗا 77 times a text, and خَطِيٓـَٔتِي, سِيٓـَٔتۡ, ٱلۡبَرِيٓـَٔةِ twice | Warsh, Qalun |
| 47 | one word set as two: as-Susi's opening أَوَ 42 times, 37:17 in five texts | as-Susi 42 |
| 28 | an invisible direction mark (U+200F) after the word | Warsh, Qalun, 14 each |
| 22 | a resting hamza on a small alef that only the Complex's face draws; spelled as Hafs's and al-Bazzi's texts spell the same word (on the line; on an alef at 7:32) | Qalun |
| 20 | the dotted ya typed where the sound is a long a (letter code only) | Qunbul 8, al-Bazzi 7, Warsh 4, as-Susi 1 |
| 8 | the small ya typed with no line under it | Warsh, Qalun |
| 6 | a sukun on a waw that is written and not read (أُوْلَٰتِ at 65:4 and 65:6; Warsh 35:1 and 48:16) | Warsh 4, Qalun 2 |
| 5 | Qunbul's tanween words typed in their pause form (13:8, 13:12, 13:34, 13:35, 16:96) | Qunbul |
| 5 | a hamza only the Complex's face draws; in the app it showed a ya that is not read (33:4, 58:2, 65:4 twice, 35:43) | Qalun |
| 4 | shaddah left off the letter after the article | Warsh 3, Qalun 1 |
| 4 | the vowel a joined alef carries | Warsh |
| 4 | the small noon typed with no line under it | Warsh, Qalun |
| 18 | thirteen smaller kinds, one or two rows each: قَالۡ for قَالَ at Qalun 17:62, a stray sukun before a merged ra (Qalun 17:80), a stray joining mark (33:37), a silent alef's circle (Warsh 4:19, 7:153), a long-vowel sign (Warsh 6:70, ad-Duri 8:47), al-Bazzi 84:12, as-Susi 14:38, 32:27 and 36:26, a pause sign typed apart from its word or before its last alef, and the invisible joiner at 17:7 in Abu Amr's two | |

**Against the Complex's own files.** 352 of the 358 older-text rows are in the old release exactly as the app had
them (349 matched by program, three that open with the hizb sign read by eye). The other six are the sukun on a
silent waw: the Complex types one sign for a sukun and for a silent letter, and the conversion to the app's marks
read these six as a sukun. Of the 53 rows where a mark was plainly wrong, 2.x makes the same fix in 24, still has
the slip in 16, and 7 are in al-Bazzi and Qunbul, which have no 2.x. Of the 56 spacing rows it agrees in 51. The
198 rows of signs typed on the wrong letter are typed the same way in 2.x: that typing is right in the Complex's
own face, which has shapes for a hamza on the line, a small ya and a small noon, and wrong in every other.

**What the app shows for a silent letter (found by a failing test).** `Ayah.displayArabicText` drops U+0652 from
every text but Hafs's (`withoutSukoon`), so a riwayah text's silent letters draw bare, and search, the Explorer
and the madd finder all read the text without the circle. Three things follow.

- The three rows that only add the circle (Qunbul 10:16, Warsh 4:19 and 7:153) change nothing on screen. They
  change what the Explorer compares.
- This pass first turned the sukun on eight silent ya's into the circle (تِلۡقَآءِي at 10:15, وَإِيتَآءِي at 16:90,
  ءَانَآءِي at 20:128, وَّرَآءِي at 42:48, in Warsh and Qalun). Bare, such a ya reads as a long vowel, and
  `QiraatMaddFinder` counted a badal at 10:15 and 42:51 (1,779 against the 1,777 of
  `QiraatMaddLengths.words`). The eight rows were taken out and the words stand as the Complex typed them.
  Their spelling cannot tell them apart from a ya that is read (وَرَآءِي at 19:5), so `silence()` could not learn
  them.
- The six on a waw stay: a bare waw is how the text's other أُوْلَٰٓئِكَ words draw, and `silence()` knows them by
  their spelling.

Drawing the circle in the riwayah texts, as the page prints it, would touch every قَالُواْ of nineteen texts and is
Abu's call; it is not part of this pass.

**81:24.** The page prints ض with a small ظ over it for the readers of ظ, and the Complex types the two letters one
after the other. This pass first wrote the word as it is read (بِظَنِينٖ, seven rows under reason 197). The same day
the orthography chat taught every bundled face to draw ضظ as the page does (`Scripts/patch_quran_signs.py`,
`Scripts/build_hijazi_font.py`), so the seven rows were taken out and the texts hold the Complex's typing again.
The system face cannot draw it; a Swift step of theirs shows a plain ظ there.

**Decided here, on "do what u think is best".** Each is undone by taking its rows out (see below).

- Qunbul's five pause-form words carry the tanween now, as his other five, al-Bazzi's text and the page do. The
  section above had left them alone.
- Qalun's 22 resting hamzas are spelled as Hafs's and al-Bazzi's texts spell the same words. All 22 were read on
  the page first: 21 on the line, 7:32 on an alef.
- Pause signs that differ between the Complex's two releases were left alone: Qalun 66, Warsh 8, ad-Duri 3,
  as-Susi 3, Shubah 2. Neither release is plainly the slip.

**Left alone on purpose.** Warsh 5:43 and 7:1 (notation) and 23:44; differences of skeleton only; Abu Jafar 33:51,
70:13, 55:20, 3:15 and his ibdal notation (ىۧ at 2:282, 8:32, 26:9, 41:10, 46:3); the spacing of مَا لِي and its
like; al-Bazzi's ta words; a hamza typed as its letter and U+0654 with nothing between (it draws as ئ or أ); the
no-break space inside a token.

**The open list of the section above.** 81:24: settled in the fonts. Yaqub's madd sign on يَٰ: taken off at all 361
places. The spacing of أَوَ: joined, as Hafs's text has it. 63:10 stands as it was.

**What follows the texts.** Built again after each batch, none patched by hand.

- *Printed lines:* two tables changed with the first batch (ad-Duri, as-Susi: the ayahs whose word count
  changed). `printlines_build.py --check` shows none would change after the typing batch.
- *Colours:* `build_tajweed_v2.py --write` three times. 38 ayahs' colours changed with the first batch, 35 with
  the typing batch (fifteen packs), none with the last eight rows and 17:7.
- *Wasl signs:* 48 ayahs' code strings changed, each an ayah whose word count changed, and Qalun 65:4.
  `UnitTests/WaslSignSamples.swift` came out the same.
- *The Explorer's index:* 32,348 ayah places (32,360 before the pass). One came (Qalun 65:4). Thirteen went:
  twelve of Qalun's resting-hamza ayahs and ad-Duri 17:7, which differed from Hafs only in their typing.
  Thirty-seven name other words than before: Warsh 24 (18 ayahs of شَيۡـٔٗا, and six where a word counts as a
  difference of marks, not of letters, now that a letter code or an invisible mark is gone), Qalun 7, Qunbul's
  five and as-Susi 17:7.

**Taking rows out again.** The patch script writes old to new on the texts as they stand; it has no pristine copy
to rebuild from. To undo rows that are applied: run it once with those rows turned round (old and new swapped,
and any boundary row on the same word set aside for that run), then install the file without them and run
`--check`. A word corrected twice keeps both rows, in the order they were made.

**Checks.** `python3 -B Scripts/patch_riwayah_errata.py --check`, `Scripts/patch_riwayah_marks.py --check` and
`Scripts/sukoon.py` all pass. A re-scan of the nineteen finds no hamza, small ya or small noon typed on a finished
letter and no invisible mark inside a word, other than Abu Jafar's ibdal notation. The full unit run on the build
that holds these texts and the new index: 1,900 tests, 8 skipped, 0 failures.

## 2026-12-24, last: the partner pass, and the small circle on a letter that is not read

Abu, after the section above: "O what u think is best I trust u. Do another pass fix more and more". Two things
came of it: 65 more words corrected, and the app now draws the silent circle in the riwayah texts.

**Applied: 45 more words in the twelve (2,900 now) and 20 more in the seven older texts (378 now).** By text, the
twelve: Ruways 764, Rawh 667, Ibn Jammaz 354, Ibn Wardan 352, Khalaf 125, Abu al-Harith 107, Khallad 103, ad-Duri
(al-Kisai) 99, Ibn Dhakwan 95, Hisham 82, Ishaq 76, Idris 76. The seven: Qalun 146, Warsh 145, as-Susi 52,
Qunbul 17, al-Bazzi 9, ad-Duri 7, Shubah 2. `Scripts/riwayah_errata.json` holds 243 reasons (229 to 242 are new).

**Where the rows came from.** The earlier passes held each text to the page and to its own rules. This one held
each text to its partner: the two narrators of one reader agree everywhere the books name no difference, so a word
on which they part, and that the books do not list, is a slip in one of them. Scans, each followed by reading the
printed line of both narrators side by side:

1. every word where the two narrators of a reader differ in a vowel, a shaddah, a dot or a sign;
2. one word typed two ways inside one text (لَولَا beside the text's other لَوۡلَا);
3. two words a narrator merges everywhere, set apart at one place;
4. the last word of every surah, in the texts that join one surah to the next (Hamzah's two, Khalaf al-Ashir's
   two, Warsh);
5. the silent signs of the same word across all twenty texts;
6. the Complex's second release, again, for the seven older texts.

A print slip (the page itself wrong) was corrected only where the partner's page, the same word elsewhere in the
text, and the books or the app's table all agree.

**The twelve newer texts, by reason (45 rows).**

| Rows | What | Where |
|---|---|---|
| 10 | two words set apart that the narrator merges at every other place | Khallad 8:38 and 13:5, Abu al-Harith 63:9, Ishaq and Idris 7:149 |
| 8 | the wrong short vowel, which none of the ten reads | Khalaf 9:56, 10:31, 66:5; Ibn Dhakwan 27:91, 40:9, 57:11, 19:66; Hisham 19:66 |
| 8 | the sukun of the soft waw left off (قَولٗا, لَولَا) | Ibn Wardan and Ibn Jammaz 2:233, 4:76, 29:53; Ruways and Rawh 63:10 |
| 7 | the last word of the surah kept Hafs's tanween where the narrator joins to the next surah | Khallad, Ishaq, Idris 104:9 and 106:4; Khalaf 106:4 |
| 5 | the imalah dot left off | Khallad 2:194, 4:170, 20:60, 79:34; Abu al-Harith 66:1 |
| 2 | the upright sign on an alef Hamzah never reads: the round circle (سَلَٰسِلَاْ, قَوَارِيرَاْ), as the page and as Khalaf's text | Khallad 76:4, 76:15 |
| 2 | the circle of a silent alef left off (تُوَلُّواْ) | Ibn Dhakwan and Hisham 2:176 |
| 1 | a red imalah dot Hamzah does not read in ٱلرُّءۡيَا | Khallad 48:27 |
| 1 | يَطۡمُثۡهُنَّ at 55:56: his page set a kasra at both 55:56 and 55:74, which no route gives | ad-Duri (al-Kisai) |
| 1 | نَكَدٗا at 7:57: his page left Hafs's kasra uncoloured | Ibn Jammaz |

The last two had been left alone by an earlier pass. Two web searches for them found nothing usable; they were
decided from the Shatibiyyah's line and an-Nashr, the partner's page and the app's own table.

**The seven older texts, by reason (20 rows).**

| Rows | What | Where |
|---|---|---|
| 8 | أَي۪مَّةٗ: Nafi softens the second hamza at all five places. The Complex writes that at 9:12 and a full hamza at 21:72, 28:4, 28:41 and 32:24, in both of its releases; the other publisher's page softens all five | Qalun 4, Warsh 4 |
| 8 | a ya that is written and not read held a sukun: تِلۡقَآءِيْ 10:15, وَإِيتَآءِيْ 16:90, ءَانَآءِيْ 20:128, وَّرَآءِيْ 42:48 | Qalun 4, Warsh 4 |
| 1 | a stop form left in the running text (وَاقٖ at 13:38) | Qunbul |
| 1 | a start dot typed on an alef inside the word (24:23) | as-Susi |
| 1 | the circle of a silent alef left off (وَجَزَٰٓؤُاْ at 42:37) | Qalun |
| 1 | a stretching line typed inside إِبۡرَٰهِيمَ (2:123) | Warsh |

The eight silent ya's are the rows the section above took out. The Complex types one sign (U+0652 in its newer
release) for a sukun and for a silent letter, on the lam of تِلۡقَآءِي and on its ya alike, and the conversion to the
app's two marks read the ya's as a sukun. The other publisher's page writes the same words as Hafs's text does
(تِلۡقَآيِٕ). That the ya is not read is not in doubt for any reader. They could come back because of the change
below.

**The small circle is drawn in every riwayah now.** `Ayah.displayArabicText` used to filter U+0652 out of every text
but Hafs's (`withoutSukoon`, added in 4.4.0, when the riwayah texts still typed every sukoon with that code). Since
`Scripts/sukoon.py` (2026-09-16) the code means one thing in all twenty texts: a letter that is written and not
read. Each text holds it 3,982 to 3,993 times, on an alef about 3,720 times, a waw 255, a ya 11 to 15, at the same
places as Hafs's. So Hafs showed كَفَرُواْ with its circle and Warsh showed the same word bare, and where the
circle is the whole reading (Qunbul's وَلَاْ أَدۡرَىٰكُم at 10:16, Ibn Amir's فَخَرۡاْجُ at 23:72) the screen could not
show it. The filter is gone; nothing else changed.

- *Colours.* The riwayah colour packs name a letter by its word and its place among the base letters
  (`baseLo`, `baseHi` in `QiraahTajweed.swift`), so a mark coming back moves nothing. Checked on screen in the list
  and the page reader.
- *The madd finder.* `QiraatMadds.swift` already reads U+0652 as silent. Bare, a silent ya read as a long vowel,
  which is why the eight rows above once made a false badal; with the circle it is dropped as it should be.
- *The comparison sheets* already skip U+0652.
- `String.removingArabicSukoon` in `Globals.swift` is left in place and unused.

To undo it: restore the helper and wrap the riwayah branch's text in it again, and take the eight silent-ya rows
out (they need the circle on screen).

**Looked at and left as they are.** Each was read on the page.

- Ruways 20:32, Khalaf and Khallad at the ends of surahs 47, 88 and 100, Ruways and Rawh 16:128, Rawh 4:139: the
  texts match their own pages.
- Qalun 38:49 and 78:19, Qalun and Warsh 23:44, al-Bazzi and Qunbul 41:28: both Complex releases or the pages
  agree with our texts.
- Abu al-Harith 55:56 and 55:74: damma first, kasra second, a transmitted way; the app's table gives both of
  al-Kisai's narrators a damma at both, a simplification of the table.
- Ruways and Rawh type a joining alef after a prefix bare at about 165 places each and voweled elsewhere.
  (Corrected on 2026-12-25, later: the page draws the joining sign at all of them, bare and voweled alike, and
  the bare ones were 176 and 173. All now carry the fatha; see that section.)
- Still open from before: Khalaf's لَّخَبِيرٞ against Khallad's لَّخَبِيرٌ at 100:11 (each as its own page; closed on
  2026-12-25, later: Khalaf's now follows Khallad's), the pause
  signs the Complex's two releases disagree on, and the list of the sections above.

**What follows the texts.**

- *Printed lines:* `printlines_build.py --check` shows none would change (no word count changed).
- *Colours:* `build_tajweed_v2.py --write` changed six ayahs in three packs (Warsh 2:123; Khallad 2:194, 20:60,
  76:15, 79:34; Abu al-Harith 66:1) and `tajweed.solidpack` was packed again. The eight silent-ya rows changed none.
- *Wasl signs:* built again, the same bytes.
- *The Explorer's index:* 32,348 ayah places, as before. Two came (Ibn Jammaz 7:57, ad-Duri of al-Kisai 55:56) and
  two went (Ibn Dhakwan and Hisham 19:66, now as Hafs). Qunbul 13:38 lost a word and Khallad 76:15 gained one.

**Against the Complex's own files.** All twenty older-text rows are in the old release as the app had them. Its
newer release keeps every one of the nineteen it could have changed (Qunbul has no newer release).

**Checks.** `python3 -B Scripts/patch_riwayah_errata.py --check`, `Scripts/patch_riwayah_marks.py --check` and
`Scripts/sukoon.py` all pass. The unit run on the build that holds these texts, the new index and the circle:
1,922 tests, 7 skipped, 2 failures, both in `IslamSearchFilterTests` (the dua search another chat was editing
while the run was going); the same two pass on a build made after that edit (18 tests of that file, 0 failures).
Every Qiraat, Tajweed, wasl and riwayah-page suite passed. Always run the unit tests with
`-only-testing:UnitTests`: this run was started without it and also ran the 90 screen tests, whose random-tap
walk left the simulator's copy of the app in Arabic (put back with one launch of `-seedClear AppleLanguages`).

## 2026-12-25: every printed glyph counted against every word, and Hafs

Abu, after the section above: "Keep going do what is best try to match the pdf check even hafs make no mistakes".
This pass read all twenty printed volumes glyph by glyph, Hafs included.

**Applied: 201 more rows in the twelve (3,101 corrections now, rows and word boundaries together); none in the
seven older texts (378 still) and none in Hafs.** By text, the twelve: Ruways 803, Rawh 700, Ibn Jammaz 407,
Ibn Wardan 405, Khalaf 126, Abu al-Harith 109, Khallad 105, ad-Duri (al-Kisai) 101, Ibn Dhakwan 100, Hisham 89,
Ishaq 78, Idris 78. `Scripts/riwayah_errata.json` holds 253 reasons (243 to 252 are new).

**The method (the glyph census).** The volumes are set in fonts whose glyph numbers mean nothing by themselves: a
volume embeds several copies of each font, and the same number is a different shape in another copy. So each
printed glyph is named by the hash of its outline, read from the font copy its page uses (where two copies on one
page share a glyph number, the code the page used says which copy). Each printed word is lined up with the text's
word, and a least-squares fit over the whole volume learns what every outline draws (which letters, vowels and
signs). A word is flagged when its own glyphs do not add up to what the text types there. A habit of the printing
house (the bare laam of الذي in the Madani volumes, a joined alef's vowel) is absorbed by the fit, so only the
irregular places are flagged; a second fit across all twelve volumes finds a sign that one volume types
differently from the rest. Every flagged word was then read on a 600 dpi picture of the page before a row was
written. Coverage: 77,354 to 77,431 of about 77,430 words placed in each of the twelve; the few left over in each
were judged as groups against the printed words in the same gap, and all add up.

**What it found in the twelve.**

1. *Pause signs, 127 rows.* In Ibn Wardan, Ibn Jammaz, Ruways and Rawh every must-stop sign (the small meem,
   U+06D8) and every one of the paired three dots (U+06DB) had been lifted as the ordinary sign (U+06D6): in those
   four volumes the glyphs share a number with it in another copy of the font. 31 places in each of Abu Jafar's
   two texts, 32 in Ruways, 33 in Rawh, the same places the eight other lifted texts and the Complex's ad-Duri
   text already had right. Ruways's page itself left off the second dot of the pair at 2:1 (a print slip; Rawh's
   page and every other volume have it), and the text now has the pair.
2. *Pause signs dropped, 27 rows:* Hisham and Ibn Dhakwan at 2:11 and 70:4, Ibn Dhakwan at 2:12, and eleven
   places in each of Abu Jafar's two texts (one of them a must-stop meem at 6:125).
3. *Letters and vowels, 9 rows:* a stray alef after the tanween of رَقَبَةً (al-Kisai's two, 90:13); the small alef
   of تَرَٰٓءَا lifted as a full one, a shaddah the page does not have on لِيَحۡزُنَ, and a lost yaa in بِأَييَّٰمِ (Abu
   Jafar's two, 26:61, 58:10, 14:7); دُولَةُۢ with its damma (Hisham 59:7, who reads it raised with تَكُونَ).
4. *A joined alef typed without its vowel, 12 rows:* six ٱئۡتِ words in each of Abu Jafar's two texts; the texts'
   nine other such words and Warsh's text have it.
5. *The same signs in the Complex's order, 25 rows (typing only):* عُتُلِّۭ in eight texts, ءَاٰ۬مَنتُم, the small
   seen of ٱلۡمُصَۜيۡطِرُونَ and of Ruways's ٱلصِّۜرَٰطَ, and three single words. Nine of these sit on a word an earlier
   row already corrected; they are second rows on the same word, which the file chains.

**Looked at and left** (the page and the text differ, and the text is right or the difference is notation): the
kasra the texts type for an ishmam, the imalah dot typed without its fatha, a coloured inserted alef where the
text types the small one, يَٰصَٰحِبَيِ (a glyph artefact in every volume), a few words where a page left a vowel or a
hamza sign off (Khallad 12:47, Yaqub 2:230 and 2:272), the Complex's بِضظَنِينٖ at 81:24, and the open and closed
shapes of a tanween where page and rule differ.

**The seven older texts and Hafs.** These come typed from the King Fahd Complex; the Islamweb volumes are a second
printing house's setting of the same riwayat, so they are a witness, not the source.

- *Hafs.* The app's text is the Complex's own file (`hafsData_v18`) character for character, 6,236 of 6,236
  ayahs. Against the printed Hafs volume every letter and vowel of all 77,430 words agrees (the 21 words the
  aligner could not place were read on the page). Pause signs differ in 256 ayahs: there the printed volume and
  Tanzil agree with each other and the app differs, because the PDF is an older printing and the app has the
  Complex's current text. Left as it is; it is the publisher's own revision.
- *Shubah, Qunbul, ad-Duri, as-Susi.* Every flagged word where the page has a letter or vowel the text lacks, or
  a different one, was read: none is a slip in the text. They are of three kinds: a place where the narrator has
  two transmitted ways and the two houses chose differently (Shubah 6:109, 7:165, 55:24, 97:2; Qunbul's
  بِٱلسُّؤۡقِ), notation (how an eased hamza, an imalah or a merged letter is drawn), and slips of the second house
  (a Hafs vowel left in place, such as وَرُسُلُنَا for Abu Amr's وَرُسۡلُنَا, or a dropped silent alef in لَإِاْلَى).
- *Qalun and Warsh.* About 550 flagged places, nearly all notation (a full alef where the Complex's Madani
  spelling has the small one, the vowels the Complex types on the opening letters). The 31 where a vowel or a
  letter is actually swapped were each checked by rule and against the Complex's own file: all are the text's
  transfer of a hamza's vowel, which the second house's page missed in places. Not every one of the 550 was read
  on a picture.
- *al-Bazzi.* His printed volume has no word spaces the pipeline can read, so it was cut into words by counting
  letters; 6,070 of 6,220 ayahs cut cleanly. Wherever his word equals Qunbul's, Qunbul's volume has already
  checked it; the 15 flagged words where he differs from Qunbul are all the Complex's notation for a dropped
  first hamza or his own readings. Nine words were covered by neither volume and were checked against the
  Complex's file by hand.

**Tables rebuilt:** the tajweed colours (two packs changed, al-Kisai's, from 90:13), the joining signs, the pack
bundles and the Explorer index (one entry changed: Hisham at 59:7 now marks دُولَةُۢ beside تَكُونَ). The
printed-lines table did not change (no word count changed).

**Traps for the next pass.** A surah's banner is set in Hamd2 in most volumes and in HQPB3 in Abu Jafar's and
Yaqub's, where Hamd2 is the one-glyph laam alef of the running text: tell banners apart by volume. A scratch
script named like a Python module (`glob.py`, `bz2.py`) breaks every other script in its folder.

## 2026-12-25, later: notation scans across every boundary, and narrators who stand alone

Abu, after the section above: "Fire keep going". This pass used no new reading of whole volumes. It held every
text to its own notation where two words meet (inside an ayah, across an ayah end and across a surah end), asked
where a narrator or a pair of narrators stands alone against the other texts, and read each word that turned up
on a 600 dpi picture of the page before a row was written.

**Applied: 374 more rows in the twelve (3,475 corrections now, rows and word boundaries together); none in the
seven older texts (378 still) and none in Hafs.** By text, the twelve: Ruways 979, Rawh 873, Ibn Jammaz 408,
Ibn Wardan 406, Khalaf 146, Abu al-Harith 109, Khallad 106, ad-Duri (al-Kisai) 101, Ibn Dhakwan 101, Hisham 90,
Ishaq 78, Idris 78. `Scripts/riwayah_errata.json` holds 259 reasons (253 to 258 are new).

**What was corrected.**

1. *A joined alef after a prefix, 349 rows (typing only): Ruways 176, Rawh 173.* These two texts are typed in the
   Complex's Basri notation, where a joined alef after وَ فَ كَ لَ carries a fatha (وَاَلۡمَلَٰٓئِكَةِ, as the Complex's
   ad-Duri and as-Susi texts type all 2,050 of theirs). 1,891 of Ruways's and 1,894 of Rawh's had it and the
   rest were bare (وَالنَّاسِ). The cause is in how the notation was applied: it was copied from ad-Duri's text
   word by word, so it missed exactly the words where Yaqub does not read as ad-Duri does (no imalah, no long
   sign before a hamza, a kept yaa, a merged letter). The page draws the same joining sign at every one, bare
   and voweled alike (the standalone sign at 168 and 165 of them, the laam-alef ligature with the sign at the
   other 8 each). The note of 2026-12-24 that "the page prints a plain alef for both, so nothing here is wrong"
   was mistaken on both counts and is corrected above.
2. *Khalaf's merging shaddah, 19 rows.* Khalaf merges a final nun or tanween into و or ي with no nasal sound, and
   his text marks it with a shaddah on that letter at about 3,290 places (2,421 inside an ayah, 869 at an ayah's
   first word). It was missing at 13 inside an ayah (4:30, 7:45, 7:56, 7:58, 7:167, 9:123, 18:29, 29:17, 33:23,
   37:104, 39:9, 46:26, 47:17) and at 6 first words (17:76, 24:39, 52:4, 54:52, 55:6, 89:20). The page leaves it
   off at all 19; at 7:45 and 7:56 it prints the و in the merge colour with no sign on it at all. Print slips:
   the rule has no exception, and a missing shaddah reads as Khallad's way.
3. *Khallad 8:72, 1 row.* وِّلَٰيَتِهِم carried Khalaf's shaddah; Khallad keeps the nasal sound and takes none at his
   other 1,455 such places. His page sets Khalaf's glyph (print slip).
4. *Khalaf 100:11, 1 row.* لَّخَبِيرٞ to لَّخَبِيرٌ: a tanween before a joining alef is the stacked sign, as at his text's
   five other surah ends that meet one, and as Khallad's, Ishaq's, Idris's and Warsh's texts have this word.
   Khalaf's page sets the side-by-side sign (print slip). This closes the item left open on 2026-12-24.
5. *Ibn Amir's two, 65:3, 2 rows.* أَمۡرَهَۥ to أَمۡرَهُۥ. Both volumes set a fatha on the pronoun's ه. The small waw
   after it is the lengthening of a damma, the fifteen other texts that read the word this way type the damma,
   and no reading has a fatha there (print slip in both volumes, which share a setting).
6. *Abu Jafar's two, 7:162, 2 rows.* قَولٗا to قَوۡلٗا: the sukun of the و, which both volumes leave off here and
   keep at the word's other places (print slip in both).

**The checks, and what they showed.**

- *A final nun or tanween against the next word's first letter,* in all twenty texts, inside an ayah, across an
  ayah end and across a surah end (`merge.py`, `ayb.py`): each text keeps one notation throughout. The only
  outliers were items 2 to 4. Known exceptions that are right as typed: Abu Jafar's clear nun at 4:135
  (إِن يَكُنۡ غَنِيًّا), al-Bazzi's doubled ت, Ruways's نَارٗا تَّلَظَّىٰ, and عَادٗا ٱلۡأُولَىٰ.
- *Every other last letter against the next word* (`bound.py`): a bare last consonant is always followed by a
  shaddah or is a hidden nun or meem, and a sukun is never followed by one, in all twenty. A word that opens
  with a shaddah after a vowel is always one of four known kinds (the و of a plural before و, al-Bazzi's ت,
  as-Susi's merges, Abu Jafar's لَا تَّنَاصَرُونَ).
- *The long sign before a hamza that opens the next word* (`madd.py`): no text mixes; a text has it everywhere
  or nowhere.
- *A rare form that is a common form of the same text minus one sign* (`twin.py`): found item 6 and nothing else.
- *The same signs on different letters* (`xpos.py`): 132 places, all the Madani fatha with its small meem typed on
  the alef, or true readings.
- *Both narrators of a reader alone against every other text* (`pairrest.py`) and *one narrator alone against all
  nineteen* (`lone.py`): every rare kind was read against the books. All are transmitted readings or notation,
  apart from items 4 and 5.
- *Ayah counts:* partners agree in every surah but 84 (see below); no gap in any text's numbering.
- *Hafs against the Complex's 2.0 file:* letters, vowels and pause signs are the same in all 6,236 ayahs. The
  two files differ only in how the 33 كَلَّا are typed (the app's file puts a tatweel between the kaf and its
  fatha, which the app already folds). Left as it is.
- *The glyph census of 2026-12-25, run again on the texts as they stand:* the words that do not add up are the
  ones looked at and left before, and the print slips corrected on purpose.

**Looked at and left.**

- *Rawh, surah 84: 25 ayahs where Ruways has the Basran 23.* Rawh's printed page numbers the surah to 25 (markers
  after بِيَمِينِهِۦ and ظَهۡرِهِۦ), so his text has 6,206 ayahs against Ruways's 6,204. The app follows each volume
  on purpose (`Docs/Quran/Mushaf Page and Line Table Fixes.md`), and the count is shown as it is. Joining the two
  pairs would need a new row type, a change to the printed-lines builder and a changed string: Abu's call.
- *Ishaq and Idris, 106:1.* Their volumes set each surah's last tanween as it joins the next surah, and 105 ends
  مَّأۡكُولٖ in the merged shape, but لِإِيلَٰفِ has no shaddah on its laam (Khalaf's and Khallad's volumes have one).
  Both pages agree and the word opens a surah, so it stays as printed.
- *Khalaf 36:1 and every text's نٓ at 68:1:* an opening letter takes no shaddah in these volumes.
- *The four Madani and Basri volumes draw the ordinary joining sign ٱ, as Hafs does,* while their texts are typed
  in the Complex's Madani and Basri notation (a vowel on the alef, a dot at a word's start). That is the
  notation chosen for the family when the texts were made, not a slip.

**Tables.** No word count changed, so the printed-lines table is as it was (checked: 0 ayahs differ in all
twenty). The tajweed colours and the joining-sign table came out byte for byte the same, and so did the Explorer
index when it was exported again (32,348 ayah places: every corrected word sits in an ayah that already differed
from Hafs). Only the eight texts and `qiraah.solidpack` changed.

**Checked in the app.** Every Qiraat, riwayah, tajweed, joining-sign and mushaf test suite passed on a build
holding the corrected texts. In the reader, Ruways 2:161 draws the fatha on the alef of وَاَلنَّاسِ, Khalaf 18:29 the
shaddah of وَّمَن, and Hisham 65:3 the damma of أَمۡرَهُۥ.

**Left open: the colour of Khalaf's 19 restored shaddahs.** The colours of the twelve come from each volume's own
colour layer, and at most of these places the page did not colour the letter (it had no sign to colour). So the
restored shaddah draws in the plain text colour where Khalaf's other merged و and ي are coloured. The text is
right; a rule in `Scripts/build_tajweed_v2.py` (a word that opens with a shaddah on و or ي after a nun or tanween
takes the merge colour) would close it.

**Where the tools are.** A restart emptied the scratch folder mid-pass, so the census scripts were replayed from
the session record and now also sit in `~/.claude/projects/-Users-theabubakrabu-Downloads-Islam-Al-Islam-iOS/
riwayah-census-tools/` (`qr7` the census, `qr2/ga.py` its renderer, `qr5/errata_io.py` the file's reader and
writer, `qr8` this pass's scans, `backups/` the corrections file before this pass). They hardcode the scratch
path they ran from; copy them back and run `qr7/rebuild.sh` (about ten minutes for the twelve).

## 2026-12-25, last: ink colour against the typed word, the rarest glyphs by eye, and each reader's rules

Abu, after the section above: "Another pass more more". This pass asked three new questions of the twelve newer
texts, and the third of all nineteen, and read every word that turned up on a 600 dpi picture of the page (some
at 1400) before a row was written.

1. *Does the page's ink agree with the typed word?* The volumes print a word that differs from Hafs in magenta
   (red, blue, cyan and orange for the named rules). Each printed word's colours were set against whether the
   typed word differs from Hafs's. Every cell off the diagonal was read: all were notation, a neighbour's
   colour, the sajdah line, Hafs's kashida or a colour slip of the page, except the finds below.
2. *What do the rarest glyph outlines draw?* The glyph census of the pass before fits each outline to a letter,
   and an outline that is rare in its volume can be absorbed by the fit (the blind spot of that method). The 185
   rarest outlines of the special faces were laid out as pictures and read by eye.
3. *Does each text keep its reader's rules?* By the books (ash-Shatibiyyah, ad-Durrah, al-Wafi, al-Budur
   az-Zahirah): the small merges (the dal of قد, the dhal of إذ, the feminine taa, the lam of هل and بل: about
   203 places a text, 0 violations in nineteen texts), the leaning of every alef written as a yaa (Hamzah's,
   al-Kisai's and Khalaf al-Ashir's lean all but the books' own exceptions), Yaqub's and Hamzah's pronoun vowel
   (Ruways 287 of 287, Rawh 286 of 287, Hamzah's three words 263 of 263), Abu Jafar's joined plural meem against
   the verified al-Bazzi (6,226 of 6,226 in both), and the madd sign, present and absent exactly as each reader
   lengthens, in all twenty texts.

**Applied: 277 more rows in the twelve (3,752 corrections now, rows and word boundaries together); none in the
seven older texts (378 still) and none in Hafs.** By text, the twelve: Ruways 1,041, Rawh 874, Ibn Jammaz 419,
Ibn Wardan 417, Abu al-Harith 168, ad-Duri (al-Kisai) 159, Hisham 151, Khalaf 146, Ibn Dhakwan 113, Khallad 106,
Ishaq 79, Idris 79. `Scripts/riwayah_errata.json` holds 268 reasons (259 to 267 are new).

**What was corrected.**

1. *The round dot of ishmam, 244 rows: Hisham 58, ad-Duri (al-Kisai) 58, Abu al-Harith 58, Ruways 58, Ibn Dhakwan
   6, Ibn Wardan 3, Ibn Jammaz 3.* Where a reader begins the kasrah of قيل, غيض, جيء, حيل, سيق, سيء and سيئت with
   the lips rounded, the page draws a small round dot over the first letter and no kasrah under it, in magenta.
   It does so at exactly the places the books give each reader (Hisham, al-Kisai and Ruways in all seven verbs;
   Ibn Dhakwan in حيل, سيق, سيء, سيئت; Abu Jafar in سيء and سيئت) and nowhere else. The lifting had typed the
   word as Hafs's (قِيلَ), which shows nothing. The Complex types the same sound in its own Qalun and Warsh texts
   with U+06EC in place of the kasrah (س۬يٓءَ, س۬يٓـَٔتۡ), so the rows type it that way: ق۬يلَ, وَغ۬يضَ, وَج۬اْيٓءَ, وَح۬يلَ,
   وَس۬يقَ, س۬يٓءَ, س۬يٓـَٔتۡ. The four places the glyph list alone would have missed (39:69 in al-Kisai's two; 39:69 and
   75:27 in Ruways, his own 39:66 and 75:26) were confirmed on crops.
2. *A softened second hamzah, 19 rows.* The page draws a tooth with a dot under it and no hamzah; the lifting had
   typed Hafs's ئِ. Typed now as the same texts type their other such words and as the Complex types al-Bazzi's
   (ى۪, U+0649 U+06EA): Ruways أَى۪نَّكُمۡ 6:19 and أَى۪مَّةَ 9:12 (own 9:13); Hisham أَٰى۪نَّكُمۡ 41:9 (own 41:8), the
   one such word he softens by ash-Shatibiyyah (his others are a black hamzah on the page and stay); Ibn Wardan
   and Ibn Jammaz وَكَآى۪ن at 3:146, 12:105, 22:48 (own 46), 29:60, 47:13 (own 14), 65:8 (own 7), فَكَآى۪ن at 22:45
   (own 43), and أَٰى۪نَّ at 26:41 (own 40).
3. *يَدِيٓ, 2 rows.* Hisham and Ibn Dhakwan at 5:28 (own 5:30): the page draws a magenta yaa with the madd sign
   and no fathah. Only Nafi, Abu Amr and Hafs open this yaa; the lifting had typed Hafs's يَدِيَ.
4. *Signs the volumes themselves set wrong, 12 rows (print slips).* The pronoun of نُّورَهُۥ at 61:8 set with a
   fatha in both of Ibn Amir's volumes (the same slip as 65:3 in the pass before). Ibn Dhakwan's leaning left off
   four of his 292 جاء and شاء (10:13, 10:77 (own 78), 11:66 (own 65), 80:12). Khalaf al-Ashir's ٱهۡتَدَىٰ at 20:135 with no
   leaning sign in both volumes, against his six other places. Ruways's ٱلۡكَٰفِرِينَ twice in al-Kahf (18:100 and
   18:102, own 101 and 103) with no leaning sign, against his 91 others. Rawh's عَلَيۡهُمۡ at 47:10 (own 11) set
   with a kasra, against 286 others and Ruways's page. Abu al-Harith's صَبَّارٖ at 42:33 set with ad-Duri's leaning
   sign, which Abu al-Harith does not read.

**Looked at and left.** Ishaq's and Idris's كِذَّابٗا at 78:35 with a full alef where Hafs's text has the small
one: the Complex's own Qalun and Warsh texts set the full alef there too, so it may be the spelling the volume
means, and the reading is the same either way. The other standing conventions are listed in the sections above.

**What the app needed.** The madd finder counted a yaa as long only after a kasrah, so the yaa after a dotted
letter was missed (Qalun's and Warsh's س۬يٓءَ and س۬يٓـَٔتۡ lost three joined madds each before this pass, and the
newly typed words would have lost theirs). `QiraatMadds.swift` now takes a dot on a letter with no vowel for the
ishmam it is; `UnitTests/QiraatMaddTests.swift` pins it. The letter table already read the dot as the rounded
sign and names it Ishmam, so a typed ق۬يلَ takes the path Qalun's س۬يٓءَ always took, and readers who share the
sound now fall in one group in the Explorer (before, Qalun's typed dot and Hisham's untyped one were two).

**What followed the texts.** Colours: only the six words whose leaning sign was restored moved (Ibn Dhakwan's
four, 20:135 in Ishaq and Idris); a dotted word keeps the tint its page inks. Joining signs: byte for byte the
same. Line tables: unchanged in all twenty, once three word-boundary rows were made to name the word as the text
now has it (the join of وَ and جِاْيٓءَ at 39:69 in ad-Duri of al-Kisai, Abu al-Harith and Ruways). The line builder
maps a printed line through a boundary row only when the row's new words are the text's words, and places the
line by proportion otherwise, which would have moved one line start in Ruways by a word: a word row that retypes
a word a boundary row made has to be mirrored in that row, and the line builder's `--check` is worth running
after every pass, even one that changes no word count. Explorer index: four entries (5:28 is new in Ibn Amir's
two; Ruways's 6:19 and 9:12 are graded as al-Bazzi's same words are). Fonts: `Scripts/patch_crowded_marks.py
--check` found the new dot hidden inside its letter in one face, Warsh.ttf, on an opening ق, غ, ج and ح (and
their forms without dots): six placements, written by that script into Warsh.ttf alone. Uthmani, Kufi and
Indopak draw the dot above the letter as they were; Hijazi draws no such dot for any text. (The four places the
check reports in Hijazi3.ttf are hadith words in the mushaf's sukoon, another chat's work in progress, left.) A
new combination of signs in a text is a reason to run that check, like any font change. Unit tests: all 1,982 pass
on the build with the patched font (Warsh's joined madds 2,026 to 2,029). A first run, before the font patch,
had seven failures on the Hafs search pack, the word alignment and the Clear Quran's footnotes, files another
chat was rebuilding at that moment and this pass does not write; they were gone on the second run.

**Not done.** The pinned least-squares refit, the rare outlines of the five Hafs faces, the placing of ۞ and ۩,
and the Qalun and Warsh notation differences never read on a picture. The open items of the earlier sections
stand (Rawh's surah 84 numbered 25 ayahs, لِإِيلَٰفِ at 106:1 in Khalaf al-Ashir's two, Khalaf's 19 restored
shaddahs drawn uncoloured).

## 2026-12-25, after the colors: the joining alif's vowel, the begin-sign, and the reading rules as a witness

Abu, once the reading-rule colors were in: "After colors are confirmed 100% go back to words and letters and comparing
to the print." This pass is small. The earlier ones held each text to the page, to its partner and to its own
notation; this one used the new reading-rule engine (`QiraahReadingRules`) as one more witness, and two scans it
made easy.

**Applied: 2 rows in the twelve (3,754 corrections now, rows and word boundaries together); none in the seven older
texts and none in Hafs.** Ruways 1,042, Rawh 875, the rest as they were. No new reason (268 still; both rows are
reason 203).

**What was corrected.** *Ruways and Rawh 9:71* نَبَأُ اَ۬لَّذِينَ: the joining alif carried a fathah after a word that
ends in a dammah. It is a leftover of the earlier row that restored the dammah of نَبَأُ: that row fixed the word and
not the alif that follows it. Typing only: the printed pages of both (and of Ibn Wardan) draw the plain joining sign,
which says nothing about the vowel, and the vowel is the one the notation derives from the word before. Typed
اُ۬لَّذِينَ now.

**The scans.**

1. *The vowel on every joining alif*, in the eight texts of the Madani and Basri notation (about 10,800 alifs a
   text), against the last sound of the word before it (a kasrah after a tanween). After a word that ends in a
   hamzah a differing vowel is the eased second hamzah, which keeps its own vowel (checked against Hafs having أ or إ
   there). One hit, the row above.
2. *The dot that says how a word is begun* (U+06EC, U+06EA, U+06DF), by the word's skeleton. Seventeen skeletons take
   two signs in one text; all are homographs or readings (Abu Jafar's ٱضۡطِرَّ, ٱتُّبِعُواْ, the eased hamzahs).
   Nothing to correct.
3. *The two narrators of one reader, by reading rule* (ten pairs): every word of the same letters that the engine
   paints differently in the two, by kind. Each kind is a difference the books give, or a slip of the engine (seven,
   all fixed in the engine and listed in the Qiraat Madd Colors Handoff). No word of a text was wrong.
4. *The print's own colors against the engine's rule on the same letter* (nineteen texts): no cell disagrees.
5. *Every tanween's shape and every vowelless noon's sign against the letter read next* (all twenty texts, about
   13,700 signs a text, across ayah ends and surah ends): a stacked tanween and a noon with its sukoon before a
   throat letter, a small meem before ب, an open tanween and a bare noon before the rest. No sign is out of place
   in any text: no stacked tanween before a letter that hides or merges it, no sukoon on a noon that is hidden.
   What the table shows instead is each reader's own usage, exactly as the books give it: Abu Jafar's noon hidden
   before غ and خ (96 noons and 128 tanweens, bare and open) with his three exceptions kept clear (إِن يَكُنۡ غَنِيًّا,
   وَٱلۡمُنۡخَنِقَةُ, فَسَيُنۡغِضُونَ); the sukoon the Madani print of Warsh, Qalun and Abu Jafar keeps on a noon before
   ي and و; as-Susi's merged noons; the last tanween of a surah drawn for the next surah's first letter in Hamzah,
   Khalaf al-Ashir and Warsh, and for the basmalah's ب in the rest; عَادٗا ٱلُّأولَىٰ merged for Nafi, Abu Amr, Abu Jafar and
   Yaqub; Ruways' light noon in نَذۡهَبَنۢ بِكَ (43:41). The letter after the noon was read too: it is doubled
   wherever the merging is whole (ر ل م ن in every text, and و and ي as well in Khalaf from Hamzah, all 3,311 of
   them), and never after a hidden noon, but for al-Bazzi's eight doubled ت and Ruways' one (نَارٗا تَّلَظَّىٰ),
   where the noon stays hidden.

**Read on the page and left.**

- *Qunbul 41:28* ٱلَّذَيۡٓنِّ: Qunbul's printed volume draws the madd sign over the ya and al-Bazzi's does not; neither
  draws it on هَٰتَيۡنِّ at 28:27. The texts have exactly that. The books give no difference between the two narrators
  here, so the sign is the volume's own, and the app follows the volume.
- *Abu Jafar 33:51 and 70:13* وَتُـُوِي, تُـُوِيهِ (open since the first pass): the page draws the ت in magenta and, in
  red on a kashida, a small sign set from a face of its own (`Hamdy4`, glyphs 92 and 214, used at these two places
  and nowhere else in the volume), smaller and lower than the volume's dammah. Most likely the small waw of a hamzah
  turned into a waw (تُووِي). Typed as U+06E5 it draws beside the kashida in the app's faces, further from the page
  than the dammah does, so the word stays. Still open: which sign it is.
- *Warsh's ٱلَّٰٓـِٔي* (33:4, 58:2, 65:4): closed. The Complex's own printed Warsh mushaf sets the word as its v2.1
  text types it; the Islamweb volume is a second house's setting. The app follows the Complex for the seven older
  texts.

**What followed the texts.** `patch_riwayah_errata.py --check`: every correction is in the texts. Line tables
(`printlines_build.py --check`): 0 ayahs differ in all twenty. Colors (`build_tajweed_v2.py`): 0 ayahs differ from
the shipped packs. Joining signs (`build_wasl_signs.py`): the same 151 samples. `patch_riwayah_marks.py --check`:
every text is typed the one way. Fonts (`patch_crowded_marks.py --check --list`): the corrected word adds no crowded
place in any face. (The run listed one place in Uthmani, Warsh and Indopak, حٰمۗ۝ۚتَنْزِيْلُ, a phrase in the
Indopak spelling with an ayah sign inside it. It is not in any riwayah text and not from this pass.)

## 2026-12-26: a last scan, every letter by its signs; no word to correct

Abu: "do a final scan of everything with qiraat whether colors or anything". Run again and clean:
`patch_riwayah_errata.py --check`, `patch_riwayah_marks.py --check`, `build_tajweed_v2.py` with no `--write` (all
nineteen color tables rebuild to the shipped ones, 0 ayahs differ).

The new scan sets every letter of the nineteen texts (its marks, the reading rule the app gives it, the letter read
next, and in a second listing the letter before) against Hafs's own painted text, and lists every combination Hafs
never has. It found three slips of the reading rules (the Madd Colors Handoff has the table) and **no slip in any
text**. One word looked like one and is not:

**Warsh 46:31** (his numbering) أَوۡلِيَآءُۖ اوْلَٰٓئِكَ has a bare alif, where his other 34 ا۟وْلَٰٓئِكَ carry the small zero
(U+06DF). The two are different things. The 34 follow a letter that is not a hamzah: the hamzah gave its vowel to
that letter and dropped, and the zero marks its empty seat. At 46:31 two hamzahs meet between two words with the same
vowel, and the Complex's own Warsh file (v2.1) types the second of such a pair as a bare alif:

| The two vowels | Places in Warsh | Typed |
|---|---|---|
| fathah, fathah | 29 | bare alif 27 times (ٱلسُّفَهَآءَ امْوَٰلَكُمُ); alif with the zero in the two جَآءَ ا۟لَ, where a long alif follows the hamzah |
| kasrah, kasrah | 17 (هَٰٓؤُلَآءِ ان) | bare alif |
| dammah, dammah | 1 (46:31, the only such pair in the Quran) | bare alif |
| two different vowels | 67 (شُهَدَآءَ ا۪ذْ, يَّشَآءُ اِ۪لَىٰ, جَآءَ اُ۟مَّةٗ) | alif with a dot or the zero |

So the app's text is the Complex's, sign for sign, and nothing was written to the corrections file. The scan's
scripts are kept in `riwayah-census-tools/qr8-reading-rules/final/` beside the memory folder.

## Appendix: the errata block, as it was in September (superseded 2026-12-23)

Additions for `VARIANT_READER_ERRATA` in `Scripts/build_qiraat_variants.py` (keyed by ayah, then by the
reading's exact source text; the value replaces the reading's reader list, transmitter cells are kept;
reader ids: 1 Ibn Amir, 2 Hamzah, 3 Khalaf al-Ashir, 4 al-Kisai, 5 Asim, 6 Abu Jafar, 7 Nafi, 8 Ibn Kathir,
9 Abu Amr, 10 Yaqub). The builder fails loudly if a keyed text no longer matches the source.

```python
    "18:86": {"حَمِئَةٍ": [5, 7, 8, 9, 10], "حَامِيَةٍ": [1, 2, 3, 4, 6]},
    "12:109": {"تَعْقِلُوْنَ": [1, 5, 6, 7, 10], "يَعْقِلُوْنَ": [2, 3, 4, 8, 9]},
    "31:30": {"يَدۡعُونَ": [2, 3, 4, 9, 10], "تَدۡعُونَ": [1, 6, 7, 8]},
    "36:70": {"لِيُنْذِرَ": [2, 3, 4, 5, 8, 9], "لِتُنْذِرَ": [1, 6, 7, 10]},
    "30:39": {"لِيَرۡبُوَ": [1, 2, 3, 4, 5, 8, 9], "لِتُرۡبُوا": [6, 7, 10]},
    "57:15": {"لَا يُؤۡخَذُ": [2, 3, 4, 5, 7, 8, 9], "لَا تُؤۡخَذُ": [1, 6, 10]},
    "4:162": {"سَنُؤْتِيهِمْ": [1, 4, 5, 6, 7, 8, 9, 10], "سَيُؤْتِيهِمْ": [2, 3]},
```

Transmitter-level, needing a small extension of the table (a way to set the `tm` cells too):
46:12 `لِيُنذِرَ` readers [2, 3, 4, 5, 9] + transmitter Qunbul (6), `لِتُنذِرَ` readers [1, 6, 7, 10] + transmitter al-Bazzi (5);
48:10 swap the two transmitter cells so `فَسَيُؤۡتِيهِ` carries Rawh (18) and `فَسَنُؤۡتِيهِ` carries Ruways (17).
The Quran-Tajweed-Engine import script carries its own copy of the errata table and needs the same block.
