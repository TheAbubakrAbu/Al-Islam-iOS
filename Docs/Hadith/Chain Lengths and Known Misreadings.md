# Chain Lengths: How the App Counts Them, and What It Still Gets Wrong

Written 2026-12-06, for us to talk through later. Everything here is uncommitted work from the
Shortest Chains page (Hadith tab, Narrators & Chains, Hadiths With the Shortest Chains).

**Short version.** The app counts how many narrators stand between each compiler and the Prophet ﷺ
in 52,091 hadiths. The counts run from 3 to 10. Three kinds of misreading were found and fixed on
2026-12-06. Two known misreadings are still in, an-Nasa'i 4630 (shows 10, should be 6) and Musnad
Ahmad 13242 (shows 3, should be 4). A third, al-Bukhari 2692, was fixed and came back when another
session rebuilt the chains pack at 17:00 the same day (section 3). Four stricter rules that would have
caught them were tried and rejected, because each one also broke real chains. The options for fixing
them are at the end.

The figures here are read from the packs as they stood at 17:00 on 2026-12-06. They move a little
whenever the chains are rebuilt (they were 51,711 an hour earlier); rerun the script at the end to
redraw them.

---

## 1. What "length" means

A chain's length is the number of narrators between the compiler and the Prophet ﷺ. Neither end is
counted: not the compiler (al-Bukhari, Ahmad, ...) and not the Prophet ﷺ.

al-Bukhari 109 is the classic short chain, a *thulathi* (three narrators):

> حَدَّثَنَا مَكِّيُّ بْنُ إِبْرَاهِيمَ، قَالَ حَدَّثَنَا يَزِيدُ بْنُ أَبِي عُبَيْدٍ، عَنْ سَلَمَةَ، قَالَ سَمِعْتُ النَّبِيَّ ﷺ ...

al-Bukhari ← Makki ibn Ibrahim ← Yazid ibn Abi 'Ubayd ← Salamah ibn al-Akwa' ← the Prophet ﷺ: **3**.

### Which chains are counted

A hadith is on the page only when the app can read a **whole** chain for it:

1. **It reaches the Prophet ﷺ.** The chain names him.
2. **Its top narrator is a Companion.** The narrators pack files every narrator under a generation:
   1 is the Companions, 2 the Successors, and so on down to the compilers' teachers.
3. **It has at least 3 narrators, or at least 4 in Sahih Muslim, Sunan Abi Dawud and Sunan an-Nasa'i.**
   Every "three" the parser found in those three books turned out to be a cut chain (a chain picked
   up in the middle), so they need four.
4. **When a hadith has several chains, only the ones that end at one of the compiler's regular
   teachers count.** "Regular" means the compiler names that teacher at the foot of at least 3 other
   single chains. This keeps out the "and from Ibn Sirin" fragments, which are half-chains that
   continue someone else's chain.

If several chains pass, the hadith is filed under its **shortest** one.

### Where the data comes from

- **The chains:** HadithChains.qpk, parsed from each hadith's Arabic text by
  `Scripts/build_hadith_chains.py`. The parser reads the chain words (حدثنا، أخبرنا، عن، ...).
  It does not understand the sentence, so it can misread one.
- **The generations:** HadithNarrators.qpk. These numbers are rough. They come from where a
  narrator usually stands in the chains, not from a biographical dictionary, so a narrator known by
  one name is often filed wrong. A bare "عبد الله" (often Ibn al-Mubarak) is filed as a Companion,
  and Malik's teacher Wahb ibn Kaysan is filed as generation 1.
- **The counting:** `own_length` and `whole_road` in `Scripts/build_isnad_trees.py`, written into
  HadithIsnadTrees.qpk.

---

## 2. The numbers

![Whole chains by length](charts/1-chain-lengths.png)

| Narrators | Hadiths | Share |
|---:|---:|---:|
| 3 | 1,056 | 2.0% |
| 4 | 11,161 | 21.4% |
| 5 | 23,240 | 44.6% |
| 6 | 13,135 | 25.2% |
| 7 | 3,044 | 5.8% |
| 8 | 398 | 0.8% |
| 9 | 47 | 0.1% |
| 10 | 10 | 0.02% |
| **All** | **52,091** | |

Five narrators is the usual chain. Nine in ten hadiths have 4 to 6.

### By book

![Each book's chains by length](charts/2-lengths-by-book.png)

![Average chain length by compiler](charts/3-length-by-era.png)

**Later compilers have longer chains.** Malik died in 179 AH and averages 3.85 narrators. an-Nasa'i
died in 303 AH and averages 5.79. That is about one more narrator for every 65 years, which matches
a generation passing between them.

Some books stand out:

- **Thulathiyyat Ahmad** is a selection of Ahmad's three-narrator chains, so it is almost all threes.
  The 9 fours are chains the app reads one narrator longer than the book's title promises; worth a
  look.
- **Musnad Ahmad** has 567 threes, more than half of all 1,056 on the shelf.
- **Sahih Muslim, Abu Dawud and an-Nasa'i** show no threes because of rule 3 above. That is by design.

---

## 3. The three misreadings fixed on 2026-12-06

When I first listed every length, the longest chains were mostly misreadings. These three rules fixed
them (all in `Scripts/build_isnad_trees.py`).

![The long end before and after](charts/4-long-end-fixes.png)

### Fix 1: two chains read as one (`chains_read_as_one`)

al-Bukhari 2788 gives the same hadith by two chains, the second one with no "and" in front of it:

> حَدَّثَنَا مُسَدَّدٌ، حَدَّثَنَا يَحْيَى، عَنْ سُفْيَانَ، قَالَ حَدَّثَنِي سَعْدُ بْنُ إِبْرَاهِيمَ، عَنْ عَبْدِ اللَّهِ بْنِ شَدَّادٍ، عَنْ عَلِيٍّ، **حَدَّثَنَا قَبِيصَةُ**، حَدَّثَنَا سُفْيَانُ، عَنْ سَعْدِ بْنِ إِبْرَاهِيمَ، ...

The parser chained them end to end: Musaddad, Yahya, Sufyan, Sa'd, 'Abdullah ibn Shaddad, 'Ali,
Qabisah, Sufyan, Sa'd, 'Abdullah ibn Shaddad, 'Ali. That is **11**. It is really two chains of **5**.

**The rule:** split the chain where a narrator is **named a second time**, right under one of the
compiler's regular teachers, when that teacher stands at least 2 generations after the first naming.
Here Sufyan comes again right under Qabisah, one of al-Bukhari's teachers.

- al-Bukhari 2788: 11 → 5.
- al-Bukhari 5972 and 2692, and Musnad Ahmad 1275 and 1681: 10 → 5.

**al-Bukhari 2692 has come back at 10.** Its second chain starts "حَدَّثَنِي إِسْمَاعِيلُ": a bare
"Isma'il", which is al-Bukhari's teacher Isma'il ibn Abi Uways. The rule only splits under one of the
compiler's regular teachers. Until 17:00 the bare name carried Ibn Abi Uways's narrator id. Since
another session rebuilt the chains pack at 17:00, it carries an id of its own with no chains at its
foot, so the rule no longer fires and the two chains read as one again. That rebuild matches names
more strictly as written, which is the app's rule; the fix should come from that side (or from the
corrections list in section 6), not from loosening this rule.

### Fix 2: the names in a story counted as narrators (`story_told`)

In an-Nasa'i 3614, 3615 and 3188, 'Uthman asks 'Ali, Talha, az-Zubayr and Sa'd in turn, "I ask you by
Allah ...". The parser read those four Companions as a chain of four people narrating from each other.

**The rule:** when 4 or more Companions stand in a row at the top, count only from the lowest one.
an-Nasa'i 3614 went from 11 to 7.

### Fix 3: a corroboration counted as part of the chain (`corroborated`)

al-Bukhari 4826 ends with "تَابَعَهُ بِشْرٌ عَنِ ابْنِ الْمُبَارَكِ ..." ("Bishr corroborated it from
Ibn al-Mubarak ..."). That is al-Bukhari noting that someone else also reported it, not a link in
the chain. The parser read it as one.

**The rule:** a chain with a narrator brought in by "تابعه" is not whole, so it leaves the page.
al-Bukhari 4826 was a 10 and is now not listed.

The chart compares two measurements taken on the same chains pack, before and after the three fixes,
so it shows the fixes alone.

### What sits at 10 now

Ten hadiths: Abu Dawud 3293; al-Bukhari 2692; an-Nasa'i 156, 998, 2885, 3848 and 4630; at-Tirmidhi
87, 1559 and 2979. Two of them (al-Bukhari 2692 and an-Nasa'i 4630) are known misreadings; I have not
checked the other eight one by one. They include the chain for "Say: He is Allah, One is a third of the Quran"
(an-Nasa'i 998, at-Tirmidhi 2979). an-Nasa'i wrote under it
"ما أعرف إسنادا أطول من هذا" ("I know of no chain longer than this"). Last turn I credited that
remark to at-Tirmidhi; it is an-Nasa'i's.

---

## 4. The two misreadings that remain

### an-Nasa'i 4630: two chains read as one (shows 10, should be 6)

> أَخْبَرَنَا عَمْرُو بْنُ عَلِيٍّ، قَالَ حَدَّثَنَا يَحْيَى بْنُ سَعِيدٍ، وَيَزِيدُ بْنُ زُرَيْعٍ، وَخَالِدُ بْنُ الْحَارِثِ، قَالُوا حَدَّثَنَا شُعْبَةُ، **وَأَخْبَرَنِي أَحْمَدُ بْنُ فَضَالَةَ** بْنِ إِبْرَاهِيمَ، قَالَ حَدَّثَنَا عُبَيْدُ اللَّهِ بْنُ مُوسَى، قَالَ حَدَّثَنَا الْحَسَنُ بْنُ صَالِحٍ، عَنِ ابْنِ أَبِي عَرُوبَةَ، عَنْ قَتَادَةَ، عَنِ الْحَسَنِ، عَنْ سَمُرَةَ، أَنَّ رَسُولَ اللَّهِ ﷺ نَهَى عَنْ بَيْعِ الْحَيَوَانِ بِالْحَيَوَانِ نَسِيئَةً.

![an-Nasa'i 4630](charts/5-nasai-4630.png)

**What it says.** an-Nasa'i gives two chains:

1. 'Amr ibn 'Ali, from Yahya ibn Sa'id (with Yazid ibn Zuray' and Khalid ibn al-Harith), from
   Shu'bah. He stops at Shu'bah and starts the second chain with "وَأَخْبَرَنِي" ("and ... told me").
2. Ahmad ibn Fadalah, from 'Ubaydullah ibn Musa, from al-Hasan ibn Salih, from Ibn Abi 'Arubah.

Both chains continue from Qatadah, from al-Hasan al-Basri, from Samurah. The first chain has **6**
narrators and the second has **7**, so the hadith belongs under 6.

**What the app does.** It hangs the second chain under Shu'bah and reads one chain of 10.

**Why Fix 1 misses it.** Nobody is named twice. The two chains only share Qatadah and above, and
an-Nasa'i writes those names once. The only signs are the word "وَأَخْبَرَنِي" and the generations
running backwards (Ahmad ibn Fadalah is an-Nasa'i's teacher, but Shu'bah, two generations older,
appears to narrate from him). The rejected rule "split where the generation goes backwards" would
catch it, and it broke 170 other rows (section 5).

### Musnad Ahmad 13242: a side remark read as a chain (shows 3, should be 4)

> حَدَّثَنَا أَبُو الْمُغِيرَةِ، قَالَ حَدَّثَنَا الْأَوْزَاعِيُّ، حَدَّثَنِي قَتَادَةُ، عَنْ أَنَسِ بْنِ مَالِكٍ، وَأَبِي سَعِيدٍ الْخُدْرِيِّ، **وَقَدْ حَدَّثَنَاهُ أَبُو الْمُغِيرَةِ، عَنْ أَنَسٍ، عَنْ أَبِي سَعِيدٍ** ثُمَّ رَجَعَ إِلَى النَّبِيِّ ﷺ قَالَ سَيَكُونُ فِي أُمَّتِي خِلَافٌ وَفُرْقَةٌ ...

![Musnad Ahmad 13242](charts/6-ahmad-13242.png)

**What it says.** Abu al-Mughirah, from al-Awza'i, from Qatadah, from Anas and Abu Sa'id: **4**
narrators. Ahmad then adds a note: "and Abu al-Mughirah has also told it to us from Anas, from Abu
Sa'id". That note is about the top of the chain (in that telling, Anas heard it from Abu Sa'id). The
two names in between are understood, not dropped. Read in full, that telling has 5.

**What the app does.** It reads the note as a chain of its own: Abu al-Mughirah, from Anas, from Abu
Sa'id. That is 3, so the hadith shows up among the shortest chains on the shelf.

**Why nothing catches it.** The chain is "whole" by every rule. It ends at a Companion, it has 3
narrators, and Abu al-Mughirah is one of Ahmad's regular teachers. What is wrong is that Abu
al-Mughirah (died 212 AH) could never have heard Anas (died about 93 AH). The app has no death
years, only the rough generations, and a generation check broke real chains (section 5).

---

## 5. Stricter rules that were tried and rejected

Last turn I wrote that each of these "wrongly dropped or shortened hundreds of real chains". That
overstated it. One was measured across the shelf and changed 170 rows. The others were rejected on
specific real chains they broke, without a full count.

| Rule tried | Would have fixed | What it broke |
|---|---|---|
| Split a chain wherever a name repeats, with no other condition | Two-chains-as-one in general | Relations given the wrong id: in at-Tirmidhi 2633 "أبي" (my father) matched a different narrator. Malik 308's "or from" (أو عن) alternatives were split as separate chains. |
| Split wherever the generation goes backwards, even with no repeat | an-Nasa'i 4630 | **170 rows changed length**, and only an-Nasa'i 4630 was a real fix. The rest came from bad generations: a bare "عبد الله" filed as a Companion, and "أبو عبد الرحمن" mid-chain matched to one of Ahmad's teachers. |
| A chain is not whole when a narrator stands far below the one above him | Musnad Ahmad 13242 | Real thulathis: Humayd (generation 2) to Yazid ibn Harun (generation 5) is a true chain of three in Ahmad. Malik's chains through Wahb ibn Kaysan, who is filed as generation 1. |
| At most 2 Companions in a row | Story chains like an-Nasa'i 3614 | at-Tirmidhi 3117: Sahl ibn Sa'd from Marwan ibn al-Hakam from Zayd ibn Thabit is a real chain. A Companion can narrate from a younger man. |

The pattern: every one of these rules leans on the generation numbers or on matching names, and
those are exactly the weak parts of the data.

---

## 6. Options for the ones left (my recommendation first)

1. **A short list of hand corrections in `build_isnad_trees.py`.** For example
   `{('nasai', 4630): 6, ('ahmed', 13242): 4, ('bukhari', 2692): 5}`, applied after counting, each with a comment saying
   why. It is exact and cannot break anything else. It only grows when someone reports a wrong
   chain. **I recommend this** for the known cases.
2. **A text rule for "وقد حدثناه".** Only 7 hadiths on the whole shelf have "وقد حدثناه" or
   "وقد حدثنا به" in their opening, all in Musnad Ahmad. A chain named after those words would be
   read as a note, not a chain. It is low risk but catches very little. Measure it before shipping.
3. **A text rule for a second chain opened with "and".** 262 hadiths have ", وأخبرني", ", وأخبرنا",
   ", وحدثني" or ", وحدثنا" in their opening. Most are the compiler starting a second chain, as in
   an-Nasa'i 4630, but some are a narrator inside the chain doing the same (az-Zuhri's "وأخبرني
   عروة"). Splitting only when the name after the "and" is one of the compiler's regular teachers
   might separate the two cases. It needs measuring like Fix 1 was.
4. **Real death years for the narrators.** With them, "could this student have met this teacher"
   becomes a real test, and it would catch Musnad Ahmad 13242 and many cases we have not found yet. It
   is the biggest payoff and the biggest job: it needs a source of narrator biographies matched to
   the app's 16,797 narrator names, and the matching is the hard part (the app matches names as
   written, on purpose).

### Questions for when we talk

- Are you fine with a hand-kept corrections list (option 1), or do you want only rules?
- Should the Thulathiyyat book count on this page? It repeats Musnad Ahmad's threes, so Ahmad's
  threes show twice across the two books.
- Is "shortest chain" the right filing when a hadith has two chains of different lengths, or should
  a hadith show under each length it has?

---

## How to redraw these charts

```
python3 Scripts/build_isnad_trees.py         # after any chains or narrators pack rebuild (about 50 s)
python3 Scripts/draw_chain_length_charts.py  # reads the pack the way the app does, writes Docs/Hadith/charts/
```

The "before" bars in chart 4 are the counts measured on 2026-12-06 before the three fixes. They are
written into the script, because the pack no longer holds them.
