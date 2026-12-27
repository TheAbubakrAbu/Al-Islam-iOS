# Riwayah texts and madd colors: handoff

Written 2026-12-25 for whoever picks this work up next. It has two parts: where the correction of the riwayah texts stands (finished for now), and the step Abu asked for the same day: **"adding colors for all madd rules for other qiraat"**, which grew into **Reading Rules** and is built, off by default and uncommitted. The second part says what was asked, what was built, how it is checked and what is still open.

The long record of the text work is [Qiraat Sources Audit](Qiraat%20Sources%20Audit.md). Read its newest sections before touching a text.

## Part 1: the riwayah texts, where they stand

**Seven correction passes are done (2026-12-23 to 2026-12-25).** Every change was read on the printed page first.

| Texts | Corrections | Where they live |
|---|---|---|
| The twelve newer ones (Hisham, Ibn Dhakwan, Khalaf, Khallad, ad-Duri and Abu al-Harith of al-Kisai, Ibn Wardan, Ibn Jammaz, Ruways, Rawh, Ishaq, Idris) | 3,752 (3,726 words and 26 ayah boundaries) | `Resources/Data/Quran/Qiraah<Name>.json.deflate`, read through `qiraah.solidpack` |
| The seven older ones (Warsh, Qalun, ad-Duri and as-Susi of Abu Amr, al-Bazzi, Qunbul, Shubah) | 378 | `Resources/Data/Quran/qiraat.qpk`, and the engine's `sources/Qiraat/Qiraah<Name>.json` |
| Hafs | none: checked against print, nothing to correct | `quran.qpk` |

- **All of it is uncommitted.** This chat ran no `git commit` and no `git add`. The index holds files another chat staged; leave it alone and ask Abu before staging anything.
- **Nothing was built for or installed on Abu's phone**, by his word.
- **All 1,982 unit tests passed** at the end of pass 7.

### How a text is changed

Never edit a text file by hand. One file holds every correction and one script applies it.

- [Scripts/riwayah_errata.json](../../Scripts/riwayah_errata.json): a word row is `[surah, the riwayah's own ayah, word index, old, new, reason index]`. There are 268 reasons; never delete one, the next new index is 268. Read and write the file with `qr5/errata_io.py` in the tools folder below (`load`, `dump`, `save`), which keeps its one-row-a-line layout.
- `python3 -B Scripts/patch_riwayah_errata.py --dry-run`, then without the flag, then `--check`. It writes all nineteen texts, `qiraat.qpk`, the engine sources and `qiraah.solidpack`.
- Build rows by code point, never from pasted Arabic. A shaddah comes before its vowel.
- A word row that retypes a word an ayah-boundary row made must also be written into that boundary row's `new` words, or the line builder loses its place.

### What to rebuild after any text change

1. Printed lines: the engine's `sources/Qiraat/_staging-riwayat/pipeline/printlines_build.py --check`, after every pass, even when no word count changed.
2. Colors: `python3 Scripts/build_tajweed_v2.py --write`, then `python3 Scripts/build_solidpacks.py`.
3. Wasl signs: the engine's `scripts/al-islam/build_wasl_signs.py --app <this repo>`.
4. The Explorer index: install a build, launch with `-skipNotificationPrompt -displayQiraah "" -exportQiraatPlaces`, wait for "QIRAAT PLACES EXPORT done" in the log, then `xz -9e --check=crc32 -c <path> > Resources/Data/Quran/QiraatPlaces.json.xz`.
5. Fonts, when a text gains a new combination of signs: `python3 Scripts/patch_crowded_marks.py --check --list` (about three minutes).

Then the three text checks: `patch_riwayah_errata.py --check`, `Scripts/patch_riwayah_marks.py --check`, `Scripts/sukoon.py`.

### Where the detail is

- [Qiraat Sources Audit](Qiraat%20Sources%20Audit.md), sections dated 2026-12-23 to "2026-12-25, last": method, every group of rows, what was looked at and left.
- The scan tools, kept outside the repo: `~/.claude/projects/-Users-theabubakrabu-Downloads-Islam-Al-Islam-iOS/riwayah-census-tools/` (`qr2` to `qr9`, `backups`, `fontshot`).
- The printed volumes: twenty PDFs in `~/Downloads/Islam/qiraat-extraction-pdfs/`.

### Waiting on Abu's word (do not start without it)

- Rawh's surah 84 is numbered 25 ayahs.
- Ishaq and Idris 106:1, لِإِيلَٰفِ, is left as printed.
- Khalaf's 19 restored shaddahs draw uncolored.

## Part 2: Reading Rules for the other riwayat (built 2026-12-25)

### What Abu asked

- 2026-12-15: the madd lengths of all the qiraat, "you don't have to color them but just so I can know". That became The Madds of the Ten.
- 2026-12-20: the lengths in the Tajweed Legend.
- 2026-12-25: "Next step is adding colors for all madd rules for other qiraat."
- 2026-12-25, later: "Let's work on adding qiraah madd colors and fixing more words and also what other tajweed stuff could we add too? By default off though like I assume all the stuff that we don't have is just the same as hafs which is cool but by default keep the hafs adjacent stuff off so that it doesn't overcrowd things so basically two types of tajweed: telling the difference (what we have now) and then reading which has everything else".
- 2026-12-25, after seeing the two palettes side by side: "I lowkey like B but have a setting so if a person really just wants to only read that qiraah they can have A". B is the softened set, A is Hafs's colors at full strength.

So a riwayah now has two kinds of color:

| Kind | What it is | Default |
|---|---|---|
| Telling the difference | The colors of its printed volume (differs from Hafs, imalah, taqlil, the plural mim, Warsh's badal and leen, ...). Unchanged. | On |
| Reading | Everything Hafs's page colors: the madds, ghunnah, idgham, ikhfa, iqlab, qalqalah, the heavy letters, the letters written and not read. New. | **Off** (Abu's word) |

### What was built

**The engine.** [QiraahReadingRules.swift](../../iPhone/Quran/Qiraat/QiraahReadingRules.swift): `QiraahReadingRules.rules(in:hiding:)` reads one ayah's text and hands back a rule, or none, for every UTF-16 unit. Seventeen rules, with the same raw names and order as Hafs's `TajweedLegendCategory`. It knows no riwayah by name: what differs between readers is in their spelling (a bare noon, an open tanween, a small meem, the madd sign, a shaddah on the letter after a merged one), so one reader of that notation serves all nineteen texts. One thing no spelling says is handed in by the caller since 2026-12-26: `stoppingOnAddedYa`, true for Ibn Kathir's and Yaqub's four texts (`QiraahTajweedStore.stopsOnAddedYa(tag:)`), who say the ya they add to a word when they stop on it as well. Hafs keeps his own painter (`TajweedStore`); this engine is never used to draw Hafs.

**The madds** come from the finder, which now gives letters as well as words: `QiraatMaddFinder.letters(in:next:)` in [QiraatMadds.swift](../../iPhone/Quran/Qiraat/QiraatMadds.swift). The separated madd follows the page: a reader who keeps it at two counts has no madd sign there, so the letter is a natural madd (the eight texts in `LegendHeldMadd.pagesWithoutSeparatedSign`: Qalun, al-Bazzi, Qunbul, as-Susi, Ibn Wardan, Ibn Jammaz, Ruways, Rawh).

**The painter.** `QiraahTajweedStore.attributedText(... reading:)` in [QiraahTajweed.swift](../../iPhone/Quran/Qiraat/QiraahTajweed.swift) paints the reading layer first and the print's layer over it, so **the print's color wins on a shared letter**. An ayah the print leaves plain is still painted. Warsh's thin raa (the print's `raa_muraqqaqah`) takes the heavy color off that raa. Under Hide Dots the engine reads the dotted twin handed over as `fullText`. `shownReadingRules(...)` answers what a word card lists.

**The colors and the switches are Hafs's.** A reading rule is drawn in `TajweedLegendCategory.color` (custom colors included) and is shown when Hafs's switch for that category is on (`isTajweedCategoryVisible`). One master switch sits over them: `showRiwayahReadingRules` in [Settings.swift](../../iPhone/Settings/Model/Settings.swift), off by default, in the QuranDisplay slice, in the cloud manifest, and part of `tajweedCategoryVisibilitySignature` so every baked color notices it. `settings.riwayahReadingRules` is nil while it is off.

**Soft, or in full color.** The reading rules are drawn softened: each color 45% of the way to the text's own color (`ReadingRuleTone.soft`, in `QiraahTajweed.swift`), paler in the dark theme and deeper in the light one, so the print's colors, which are never softened, stand out. `riwayahReadingRulesFullColor` (off by default, same slice, cloud manifest and signature) draws them in Hafs's colors as they are. The two travel together as one value, `QiraahReadingLayer` (the rules and `fullColor`), which is what `settings.riwayahReadingRules` hands every painter and what the paint cache and the composed page keep, so a change of strength repaints exactly what a change of rules does. A grey is not softened: see the decisions below.

**Where it shows.** The list reader, page mode, the ayah sheet and the word card (a new "Reading Rules" list under "In This Riwayah"). The comparison surfaces do not take it: they are for telling the difference.

**The Legend.** [TajweedLegendView.swift](../../iPhone/Quran/Tajweed/TajweedLegendView.swift): a Reading Rules card (a name, one line, a switch) stands between "Colored in the Mushaf" and the Madd group on both pages of a riwayah's Legend. On, the madd tiles and their example words take their colors (`LegendHeldMadd.paintedSample`) and the other groups of Hafs's Legend (all but its madd groups, which the riwayah's own Madd group replaces) come in under them. With Tajweed colors off the switch is disabled and its line says why. While it is on, the card has a second row under a hairline, **Full Color**, with its own switch (`LegendLeadRow`, two rows on one `legendLeadSurface`). The tiles, counts, example words and cards of the reading rules are softened with the page (`\.legendSoftColors` in `LegendKit.swift`, set on those tiles alone), so a color on a tile is the color on the page, and the riwayah's own tiles keep their full colors beside them. The word card's Reading Rules list is softened the same way. Since 2026-12-25 every Legend tile wears its color on its own surface (Design Grammar, section 17); a reading-rule tile wears the softened one. It is not in Settings: the HIG asks for an option like this "in the screens they affect" (Settings, task-specific options).

**Other targets.** `QiraatMadds.swift` and `QiraahReadingRules.swift` are in the iPhone, Watch, Widget and Complication targets, because `QiraahTajweed.swift` is. Only the iPhone passes `reading:`.

**What's New:** item `4.7.0-riwayah-reading-rules`.

### Decisions taken, and whose they are

| Decision | Taken | By |
|---|---|---|
| Off by default | Yes | Abu |
| Which rules | All seventeen of Hafs's, not the madds alone | Abu ("reading which has everything else") |
| Colors | Hafs's, drawn softer (B). Full Color in the Legend brings them back as they are (A). | Abu, from screens of both: "I lowkey like B but have a setting so if a person really just wants to only read that qiraah they can have A" |
| How soft | 45% of the way to the text's color, the amount in the pictures he chose from | Abu's pick of the picture; the number is mine |
| A grey rule (the silent letters) is not softened | A softened grey is 1.5:1 against white text in the dark theme (2.1:1 as it is), so a silent letter stopped looking silent. One line in `ReadingRuleTone.soft`. | Me, told to Abu |
| Where Full Color lives | A second row of the Reading Rules card, only while that is on | Me |
| A shared letter | The print's color stays | Me |
| The separated madd of a reader who keeps it short | Follows the page: natural color where there is no sign | Me |
| The per-rule switches | Hafs's own, shared | Me |

Where the colors meet: Hafs's separated-madd pink beside the print's magenta, his joined-madd red beside the print's red (taqlil, imalah), his heavy-letter blue beside the print's blue and cyan. Softened, the reading colors step back from those. The word card names both layers in words, so nothing is told by color alone.

### How it is checked

[QiraahReadingRulesTests.swift](../../UnitTests/QiraahReadingRulesTests.swift), twenty-three tests (twelve from the first round, seven from the second pass and four from the third, both below):

1. **Hafs is the answer key.** The engine run on Hafs's text against what Hafs's painter paints, letter by letter, over the whole Quran (187,086 painted letters). They differ in 14 ayahs, each pinned with its count. All 14 were read: they are oddities of Hafs's painter, listed under Still open.
2. **Every madd sign has its kind** in all twenty texts. One is left over and pinned: Qunbul 41:28, ٱلَّذَيۡٓنِّ, where the page prints the sign and the app follows the page.
3. **How often each rule comes**, pinned for all twenty texts in the order of `QiraahReadingRule.allCases`, each text read as its own reader stops (`stopsOnAddedYa`). The separated madd is exactly 0 for the eight texts above and for no other.
4. Spot checks, one test each: a lam written once, Warsh's alif after the article, as-Susi's merged last letter, Abu Jafar's noon before kha, Warsh's thin raa, the seven of the second pass (the last raa after a leaned alif, an eased second hamzah, Warsh's emptied hamzah seat, the noon before a doubled ta, the alif read as a ya, an eased hamzah after a heavy raa, as-Susi's merged waw and ya), and the four of the third (a ط gone into a doubled ت, the added ya at a stop, which four readers the app reads that way and that it reaches a word's card, a changed hamzah after a joining alif).
5. The print's colors stay on top; the switch is off by default and follows Hafs's switches.
6. Soft, or in full color: Full Color is off by default and a flip changes the repaint signature; a heavy letter is drawn 45% of the way to the text's color in light and in dark, and in Hafs's own color with Full Color on; a grey is the same either way; the letters the print colors are the same either way.

The whole unit suite passed with the soft colors in (2,040 tests, 6 skipped, 0 failures, 2026-12-25). After that run the row of letters inside a rule's card was softened too (three lines in `LegendRuleCard`), and the reading-rules, Legend, settings-slice and rule-order tests were run again on that build (39 tests, 0 failures).

After the second pass (2026-12-26, the build with all seven fixes and the Legend's colored tiles): the nineteen reading-rule tests pass, and in the whole suite (2,121 tests, 6 skipped) every suite of this work passes: `QiraahReadingRulesTests`, `QiraatMaddTests`, `QiraatPlaceTests` (so the Explorer index needed no new export after the 9:71 row), `WaslSignTests`, `LegendRuleTests`, `TajweedLegendExampleTests`, `SettingsSliceTests`, `WhatsNewTests`. Four tests failed, none of this work: three in `CapitalsInsideWordsTests` (another chat's work in progress) and `AskAIThemeResolverTests.testEveryPointedPhraseStandsInItsHadith` (two Tirmidhi phrases, 2398 and 2485, left behind by a change to the hadiths' English).

After the third pass (2026-12-26, the build with its three fixes and the Beta mark): the eight suites of this work pass (102 tests, 0 failures), and in the whole suite (2,137 tests, 6 skipped) one test fails, `IslamLibraryCatalogTests.testEveryIslamPageHasTheSettingsGear`, on two Islam tab pages (`InheritanceView`, `JournalView`) that this work does not touch. Looked at in the reader before and after, with Full Color on: Rawh 13:34 (the alif of عِقَابِۦ from ending madd to natural) and Qalun 5:30 (the ط of بَسَطۡتَّ from bounce to grey). Not checked: a real phone, VoiceOver, the iPad.

`QiraatMaddTests` still pins the word counts. The scan corrected them: about 240 madds had been missing from The Madds of the Ten, Hafs's separated madd is 3,220 words and not 3,216 (four أَهَٰٓؤُلَآءِ), as-Susi's 41 ٱللَّه هُّوَ no longer read as a solar lam, and Warsh's long vowel before an article whose lam took a hamzah's vowel (فِي اِ۬لَارۡضِ) is dropped in connected reading.

Cost: the engine reads the nineteen texts and Hafs whole in about 5 seconds of processor time in an optimized build, about 0.04 ms an ayah (measured on a busy Mac, so rough), and the store keeps every finished paint.

### The words that were looked at

"Fixing more words" was run as a scan by the new engine: every place it could not read was read on the printed page. **No row was added to the corrections file this round.** What was looked at and left:

- **Qunbul 41:28** ٱلَّذَيۡٓنِّ: the page prints the madd sign for Qunbul and not for al-Bazzi, and neither at 28:27. The app matches.
- **أَنَا before a hamzah (Qalun, Warsh):** Islamweb's page prints a ring over the alif (7:11); the Complex's own Warsh v2.1 types a bare alif. The app follows the Complex.
- **Warsh's ٱلَّٰٓـِٔي** (33:4, 58:2, 65:4 twice): the app matches the Complex's v2.1 typing (lam, U+06EA, ya), which its own fonts draw with no shaddah, long alif or madd. Islamweb's page prints the lam with a shaddah and a fathah, a dagger alif with a madd, a large dot, and a ya with a ring. **Closed 2026-12-25: left as the Complex types it.** The Complex's own printed Warsh mushaf (page 418) sets the word the way its v2.1 text types it, in the Maghribi convention; the Islamweb volume is a second house's setting of the same reading. Both are right, and the app follows the Complex for the seven older texts, so no row was written.
- **The order of the marks in ٱلَّٰٓءِ** (Qalun four times, Ruways 33:4, Rawh 33:4, Qunbul): typing order only. It belongs to the orthography chat's `patch_riwayah_marks.py`.
- Susi and Duri 77:11, Ruways 55:52 and Ibn Wardan 5:34 are right as they stand.

### The second pass (2026-12-25, later)

Abu: "I want u to do another pass making sure everything is good ... Make sure everything is good and correct with qiraat. After colors are confirmed 100% go back to words and letters and comparing to the print."

**How the colors were checked.** Three new witnesses, each read to the end. The scripts named below, and the small harness that runs the engine outside the app, are kept outside the repo in `~/.claude/projects/-Users-theabubakrabu-Downloads-Islam-Al-Islam-iOS/riwayah-census-tools/qr8-reading-rules/` (their paths point at a scratch folder that is gone, so set the paths first):

1. *The two narrators of one reader, rule by rule.* For each of the ten pairs, every word the two texts spell with the same letters and the engine paints differently was listed by kind (`pairdiff.py`; Hisham and Ibn Dhakwan 211 letters, Shubah and Hafs 187, al-Bazzi and Qunbul 94, Ruways and Rawh 108, Abu al-Harith and ad-Duri 54, Ibn Wardan and Ibn Jammaz 5, Ishaq and Idris 0; Khalaf and Khallad, ad-Duri and as-Susi, Warsh and Qalun in the thousands, each one rule of the reader: the ghunnah, the great merging, the long separated madd). Every kind is a difference the books give between the two, except the slips below.
2. *The print's own colors against the engine.* Each letter the printed volume inks for a rule (merging, leaning, sakt, al-Bazzi's doubled ta, Abu Jafar's hidden noon, Warsh's thin raa and heavy lam) was set against the rule the engine gives the same letter, in all nineteen texts (`printvs.py`). No cell disagrees: a merged letter is grey, a leaned raa is never heavy, a noon the print marks hidden is hidden.
3. *Hafs as the answer key*, after every change: the same 14 ayahs, nothing new.

**Seven slips of the engine, fixed, each with a test.**

| What was wrong | Where | Now |
|---|---|---|
| A raa stopped on after a leaned alif was heavy | Warsh, ad-Duri, al-Kisai's ad-Duri, Khalaf: ٱلنّٜارِ at an ayah's end | Thin: the lean is still heard at the stop (an-Nashr, the chapter of the raas) |
| The eased second hamzah of two that meet between words was greyed as a joining alif | Nafi's two, Ibn Kathir's two, Abu Amr's two, Abu Jafar's two, Ruways: يَشَآءُ اِ۪لَىٰ | Read. It keeps its own vowel, where a joining alif carries the vowel before it, and that tells them apart |
| Warsh's emptied hamzah seat after a moved vowel was plain, and its long waw unpainted | قَدُ ا۟وتِيَ, كُفَّارٌ ا۟وْلَٰٓئِكَ | The seat is grey, the waw a natural madd |
| The noon before al-Bazzi's doubled ta was greyed as merged | al-Bazzi 11:3, 11:56, 24:52, 26:220, 33:52, 60:9, 92:14; Ruways 92:14 | Hidden (ikhfa): two resting letters meet there and nothing merges (an-Nashr, the chapter of his doubled ta) |
| The alif of لِاَهَبَ was greyed as a joining alif | Warsh, Ruways, Rawh 19:18 | Read: it is written for the hamzah and read as a ya (لِيَهَبَ). A joining alif stands before a letter with no vowel; this one does not |
| The eased hamzah of أَرَٰ۬يۡتَ took the heavy raa's color | Qalun, Ibn Wardan, Ibn Jammaz, 34 places each | Plain: it is a letter of its own |
| A و or ي merged into the same letter in the next word was painted as a long vowel | as-Susi, 26 places: هُو وَّٱلَّذِينَ, يَاتِي يَّوۡمٞ, خِزۡي يَّوۡمِئِذٍ | Grey, a merged letter: a long vowel never merges, so the shaddah after it says which it is |

The pinned counts moved only where these say they should (the test's table has every number).

**The words.** Two scans over the eight texts in the Madani and Basri notation (about 10,800 dotted joining alifs each): the vowel every joining alif carries against the last sound of the word before it, and the dot that says how the word is begun, by skeleton. One slip, typing only: **Ruways and Rawh 9:71** نَبَأُ اَ۬لَّذِينَ carried a fathah where the word before ends in a dammah (a leftover of the earlier row that gave نَبَأ its dammah). The page draws the plain joining sign, so nothing was read differently. Corrected through the errata (reason 203, one row in each text; 3,754 corrections in the twelve now) and every script check rerun: the line tables, the colors and the joining signs are unchanged. The seventeen skeletons that take two begin-signs are all homographs or readings. A third scan, over all twenty texts: every tanween's shape and every vowelless noon's sign against the letter read next (about 13,700 signs a text). No sign is out of place anywhere, and each reader's own usage shows exactly as the books give it (Abu Jafar's noon hidden before غ and خ with his three exceptions, the Madani print's sukoon on a noon before ي and و, the last tanween of a surah drawn for the next surah in Hamzah, Khalaf al-Ashir and Warsh). The table is in the Qiraat Sources Audit.

**Looked at on the page and left.** Qunbul 41:28 ٱلَّذَيۡٓنِّ again, this time on the printed volumes of both narrators: Qunbul's page draws the madd sign over the ya and al-Bazzi's does not, and neither draws it on هَٰتَيۡنِّ at 28:27, exactly as the texts have it. Abu Jafar's وَتُـُوِي at 33:51 and تُـُوِيهِ at 70:13 (an open item of the earlier passes): the page draws the ت in magenta and, in red on a kashida, a small sign from a face of its own (`Hamdy4`, used at these two places and nowhere else in the volume), smaller and lower than the volume's dammah. It is most likely the small waw of a hamzah turned into a waw (تُووِي). Typed as a small waw it draws beside the kashida in the app's faces, further from the page than the dammah does now, so the word stays as it is until someone settles which sign it is; no rule depends on it.

### The third pass (2026-12-26): marked Beta, and a last scan

Abu: "Make sure to mention that the other tajweed colors are beta and could gave issues okay do a final scan of everything with qiraat whether colors or anything".

**Beta, said in three places.** The app's own mark (`BetaBadge`, the orange BETA capsule the beta riwayat already wear) stands after the name "Reading Rules" on the Legend's card (`LegendLeadRow(beta:)`) and after the "READING RULES" heading on a word's card (`wordRuleList(beta:)`). The card's line says why: "They are worked out from the spelling instead of taken from a print, so they may have mistakes." (the short page: "Madd, ghunnah and more. May have mistakes."). The What's New item is now "Reading Rules in the Other Riwayat (Beta)" and ends with the same sentence. The print's own colors are not beta and carry no mark.

**What was run again, all clean.** `patch_riwayah_errata.py --check` (every correction is in the texts, and `qiraat.qpk` matches its sources), `patch_riwayah_marks.py --check` (every text typed the one way), `build_tajweed_v2.py` without `--write` (all nineteen color tables rebuild to the shipped ones: 0 ayahs differ), and Hafs as the answer key (the same 14 ayahs).

**A new witness: every letter against Hafs, by its signs.** For each letter of the nineteen texts: its marks, the rule the engine gives it, and the letter read next (and, in a second listing, the letter before). Every combination that never occurs in Hafs's own painted text was listed: 519 looking forward, 546 looking back. All of the first and the rarer half of the second were read. Nearly all are notation (a vowel-typed joining alif, a leaning dot, the opening letters as the Madani pages write them). Three were slips of the engine:

| What was wrong | Where | Now |
|---|---|---|
| A ط under its rest sign before a doubled ت was painted as a bounce | Qalun and Warsh, four words each: بَسَطۡتَّ, أَحَطۡتُّ, فَرَّطۡتُّمۡ, فَرَّطۡتُّ | Grey, as Hafs's bare one (بَسَطتَ): it goes into the ت and has no bounce |
| An ayah that ends in an added ya was painted as the other readers stop on it: an ending madd before it, a bounce on a final ب, د or ق, a heavy raa in يَسۡرِۦ and وَنُذُرِۦ | Rawh and Ruways 83 ayahs each, al-Bazzi and Qunbul 5 each | These two readers say that ya at a stop too (an-Nashr, the chapter of the added ya), so the ayah ends on a long vowel: an ordinary long vowel before it, no bounce, a thin raa. This is the one place the engine is told about the reader |
| A resting hamzah after a joining alif that the reader turns into a long vowel was left plain, and its و seat greyed | Warsh 12 and as-Susi 11 of their 16 such words (اُ۪يتِنَا, اَ۪يتُونِي, اِ۟وتُمِنَ; the rest follow a kasrah and were already right), Abu Jafar's two 7 each (اُ۪ىُتِنَا) | A natural madd on the seat. Where Abu Jafar's page writes a small letter after the seat (اَ۪ىٰتِنَا, اِ۟وۧتُمِنَ) that letter was already the long vowel. In every one of these 37 places the print colors the seat itself (the letter that differs from Hafs), and the print's color wins, so the reader looks the same as before unless that print rule is hidden in the Legend |

One more thing came out of the second: **a small waw or ya after the last letter said is not painted at an ayah's end**, whoever it belongs to. Hafs's painter already left the pronoun's (بِهِۦ) unpainted there; the same now holds for the waw of the plural meem (al-Bazzi, Qunbul, Abu Jafar's two: 42 or 43 ayahs each, Warsh 11) and for the added ya of the readers who drop it at a stop (Warsh 26, the others 1 to 6).

Each has a test, the pinned counts moved in twelve texts and only by these, and Hafs's answer key did not move.

**A text question, closed with no change.** Warsh 46:31 (his numbering) has أَوۡلِيَآءُۖ اوْلَٰٓئِكَ with a bare alif, where his other 34 ا۟وْلَٰٓئِكَ carry the small zero. It is not a missing sign: the Complex's own Warsh file (v2.1) types the second of two hamzahs with the same vowel as a bare alif (27 times after a fathah, 17 after a kasrah, and this one, the only two dammahs that meet in the Quran; the table is in the Qiraat Sources Audit), and the 34 with the zero are a different thing, a hamzah whose vowel moved onto the word before.

**Also read and left:** al-Bazzi's لَأُاْقۡسِمُ (75:1, the Complex's typing of his reading), Yaqub's merged ت in رَبِّكَ تتَّمَارَىٰ (painted grey, right), as-Susi's bare last letter where an ayah's end merges into the next ayah (painted as stopped on, like every ayah's end).

**Settled the same day:** "should for legend it be centered rather than leading?" Shown both on real screens, Abu chose centered ("yes keep going centered"). A Legend tile that shares its row sets its name, dot and line under the word's middle; a tile as wide as the page keeps the near edge (Design Grammar, section 17). The test-only switch that drew both is gone. Checked on the build of 2026-12-27: the eight suites above with the theme, chip and Islam library ones (130 tests, 0 failures, the Settings gear test among them now), and the Hafs, Warsh and Signs pages on screen, at the largest ordinary text size and at an accessibility one.

### Still open

1. **Hafs's own painter**, found by the answer key and not touched: the lam of the Name after a tanween painted heavy at 7:164 and 11:31 (`shouldUseHeavyAllahLam`); a small ya that is a consonant painted as a madd (7:196, 25:49, 46:33, 75:40); the eased hamzah's alif at 41:44. `UnitTests/TajweedPaintTests.swift` and that painter belong to another chat.
2. **Not looked at:** a real phone, VoiceOver, the iPad. (Looked at on the iPhone 17 Pro simulator: Warsh and Qalun, dark and light, and the Legend at an accessibility text size, where the card stacks like the page's first card.)
3. **Rules that could come later**, none of them the same as Hafs: what a reader does at a stop (Hamzah's and Hisham's stop on a hamzah, al-Kisai's leaning of the feminine ha), the eased hamzah and the moved vowel (naql) as rules of their own where the print does not ink them, and the stop-only madds, which Hafs's page does not paint either.

### Reference tables

**The lengths, as the app holds them:**

| Madd | Counts |
|---|---|
| Muttasil | 6: Warsh, Khalaf, Khallad. 4 or 5: Hafs, Shubah. 4: everyone else |
| Munfasil | 6: Warsh, Khalaf, Khallad. 4 or 5: Hafs, Shubah. 4: Hisham, Ibn Dhakwan, both of al-Kisai, Ishaq, Idris. 2 or 4: Qalun, ad-Duri of Abu Amr. 2: al-Bazzi, Qunbul, as-Susi, Ibn Wardan, Ibn Jammaz, Ruways, Rawh |
| Lazim | 6: everyone |
| Badal | 2, 4 or 6: Warsh. 2: everyone else |
| Leen before a hamzah | 4 or 6: Warsh alone |

**The madd sign in each text** (counted 2026-12-25; the second number is a rough count of signs on a word's last letter, which is the separated madd written long):

| Text | Madd signs | On a word's last letter |
|---|---|---|
| Warsh | 6,336 | 3,298 |
| Khalaf, Khallad | 5,677, 5,678 | 2,547 |
| Ishaq, Idris | 5,673 | 2,550 |
| ad-Duri and Abu al-Harith of al-Kisai | 5,672 | 2,549 |
| Shubah | 5,670 | 2,543 |
| Hisham, Ibn Dhakwan | 5,647, 5,650 | 2,523, 2,524 |
| ad-Duri of Abu Amr | 5,551 | 2,467 |
| Qalun | 2,424 | 38 |
| Qunbul, al-Bazzi | 2,398, 2,380 | 23, 51 |
| Ibn Wardan, Ibn Jammaz | 2,395, 2,394 | 25 |
| Ruways, Rawh | 2,384, 2,381 | 23 |
| as-Susi | 2,341 | 23 |

So the page itself separates the readers: those who lengthen the separated madd have the sign on it, and those who keep it at two do not. Qalun's volume prints his short way, ad-Duri's his long way.

### Rules that are easy to miss here

- **Other chats edit this folder at the same time.** Keep edits small. Do not save `Resources/Localizable.xcstrings` by hand; new words go in code with `String(localized:)`. Fonts and `UnitTests/TajweedPaintTests.swift` belong to the orthography chat; `QiraatNumbers.swift`, its tests and `QiraatVariants.json.xz` to another; `quran.qpk` and the footnotes files to another.
- **Tests:** always `-only-testing:UnitTests`. While other chats build, copy the built products and the `.xctestrun` file aside after a good build and run `xcodebuild test-without-building` from the copy; a failed shared build deletes the good app.
- **Pictures of a riwayah page:** launch with `-skipNotificationPrompt -launchTabQuran -quranListMode -lastRead S:A -displayQiraah "<tag>"`, where the ayah is the riwayah's own number. `-displayQiraah ""` switches the newer riwayat on (needed before the unit tests); `-betaQiraatLocked` tidies up and needs about twelve seconds.
- **This is a color layer only.** It must not change one letter of any text. If the work turns up a word that looks wrong, read it on the printed page and add a row to the corrections file; never fix it in the painter.
- **What's New:** the line is in release 4.7.0 of [WhatsNewNotes.swift](../../iPhone/WhatsNewNotes.swift) (`4.7.0-riwayah-reading-rules`). Update it, do not add a second one.
- **Do not build for or install on Abu's phone** unless he asks.
