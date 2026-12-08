# Mushaf page and line table fixes

Raised on 2026-12-04 in a private review of the Quran Tajweed Engine's `data/mushaf/` tables. This file gives the questions in our own words and names nobody.

**Status, 2026-12-06: every item below is fixed in the working trees of both repos. Nothing is committed or pushed, and the reply has not been sent.** What is left is listed under [Still open](#still-open).

The same file lives in the engine at `Quran-Tajweed-Engine/docs/mushaf-table-fixes.md`; keep the two in step.

## What was asked

The questions, in our words:

1. **Numbering.** The documentation said the page tables cover all 6,236 Hafs ayah ids, but the entry counts differ by riwayah (Warsh 6,214, al-Bazzi 6,220, ad-Duri an Abi Amr 6,217). Are the references in each print's own numbering? Is there a verified cross-reference for merged and split ayahs?
2. **Al-Fatihah.** Several tables put its last ayahs on page 2 (Warsh and al-Bazzi 1:6 to 7, as-Susi 1:5 to 7). Is that the print, a page-boundary convention, or a mapping error?
3. **Counts.** Ruways has 6,204 entries and Rawh 6,206. Which counting traditions and source editions are these, and is the difference intended? Another source gives 6,218 for one ad-Duri edition, against 6,217 here.
4. **Line tables.** Are the offsets UTF-16 units, Unicode code points, or something else? Does an omitted ayah mean no line break or missing data? Which text revision do they index?
5. **Method.** How were the tables made and checked, what are the known limits, and is there verified reference data to check all twenty against?

## What was found

The al-Fatihah report was the visible end of a much bigger error.

- **The page tables were wrong far beyond al-Fatihah.** The 19 non-Hafs tables came from the tajweed extraction's stage 2 (`Scripts/tajweed-extraction/tj_stage2_v3.py`), which aligns page **images** to the text. Rebuilt from each facsimile's text layer, **3,177 ayah entries moved** (11 to 580 per table). Almost all were the first ayah of a page that had been put on the page before; a few were two or three pages off.
- **Why al-Fatihah landed on page 2.** On pages 1 and 2 every line is short and centred, so stage 2 could not tell a heading from a line of text. Reproduced on Warsh: it laid al-Fatihah's words over the surah-name, ayah-count and basmalah lines, and pushed ayahs 6 and 7 onto page 2's heading lines.
- **The app never used those tables.** `QiraahTajweedStore.pageTable(for:)` has no callers; the app pages a non-Hafs riwayah by the Hafs page of the aligned ayah (`hafsPageTable` in `MushafReader.swift`). So the error was only ever visible through the engine. The line tables are inert in the app too (`MushafComposeConfig.printLines` is nil).
- **The docs described the numbering and the line format wrongly** (sections 1 and 4), in `docs/10-mushaf.md` and in all seven ports.
- **The Hafs table was on another edition's pages** (section 6).
- **Two engine ports dropped ayahs.** Rust and Go listed a page's ayahs by walking the Hafs ayah count, so a riwayah with more ayahs in a surah than Hafs lost the extra ones: 310 ayahs across twelve riwayat (Ruways 2:287, al-Bazzi 112:5 and 114:7, Warsh 67:31, Hisham 20:136 to 20:140 among them).
- **The line tables broke al-Fatihah 1:1 in its middle in ten riwayat.** Where the basmalah is not al-Fatihah's first ayah, the print sets it as an unnumbered line, and its four words were being counted as the ayah's.

## Where the data comes from now

| Engine file | Source | Built by |
|---|---|---|
| `data/mushaf/pages/hafs.json` | every ayah's `page` in the engine's `data/quran.json`, which the import now copies from `sources/Quran.json` | `Scripts/mushaf-pdf/sync_pack_pages.py --engine` (app), then the importer's `quran-text` section. The importer refuses a table that differs from the app's `quran.qpk`. |
| `data/mushaf/pages/<slug>.json` (other 19) | the `"pages"` key of the app's `Resources/Data/Quran/Tajweed<Name>.json.deflate` | `sources/Qiraat/_staging-riwayat/pipeline/printpages_build.py` (engine repo), new. It rewrites only that key. |
| `data/mushaf/lines/<slug>.json` (8 with text) | the app's `Resources/Data/Quran/Lines<Name>.json.deflate` | `pipeline/printlines_build.py` |
| `data/mushaf/print-numbering.json`, and the count fields of `index.json` | `sources/Qiraat/print-numbering.json` and `print-lines.json` (facts only, no text) | written by the two builders above |

So **data fixes go into the app first**, then the engine is re-imported. `Scripts/build_tajweed_v2.py` now carries the shipped `pages` over as they stand, so a tajweed rebuild cannot bring the stage 2 pages back.

To redo it: `python3 printpages_build.py --write` and `python3 printlines_build.py` in the pipeline folder, rebuild the `tajweed` and `lines` solidpack families in the app, then in the engine `python3 scripts/import-al-islam-data.py --only quran-text,mushaf`, `node scripts/build-data.mjs` and `node scripts/sync-package-resources.mjs`.

## 1. Page tables use the text's numbering: not Hafs IDs, and not always the print's

`docs/10-mushaf.md` said every table covers all 6,236 Hafs ayah ids. That was false. Each table is keyed by the ayah numbering of **the riwayah's own text**.

| Table | Entries | Count | The facsimile |
|---|---|---|---|
| hafs, shubah, khalaf, khallad, abu-harith, duri-kisai, ishaq, idris | 6,236 | Kufi | agrees, every surah, every printed number |
| hisham, ibn-dhakwan | 6,226 | Shami | agrees |
| buzzi | 6,220 | Makki | differs in 2 surahs (at-Tariq, ash-Shams) |
| qunbul | 6,220 | Makki | 6,222 markers; differs in 4 surahs |
| duri | 6,217 | Madani (earlier) | **6,204 markers, the Basran count**; differs in 40 surahs |
| susi | 6,217 | Madani (earlier) | **6,204 markers, the Basran count**; differs in 41 surahs |
| warsh | 6,214 | Madani (later) | 6,213 markers; al-Mulk is 30 in the print, 31 in the text |
| qaloon | 6,214 | Madani (later) | 6,214 markers, but divided differently in 15 surahs |
| ibn-wardan, ibn-jammaz | 6,214 | Madani | agrees, except that al-Qiyamah's printed numbers skip 16 |
| rawh | 6,206 | Basri | agrees (it numbers al-Inshiqaq to 25) |
| ruways | 6,204 | Basri | agrees |

Three things worth knowing:

- The Qalun facsimile, and Abu Ja'far's two tables, share one division, surah for surah. It is not Warsh's: it differs from Warsh in 15 surahs.
- The as-Susi facsimile's division is the Ruways table's, surah for surah. The ad-Duri facsimile differs from it in two places, both checked by eye: the ornament of Ibrahim 32 is a blank in the PDF, and it ends an ayah at وَٱلۡحَقَّ أَقُولُ in Sad (86 against 85).
- Surah banners in these prints are not reliable (the Qalun banner for Sad says 88, its markers end at 86). Count markers.

**Fix.**
- [x] Engine: `docs/10-mushaf.md` rewritten: the keys are the riwayah's own numbering, each table's count, where each facsimile differs.
- [x] Every remaining table's markers checked the same way (all twenty, by `printpages_build.py`, which reports marker counts and printed numbers for every surah).
- [x] `index.json` says which case each table is in (`numbering`: `print` or `text`), and the new `data/mushaf/print-numbering.json` lists every surah a facsimile divides differently, with both counts.
- [ ] A text-to-print cross-reference for the eight `text` tables (so a reader can look an ayah up by the number printed on the facsimile) is **not** built. `print-numbering.json` says where one would be needed. Separate task, if anyone asks for it.

## 2. al-Fatihah assigned to page 2 in eight tables

A mapping error, not the print. See "What was found" for the cause.

**Fix.**
- [x] App: root cause found and reproduced (stage 2's alignment on the opening pages).
- [x] App: the 19 `Tajweed<Name>.json.deflate` packs carry the rebuilt `pages` (only that key changed; every other key is byte for byte what it was), and `tajweed.solidpack` is rebuilt.
- [x] App: `RiwayahPageTableTests` (in `UnitTests/SurahPageLengthTests.swift`): every pack has a full table, al-Fatihah is on page 1 and 2:1 on page 2, pages run in order and cover 1 to 604, and six known boundaries. 4 tests pass.
- [x] Engine: re-imported (mushaf sections only), and the same checks added: the importer refuses a table that breaks them, and the conformance vectors `mushafPage`, `mushafAyahsOnPage` and `pageForAyah` pin them in all seven ports.
- [x] Scan every table for any ayah whose page is lower than the ayah before it, or that jumps more than one page: none, and every table covers pages 1 to 604.

## 3. Ayah counts

Answered in the table in section 1. The two questions asked:

- **Ruways 6,204 against Rawh 6,206.** Intentional: each table follows its own facsimile, and the Rawh facsimile numbers al-Inshiqaq 1 to 25 where the Ruways one has 23. It is the only surah where the two differ.
- **ad-Duri 6,217 against their source's 6,218.** 6,217 is the count of the text we publish (KFGQPC's, the earlier Madinan count). The facsimile shipped beside it does not use that count at all: it has 6,204 markers, the Basran count. We have no edition with 6,218.

**Fix.**
- [x] Rawh: documented.
- [x] ad-Duri and as-Susi: the facsimiles' markers counted (6,204 each); both numbers recorded in `index.json` (`ayahCount`, `printAyahCount`) and in the docs.
- [x] `index.json` carries `ayahCount`, `countTradition`, `numbering` and `printAyahCount` for every riwayah.

## 4. Line tables were documented wrongly

The values are not character offsets. Each is `token * 2 + full`:

- `token` indexes the ayah's text split on single spaces, counting every token, a sign standing alone included. `token` equal to the number of tokens means the line starts at the ayah-number ornament.
- `full` is 1 when the printed line fills the width (justify it), 0 for the print's short lines.
- An omitted ayah means no printed line starts inside it.
- The offsets index the text the engine publishes for the riwayah, in the same release.

**Fix.**
- [x] Engine: the `lines/<slug>.json` section of `docs/10-mushaf.md` rewritten.
- [x] Engine: the line-break docstring fixed in all seven ports. `lineBreaks()` still returns the packed ints (no API change); returning `{ token, full }` objects is left as a possible later change.
- [x] Engine: the approximate ayahs are published (`linesByWordCount` in `print-numbering.json`: Hafs 5, Shubah 9, Warsh 12, Qunbul 72, ad-Duri 76, Qalun 87, al-Bazzi 134, as-Susi 137).
- [x] The text mismatches are gone: the tables are rebuilt from the current texts (ad-Duri 4:44, as-Susi 4:44 and 71:26 changed; Khalaf 53:23, Ibn Wardan 12:51 and Ruways 5:92 to 5:93 in the app only).
- [x] al-Fatihah 1:1 no longer breaks in its middle in the ten riwayat whose basmalah is an unnumbered line.
- [x] `printlines_build.py` reads the app's current packs through the new `pipeline/apptexts.py`; it no longer needs the `-dumpPrintTokens` dump.

## 5. Method and known limitations

- [x] Engine: "How these tables were made", "What changed in 1.3.0" and "Known limitations" added to `docs/10-mushaf.md`.
- [x] Engine: Islamweb added to `CREDITS.md` as the source of the facsimiles.

The limitations, in short: machine-made and not checked against an independent reference; no Hafs cross-reference in these tables; eight tables follow the text where the facsimile numbers differently; one page placed by counting words (Qalun 14:27, and the count is exact there); inner line starts placed by proportion in the ayahs listed.

## 6. The Hafs page table was on the wrong edition

56 ayahs on 25 page boundaries, and the page ranges of surahs 80, 84, 88, 90, 94 and 96, carried the 1441 AH print's pages. The app, and the Hafs facsimile the engine ships, follow the Madinah 1421 AH layout.

**Fix.**
- [x] `python3 Scripts/mushaf-pdf/sync_pack_pages.py --engine` run from the app (68 page fields written to the engine's `sources/Quran.json`).
- [x] Engine: `import_quran_text()` copies `page`, `pageStart`, `pageEnd` and `numberOfPages`; re-imported.
- [x] Engine: the juz and page API reads the corrected pages; the `pageForAyah` vectors pin 16 of them, and a `filterByCounts` case pins the 30 one-page surahs (was 24).
- [x] The importer refuses a Hafs table that differs from the app's `quran.qpk`. The table read off the Hafs facsimile by the new method also equals it on all 6,236 ayahs.

## How it was checked

- The method checks itself on Hafs: the table read off the facsimile equals the app's own Hafs pages on every ayah.
- In fourteen of the twenty tables every ayah of the text matches one marked ayah of the print, one to one.
- App: `RiwayahPageTableTests`, 4 of 4.
- Engine: all seven ports' suites on the final data, with the new vectors, no failures: JavaScript 189 tests, Swift 193, Kotlin 172, Dart 168, Rust 188, Go 176, Python 175 (rerun on 2026-12-06 after the documentation pass; Kotlin gained one test there). The new `mushafAyahsOnPage` vectors failed in Rust and Go before their fix (four of nine cases) and pass after it. pytest is not installed on this Mac, so the Python tests were run by calling each test function in turn.
- Three oddities in the facsimiles' numbering (al-Qiyamah in Abu Ja'far's two, as-Saffat in Qalun, Ibrahim in ad-Duri) were looked at on the page.

## Still open

- **Commit and release.** Both working trees are uncommitted. The engine's tree also holds the rest of the unreleased 1.3.0 work.
- **The reply.** The 2026-12-04 draft said four wrong things (each table uses its print's numbering; Rawh is probably two wrong entries; Abu Ja'far shares Warsh's count; lone signs are not counted). A corrected reply is drafted; send it once the release is pushed, so the links in it work. Decided 2026-12-07: the person who asked is not named or mentioned in either repository.
- **Should the app open a riwayah's facsimile by these tables?** It pages by the Hafs page of the aligned ayah today. The corrected tables are in the packs and unused. Decided 2026-12-07: not in this release. It changes how the reader opens a page, so it needs its own pass with before and after pictures.
- ~~**Count names.**~~ Settled on 2026-12-07, engine and app. Abu Ja'far's two tables were checked against al-Dani's *al-Bayan fi 'Add Ay al-Qur'an* (the OpenITI text of the Ghanim Qadduri al-Hamad edition). Al-Dani gives the two Madinan counts different totals in twelve surahs (Hud, Maryam, ash-Shu'ara, ar-Rum, Fatir, al-Mujadilah, al-Mulk, al-Muzzammil, al-Muddaththir, at-Tariq, ash-Shams, az-Zalzalah); the tables have the earlier count's total in all twelve. In as-Saffat, 'Abasa and at-Takwir they are one ayah short of every other count, and those are the three ayahs al-Dani records Abu Ja'far alone as not counting. 6,217 less 3 is 6,214. So the engine's "Madani" is true, and the exact name is the earlier Madinan count as Abu Ja'far counted it. The app followed on 2026-12-07: `QiraatTextAnalysis.countingTraditions` had Abu Ja'far with Nafi' under the later Madinan count, and now reads "Abu Amr al-BaSri; Abu Ja'far counts 6214" under the earlier count and "Naafi" alone under the later, in English and the 14 translations.
- ~~**The stage 2 reader bug.**~~ Fixed 2026-12-06. `tj_common.riwayah_texts` read every reading of `qiraat.qpk` from the block's first byte, so six of the seven riwayat got Warsh's bytes cut to their own ayah counts. It now carries one reader through the shared block, and all seven match the texts `apptexts.py` reads. Nothing shipped depended on it.
