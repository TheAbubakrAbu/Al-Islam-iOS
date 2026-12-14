# Design Grammar

How every screen of Al-Islam is built from the same few parts, the way Apple's own apps are. The rules
below are the ones the 2026-10-26 consistency pass applied across the app; a new screen follows them,
and a screen that needs something the grammar does not have gets a new shared part, never a one-off.

The parts live in `iPhone/Helpers/ViewExtensions.swift` (headers, chips, badges), `iPhone/Settings/SettingsControls.swift`
(switches, captions, sliders, action rows, Essentials, More Options) and `iPhone/Settings/SettingsSearch.swift`
(the row label). All three compile into every app target (the widget extension has no `SettingsControls.swift`),
so a part may not need UIKit outside `#if os(iOS)`.

## 1. Section headers

| Where | What | Part |
| --- | --- | --- |
| A tab root (Adhan, Quran, Hadith, Islam, Settings) | Uppercase title with a leading SF Symbol | `SectionIconHeader(title, icon:)` |
| A tab root section with a count, a shuffle, a search or a fold | The same, plus the trailing cluster | `SectionPillHeader(title:count:icon:...)` |
| An Islam tab resource's own screen (section 9) | The tab root's header: a symbol, and a count where the section lists things you open | `ResourceSectionHeader(title, count:, icon:)` |
| Any header that carries its own control (Clear All, Attach, Listen All, a count as text, a star) | Title at the leading edge, the controls trailing, stacking on two lines where they do not fit | `SectionHeaderLine(title, icon:) { controls }` |
| Every other screen: sub-pages, sheets, settings pages, article sections | A plain uppercase `Text` header in the List's own gray | `Section(header: Text("TITLE"))` |
| A learning stage (a lesson's part, a test's chapter) | Heavy headline with a symbol and a blurb | `StudyStageHeader` (`TajweedLessonHeader` is it in the lesson's colour) |

Rules:

- Icon headers belong to tab roots and to an Islam tab resource's own screen (Abu, 2026-12-13, section 9). A
  settings page or a page opened FROM a resource (an article, a lesson, a letter) never puts a symbol on its header.
- Accent title and icon only for a section that is YOURS (Your Summary, Favorites, Bookmarks, Saved Reflections,
  Last Read, Khatm Progress, the Prayer Tracker, Start Here, Need a Hand?). Catalogs, settings, search results and
  Ask AI stay gray. The icon follows its title.
- The trailing cluster's order is fixed: count pill, search, shuffle, trash, chevron. Header buttons are
  circles the height of the count pill, on the same content surface as the pill (section 4a); a header's text action is `SectionHeaderAction("Clear All")` (caption
  semibold, accent, title case).
- Never `.font(...)` or `.textCase(nil)` on a plain header. The List sets the size and the case.
- Ask AI's header is `SectionIconHeader("ASK AI", icon: "sparkles")` on all three tabs.

## 2. Footers and captions

- A note that closes a section is its `footer:`, as a plain `Text`. Never `.font(.caption)` or `.font(.caption2)`
  or a `.foregroundStyle(.secondary)` on it: the List already sets the footer's size and colour, and the smaller
  overrides gave the app three footer sizes. Credits and source lines at the bottom of a screen are ordinary
  footers too.
- A note under one control that has more controls after it stays in the card as `SettingsCaption(text)`,
  padded `.vertical, 2` as its own row.
- A caption inside a control's label (under a switch's title) is `SettingsToggle(_, caption:)`; never a
  free-standing caption `Text` under a `Toggle`.
- A switch that cannot act in the state on screen (another reader layout, another riwayah) stays where it is,
  disabled, keeping its value, and its caption becomes the one-line reason: the word features off Hafs, and the
  four Quran switches only one layout reads (`ReaderLayout` in SettingsQuranView.swift: "List layout only. You
  are reading in Pages."). The page search and the tips link to the row, so it is not hidden. A control that
  only refines another choice (the Hijazi mark styles) is the other case: it is not drawn until that choice is
  made.
- A page whose switches the mushaf page does not read, while the sheets and search results still do (English
  Text, and Arabic Text under a printed or an English page), stays live and says so in its first section's
  footer while the reader is in Pages.

## 3. Rows

| Row | Part |
| --- | --- |
| A door: a row that opens another screen and carries a caption, a value or an accessory | `SettingsRowLabel(title:systemImage:subtitle:value:)`: the accent chip, a body title, a one-line caption (two on a content row: `subtitleLineLimit: 2`), a trailing read-out in gray at the title's size (never the caption's: a menu row's value is body size, and a door's beside it read smaller, 2026-12-13). `chip:` takes a chip of the row's own (the theme legend), `accessory:` a count pill or an Arabic title. |
| A switch | `SettingsToggle(title, caption:, systemImage:, isOn:)`: body title, caption inside the label, accent tint, haptic, the flagged page animation. Never a `Toggle` with `.font(.subheadline)` or `.font(.caption)`, never `.scaleEffect` on it (the share sheets' secondary options were 0.8 until 2026-10-26), never `.animation()` on its binding, never a second haptic in the binding's setter. The Adhan tab's optional-prayer switches keep the tab's second accent as their tint. The hadith and name share sheets' switches are plain accent `Toggle`s at full size in their scroll view, every one padded the same; Share Ayah's are chips (section 6). |
| A text size | `FontSizeSlider` (one write on release). |
| An action row (Set Home City, Refresh Widgets, Restore Default Colors) | `SettingsActionLabel(title, systemImage:, caption:)`: accent symbol and accent title, an optional one-line gray caption, no chip, no chevron. Destructive: `role: .destructive` and `tint: .red`. The Settings home, a tab root, keeps chips on its action rows (section 8b). |
| A content row (a surah, a book, a chapter, a theme, a name) | One family across the tabs (section 3a): a number pill, a `.subheadline.weight(.semibold)` title, `.caption2` captions in `.secondaryOnGlass`, the Arabic name in the primary colour with its number in the accent. |

Rules:

- Row titles are body size. Subheadline semibold is for an eyebrow over Arabic content, not for a navigable
  row's title.
- A count beside a row or in a header is `CountPill`, never a hand-drawn capsule. A read-out that is
  not a number ("12 of 40", "Page 2 • 7 Ayahs") goes in the same pill through `countText:`.
- Secondary text on a tile is `.secondaryOnGlass`, never `.secondary` (3.1:1 there).
- A door drawn as a `Button` (one that pushes through state because its row cannot hold a link) passes
  `showsChevron: true` so it still reads as a door.

### 3a. Content rows: the surah row is the family

The Quran tab's surah row (`SurahRow`) is the content row every catalog in the app follows; the Hadith tab's
book rows, book tiles, chapter rows and chapter tiles were brought to it on 2026-10-26, so the two tabs read
as one app:

| Part | List row | Grid tile |
| --- | --- | --- |
| Number | A pill the row's height, caption bold on the accent, tinted when favorited; the star in its corner | The tile's corner star |
| Title | `.subheadline.weight(.semibold)` primary (two lines for a book) | "1: Title", the number `.subheadline` bold on the accent |
| Captions | `.caption2` in `.secondaryOnGlass`: "286 Ayahs", "97 Chapters • 7,277 Hadiths", the era | The same lines, centered |
| Arabic name | At the trailing edge, `.title3` in the primary colour, its number beside it in the accent (the Arabic face draws the digits in the ayah ring) | The top line, number first |
| Counts of the thing's own children | `CountPill` at the trailing edge (a chapter's hadiths) | "Hadiths 1-7 • 7" as a caption |

The accent carries the NUMBER, never the name: an Arabic title painted in the accent (the Hadith tab until
2026-10-26) reads as a control, and the Quran's names never were.

### 3b. The two tab roots

The Quran and Hadith roots are the same screen with different content, and share every part: `YOUR SUMMARY`
is `SectionHeaderLine` with the accent sparkles and the Today pill, each tile carries its own +/- that
unfolds that tile's recents under the grid (the Quran's four, the Hadith of the Day's earlier days and
where each book was left), `NEED A HAND?` / `BOOKMARKS` / `FAVORITES` are `SectionPillHeader`, the catalog
headers are the icon header with the count pill and the shuffle, search results are `SectionPillHeader`
with the magnifier, and a section the other tab lacks (ABOUT HADITH & THE SUNNAH) is still an icon header
over door rows with a footer, never a card of its own. The sub-screens pair the same way: both History
screens open with the article kit's lead card, Browse by Theme and Browse by Topic with a `ResourceHero`.

## 4. Buttons and chips

| Control | Part |
| --- | --- |
| A chip inside a row or a card (Hear Hafs, a goal preset, Hear It, a quick filter) | `.buttonStyle(.accentChip)`: caption semibold on the accent at 12%, capsule. `.accentChip(filled: true)` for the active state (white on the accent), `tint:` for a rule's own colour. |
| A header accessory (count, shuffle, search, trash, fold) | A pill or a circle on the content surface (`contentSurface()`, `contentSurface(circle: true)`). |
| A grid tile (Settings, the profile tiles, the Explore shelf) | `SettingsGridTile`, on the content surface: a 32 pt chip, the title, a one-line caption in `.secondaryOnGlass` (`captionLines: 2` where the caption is an answer the reader gave). |
| A floating bar (search, Now Playing, the reader's legend) | Glass (`conditionalGlassEffect`), `BottomBarCushion.standard` under it, `adaptiveSafeArea`. On iOS 26 a bottom bar stands on the hard scroll-edge ground, so rows end behind the bar and never show through the search field; `groundsBar: false` only for one large card (the Tasbih counter) or a bar over a map. |
| A full-width call to action (a notice, a welcome page, Share Ayah, a dua session's Next) | `.buttonStyle(.glassAction)`: Liquid Glass carrying the accent at 16%, the label in the accent, a capsule at least 50 pt tall (`WelcomeActionBar`, `BetaTextConsentCard`, the location ask). A second full-width choice is `.glassAction(tinted: false)`, plain glass; `cornerRadius:` squares it off where it closes a block of tiles (the ayah actions sheet). Never a solid accent fill under a white label, and never `.borderedProminent` (both until 2026-11-18). A text link under the primary ("Skip", "Back") is `.subheadline.weight(.medium)` on the accent. |
| An action tile in a sheet's grid (the ayah actions sheet) | Glass (it is a button that acts) at the tile's own colour, 10%, 18 pt corner, `inRow: true`; rows from `AyahActionLayout`, so every row fills the width and no tile stands alone. |
| A toolbar button | A bare symbol, `.body.weight(.semibold)`, tinted the accent; a menu of options is `slider.horizontal.3`. |

Never `.bordered` for a small chip in a row, and never a hand-drawn capsule at 0.08, 0.14 or 0.15: the chip style is
the one tint strength.

### 4a. Glass floats, content does not (2026-11-22)

Every shape the app draws behind something takes one of two modifiers, both in `Helpers/UI/GlassEffect.swift`:

| The shape | Modifier | With Liquid Glass on |
| --- | --- | --- |
| Floats over the page: a bottom or top bar and the controls in it, a floating or pinned header, the title pill, an overlay (the search help card, a map's panels, the focus overlay), the Now Playing bar | `conditionalGlassEffect(...)` | Liquid Glass |
| A button that acts and stands alone: a call to action, an action tile, a share or play button, the location pill, a prayer bell, Next Question | `conditionalGlassEffect(...)` | Liquid Glass |
| Holds content: a card, a tile (even one that opens something), a banner, a stat, a picker's backing | `contentSurface(...)` | The Classic Look's fill and hairline |
| A read-only badge: a count, a number pill, an ayah or hadith reference | `contentSurface(...)` | The same |
| Repeats down a scrolling list: a row's play and more buttons, a section header's accessories | `contentSurface(...)` | The same |

Why: a glass tile inside a list card is a lit pillow (measured in Dark: fill 58 on a card of 28, a rim at 110, a
shadow) where the surface is a quiet 42 with a hairline, and a screen of them outshouts its own text. Abu,
2026-11-22: "maybe make it a little less. I kind of like how it looks like with classic mode". It is also Apple's
rule (HIG, Materials: "Don't use Liquid Glass in the content layer"), and each glass shape costs 2.5 to 4 ms when
its row is built. Before that day all ~250 shapes were glass.

- Under the Adhan tab's whole-tab sky every surface is clear glass again: there the page is a picture.
- The Classic Look and iOS 18 draw both modifiers the same way, so a surface looks the same in both looks.
- The watch keeps glass on its surfaces.
- **Liquid Glass Everywhere** (Appearance › Look and Feel, under Show Liquid Glass; `Settings.liquidGlassEverywhere`, OFF by default) draws the surfaces as glass again, the look before 2026-11-22, for anyone who preferred it (Abu, 2026-11-22: "have an option ... to have liquid glass everywhere like the old stuff ... but default off"). It changes only the surfaces: the bars keep their ground, and a hot or 3 GB-class phone still draws the shapes in list rows in the fill. The DEBUG `-contentGlass` argument turns it on without touching the stored setting, for a before and after from one build.

The bars got the other half of what the Classic Look did better. Left to `.automatic`, iOS 26 draws a blurred
ground under a `safeAreaBar` only when the bar holds text outside glass, which is the Classic Look and never
Liquid Glass: with glass on, the Quran tab's surah tiles stood in full ink behind the search field. So
`adaptiveSafeArea(edge: .bottom)` asks for `.scrollEdgeEffectStyle(.hard, for: .bottom)` in both looks. `.soft`
was tried and fades the rows only near the screen's edge, which leaves text behind the upper rows of a stacked bar.

## 5. Colour

- The accent is `appearance.accent` (or the equivalent `settings.accentColor.color`): the user's choice, already
  moved to read 4.5:1 per appearance. The Adhan tab's second accent is `accent2`.
- Semantic colours mean one thing each: red is destructive or wrong, green is right or done, orange is beta or a
  warning (`BetaBadge`), the tajweed and theme colours are their rule's or their meaning's. Nothing else is a
  literal system colour.
- Glass tints follow the reading theme at a quarter strength or less (`Settings.themeGlassTint`).

## 6. Sheets and screens

- A sheet is `SheetNavigationContainer` with `sheetDismissToolbar` (X at the leading edge), an inline title, the
  app's own bottom `SearchBar` where it searches, and `accentWashedBackground`.
- A screen with modes shows them as a segmented control: in the toolbar's principal slot when the screen's band
  already says where you are (the Qiraat Explorer), or at the top of the pinned band when the title carries the
  context (the Qiraah Comparison sheet). Options go in the toolbar menu, never in single-switch sections above
  the content. Applied so far: the Qiraat Explorer, the Qiraah Comparison sheet, Select Text, the three share
  sheets (ayah, hadith, name: what to INCLUDE stays under the preview, what shapes the card is in the menu) and
  City Prayer Times (2026-10-27). A choice of CONTENT (which riwayah, which tafsir) stays a row or a control.
- A share editor (Share Ayah, 2026-11-30) reads top to bottom: the mode's segmented control under the title; the
  preview in all the room that is left, the card at its real size (the sheet opens at the large detent when it
  opens on the card, `ShareAyahSheet.opensLarge`); the card's design as painted swatches (`ShareBackdrop.swatch`),
  never captioned chips; what to include as chips (`ShareIncludeChipLabel`: filled is on, the last one on stays
  on, the two translations share one chip that opens their switches); then Copy in plain glass beside Share in
  tinted glass, each with its symbol. The hadith and Name of Allah sheets wear the same shape (2026-11-30, from
  the shared views in `ShareSupport.swift`: `ShareStyleRow`, `ShareIncludeChip`, `ShareCardPreview`,
  `ShareTextPreview`, `ShareSheetActions`); each remembers its own design. Share Hadith's chips are the
  narration's parts, then two menu chips: More (its tags, chapter, the book's full title, the compiler and his
  date, similar hadiths) and Chain (off, its own chain, or the tree of every chain; vertical or horizontal).
- The share card (`ShareAyahSheet.composeCard`) is a quote, not a transcript: the Arabic centered and sized by
  its length (`arabicCardScale`), its Arabic reference above it between two flanks, a diamond rule, the
  translation (centered up to about seven lines, set left beyond that and for numbered lines), ONE citation
  under it (surah and number in the accent, the English name and the translator in the caption ink), the app's
  line last and quiet. No brackets, no "- Translator" lines. Every backdrop draws the same column.
- All three cards are composed by ONE renderer (`ShareCardComposer`, `ShareCard.swift`): a sheet builds a column
  of pieces (words, a reference between flanks, the diamond rule, chips, a drawing), the composer measures them,
  paints the design under them and signs the card. A drawing wider than the column is drawn smaller down to its
  `minimumScale`, and past that the CARD grows wider (a horizontal chain, a tree), never the words' measure
  (520 pt at most). The hadith card is the ayah's grammar for a narration: Arabic under its Arabic reference, the
  rule, the narrator line and English, the grading ALWAYS (each verdict in its rung's colour), then what was
  asked for, and the citation with its chapter, full title and compiler last. A chain is drawn in the card's
  inks (`ShareHadithChain.swift`), down the card with the word of transmission on each link, or across it as
  a snake of equal chips read right to left.
- A resource's opening is a `ResourceHero`; an article's parts use the article kit (`ArticleDesign.swift`).
- Dialogs are confirmation dialogs, not alerts (except the two that take text).

## 7. Checklist for a new screen

1. Headers: icon header on a tab root, plain `Text` everywhere else, `SectionHeaderLine` if it carries a control.
2. Every switch is a `SettingsToggle`; every text size is a `FontSizeSlider`.
3. Every door row is a `SettingsRowLabel`, every action row a `SettingsActionLabel`; counts are `CountPill`.
4. Footers are plain `Text`; captions under one control are `SettingsCaption`.
5. In-row chips are `.accentChip`; header accessories, tiles, cards and badges are `contentSurface`; glass
   (`conditionalGlassEffect`) is for what floats and for a button that acts (section 4a).
6. Options live in a toolbar menu; modes in a segmented control.
7. Nothing reads smaller than `.caption`; no literal colour outside the semantic set.

## 8. Settings pages (2026-12-13)

Every settings page is built from sections 1 to 3. These rules are about how the pages relate to each other, so
that the five areas (Notifications, Prayer, Quran, Hadith, Islam) read as one screen with different content. The
design behind them, with each page's rows, is `Docs/Product/Settings Redesign Design.md`. The motto: simple on
top, everything underneath. Nothing is removed; the rarely used moves one door down.

### 8a. One order on every page

A page leaves out what it does not have; it never reorders.

1. **The master switch**, if the page has one (Allow Notifications, Nagging Mode, Traveling Mode), in a section
   of its own, as the iOS Settings app does.
2. **ESSENTIALS** on an area page, the **everyday settings** on a sub-page: what most people come for, three to
   five rows (`EssentialsSection`).
3. **The doors**, under the headers the page has always had (PRAYER TIMES, READING, MORE).
4. **ON THE X TAB**, the switches that decide what the tab shows (`TabSectionsSettingsSection`).
5. **More Options** on a sub-page that runs past about one screen (`MoreOptionsSection`): an `ellipsis` chip in
   the area's tint and a caption naming what is behind it. Always the last section above Help & Tips. On the
   watch, which has no doors, the same sections stay inline.
6. **Help & Tips**, one row, last (`HelpAndTipsRow`). Its page holds the tutorial, Tips & Tricks and the
   area's answers; no settings page carries a DISCOVER, LEARN MORE or NEED A HAND? card of its own.

| Page | ESSENTIALS | Doors | Controls |
| --- | --- | --- | --- |
| Notifications | Prayer Notifications, Adhan Sound | MORE | ADHAN, ALERT TONE, THE ISLAMIC CALENDAR |
| Prayer Settings | Notifications, Calculation Method, Asr Time, Adhan Sound, Layout | PRAYER TIMES, MORE | ON THE ADHAN TAB |
| Quran Settings | Reciter, Layout, Show Translation, Tajweed Colors | READING, MORE | |
| Hadith Settings | Show English, Chain of Narrators, Show Hadith of the Day | READING | ON THE HADITH TAB |
| Islam Settings | Text Size, Arabic Font, Article Length, Grid Mode | READING, MORE | |

- **A page is titled as its door is named.** The Prayer Settings door opens "Prayer Settings", Notifications
  opens "Notifications". The search breadcrumbs and the page's own search field use the same name.
- **Headers are plain text on every pushed page** (section 1). `SectionIconHeader` is for the Settings home and
  the other tab roots only; Simple Mode, Widgets and All Widgets lost theirs on 2026-12-13.

### 8b. Rows

| Row | Look | Part |
| --- | --- | --- |
| Essentials, a door | Chip, title, the current value in gray at the title's size, chevron. No caption. | `SettingsRowLabel(value:)` |
| Essentials, a short choice | Chip, title, a menu showing the value in the accent with ⌃⌄. No caption. | `SettingsMenuRow` |
| Essentials, a switch | Chip, title, the switch. No caption. | `SettingsToggle(chipTint:)` |
| A door below Essentials | Chip, title, a one-line caption saying what is behind it, chevron. | `SettingsRowLabel(subtitle:)` |
| A switch or control on a sub-page | Title, a caption of one or two lines. | `SettingsToggle(caption:)` |
| A switch that changes how text looks | The switch, then the same words Off and On in two plain tiles, in the reader's own face and size. | `SettingsPreviewToggle` |
| A choice that is clearer shown than named | Title and caption, then a tile per choice drawing the same words as that choice does; the chosen one ringed in the accent with a checkmark. Replaces a segmented picker (Hamzat al-Wasl, Hijazi Marks, Uthmani Script). | `SettingsPreviewTiles(selected:choose:)` |
| An action on a pushed page | Accent symbol and accent title, an optional gray caption; no chip, no chevron. Red when destructive. | `SettingsActionLabel` |

- **Three kinds of row, three looks.** A chip, a primary title and a chevron open a page. An accent symbol and
  title do something here (Refresh Widgets, Back Up Now, Set Home City, Play the Launch Screen, the About page's
  Website and Contact). Plain text is information you cannot tap (the Widgets page's how-to steps). On
  2026-12-13 Refresh Widgets and the how-to rows above it looked the same, and so did the About page's links
  and its doors. iOS Settings draws an action as tinted text, and the HIG keeps colour for "elements that truly
  benefit from emphasis, such as ... primary actions" (`color.md`).
- **The Settings home keeps chips on its action rows** (Language, Open App Settings, Leave a Review, Reset All
  Settings): it is a tab root, where every row is a chip row.
- **A file the Widget target also compiles cannot use `SettingsActionLabel`** (`SettingsControls.swift` is not in
  that target): `CustomPrayerNames.swift` draws the same thing with a `Label` tinted by `foregroundColor`.
  `SettingsQuranView.swift` is compiled by the watch, so it may use the iOS-only parts (`SettingsActionLabel`,
  `SettingsPreviewTiles`) only inside `#if os(iOS)`; `SettingsPreviewToggle` is safe everywhere (the watch draws
  the switch alone).
- **Menu or door.** A menu when the choice is a short list that needs no explanation (Layout, Asr Time, Adhan
  Sound). A door when the choice needs its own page (the twenty calculation methods, the reciters with their
  downloads). A door's gray value and chevron say "opens a page"; a menu's accent value and ⌃⌄ say "choose here".
- **One chip style in a card.** Every row in an Essentials card carries a chip; a chipless switch is never mixed
  into it.
- **An Essentials row is a shortcut.** Each one keeps its home on its full page (Adhan Sound stays on
  Notifications; Asr Time stays on Calculation Method). Both read the same setting.
- **A card holds doors or controls, never both.** A door among switches moves to the page's door card or gets a
  section of its own (RECITER over Choose Reciter, with RECITATION under it). The one exception is a door that
  only customises the switch directly above it (Customize Tajweed Colors under Show Tajweed Colors).
- **One control a row.** Two switches never share a row in a `VStack`. A switch that belongs to the one above it
  is still its own row, with `.settingsDependent()`. A size block is one control and stays one row: the preview,
  the `FontSizeSlider` and Use Device Text Size.
- **The same switch has the same name on every page:** Show Arabic, Show English, Highlight Allah, Use Device
  Text Size, and SIZE over every size block. A switch the reader's own menus also offer takes their name (Hide
  Tashkeel and Signs, Hide Dots). Row titles are in Title Case.

### 8c. Words

- **A caption is one or two lines** (Abu, 2026-12-13: "captions can be a little longer"), about 45 characters a
  line in English on an iPhone 17 Pro (about 38 beside a symbol). A door's caption stays one line. It says, in
  plain words, what the setting changes for the reader; never how the code does it. Anything longer becomes the
  section footer, moves to Help & Tips, or goes.
- **Show it, don't only tell it** (Abu, 2026-12-13: "I like me some previews ... add preview and explanations
  everywhere"). A setting that changes how text looks carries a preview of the same words both ways
  (`SettingsPreviewToggle`), or tiles as its control (`SettingsPreviewTiles`), in the face and at the size the
  reader will see. A page of several such settings may share one preview row at the top of its section (the
  notification wording's banner, the SIZE section's reader row). Arabic in a preview is always set in an Arabic
  face, never named in English.
- **Explanations are footers.** No paragraphs inside a card: what a riwayah is reads under the RIWAYAH / QIRAAH
  card. A privacy note stays visible as a footer (the Apple Weather note under WEATHER).
- **A segmented picker's footer reads the chosen value**, one line per choice (Article Length, Keep Screen On),
  rather than explaining every choice at once.
- **A history or long reference is a door, not a caption.** The Uthmani script history that ran under the font
  picker on three pages is About the Scripts (`ArabicScriptsHistoryLink`), one page for the five faces.

### 8d. Grouping

- **A setting only one reader layout reads sits in a section named for that layout** (PAGES holds Fit Page to
  Screen and Two-Page Spread), and goes dead with its reason in the other layout (section 2).
- **Everything about one thing is one section.** Manual Offsets is PRAYER OFFSETS, then HIJRI DATE (the day
  offset, today's date, the Maghrib switch).
- **Short sections lead, a long list follows.** Prayer Calculation is AUTOMATIC, MADHAB, then the twenty METHODS.
- **A catalog that is reference, not settings, gets a door.** The widget catalog (what each widget shows, and
  how to add one) is All Widgets; the Widgets page keeps the switches and doors.

## 9. Resource pages (2026-12-13)

Abu, 2026-12-13: "Consistency across Al Islam tab especially for each resource and section I want consistency and
standardization." Every resource the Islam tab opens is built the same way, the way section 8 builds a settings
page. The design and the screens it was measured on: `Docs/Product/Islam Tab Consistency Design.md`.

### 9a. One order on every page

A page leaves out what it does not have; it never reorders.

1. **The hero** (`ResourceHero`). Not on the two maps (a card would cover them), Ask AI (its welcome card is its
   hero) or the Qiraat Explorer (the comparison is the first screen).
2. **The mode switch**, if the page has modes: the system segmented control under the hero (the Alphabet's
   Letters / Learn, Stories of the Prophets' Stories / Prophets).
3. **START HERE**, then **CONTINUE** once there is progress: one section, one row, accent, for a resource you
   work through (Arabic Practice, Quran Words, the Tajweed Course). Never a solid button inside the hero.
4. **The content**, under its headers.
5. **ALSO IN THE APP**: every door to another screen of the app, closest first, in one section
   (`AlsoInTheAppSection(doors:)`; `AlsoInTheAppHeader` over rows of a page's own, like Tajweed's legend). Each
   row says where its page lives, so no "Learn more under ..." pointer follows. Never a card of buttons.
6. **FURTHER READING**: links that leave the app (Proving Islam's).
7. **Sources and credits**: the last section's plain footer.

### 9b. Headers

`ResourceSectionHeader(title, count:, icon:)` on every section of a resource's own screen: a symbol always, a count
where the section lists things you open, none for controls or prose; `accentTitle` for a section that is yours
(START HERE, CONTINUE, a last result). A header with a control (a shuffle, a fold) is a `SectionPillHeader` with
the same title, symbol and count. Search results use `magnifyingglass`. A section of one (ASK AI's banner on the
root, the Alphabet's SAY IT FAST) has no count, and START HERE and CONTINUE never have one.

### 9c. Rows

- **A reading library's page** (Pillars & Beliefs, How-To Guides, the Sunnahs, the six libraries, Proving Islam
  and the three signs libraries) is a `ResourcePageRowLabel`: a 32 pt tile in the chip's gradient, the title in
  subheadline semibold and the primary colour, the Arabic name trailing, one caption, the tags.
- **The tile by meaning**: a number where the library is read in order (the six libraries, Proving Islam), the
  group's symbol where you look things up (Pillars, How-To, the Sunnahs, the signs libraries). A row that opens
  a list of pages carries their count (`count:`, Miracles of the Quran's subjects).
- Search results keep their highlighted rows.

### 9d. Controls

- **One "show more"**: `ShowMoreRow`, "Show All 12 Prophecies" and "Show Fewer", the arrow leading.
- **Share beside the search field** (`SearchBarWithShare` with the resource's `PageShare`), never a grid toggle or
  a menu there; ways to lay the page out (grid or list, the Alphabet's grouping) are toolbar items.
- **A toolbar menu** of options is `slider.horizontal.3`; a menu of actions (the Journal's New Entry and Export)
  is `ellipsis.circle`.
- **The screen's title is the tile's** ("Islamic Wallpapers", "Hijri Date Converter"); the spellings of
  2026-12-01 (TasbeeH Counter, Zakaah Calculator) stay.
