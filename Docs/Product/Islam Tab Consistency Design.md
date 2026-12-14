# Islam Tab Consistency: Design

Abu, 2026-12-13: "Consistency across Al Islam tab especially for each resource and section I want consistency
and standardization." He chose all four rounds below. The motto in the global CLAUDE.md applies: simple on top,
powerful underneath, the same thing drawn the same way everywhere.

The rules this produces become **Design Grammar section 9, Resource pages**, the resources' counterpart to
section 8 (Settings pages). A new resource follows it.

## 1. What differs today

Measured on 2026-12-13 from screenshots of all 33 resources (top, middle and bottom of each) and the tab root
in both layouts, plus the code.

**The tab root is already consistent**: one header part per section (`SectionPillHeader` with the subject's
symbol and count), whole rows of three tiles, the same list rows in List mode. Its one oddity: ASK AI carries a
count pill of "1".

**The resource screens:**

| Resource | Below the hero | Start | Section headers | Rows | Related pages at the foot | Search field |
| --- | --- | --- | --- | --- | --- | --- |
| Arabic Alphabet | Letters / Learn switch | | gray + count + shuffle | letter tiles | About card | "Search letters" + order menu |
| Arabic Practice | | START HERE | symbol, no count | shelf tiles | | none |
| Arabic Grammar | | CONTINUE | plain | numbered lessons | QUICK REFERENCE, LEARN MORE | "Search lessons" + Share |
| Quran Words | solid button in the hero | (the button) | symbol, no count | word tiers | | none |
| Tajweed Foundations | | START HERE | plain | chip rows | QUICK REFERENCE, LEARN MORE | "Search tajweed" + Share |
| Tajweed Course | | CONTINUE | plain + stage headers | numbered lessons | TEST YOURSELF, QUICK REFERENCE, UNDERSTAND WHAT YOU RECITE, LEARN MORE | "Search lessons" + Share |
| Qiraat Explorer | "New to the Explorer?" card, no hero | | plain | | | the ayah navigator |
| Duas | | | gray + count | tiles | ABOUT, About Dua card | "Search duas" |
| Dhikr | | | gray + count + Listen All | dhikr rows | About card | "Search dhikr" |
| Tasbih, Rakah, Zakah, Inheritance, Hijri, Wallpapers | | | plain | controls | About card (Tasbih, Zakah, Inheritance), CREDIT (Rakah) | none |
| 99 Names | category chips | | gray + count | name tiles | About card | "Search the 99 Names" |
| Islamic Journal | | Write an entry | | entries | | "Search your journal" |
| Masjid, Halal Food | the map (no hero, by design) | | | | | at the top |
| Pillars & Beliefs | | | plain | chip + GREEN title (THE BASICS), chip + white (the rest) | | "Search Pillars & Beliefs" |
| How-To Guides | | | plain | chip + white title | | "Search How-To Guides" |
| Sunnahs | | | symbol + count | title + caption, nothing leading | About card | "Search sunnahs" |
| The 6 libraries | Stories only: a custom Stories / Prophets switch | | symbol + count | numbered tile | ALSO IN THE APP | "Search (title)" |
| Proving Islam | | | plain | numbered tile | THE SIGNS LIBRARIES, GO FURTHER, FROM PROVINGISLAM.COM | "Search Proving Islam" |
| Miracles of the Quran | | | plain AND symbol + count on one screen | bare symbol + bare count | FROM PROVING ISLAM, About card | "Search miracles" |
| Miracles of the Prophets, Prophecies | | | symbol + count | title + caption, nothing leading | FROM PROVING ISLAM, About card | "Search miracles", "Search prophecies" |
| Ask AI | its own welcome card | | plain | | | the composer |

So, in short:

1. **Five header looks** on resource screens, and the same family disagrees with itself: Proving Islam's THE METHOD
   is plain, The Domino Process's and Refuting Religions' THE METHOD carry a symbol and a count. Design Grammar
   section 1 says symbols belong on tab roots only.
2. **Five row shapes** across the twelve reading libraries.
3. **Six names and two looks for "related pages"**. The commonest is the "About ..." card (`AboutSignsSection`) on
   eleven resources (Duas, Dhikr, Tasbih, the 99 Names, the Alphabet, Zakah, Inheritance, the Sunnahs and the three
   signs libraries): a titled card of buttons with no chevrons and a caption2 pointer, which its own code calls
   "the twin of the Hadith tab's About Hadith & the Sunnah card". That Hadith card became door rows under a header
   on 2026-10-26 (section 3b: "never a card of its own"); this twin was left. The others are door rows under ALSO
   IN THE APP (the six libraries), LEARN MORE and QUICK REFERENCE (Tajweed, Grammar), FROM PROVING ISLAM (the signs
   libraries, beside their About card) and THE SIGNS LIBRARIES (Proving Islam). Pillars & Beliefs and How-To
   Guides have none.
4. **Four forms of "where to begin"**: START HERE, CONTINUE, TEST YOURSELF, a solid button inside a hero (which
   section 4 forbids: a call to action is glass, never a solid accent fill).
5. **Two "show more" controls**: "Show All 25 Prophets / Show Fewer" with a leading arrow (Pillars) and "Show 8
   more / Show fewer" with a trailing arrow (the Strongest sections).
6. **One custom switch** where every other screen uses the system segmented control (Stories / Prophets).
7. **Two titles that do not match their tiles**: Wallpapers (tile: Islamic Wallpapers) and Hijri Converter (tile:
   Hijri Date Converter). The spelling differences (TasbeeH Counter, Zakaah Calculator, Halaal Food Locator) are
   Abu's rule of 2026-12-01 and stay.
8. **Paragraphs inside cards** on the tools (Rakah's HOW IT COUNTS, Zakah's OTHER ZAKAAH, Inheritance's NOTES ON
   THIS CASE), where section 2 puts an explanation in the footer.
9. **A bug**: Masjid Locator says "25 matches found" above "No masaajid found in this area".

## 2. Round 1: one order on every resource page

A page leaves out what it does not have; it never reorders. The same idea as Settings' section 8a.

1. **The hero** (`ResourceHero`). Every resource but three tools whose first screen IS the tool: the two maps
   (a card would cover them), Ask AI (its welcome card is its hero) and the Qiraat Explorer (the comparison
   itself, with a "New to the Explorer?" card that closes once read).
2. **The mode switch**, if the page has modes: the system segmented control, directly under the hero (Letters /
   Learn, Stories / Prophets). Stories' custom capsule switch becomes it.
3. **START HERE**, then **CONTINUE** once there is progress: one section, one row, for a resource you work
   through (Arabic Practice, Tajweed Foundations, Tajweed Course, Quran Words). Quran Words' solid button in its
   hero becomes this row.
4. **The content**, under its own headers (round 2) and rows (round 3).
5. **ALSO IN THE APP**: every door to another screen of the app, in one section of door rows (chip, title, one
   caption, chevron), closest first. It replaces LEARN MORE, QUICK REFERENCE, UNDERSTAND WHAT YOU RECITE, FROM
   PROVING ISLAM, THE SIGNS LIBRARIES and the "About ..." card on all eleven of its screens (its doors become rows;
   its closing pointer becomes the footer). Pillars & Beliefs and How-To Guides get one.
6. **FURTHER READING**: links that leave the app (Proving Islam's GO FURTHER, the FROM PROVINGISLAM.COM list).
7. **Sources and credits** as the last section's plain footer (Rakah's CREDIT card becomes one).

Also in this round: one "show more" control (the Pillars one: "Show All N", "Show Fewer", title case, the arrow
leading, already shared with the Quran themes), the two titles fixed, and the ASK AI section on the tab root
without its count of one.

## 3. Round 2: one header look

Every resource screen uses `ResourceSectionHeader(title, count:, icon:)` (ViewExtensions.swift). The options,
shown to Abu as screenshots of the same four screens (The Domino Process, Proving Islam, Miracles of the Quran,
Arabic Practice):

- **A. Plain**: the List's gray header, no count, no symbol (section 1's rule for sub-screens as written today).
- **B. Count** (my recommendation): the gray header, with a count pill where the section lists things you open.
- **C. Symbol and count**: the tab root's header on every screen.

**Chosen (Abu, 2026-12-13): C, symbol and count.** Every section header on a resource's own screen carries a
symbol, and a count where the section lists things you open (`SectionPillHeader`); a section of controls or prose
has the symbol and no count (`SectionIconHeader`). Pages opened FROM a resource (an article, a lesson, a letter)
keep the plain header (`ArticleHeader`). Design Grammar section 1 changes with it: icon headers belong to tab
roots AND to a resource's own screen.

## 4. Round 3: one row for every reading library

Pillars & Beliefs, How-To Guides, the Sunnahs, the six libraries, Proving Islam, Miracles of the Quran, Miracles of
the Prophets and Prophecies draw every page with `ResourcePageRowLabel` (IslamSearch.swift): a 32 pt tile in the
chip's gradient, the title in subheadline semibold and the primary colour (no accent titles), the Arabic name at
the trailing edge, one caption, the tags. Options, shown on The Domino Process, Pillars & Beliefs and the Sunnahs:

- **A. Numbers everywhere.**
- **B. Symbols everywhere** (the group's symbol).
- **C. By meaning** (my recommendation): a number where the library is read in order (the six libraries, Proving
  Islam), the group's symbol where you look things up (Pillars, How-To, Sunnahs, the signs libraries). "Structure
  encodes information": a number says "read me in this order" only where that is true.

**Chosen (Abu, 2026-12-13): C, by meaning.**

## 5. Round 4: search, toolbar, tools, and the bug

- **Search field**: placeholder names what the field finds; the outliers are aligned ("Search tajweed" becomes
  "Search Tajweed Foundations", the libraries keep "Search (title)").
- **Share beside the search field**: every resource has a link (each tile's Share Link), but only Tajweed
  Foundations, Tajweed Course and Arabic Grammar offer it, from beside their search field
  (`SearchBarWithShare`). Every resource with a search field gets the same button. The Alphabet's order menu,
  which sits there now, moves into its STANDARD ARABIC LETTERS header, the section it orders.
- **Grid / list**: in the toolbar on every resource that has both layouts, never beside the search field.
- **A toolbar menu of options** is `slider.horizontal.3`; the Journal's `ellipsis.circle` becomes it.
- **Paragraphs in cards** on Rakah, Zakah and Inheritance become their sections' footers.
- **Masjid Locator**: the count and the "none found" line agree.

## 5a. As built (2026-12-13)

What the build decided where the rounds above left a choice or met the code:

- **The Alphabet's grouping menu** went to the toolbar beside the grid toggle, not into the STANDARD ARABIC
  LETTERS header: a grouping replaces that section, so no one header survives every grouping. Its symbol is
  `slider.horizontal.3` (a menu of options), not the current grouping's: "in order" is a grid symbol, which
  beside the grid toggle would read as a second grid button. The two share one toolbar item.
- **START HERE never shows a count**, even Tajweed Foundations' (two pages): every START HERE looks the same.
- **Translations:** ALSO IN THE APP, "Search Tajweed Foundations" and Quran Words' tier caption were translated
  into all 14 languages the same day; the What's New line waits for the release's translation round.
- **Proving Islam's FROM PROVINGISLAM.COM** stays a content section: its rows open the app's own articles. Only GO
  FURTHER (links to the web) became FURTHER READING.
- **Tajweed's tools** (the legend sheet, the letter indexes, the rule counts, the course) are rows of ALSO IN THE APP
  under its shared header, beside the articles; TEST YOURSELF stays content.
- **Rakah's HOW IT COUNTS, Inheritance's NOTES ON THIS CASE, Zakah's OTHER ZAKAAH** stay sections: each is a list of
  separate points, not a paragraph in a card. Rakah's CREDIT stays a row (it is a link). All carry symbols.
- **The Journal's ⋯ menu** keeps its symbol: it holds actions (New Entry, Export), which Apple puts in a More menu;
  `slider.horizontal.3` is for a menu of options.
- **Share beside search** on the libraries, the Sunnahs, the signs libraries, the Alphabet and the 99 Names. Not the
  Journal (private writing). Duas and Dhikr wait with the rest of their changes.
- **Duas and Dhikr** already show ALSO IN THE APP: their files were not touched, but the "About ..." card they call
  draws it now.

## 6. Out of scope

- **Arabic Grammar** (its landing page and lessons): another chat is restructuring it now. It gets the same
  rules once that work lands.
- **Duas and Dhikr** while another chat has uncommitted edits in them; their header and ALSO IN THE APP changes
  wait until those edits are saved.
- The article pages themselves (the article kit already governs them).

## 7. Verification

- Build clean, then the unit tests that pin the catalog and the libraries (IslamLibraryCatalogTests and the rest
  of the suite).
- Before and after screenshots of every resource changed, on the iPhone 17 Pro, same scroll positions.
- One look at accessibility sizes (a row with a number tile at AX3) and VoiceOver on one row of each shape.
- What's New: one line in 4.6.9 for the Islam tab's consistency pass.
