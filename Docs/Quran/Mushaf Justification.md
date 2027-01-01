# How the mushaf page justifies its lines

The full, current description of how a composed mushaf page (page mode, `MushafReader.swift`)
decides its font size, its line breaks, and its word spacing, for **every** qiraah/riwayah,
at runtime. Nothing here is precomputed for Hafs: the only precomputed inputs are each
riwayah's own ayah→page table (which ayahs live on page N of *its* print), shipped in its
tajweed pack. Everything below runs on the riwayah's actual text, measured with the same
TextKit stack the page renders with.

The goal, in one sentence: **every line, the closing one included, reaches both margins,
with moderate word gaps as even as the words allow, and the leftover height (if any) goes
between the lines instead of into one exploded line.** The one line that may stop short
of the margins is a surah's short closing line, centered the way the print centers it
(stage 1a).

## The pipeline, in order

Each stage's output feeds the next; all of it is a pure function of
(page, width, height budget, settings), which is why the results can be cached and persisted.

### 1. Fit the font size: `fittedSize`

Binary search on the whole composed page: the largest size that does not overflow the height
budget, verified against a real `NSLayoutManager` (not `boundingRect`; the two disagree on
RTL text that mixes fonts). Ceiling: Hafs may grow up to 2.5× the reader's size (its pages
genuinely fill, so growth is uniform); every other riwayah holds the reader's own size:
their text poured into page boundaries can leave pages short, and chasing the page bottom
with type growth made page-to-page sizes visibly uneven (`fitCeiling`).

### 1a. Set a short section so its lines are full: `segmentSettings`

The page's size is fitted to its whole text, so a **short** section on it (a surah's last
ayahs at the head of a page, a surah's opening at its foot, a whole short surah in juz 30)
holds whatever lines that size happens to give it. Two ayahs the print sets as one full line
come out as a line and a fifth; stage 3 pins that count and stage 4 stretches both lines to
the margins, five words flung across each (2026-12-12: "End of mutaffifin begining of
dhariyaat so spaced out"; page 589 measured 2 em per gap, where an ordinary line sits at
0.15). A long section spreads a short last line over a dozen lines and nobody sees it. A
short one has nowhere to put it.

So each section gets its own setting, `SegmentSetting { scale, centersClosingLine }`, decided
before anything is laid out:

- **When.** Only when stretching the section's lines to the margins would open its gaps by
  more than **0.4 em on average** (`sparseGap`). Ordinary sections sit far below that and are
  never touched. Sections over 110 words are not even measured.
- **How it is decided.** The section's words are measured once at a reference size and scaled
  (`SectionModel`), and a greedy line simulation answers "how many lines at this size, and
  how much room is left over". Every answer is then checked against a real TextKit layout of
  the section (`verified`), stepping down a little where a number lays out wider in its line
  than alone. If the model and the real layout disagree about the section as it stands, the
  section keeps the page's setting.
- **The ladder**, first rung that works:
  1. a small shrink (to 0.93 at most) that drops one line;
  2. a small growth (to 1.08 at most) that leaves the lines it has full (0.3 em per gap or less);
     not when that is only true on average: where the loosest of its lines would still open by more than 0.5 em
     (`loosestLine`, `looseLine`) and a line fewer is within reach, the next rung is taken first. Page 604's an-Nās, grown to
     four lines, opened with five words across the page (2027-01-01). For one loose line alone the section may go down to 0.78
     (`looseShrinkFloor`), but only where its letters stay as large as an ordinary page's, 0.0632 of the measure
     (`looseLetters`, 24.4 points on 386): in practice, a page of short surahs (600 and 604). Without that second limit nine other pages gave
     up to 17% of a surah's letters for gaps nobody had minded;
  3. a larger shrink (to 0.86);
  4. a larger growth (to 1.12);
  5. for a section that **ends its surah**: the closing line is centered at its natural gaps
     (`centerClosingLine`), under lines grown as far as they hold;
  6. for a section the surah **runs on from** (its last line has to reach the margin, the text
     carries on over the page): one line fewer at a smaller size still (to 0.80,
     `deepShrinkFloor`), and failing that whatever growth the lines hold.
- **A scaled section** is composed at `size × scale` with its own proportional line boxes and
  carries the inert `.mushafLineScale` attribute: the baseline delegate scales the forced
  baseline by it. Stages 3 and 4 run on it as on any other section. Stage 2 does not run at
  all on a page with any section set this way (below).
- **A centered closing line** keeps the lines above on their greedy breaks, full. Where the
  line would be a stranded word or two, words come down from the line above for as long as
  that line can spare them (the centered line reaches 40% of the measure at least, the line
  above opens by no more than 0.2 em per gap). The soft-wrap space is replaced in place by a
  newline, so no character index moves; the range travels to the colored compose in
  `justification().centeredTails` and `applyCenteredTail` makes the same edit there. The new
  paragraph takes the centered alignment and nothing else: adding the line spacing back as
  paragraph spacing made the page taller than its fit by exactly that much.

The settings are a pure function of (page, size, width, settings), remembered per pair in the
composer's `SectionScratch`, so the fit's measurements, the justification and the colored
compose all set the same page. Every measuring pass passes the measure as `planWidth` for
that reason, even when it lays out unjustified.

Three things to know when tuning:

- The fit maximizes the page's size, so freeing a line lets the page grow until the shrunk
  section sits at its floor. The floors are therefore the sizes that will actually be seen,
  not rare worst cases.
- Page height is no longer monotonic in size: a hair smaller can set a section a step larger
  and the page a point taller. `fittedSize` rounds its answer down to the hundredth, so on a
  page with a set section it lays the rounded size out too and keeps the proven one if the
  rounded one does not fit (page 587 came out 0.7pt over its budget before that).
- The fit can settle more than a line and a half short of the budget (the next size up needs
  a line more). Stage 2 would then loosen the page, and with the set sections left alone the
  whole loosening lands on the remaining ones: page 603's al-Masad went from three lines to
  four, 1.3 em between words. So `balancedSpaceTracking` returns 0 for any page with a set
  section, and the leftover height goes to the leading (stage 5).

**Measuring it.** `-auditPageStretch [width height]` (DEBUG) fits all 604 pages at that size
and writes one row per body line to `Documents/page-stretch.tsv`: the gap each line was
opened by in ems, its fill, the section's scale, whether it is centered, and the page's
justified height beside its fitted height (they must match). Every threshold above can be
overridden for one launch (`-sectionShrinkFloor 0.9`, `-sectionSettingsOff YES`, and so on; the
names are the constants' with a `section` prefix), so a change can be measured and looked at
without a rebuild. The overrides salt the persisted fit numbers.

One more switch: `-pageLineBox 0.86` sets how much of the face's line box a fitted page keeps. With
`-auditTouch`, `-auditPageStretch` also counts the pixels each line's ink shares with the
line under it (its `touch` column, at 3x).

**A surah's title costs the page's letters nothing (2026-12-30).** The heading is the printed mushaf's
frame (`SurahHeadingPlate`), 1.1 times the letters' size tall and never past a tenth of the page's
width, over a soft panel that holds the basmalah. Abu picked it from three looks ("1 for the surah name
but less vertical and 3 for the basmalah"), then asked that it "don't take up more vertical space".
Every point of its height comes out of the letters, so the two together are held under what the heading
before the frame took: 49 points where that took 52, at letters of 22. The words beside the two numbers
(سورة, آياتها) say which is the ayahs. Letters on an iPhone 17 Pro with the bars shown:

| | Page 604 (three surahs) | Page 187 | The 98 pages where a surah opens | The other 506 |
|---|---|---|---|---|
| Before the frame | 28.4 | 21.7 | 22.1 | 22.2 |
| Frame of 12-29 | 24.5 | 22.0 | 22.4 | 22.9 |
| 12-30 | 30.2 | 22.4 | 23.0 | 22.9 |

Since 2027-01-01 the heading is one size on every page (Abu: "I don't like how Surah headers can change size"). It had
followed the page's letters. It was made a little roomier the same day ("give some padding", "but also I like small"). Measured
again over all 604 pages in the room the page has on that phone today, 386 by 605 points (the table above was taken at 534, so the
two are not to be compared):

| 386 by 605 | Page 604 | Page 600 | Page 187 | The 98 pages where a surah opens | The other 506 |
|---|---|---|---|---|---|
| Before 2027-01-01 | 30.2 | 27.1 | 24.4 | 24.6 | 24.4 |
| One size, two rows | 33.7 | 27.9 | 24.1 | 24.5 | 24.4 |
| One row, the same day | 35.9 | 29.0 | 24.6 | 24.9 | 24.4 |

The heading on one row (Abu: "a fancier version but horizontal and get rid of ayah number") has the name and the
basmalah each about a third larger, in a box of 46 points where the two rows took 56 (Save 10: 50 on page 128, 61 on 604; the
original line between two rules: about 46, and taller where the letters were larger). Against the two rows 61 pages gained and none lost a tenth of a point.

With the two rows, 51 pages gave up a little to the one size, page 591 the most (0.85 points), and 12 gained. Gaps of more than 0.6 em between words: 12 pages
before, 10 now (2, 599 and 600 are cured, 591 is new at 0.62). (The first row of the older table also has the older margins and
line box: see below.)

**What holds the letters down is the height (2026-12-29).** Abu: "Why is our Arabic font for
mushaf still smaller than other apps??" Other apps show the printed page as wide as the phone:
15 lines, letters of 23.4 points, and a page 667 points tall that the bars lie over or that
scrolls. Ours stops at the bars, which leaves 534. Averages over pages 3 to 581 on an iPhone 17
Pro:

| | Bars shown | Folded |
|---|---|---|
| Before | 22.1 | 24.1 |
| Now | 22.8 | 24.9 |

Two things gave the points: the side margins went from 12 to 8 (1%), and the line box from 0.90
to 0.86 of the face's own (2%). What bounds the second is ink of one line touching the next: on
50 sample pages, 6 lines in 747 share a few pixels at 0.86 and 2 in 733 did at 0.90, each the
tail of an ع beside a small stop mark. Following the print's own line breaks would give the
last 2%, and was tried and withdrawn (2026-08-31).

### 2. Loosen the whole page a little: `balancedSpaceTracking`

Font sizing is quantized by whole lines, so a fitted page can still end short of the budget.
A typesetter's first tool is setting the page slightly looser so words cascade down and the
last line fills. Binary search for the smallest uniform extra advance on every word gap that
makes the page meet its budget, **capped at 0.4× the font size** (≈ two and a half natural
spaces per gap). Pages the cap can't fill keep the cap and leave the rest to stages 5–6;
chasing the budget without the cap is what produced the broken, em-wide gaps on non-Hafs
pages. Skipped entirely when the page already sits within a line and a half of the budget.

### 3. Re-choose the line breaks: `balanceLineBreaks` / `balanceParagraph`

TextKit breaks greedily, so a paragraph's closing line gets the leftovers: three words
where the lines above hold twelve. This pass "takes words from the top and puts them at the
bottom", all at once instead of cascading:

- Model every word's advance width (measured standalone, valid because a space breaks
  Arabic joining) and every gap's advance (space + its tracking).
- A dynamic program picks, among **all** ways of breaking the same words into the **same
  number of lines** (the count is pinned; a different count is a different page height),
  the breaks minimizing the summed *squared* per-gap widening. Squared, so sparseness
  spreads evenly instead of piling anywhere. Lines of one token are inadmissible (nothing
  to stretch; they could never reach the margin).
- The chosen breaks are **forced**: each line's gaps widen until the line is just short of
  the measure, so the greedy layout has no choice but to break where the program chose.
- A probe/verify loop relays out and compares. A line laying out *wider* in context than
  modeled earns a width surcharge (fill backs off); a line laying out *narrower* drives the
  surcharge negative (fill reaches past the nominal measure). Eight rounds; only if it never
  converges does the paragraph keep its greedy breaks.
- Two-line paragraphs skip the DP and keep the print-style break: first line as full as it
  fits, moving a word down only so the closing line holds at least two tokens.

#### The ayah number rule

No line opens with an ayah's number (2026-11-30: "Never let an ayah number be the first thing
on the next line. Either put the whole ayah on one line or push the last word on the next line
too but try ur best to always squeeze it to one line"). Two things make that so:

- **The glue.** The composer sets a space followed by a word joiner (U+2060) between an ayah's
  last word and its number (`AyahNumberGlue.tracked`, `MushafPageComposer.ayahMarkerGlueString`).
  TextKit will not break in front of the joiner, so the two are one unbreakable pair in every
  layout the page ever gets: the fit, the loosening, the final render. On its own that is the
  fallback: where the number alone used to drop to the next line, the last word now goes down
  with it. The space is an ordinary space, so it stretches and tightens with every other gap;
  the model just never breaks at it. (Not a no-break space: TextKit ignores `.tracking` on
  U+00A0, which left justified lines short of the margin with the number hugging its word.
  SwiftUI text is the opposite case: CoreText's breaker ignores the joiner, so the one-`Text`
  list rows use the no-break space, `AyahNumberGlue.string`.)
- **The squeeze.** In the program above, a line that closes on an ayah's number may run *over*
  the measure by what its gaps can give (each keeps 62% of its font's bare space,
  `squeezeFloor`), and is then tightened to fit instead of widened. Starting a line with an
  ayah's last word and number, when the word alone had room on the line above, carries a fixed
  penalty, so the program takes the squeeze (or a break somewhere better) first and the carry
  only when the gaps cannot give enough. A paragraph in which greedy carried a pair down never
  takes the already-even shortcut, so the squeeze always gets its chance. If TextKit refuses
  the tightened breaks, the program runs again without the squeeze.

The line count is still pinned, so a squeeze moves a pair up within the lines the page was
fitted at; it never removes a line (removing one is stage 1a's job, by size). Pages the program does not run on (below) get the glue
alone.

### 4. Top every line up to the exact margins: `spaceJustified`

Per line, measure the real laid-out slack and distribute it across that line's spaces as
`.tracking` (never `.kern`, and never `.justified`; TextKit justifies Arabic with kashidas,
which slide tashkeel off stretched final letters). This is what actually makes every line,
the closing one included, land flush on both margins.

### 5. Spread the leftover height: `fitMetrics`

Whatever height stages 1–2 could not fill is spread between the lines as extra leading, so
the page spans its height. Only a page on the print's own lines caps it (3.2× its size a
line), because its size is bound by width and the surplus can be far more than leading
should take.

It takes two helpings on a page that holds a surah heading. The first is budgeted over every
line gap, but a heading's lines keep their own fixed hair of spacing (`surahOpeningHeading`),
so their share is never spent. On most pages that was a few points. On a page of short
surahs it was a visible band: pages 602 and 603 stood 29 and 35 points short once stage 1a
had set a surah on one line fewer, clear of their top and bottom while the pages beside them
reached theirs.

So the second helping gives the rest to the running text's line gaps as well. How far the
first helping moved the page says how many gaps carry the spacing, and the spacing is scaled
to fill the page from that. (Abu, 2026-12-12, shown page 603 as real screens with the spare
above and below the page, above each surah heading, and in the line gaps, chose the line
gaps.)

- It is worked out on the **unrounded** heights (`balancedLayoutExtent`). The first helping
  can be half a point a line on a page of headings, and whole points then misjudge the count
  of gaps by enough to overshoot the budget and be turned down: page 604 with its bars
  folded kept 6 points that way.
- The result is laid out once more and kept only if it fits, so a page can never come out
  taller than its budget.
- Page 603's lines sit 8.7pt apart instead of 3.8 (bars shown), page 602's 6.5 instead of
  3.1 (folded). The pages whose one heading opens them gain about half a point a line and
  lose the 6pt band they used to split above and below.

**The opening spread fills its lines at the size and the breaks that keep its gaps small (2027-01-01).** Pages 1 and 2 hold a
few large words a line, so where the lines break decides everything. Broken greedily at the largest size that fits, page 2 had a
line of three words with 1.08 em between them (Abu: "weird ahh spacing for the first two pages"). For part of a day every line was
centered at its natural gaps instead, which left both sides ragged: "it's chopped but the first 2 pages in Al Quran are good".
Al-Quran fills every line but the last, and centers that one; so does this, with two things more. `OpeningLines.set` breaks the
lines so that the widest gap is the least it can be, and `openingSize` takes the largest size, from the largest that fits down to
0.86 of it, whose widest gap is within 0.03 em of the best. Measured on the iPhone 17 Pro's 386 x 605 page:
page 1 from 43.08 points and 0.48 em at its widest to 43.58 and 0.45, page 2 from 40.00 and 1.08 to 39.78 and 0.48. The words are
measured by their drawn advances (`CTLineGetTypographicBounds`) against the whole width: at the largest size that fits, one line is
as wide as the page, and a looser measure refuses that size.

**The opening spread's last line.** Pages 1 and 2 centered their last line by making it a
paragraph of its own (`centerLastLine`). That paragraph used to carry `paragraphSpacingBefore`
equal to the line spacing, to make up for spacing the split was thought to remove. TextKit
sets `lineSpacing` under every line, a paragraph's last included, so nothing was removed and
the page was drawn one line gap taller than the height it was fitted to (page 2: 1 to 3
points; page 1 has no spare spacing at these sizes and never showed it). Harmless while the
page had spare height; with the page filled it ran 2pt past the budget. The compensation is
gone, and the drawn height is the fitted one on all 604 pages.

**What a highlight fills.** TextKit fills a line's whole fragment with its background color,
and two things make that box sit badly on the words. All of the leading is UNDER each line,
so an ayah's wash (a lit theme, the highlighter) or tint (a tapped, recited or selected ayah)
hung as far below its words as the page had leading to spread, and nowhere above them: a
fraction of a point on an ordinary page, 7 to 9 points on pages 602 and 603 (Abu, 2026-12-12:
"don't add vertical padding to the selection when it is highlighted make it the same both
ways"). And inside its pinned box the text sits low: the squeezed box and the forced baseline
put the weight of the letters about a fourteenth of the box under the box's middle, so a fill
of the box alone, the first fix, left the words on the floor of their highlight and flush
with its sides (Abu, the same day: "there's NO PADDING and now looks like the bottom is too
small"). What was wanted both times was the same air over the words as under them.

`MushafPageLayoutManager` paints the page's washes and tints itself (`backgroundPaint`);
TextKit's own fills are skipped.

- **Rows.** A painted line fills a row as tall as the line pitch (the box plus the leading),
  centered on the weight of the page's running text. The weight is measured, not assumed:
  `inkCenter` is the middle of every glyph's ink box, counted by area, as a share of the line
  box (0.069 to 0.080 under the middle on Hafs pages), so another face needs no number of its
  own. Rows tile, one ending where the next starts, so paint over several lines is one block,
  and a row has the same air over its words as under them on a tight page and a loose one. A
  paragraph's last line has no leading under it: it and the line after it meet halfway.
- **Sides.** An end takes a little padding (`sidePadding`: 9% of the line box, 3 to 5.5
  points), held to half the word gap it stands in. A stretch that ends within 2.5pt of a
  margin (a justified line's first glyph can sit a point in, by a different hair on each
  line) is carried the padding past the column, into the text view's bleed, so a lit passage
  has one straight edge on each side. A wash or tint still stops at its ayah's NUMBER
  (`MushafPageTextView.closingAtTheNumber`; Abu, 2026-12-12: "make the ayah number be the
  limit"): the word gap after the number is stretched by the justification, so the room past
  the number is the painter's fixed padding and never the gap. The gap is painted only when
  the next ayah is painted too, and two different washes that meet in a gap split it.
- **Corners.** A color's stretches are joined into one outline with every corner rounded,
  the inner ones too (`MushafPaintOutline`, `cornerRadius`: 15% of the box, 4.5 to 8 points),
  so an ayah that starts mid-line and stops mid-line is one staircase and not three boxes.
  All the washes share ONE outline and each fills its own square rects inside it: two rounded
  shapes fitted into each other left a dark hairline along the curve, so the edge between two
  washes is straight and on a pixel. A tint has its own rounded outline and is cut out of
  what it stands on, so the wash shows in its corners. For that a tint notes the wash it
  covers (`.mushafWashUnderTint`): the wash's shape runs on under it.
- **The page's edges.** The page band clips at the text column plus
  `MushafPageContent.verticalPadding` (2 points), and a row centered on its text reaches
  about 7 points under a full page's last line. The first and last rows are held to what
  shows (`reachAboveThePage`, `reachBelowThePage`), so a full page's last line has less air
  under it than over it and keeps whole round corners, instead of a shape the band cuts
  square. Widening the clip was tried: the pager clips at the band as well, and with the bars
  folded the extra reach met the fold chevron.
- **One pass.** The text view draws in 128-point bands, one `drawBackground` call each. The
  whole page's paint is worked out once and kept until the text or the container changes, and
  each band's clip cuts it; working out only the band's own lines would round the shapes off
  at every band's edge. Edges are snapped to device pixels. A tint that moves in place (the
  recited ayah) asks for its old and new lines to be redrawn with a line of room round them
  (`redrawPaint(around:)`), because a row reaches past its line's fragment.

Two things ride with it. A tint keeps to its ayah on a centered closing line, where a wash
still closes the line to both margins (`.mushafWashFillsMeasure`). And a bookmark's badge is
centered on the number's ink (`NSLayoutManager.inkBounds`), not on the box TextKit reports
for the number's characters: the glue that ties a number to its last word shapes into one
cluster with the medallion, so that box also holds the glue's space, which the justification
stretches, and the badge sat half a gap off its number. Up and down it sits in the air
between the row's top and the number's ink, inside the highlight.

None of this is layout: `fitterVersion` does not move. `MushafShortSectionTests` pins it
(`testAHighlightsRowIsCenteredOnItsLinesText`,
`testAHighlightHasAirRoundItsWordsAndRoundCorners`, `testAPaintedShapesOutline`,
`testAHighlightStopsAtItsAyahsNumber`, `testABookmarkBadgeIsCenteredOnItsNumber`).

### 6. The remainder centers

Any still-unabsorbed height becomes the symmetric top/bottom band of the centered layout: a
page on the print's lines, or the point stage 5 leaves on the table so a fitted page can
never scroll.

## Where it deliberately does not run

- English page languages (prose reads on constant leading, natural alignment).
- The Basic face and "Hide Arabic Dots" (`usesSystemFont`, system-font typography).
- The opening spread: pages 1 and 2 fill every line but the last, which is centered (`setOpeningLines`).

Stage 1a also stays out of sections set with beginner letter spacing and pages on the print's
own lines.

## Per-riwayah caveats that shaped the design

- **Pagination** comes from each riwayah's own print's page table when its pack ships one;
  riwayat without a table fall back to Hafs page boundaries through the ayah alignment.
  The Hafs boundaries are the Hafs printed-mushaf PDF's own (the Madinah 1421 AH pages):
  `Scripts/mushaf-pdf/sync_pack_pages.py` writes them into `quran.qpk` from the layout the PDF
  is built on, and `MushafPageOrderTests` pins all 604 page openings.
- Word/gap widths differ per riwayah (orthography, mark stacks, the Warsh face), which is
  why nothing is measured once for Hafs: every stage measures the riwayah's actual text.
- The ayah ornament always uses the Hafs Uthmani face; mixed-font lines are exactly where
  standalone word measurement drifts from in-context layout; the probe loop in stage 3
  exists for that drift.
- Fit numbers are persisted across launches, salted with the fitter version, app build, OS,
  and the byte sizes of every bundled `.ttf`/`.qpk`/`.solidpack`/`.deflate`, so any change to
  the algorithm, a font, or a text pack must miss the whole store rather than serve stale
  numbers (bump `fitterVersion` in `MushafReader.swift` when changing the algorithm).
