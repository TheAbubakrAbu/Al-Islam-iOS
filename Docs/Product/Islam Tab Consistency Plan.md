# Islam Tab Consistency Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every resource screen of the Islam tab follows one order, one header look (symbol and count), one row for
reading libraries, one "also in the app" section and one search/share field.

**Architecture:** Four shared parts carry the rules, so a page only chooses words and symbols:
`ResourceSectionHeader` (ViewExtensions.swift), `ResourcePageRowLabel` and the new `AlsoInTheAppSection` and
`ShowMoreRow` (IslamSearch.swift). Each resource file then swaps its own headers, rows and related sections for
them. No new files (the project has no folder sync).

**Tech Stack:** SwiftUI, iOS 26 SDK, XCTest (UnitTests target), scheme `iPhone`.

**Spec:** `Docs/Product/Islam Tab Consistency Design.md` (Abu's picks: headers C, rows C, rounds 1 to 4).

## Global Constraints

- Never commit. Leave every change uncommitted (global CLAUDE.md).
- No em dashes anywhere, code comments included.
- Do not edit `DuaView.swift`, `AdhkarView.swift` or the Arabic Grammar files (other chats). Shared parts may
  change how those screens draw, never their files.
- Re-read `git diff` of a file before editing it: other chats are active in the tree.
- Builds use the default DerivedData; fall back to `~/Library/Developer/Xcode/DerivedData/Al-Islam-screens` with
  a clean copy only if another chat's work breaks the shared tree.
- Simulator: the spare `iPhone 17 Pro (Claude Tabs)` (36FB0833-BC6F-4521-99DD-BC8759619489), never the user's.
- Header rule: a section that lists things you open gets `count:`; every header on a resource's own screen gets
  `icon:`. Pages opened FROM a resource keep `ArticleHeader`.
- Copy: "ALSO IN THE APP", "FURTHER READING", "START HERE", "CONTINUE", "Show All N <noun>", "Show Fewer".

## Review Focus

1. A door to an article already on the navigation stack must grey out, not push a second copy:
   `AlsoInTheAppSection` uses `ArticleDoorRow`, whose `OpenScreenLink` already guards; check one loop by hand
   (Proving Islam > ALSO IN THE APP > a library > back).
2. Search results must keep working: every results header changes, the results rows do not.
3. Arabic and AX sizes: the 32 pt number tile and a long caption at AX3 must wrap, not clip.
4. Duas and Dhikr (untouched files) must still build and draw their ALSO IN THE APP through the wrapper.
5. Masjid Locator with cached results, then a live search returning the same places: the list must show them.

---

### Task 1: Shared parts

**Files:**
- Modify: `iPhone/Helpers/ViewExtensions.swift` (ResourceSectionHeader)
- Modify: `iPhone/Islam/Content/IslamSearch.swift` (ResourcePageRowLabel, AlsoInTheAppSection, ShowMoreRow)
- Modify: `iPhone/Islam/Proofs/SignsAndProphets.swift` (SignsAboutDoor, AboutSignsSection, StrongestSection)
- Modify: `iPhone/Islam/Beliefs/PillarsView.swift` or wherever `foldButton` lives (use ShowMoreRow)
- Test: `UnitTests/IslamLibraryCatalogTests.swift`

**Interfaces (produced):**
- `ResourceSectionHeader(_ title: String, count: Int? = nil, icon: String)`: count present draws
  `SectionPillHeader(title:count:icon:)`, absent draws `SectionIconHeader(title, icon:)`. The DEBUG
  `ResourceHeaderStyle` switch is removed.
- `ResourceRowLeading.forPage(number: Int, symbol: String, readInOrder: Bool) -> ResourceRowLeading`. The DEBUG
  `ResourceRowStyle` switch is removed.
- `ResourcePageRowLabel(leading:title:arabic:caption:tags:livesIn:count:)`: `count: Int?` adds a trailing
  `CountPill` (Miracles' categories).
- `AlsoInTheAppSection(doors: [ArticleDoor], footer: String? = nil)`: header
  `ResourceSectionHeader("ALSO IN THE APP", count: doors.count, icon: "arrow.up.forward.app")`, one
  `ArticleDoorRow` per door, optional plain footer.
- `ShowMoreRow(expanded: Binding<Bool>, total: Int, noun: String)`: "Show All \(total) \(noun)" / "Show Fewer",
  leading `chevron.down.circle` / `chevron.up.circle`, the look of today's Pillars fold button.
- `SignsAboutDoor.articleDoor: ArticleDoor` (`.provingIslam` for `.provingIslam`, `.article("<ViewType>")` for the
  rest, the same view each `destination` builds today).
- `AboutSignsSection(heading:systemImage:doors:openDoor:)` keeps its signature for DuaView and AdhkarView and draws
  `AlsoInTheAppSection(doors: doors.map(\.articleDoor))`.

- [ ] **Step 1: Failing test** `testEveryAboutDoorOpensACatalogArticle`: for every `SignsAboutDoor.allCases`,
  `door.articleDoor` is `.provingIslam` or `.article(id)` with `IslamArticleCatalog.byID[id] != nil`.
- [ ] **Step 2:** Run it; expect a compile failure (`articleDoor` missing).
- [ ] **Step 3:** Implement the interfaces above; `StrongestSection` switches to `ShowMoreRow`.
- [ ] **Step 4:** Build and run `IslamLibraryCatalogTests`; expect PASS.

### Task 2: Reading libraries (rows C, headers C, round 1 order)

**Files:** `IslamLibraryView.swift`, `ProvingIslamView.swift`, `SunnahView.swift`, `MiraclesView.swift`,
`PropheciesView.swift`, `ProphetMiraclesView.swift`, `PillarsView.swift`, `HowToGuides.swift` (index part only).

- [ ] Six libraries: `relatedSection` becomes `AlsoInTheAppSection(doors: related, footer: footer)`; Stories'
  `StoriesListingSwitch` becomes a system segmented `Picker` directly under the hero.
- [ ] Proving Islam: THE SIGNS LIBRARIES becomes `AlsoInTheAppSection`; GO FURTHER and FROM PROVINGISLAM.COM merge
  into one FURTHER READING section (icon `safari`), last.
- [ ] Signs libraries (Miracles, Prophecies, Prophet Miracles): FROM PROVING ISLAM doors, then the About doors, in
  ONE `AlsoInTheAppSection` whose footer is the sources line (the empty trailing footer section goes). Their
  `openDoor` state and `.aboutSignsDestination` go. Rows of Prophecies, Prophet Miracles and the Strongest
  sections draw `ResourcePageRowLabel` with the group's symbol; Miracles' category rows draw it with `count:`.
- [ ] Sunnahs: About card becomes `AlsoInTheAppSection`.
- [ ] Pillars & Beliefs and How-To Guides: add `AlsoInTheAppSection` (Pillars: Proving Islam, Sunnahs, How-To;
  How-To: Sunnahs, Duas article `MakeDuaView`, Pillars `SalahView`).
- [ ] Every remaining header on these screens, search results included (icon `magnifyingglass`), uses
  `ResourceSectionHeader`.
- [ ] Build; run the unit suite's Islam tests; expect PASS.

### Task 3: Learning resources

**Files:** `ArabicView.swift` (Alphabet), `QuranWordsViews.swift`, `TajweedFoundations.swift`, `TajweedView.swift`
(course index), `NamesView.swift`.

- [ ] Every header on these screens gets a symbol (`ResourceSectionHeader`); results headers `magnifyingglass`.
- [ ] Alphabet and Names: the About card becomes `AlsoInTheAppSection`; the search field becomes
  `SearchBarWithShare(... share: PageShare(link: .resource("<rawValue>"), title:))`; the Alphabet's order menu
  moves into its STANDARD ARABIC LETTERS header.
- [ ] Tajweed Foundations: QUICK REFERENCE and LEARN MORE merge into `AlsoInTheAppSection`; placeholder
  "Search Tajweed Foundations". Tajweed Course: QUICK REFERENCE, UNDERSTAND WHAT YOU RECITE and LEARN MORE merge
  into one `AlsoInTheAppSection`; CONTINUE shows START HERE before any progress.
- [ ] Quran Words: the solid hero button becomes a START HERE / CONTINUE section with one row.
- [ ] Build; launch each with `-islamDestination <raw>`; expect no blank sections.

### Task 4: Tools, titles, root, Masjid

**Files:** `TasbihView.swift`, `RakahCounterPhoneView.swift`, `ZakahView.swift`, `InheritanceView.swift`,
`DateView.swift`, `WallpaperView.swift`, `JournalView.swift`, `MasjidView.swift`, `IslamView.swift`.

- [ ] Every header gets a symbol; the About cards become `AlsoInTheAppSection`.
- [ ] Rakah: HOW IT COUNTS becomes the RAKAHS footer, CREDIT the last footer. Zakah and Inheritance: a paragraph
  card that only explains becomes its section's footer.
- [ ] Journal: a toolbar menu of options uses `slider.horizontal.3`.
- [ ] Titles: WallpaperView "Islamic Wallpapers", DateView "Hijri Date Converter".
- [ ] Root: ASK AI section header without its count.
- [ ] Masjid: in the live search completion, `selectedItem = shown.first { isSameItem($0, old) } ?? shown.first`
  so the identity check in `collapsedContent` finds it.
- [ ] Build; launch Masjid with a cached location; expect the count and the list to agree.

### Task 5: Rulebook, What's New, verification

- [ ] Design Grammar: section 1 (icon headers on tab roots AND a resource's own screen), new section 9 Resource
  pages (the order, the four parts, the exceptions).
- [ ] What's New 4.6.9: one line, "A Tidier Islam Tab".
- [ ] Full unit suite; after-screenshots of every changed screen at the before positions; a fresh-eyes review of
  the whole diff.
