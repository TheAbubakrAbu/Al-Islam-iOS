# Hadith Chains: What Is Still Open, and the Choices to Make

Written 2026-12-07, for us to talk through. Nothing here is committed, in the app or in the engine.

**Short version.** I read by hand every hadith that had no chain in Sahih al-Bukhari (35), Sahih
Muslim (51), Ibn Majah (9), ath-Thulathiyyat (3) and ash-Shama'il (1). 87 of those 99 now have their
chain. Twelve are left, six in each Sahih, and none of the twelve can be drawn from its own words.
Twenty of the 87 are hadiths that carry on from the one before and name only their Companion: they
have a chain in the data, but the hadith itself looks the same as before, and the chain sheet words
them wrongly. One change would settle the twelve, those twenty, and one of the four choices below: a
link that says "this hadith carries on from hadith N". The decisions I need from you are in section 9.

**About the numbers.** Every hadith number here is the one the app shows. My earlier lists used the
row number in the data, which is often different (al-Bukhari row 476 is hadith 485 in the app). Where
the two differ, the row number is in brackets, because the scripts and launch arguments use it.

---

## 1. What the hand pass did

| Book | No chain before | No chain now |
|---|---:|---:|
| Sahih al-Bukhari | 35 | 6 |
| Sahih Muslim | 51 | 6 |
| Ibn Majah | 9 | 0 |
| ath-Thulathiyyat | 3 | 0 |
| ash-Shama'il | 1 | 0 |
| All 20 books | 2,016 | 1,929 |

The whole library now has 76,389 chains (76,302 before), on 16,726 narrator pages; 65,149 of them
reach the Prophet ﷺ. No chain that existed before changed, except al-Bukhari 7033 (section 5).

**Why these had no chain.** Not because the names were unclear. In 54 of the 99, every narrator is
written plainly, but the roads come together in stages ("... كلهم عن عبيد الله، ح ... كلهم عن نافع"),
or a note sits between two roads, and the rules only join roads in the few shapes they know. 23 carry
on from the hadith before and name one narrator. 10 seemed to name one man twice. 5 name no one. 7 I
had taken out by hand in an earlier pass.

**How they are drawn now.** The engine has a new file, `tools/hand_chains.py`. An entry is the names
of a chain, generation by generation, typed as the hadith writes them. The builder then finds each
name in the hadith and stores where it is, exactly as it does for every other chain, so nothing is
copied or composed: a name the hadith does not write stops the build. Each entry that took judgment
has the hadith's own words in a comment beside it.

The 88 hadiths with a hand entry, by the app's numbers:

- **al-Bukhari (30):** 115, 188, 279, 313, 485 to 492, 804, 2038, 2169, 2245, 2796, 3056, 3226, 3299,
  3918, 4620, 4910, 4931, 5032b, 5337, 5517, 6423, 7033, 7034
- **Muslim (45):** 21b, 26, 31, 58, 109b, 151b, 153, 155b, 190b, 209c, 232a, 306a, 419a, 480e, 561b,
  786, 801b, 804b, 952c, 958b, 997f, 1066d, 1211q, 1418, 1428a, 1474c, 1487, 1552e, 1686b, 1726b,
  1887, 1929d, 1969c, 2036c, 2049c, 2065b, 2067c, 2167b, 2207b, 2380c, 2394b, 2515, 2534b, 2577c, 2963c
- **Ibn Majah (9):** 384, 408, 903, 1584, 2296, 2646, 2664, 2896, 3748
- **ash-Shama'il:** 49. **ath-Thulathiyyat:** 29, 203, 315

---

## 2. The twelve still without a chain

| Hadith | Row | What it says | Its chain is in |
|---|---:|---|---|
| al-Bukhari 239 | 239 | names no one, carries on | 238 |
| al-Bukhari 1848 | 1780 | names no one, carries on | 1847 |
| al-Bukhari 4231 | 4053 | names no one, carries on | 4230 |
| al-Bukhari 5956 | 5728 | names no one, carries on | 5955 |
| al-Bukhari 6625 | 6384 | names no one, carries on | 6624 |
| al-Bukhari 533 | 523 | two names run into one word ("هريرة.ونافع"), and two Companions | itself, once the space is put back |
| Muslim 432b | 875 | several roads, then "بهذا الإسناد" | 432a |
| Muslim 436c | 882 | several roads, then "بهذا الإسناد" | 436b |
| Muslim 916b | 2011 | several roads, then "بهذا الإسناد" | 916a |
| Muslim 2107e | 5383 | several roads, then "بهذا الإسناد" | 2107d |
| Muslim 2391b | 6034 | several roads, then "بهذا الإسناد" | 2391a |
| Muslim 2392b | 6036 | several roads, then "بهذا الإسناد" | 2392a |

In the six of Muslim the roads are all there, but the narrator they meet at is only named in the
hadith before. A chain here is one hadith's own words, with one meeting point, so there is nothing to
join them to.

---

## 3. The twenty that carry on from the hadith before

These name one narrator (two, in three of them) and are drawn as just that.

| Hadith | Row | Carries on from |
|---|---:|---|
| al-Bukhari 279 | 278 | 278 |
| al-Bukhari 485 to 492 | 476 to 483 | 484 (one long hadith of Musa ibn Uqbah from Nafi', cut into rows) |
| al-Bukhari 804 | 787 | 803 |
| al-Bukhari 2796 | 2683 | 2795 |
| al-Bukhari 3056 | 2931 | 3055 |
| al-Bukhari 3918 | 3755 | 3917 |
| al-Bukhari 5337 | 5123 | 5334 to 5336 |
| al-Bukhari 6423 | 6184 | 6422 |
| al-Bukhari 7034 | 6772 | 7033 |
| Muslim 1428a | 3378 | 1365e |
| Muslim 1487 | 3603 | 1486b |
| Muslim 2380c | 6009 | 2380b (the source cut one hadith in two) |
| ash-Shama'il 49 | 48 | 48 |

**What you see in the app.** The hadith looks exactly as it did: the app sets a chain apart only
when it has two narrators or more. The narrator's page now lists the hadith, which is right. The
chain sheet shows the Companion and then "al-Bukhari · cited without his own chain".

**That last line is wrong for these.** It is true of a real citation (al-Bukhari 188, "وقال أبو
موسى"). It is false for a hadith that carries on: al-Bukhari has a full chain for 485, written in 484.
This is not new with this pass. The same line already stood on older hadiths of the same kind, for
example al-Bukhari 4 ("قال ابن شهاب: وأخبرني أبو سلمة"), which carries on from 3. The data only says
"this hadith gives no link of the compiler's own"; the app turns that into "cited without his own
chain".

---

## 4. Chains drawn in part

Each of these is true as far as it goes, and its entry says what is left out.

- **Muslim 480e** (row 982): five of seven roads. The other two add Ibn Abbas above the point where
  the roads meet.
- **Muslim 1552e** (row 3843): only Hafs ibn Ghiyath's road. The other three add Umm Mubashshir
  after Jabir.
- **Muslim 1726b** (row 4381): without the road of Ma'mar. The source runs his name into the next
  word ("معمر،عن"), so it cannot be marked.
- **Muslim 2036c, 2515, Ibn Majah 2664** (rows 5174, 6273, 2400): two Companions. The roads of the
  one the report follows are drawn.
- **Muslim 958b, 1474c** (rows 2105, 3557): two narrations in one hadith. The one that carries the
  report is drawn.
- **Muslim 109b** (row 207): the roads meet at "سليمان" (al-A'mash), who is named only in the note
  on Shu'bah's wording.
- **al-Bukhari 2245, 3299, 4620, 4931, 5032b**: roads al-Bukhari only cites beside his own are not
  drawn.

**Names pinned to the right person.** A hand entry takes each narrator's page from sunnah.com's tag
on those words. Four tags name the wrong person, and I set the right one by hand:
"الزهري" in Muslim 155b and 1969c was tagged as Ibrahim ibn Sa'd; the second "هند" of al-Bukhari 115
as Umm Salamah (she is Hind bint al-Harith); "زينب زوج النبي ﷺ" in Muslim 1487 as Zainab bint Abi
Salamah (she is Zainab bint Jahsh); "عبيد الله بن عمر" in Muslim 1686b as his brother Abdullah. Where
a hadith has no tags I named the person only when the hadith leaves no doubt (Sufyan ibn Uyainah in
Muslim 2394b, Anas ibn Sirin in ath-Thulathiyyat 203). "الحسن والحسين ابنا بشر" in Muslim 2577c
stay as written: I am not sure which page is theirs.

---

## 5. One older chain corrected, and one newly noticed

- **al-Bukhari 7033** (row 6771) stopped at Ubaidullah ibn Abdullah and was marked as reaching the
  Prophet ﷺ by "عن". The words are "سألت عبد الله بن عباس عن رؤيا رسول الله ﷺ": he asked Ibn Abbas
  *about* the dream. It now goes up to Ibn Abbas and stops; the answer is 7034.
- **al-Bukhari 160**, seen while checking, is drawn as two roads (Ibrahim from Salih, and Ibn Shihab)
  meeting at Urwah. It is one line: Ibrahim, Salih ibn Kaisan, Ibn Shihab, Urwah, Humran, Uthman.
  Not fixed yet; it joins the list in section 6.

---

## 6. The list from before, still open

**Misspelt in the source.** I do not reword a hadith's text, so these stand:

| Hadith | Row | The slip | What it should be |
|---|---:|---|---|
| Muslim 1821c | 4576 | "سماك بن جابر بن سمرة" | "سماك عن جابر بن سمرة" |
| Muslim 615a | 1291 | "أخ برنا" | "أخبرنا" (a space inside the word) |
| Mishkat 5486 | 4540 | "أي عبيدة" | "أبي عبيدة" |
| Riyad as-Salihin 175 | 1392 | "وعن العباس سهل بن سعد" | "وعن أبي العباس سهل بن سعد" |
| ad-Darimi 1134 | 485 | "أننساء" | "أن نساء" (a missing space) |
| al-Bukhari 533 | 523 | "هريرة.ونافع" | "هريرة. ونافع" (a missing space) |
| Muslim 1726b | 4381 | "معمر،عن" | "معمر، عن" (a missing space; new this pass) |

**One hadith split in two by the source.** Musnad Ahmad 13903 (row 13805) holds the chain and 13904
(row 13806) the text, cut inside "أنس بن مالك". 13904 shows no chain.

**Long stories.** A report that tells more than about thirty words of story before naming the
Prophet ﷺ shows its chain to the Companion only.

**Tops named in a story.** 3,585 chains end on someone named in a story ("دخلت على عائشة"). I read
the 407 whose top never speaks. The other 3,178 stand as reports about that person, unread.

**Known wrong shapes.** Abu Dawud 1567 (row 1568), Ibn Majah 2702 (row 2438), Musnad Ahmad 4158,
19462, 22441, 22143 (rows 4086, 19350, 22335, 22033), ad-Darimi 2276 (row 1627), and now al-Bukhari
160. With `hand_chains.py` these eight can simply be drawn by hand.

---

## 7. The four choices that can be undone, and what I would do

**1. A relation reads as written: "حدثنا أبي" shows "my father narrated to us", not the father's
name.** Keep the words, and add the name where the data already knows it. In the six books
sunnah.com tags who the father is, and the hadith already sits on his page; only the box in the
chain does not say so. The box would read "his father" with "Urwah ibn az-Zubair" beneath. Where
nobody tags him (Muslim 21b, the other books), it stays "his father". Small app change, no data
change.

**2. A name reads as the hadith writes it: "az-Zuhri" on Ibn Shihab's page.** Keep. It matches the
Arabic beside it, and the page is what gathers the forms of his name. Changing it would put words in
the chain that the hadith does not have.

**3. A hadith that is only a chain ("بهذا الإسناد مثله") has no similar list, and is not listed
under the hadith it points at.** Build it, as part of the link in section 8. It is the same fact:
which hadith this one points at. About 1,115 hadiths only point at another.

**4. Riyad and Mishkat rows that open with one Companion show no chain box.** Keep. One name is not
a chain to set apart, the hadith already opens with it, and his page lists it.

---

## 8. The one change that settles most of this: "carries on from hadith N"

**What it is.** One more optional piece on a hadith's chain in the engine: the hadith it carries on
from. Set by hand for the Sahih hadiths in sections 2 and 3, and by rule where the hadith says so in
words ("بهذا الإسناد", "وعنه").

**What the app would do with it.** The chain sheet draws the earlier hadith's narrators below this
hadith's own, in a lighter style, marked "from hadith 484". "Cited without his own chain" stays only
on real citations.

**What it settles.**
- eleven of the twelve in section 2 (al-Bukhari 533 needs its space back instead)
- the twenty in section 3, and older hadiths of the same kind such as al-Bukhari 4
- choice 3 in section 7

**What it costs.** It changes the chain format: the engine's builder and spec, the app's importer
and decoder, the tests, and a pack version step. I would rehearse it in a scratch copy first, as
with any format change. My guess is one long session.

---

## 9. What I need from you

- **A. Build "carries on from"?** I recommend yes.
- **B. Until then, reword "cited without his own chain"?** A wording that is true for both kinds:
  "no link of his own in this hadith". Or leave it until A is built.
- **C. Put back the four missing or stray spaces** (Muslim 615a, ad-Darimi 1134, al-Bukhari 533,
  Muslim 1726b)? They are spacing only, no letter changes. I recommend yes, through the engine's
  repair list so each is recorded. The three slips of wording (Muslim 1821c, Mishkat 5486, Riyad 175)
  I would leave until each is checked against a printed copy.
- **D. Draw the eight known wrong shapes by hand?** I recommend yes; it is a short job now.
- **E. Read the other 3,178 story tops?** I would read a sample of 200 first, to see how many are
  wrong before deciding.
- **F. The four choices in section 7:** add the name under a relation (1), keep (2), build with A
  (3), keep (4).

---

## 10. Also seen, not touched

- The chain diagram for a hadith with nine or more roads draws the road boxes without their names at
  phone size. It was already so on Muslim 1870b; Muslim 1686b (ten roads) is new and shows the same.
- The rest of the library was not read by hand. Hadiths with no chain there: Musnad Ahmad 765, the
  Muwatta' 356, Bulugh al-Maram 312, Hisn al-Muslim 268 (all of it: the book gives no chains), the
  Forty of Shah Waliullah 40 (all of it), ad-Darimi 57, Abu Dawud 30, Mishkat 28, Riyad 22,
  at-Tirmidhi 16, al-Adab al-Mufrad 14, Virtues of the Quran 9. An-Nasa'i has none.

---

## How to recheck

```
cd ~/Downloads/Islam/Hadith-JSON-Engine
python3 tools/build_sunnah_chains.py --check        # the chains are what the sources yield today
python3 tools/build_sunnah_chains.py --inspect bukhari:476 muslim:4277   # draw one (row numbers)
python3 tools/verify_packs.py ../Al-Islam-iOS/Resources/Data/Hadith --app=../Al-Islam-iOS
```

After any change to a chain: the engine's `build_sunnah_chains.py`, `build_similar.py` and
`build_isnad_trees.py` with `--apply`, then the app's `Scripts/import_engine_chains.py`,
`build_similar_hadiths.py`, `build_isnad_trees.py` and `build_hadith_attribution.py`, in that order.
