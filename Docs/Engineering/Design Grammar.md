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
- **Multicolor is the default accent** (2026-12-22): the accent answers with the tab it is drawn in (`AccentPlace`: Adhan
  gold, Quran green, Hadith blue, Islam red, Settings green). Read the accent as always and it is right, sheets included. Color
  drawn for another place (CarPlay, a shared picture) names its place: `accentColor.fixedColor(at:with:)`. Each tab's root says its
  place once (`.environment(\.accentPlace, …)`), and nothing above the tabs does. An environment key bridged to a UIKit trait has
  to be read and written inside `if #available(iOS 17.0, *)`: outside it Swift takes the plain subscript, the trait is never
  set, and no color hears the place. That was Multicolor's state until 2026-12-25. A second color inside
  a tab comes from `adhanInk`, on symbols, bars and outlines and never on words; help and resources wear `quietInk`. Never wash
  a colored ground in gold.
- Accent title and icon only for a section that is YOURS (Your Summary, Favorites, Bookmarks, Saved Reflections,
  Last Read, Khatm Progress, Start Here, Need a Hand?). Catalogs, settings, search results and Ask AI stay gray, and
  so does every header on the Adhan tab, the Prayer Tracker with them (section 9b). The icon follows its title.
- **Accent headers stand at the top or the foot of a page, never in the middle** (Abu, 2026-12-19: "im fine with
  color being at the top or the bottom just not in the middle unless its special or favorite"). Between two gray
  headers a section is gray, even one that is yours (LAST PRAYER on the Rakah Counter). Two kinds are accent wherever
  they stand: FAVORITES and BOOKMARKS (the 99 Names, the Journal, a search's bookmarks), and a level above the gray
  headers (QIRAAH OF in the reciter list). TODAY leads the Islam tab in the accent, over START HERE and FAVORITES, as
  YOUR SUMMARY leads the Quran and Hadith tabs.
- Everything in the cluster stays at the trailing edge, on one line or two. A list's order and Compact sit
  left of the count while they fit; where they do not, the count keeps its place beside the title and they
  take the line under it, trailing too (`SectionPillHeader.listHeader`, 2026-12-15: a search's "3 Hadiths •
  2 Books" used to drop to the leading edge with them).
- **How many there are is always a `CountPill`** (Abu, 2026-12-29: "use count pills everywhere in general"): at the trailing
  end of a header, a fold, a card's title or a row, never bare gray digits. With a unit it is the same pill
  (`countText: "16 riwayat"`), and in a drawing it is `context.countPill`. Bare figures are for data (a chart's values, a
  percentage), for a chip that is a pill already, and for the corner of a tile.
- The trailing cluster's order is fixed: count pill, search, shuffle, trash, chevron. Header buttons are
  circles the height of the count pill, on the same content surface as the pill (section 4a); a header's text action is `SectionHeaderAction("Clear All")` (caption
  semibold, accent, title case).
- Never `.font(...)` or `.textCase(nil)` on a plain header. The List sets the size and the case.
- Ask AI's header is `SectionIconHeader("ASK AI", icon: "sparkles")` on all three tabs.
- **The icon is a picture, never a bare letter, digit or sign of type** (Abu, 2026-12-14). At the title's own size
  and weight the symbol `character` beside STANDARD ARABIC LETTERS read as a stray word: "A STANDARD ARABIC
  LETTERS". A header, a hero card or a callout about letters or numbers takes a framed symbol from
  `HeaderSymbol` (`arabicLetters`, `arabicNumbers`, `marks`). Chips and menus may still use the bare ones: the
  chip says it is an icon. `ArabicTopicSearchTests.testNoHeaderDrawsABareGlyph` reads the source and holds
  every header to it.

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
| An action row (Refresh Widgets, Restore Default Colors) | `SettingsActionLabel(title, systemImage:, caption:)`: accent symbol and accent title, an optional one-line gray caption, no chip, no chevron. Destructive: `role: .destructive` and `tint: .red`. The Settings home, a tab root, keeps chips on its action rows (section 8b). |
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
| Number | A pill the row's height, caption bold on the accent, tinted when favorited; the star in its corner | A favorite's star in the tile's corner |
| Title | `.subheadline.weight(.semibold)` primary (two lines for a book) | "1: Title", the number `.subheadline` bold on the accent |
| Captions | `.caption2` in `.secondaryOnGlass`: "286 Ayahs", "97 Chapters • 7,277 Hadiths", the era | The same lines, centered; a book's tile gives its chapters and its hadiths a line each |
| Arabic name | At the trailing edge, `.title3` in the primary colour, its number beside it in the accent (the Arabic face draws the digits in the ayah ring) | The top line, number first |
| Counts of the thing's own children | `CountPill` at the trailing edge (a chapter's hadiths) | "Hadiths 1-7 • 7" as a caption |

The accent carries the NUMBER, never the name: an Arabic title painted in the accent (the Hadith tab until
2026-10-26) reads as a control, and the Quran's names never were.

A dua, a dhikr and a supplication (`AdhkarRow`, 2026-12-14) are laid out like the ayah and hadith rows, wherever
they appear (the collections, Hisn al-Muslim, the Dhikr page, a How-To step, a search, Ask AI):

| Part | What |
| --- | --- |
| Top line | The badges and the source capsule leading, a round play button trailing. The capsule is accent with a chevron where it opens its source, gray where it does not |
| Arabic | `.primary`, always against the trailing edge, short or long. Never the accent: beside the red Name it read as two colours fighting over one phrase |
| Below it | The transliteration in `.secondary`, then the translation in `.primary`, 6 pt apart and 12 pt from the Arabic |

Each one is a card of its own (a `Section`), never a run of rows with a separator. `TasbihRow` takes the same
colours, its Arabic leading because the counter holds the trailing edge.

### 3b. The two tab roots

The Quran and Hadith roots are the same screen with different content, and share every part: `YOUR SUMMARY`
is `SectionHeaderLine` with the accent sparkles, one line per place to pick up from and the day's text last,
`NEED A HAND?` / `BOOKMARKS` / `FAVORITES` are `SectionPillHeader`, the catalog
headers are the icon header, search results are `SectionPillHeader`
with the magnifier, and a section the other tab lacks (ABOUT HADITH & THE SUNNAH) is still an icon header
over door rows with a footer, never a card of its own. The sub-screens pair the same way: both History
screens open with the article kit's lead card, Browse by Theme and Browse by Topic with a `ResourceHero`.

**The summary is one row shape for both** (`SummaryRow`, 2026-12-24, started over after "the play and open buttons it's
just all horrible"): a colored tile, the name of the ayah or hadith, under it what the row is ("Continue Reading • Page 6"),
and one round ▶ at the end. **One tap opens it, ▶ plays it, a hold has the rest.** No Open button, no ⋯, no focus and no
unfolding: each was a second thing to learn for a row that has one obvious use. The first row, where the reader left off, is the lead:
a wash of the tab's own color, ▶ filled in it, two lines of the text and a thin bar for how far along they are (no words
under it, the line above already says the page). The day's ayah or hadith shows its text too; what was last listened to is
the name and the reciter. ▶ turns into a pause for the Quran and a stop for the read-aloud hadith (`SummaryPlayGlyph`),
34 pt drawn in a 44 pt touch area. Each row is a List row of its own, so the system draws the press and the hold.

Both have the calmer form (the Quran tab 2026-12-22, the Hadith tab 2026-12-24, Docs/Product/Motto Redesign
Research.md): a list's sort is a pill beside the title of the list it orders, never a row at the
bottom, and the arrow lit on the pill is the order in use (`SortOrderSymbol`; one arrow alone read as "scroll up"). A star marks a favorite and nothing else
(`gridFavoriteStar(showsOutline: false)`), on books, chapters, letters, names and the Islam tab's resources too. A header is the name of what is under it: how many there are is
in plain sight or on the page's own card, and opening one at random is in the ⋯ menu (Random Surah, Random Ayah; Random Book, Random Chapter, Random Hadith). What a door already holds is not unfolded in the summary as well.

**The Islam tab is the third of the same family** (2026-12-26): its subject headers count nothing, a star marks a favorite
alone, and the bar's two buttons are in the neutral ink. Those two are the first page's only: every page inside it has one ⋯ (9d).

**One grid or list choice for a tab** (Abu, 2026-12-26: "just follow books so if books are grid chapters are grid"): it is in the
tab's ⋯ menu, and every page inside the tab follows it. The Hadith books' choice is their chapters' (`hadithGridMode`), the
Islam tab's is the Alphabet's, the 99 Names', Dua's and Hisn al-Muslim's (`Settings.islamGridKey`). A page never has a grid
button of its own.

**What orders a list, and what narrows it** (Abu, 2026-12-30, of the Arabic Alphabet: "choose/sort/filter looks so horrible ...
also inconsistency with buttons"; of the 99 Names: "bring back 99 names sort always there"):

- The order is the pill beside the title, on every page, in list and in grid, and while a search is on too. It never leaves.
- A choice between kinds that has its own words (the alphabet's shelves: Noon Sakinah, Heavy and Light ...) is one card under it:
  the kind's name, which is itself the menu that changes it, its Arabic term, an ⓘ, one line saying what it asks, and one row of
  `.accentChip`s to narrow by. Never two rows of chips, and never outlined and filled chips on one page.
- A filter without words of its own is that one row of chips (the names' themes). Changing the order keeps the filter;
  typing a search clears it.

## 4. Buttons and chips

| Control | Part |
| --- | --- |
| A chip inside a row or a card (Hear Hafs, a goal preset, Hear It, a quick filter) | `.buttonStyle(.accentChip)`: caption semibold on the accent at 12%, capsule. `.accentChip(filled: true)` for the active state (white on the accent), `tint:` for a rule's own colour. |
| A button inside a card, a row or a popover (Change Home City, View Full Prayers, Learn More, Tree of Narrators) | `.buttonStyle(.cardButton)`: the words in the accent on a breath of it, `.subheadline` semibold, 40 pt, as wide as it is offered (`hugs: true`: as its words). Two or three side by side go in a `CardButtonRow { }`, which gives them one height; `isMain: true` fills the one that is the answer most people want. A `Menu`'s label wears `.cardButtonLook()`. Never drawn by hand: until 2026-12-30 eleven of these each had a height, a font and a ground of their own. |
| A header accessory (count, shuffle, search, select, trash, fold) | A pill or a circle on the content surface (`contentSurface()`, `contentSurface(circle: true)`). |
| A grid tile (Settings, the profile tiles, the Explore shelf) | `SettingsGridTile`, on the content surface: a 32 pt chip, the title, a one-line caption in `.secondaryOnGlass` (`captionLines: 2` where the caption is an answer the reader gave). |
| A floating bar (search, Now Playing, the reader's legend) | Glass (`conditionalGlassEffect`), `BottomBarCushion.standard` under it, `adaptiveSafeArea`. On iOS 26 a bottom bar stands on the hard scroll-edge ground, so rows end behind the bar and never show through the search field; `groundsBar: false` only for one large card (the Tasbih counter) or a bar over a map. |
| A full-width call to action (a notice, a welcome page, Share Ayah, a dua session's Next) | `.buttonStyle(.glassAction)`: Liquid Glass carrying the accent at 16%, the label in the accent, a capsule at least 50 pt tall (`WelcomeActionBar`, the location ask). A second full-width choice is `.glassAction(tinted: false)`, plain glass; `cornerRadius:` squares it off where it closes a block of tiles (the ayah actions sheet). Never a solid accent fill under a white label, and never `.borderedProminent` (both until 2026-11-18). A text link under the primary ("Skip", "Back") is `.subheadline.weight(.medium)` on the accent. |
| A row of actions of ONE kind in a sheet (the ayah and hadith sheets: the ways to play, then Bookmark, Note, Copy, Share) | One glass panel (`actionStripGlass`, the accent at 16%, 18 pt corner) with an `ActionStripLabel` per action: the symbol over a short title, in equal shares, every title at one size (`ActionStripLabel.titleSize`), and a title of two words or more on two lines ("Repeat" over "Ayah", `ActionStripLabel.lines`), so it says its whole name: "Custom Range", not "Range". Never two kinds in one row, and the full name goes to VoiceOver. The ayah sheet's toolbar keeps only its ⋯: a ▶ there repeated the Listen panel. |
| The ayah's and the hadith's hold sheets | One sheet, drawn twice from the same parts (Abu, 2026-12-26: "I want consistency between the two"): the text, playing in a row of its own (an ayah's: Play This, Play From, Word by Word, Repeat, Range), Bookmark, Note, Copy and Share, the highlighter's dots (`ActionHighlightDots`), then the rest in one panel, and a ⋯ at the top right that ends with the sheet's two switches (`ActionSheetSwitches`). A change to one is a change to both. What is about how the text is drawn (Apply Settings) is in the ⋯ only. |
| The panel under the strip | `ActionGrid` on `actionStripGlass`: the strip's own `ActionStripLabel`s in the strip's own four columns, so every symbol stands under Bookmark, Note, Copy or Share and every title is centred at one size. `AyahActionLayout.panelColumns` never leaves one action alone on a row. Until 2026-12-26 these were pills, two to a row ("I don't know if I like it where they are all on the left but also if they are centered they are offf"). |
| How many an action opens | A number on its symbol's corner (`ActionStripLabel(badge:)`), and in a menu the grey second line in words ("3 repeated phrases"). Every action that opens a list of the ayah's or the hadith's own things says how many (Abu, 2026-12-26): Similar Ayahs, Mutashabihat, Chain of Narrators, Tree of Narrators, Similar Hadiths. It is the number the page shows in its header, read from an index and never by building the page. No number where the action opens one thing, or the same list every time (See Tafsir, Compare Ayah), and none at zero. |
| An action pill in a sheet | `AyahSheetPillLabel` on `ayahSheetPillGlass()` (the accent at 10%), with its row to itself, its symbol and title centred. |
| Choose Reciter, anywhere | It names the reciter chosen now (Abu, 2026-12-19): `ChooseReciterMenuLabel` in a menu, `ChooseReciterRowLabel` on a page, `currentReciterDisplayName` as a settings row's caption. Where it sits beside play buttons, it goes right under them. |
| A toolbar button | A bare symbol, `.body.weight(.semibold)`, tinted the accent; a menu of options is `slider.horizontal.3`, and the ⋯ of a page or a tab is `MoreGlyph` (`ellipsis`: the bar draws its own circle). |

**Round only while the words take one line** (2026-12-23). Round ends are half as tall as the chip, so around two
lines they curve in on the first and last letters and the words read as chopped. Every chip whose words can wrap (a
name, a phrase, a longer language, a large text size) wears `ChipShape(.caption)`, given the text style it is set in,
and not `Capsule()`: it is a capsule at one line and a rounded rectangle past it. The glass and surface modifiers take
`chip: .caption` for the same thing. A number, a single letter or a chip held to one line keeps the capsule. A box
that always holds several lines (the coordinates beside the compass, the calendar's floating date) is
`rectangle: true` with a `cornerRadius` of its own.

Never `.bordered` for a small chip in a row, and never a hand-drawn capsule at 0.08, 0.14 or 0.15: the chip style is
the one tint strength.

### 4a. Glass floats, content does not (2026-11-22)

Every shape the app draws behind something takes one of two modifiers, both in `Helpers/UI/GlassEffect.swift`:

| The shape | Modifier | With Liquid Glass on |
| --- | --- | --- |
| Floats over the page: a bottom or top bar and the controls in it, a floating or pinned header, an overlay (the search help card, a map's panels, the focus overlay), the Now Playing bar | `conditionalGlassEffect(...)` | Liquid Glass |
| A title in the navigation bar that opens a menu (the surah's, the hadith book's) | `barTitleGlass()` | Liquid Glass in the exact color of the system's round buttons beside it, in every theme and in the Classic Look (2026-12-25) |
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
- A header pinned under the title is a button when it names a place: the hadith chapter opens Choose Chapter
  (Abu, 2026-12-25), with small up and down arrows to say so. It is one piece of glass with nothing glass inside it: the
  number in a plain tinted circle, the name over "8-58 • 51 Hadiths", and the Arabic name across from them at a title's size. How far the chapter is read is the bar over the card
  (`ChapterProgressBar`, 2026-12-29); a ring around the number stood in for it for a few days and nobody read it as progress.
- **Liquid Glass Everywhere** (Appearance › Look and Feel, under Show Liquid Glass; `Settings.liquidGlassEverywhere`, OFF by default) draws the surfaces as glass again, the look before 2026-11-22, for anyone who preferred it (Abu, 2026-11-22: "have an option ... to have liquid glass everywhere like the old stuff ... but default off"). It changes only the surfaces: the bars keep their ground, and a hot or 3 GB-class phone still draws the shapes in list rows in the fill. The DEBUG `-contentGlass` argument turns it on without touching the stored setting, for a before and after from one build.

The bars got the other half of what the Classic Look did better. Left to `.automatic`, iOS 26 draws a blurred
ground under a `safeAreaBar` only when the bar holds text outside glass, which is the Classic Look and never
Liquid Glass: with glass on, the Quran tab's surah tiles stood in full ink behind the search field. So
`adaptiveSafeArea(edge: .bottom)` asks for `.scrollEdgeEffectStyle(.hard, for: .bottom)` in both looks. `.soft`
was tried and fades the rows only near the screen's edge, which leaves text behind the upper rows of a stacked bar.

In a sheet the page ends above its bar instead, and the bar stands on the page's own ground (`PageGround`, the color
`accentWashedBackground` starts from). It had no ground of its own until 2026-12-30: a half-height sheet is glass, so
the search field sat in a band of whatever lay behind the sheet, pink under a sunset in Prayer Calculation. A bar that
only floats (`groundsBar: false`, the map's card) still has none.

### 4b. Cards side by side are one height (2026-12-14)

No grid and no row in the app shows cards, tiles, chips or buttons of different heights. The tallest card in a
row sets the row, its neighbours fill it, and the words line up at the top.

- **A grid of cards is a `SummaryTileGrid`** (`columns:` or `adaptiveMinimum:`, `alignment: .top`, and
  `rightToLeft: true` where the first card belongs on the right), never a `LazyVGrid`: a lazy grid does not
  propose the row's height, so each card stops at its own text. A `LazyVGrid` is right only for tiles of one
  fixed height, or for a grid long enough to need the laziness, whose tiles then need a fixed or minimum height.
- **The card fills before it paints:** `.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)` goes
  above the padding and the surface. Below the surface it only adds empty space around a short card.
- **A row of cards in an `HStack`** also takes `.fixedSize(horizontal: false, vertical: true)` on the stack, or
  the filling cards stretch to whatever height the page offers.
- **`minimumScaleFactor` shortens a line as it shrinks it**, so one long word can leave its tile shorter than the
  rest. Filling the row covers this as well.
- **Columns side by side share their rows too** (2026-12-19). Two stacks next to each other drift apart from the
  first line that wraps, though every card in them is right on its own: the two roads of a divided chain of
  narration stood a line apart from the third narrator down. Where the cards of two columns read across, lay them
  out as rows (`IsnadRoads` in `IsnadDiagram.swift`, a `Grid`, or a `SummaryTileGrid`) and let the links between
  them take up the slack.
- **Previous and Next are not cards: they stay centred** (Abu, 2026-12-19: "that doesn't count, keep it
  centered"). Each label sits centred on its chevron and the two halves on each other, even when one name takes a
  second line. Never line the pair up from the top.
- Check with one short card beside one long one, and again at an accessibility text size.

## 5. Colour

- The accent is `appearance.accent` (or the equivalent `settings.accentColor.color`): the user's choice, already
  moved to read 4.5:1 per appearance. The Adhan tab's second accent is `accent2`.
- Semantic colours mean one thing each: red is destructive or wrong, green is right or done, orange is beta or a
  warning (`BetaBadge`), the tajweed and theme colours are their rule's or their meaning's. Nothing else is a
  literal system colour.
- **Each tab has a color of its own in Multicolor**: Adhan gold, Quran green, Hadith blue, Islam red (2026-12-26, Abu:
  "Make Islam tab red?"), and its Settings chip, tips and tutorial wear the same (`SettingsTint`). The Islam red is a
  deep crimson (215, 38, 61), not the system red that means delete and wrong, and it is the red that stays furthest from
  the Quran's green for a color-blind reader while white still reads on it. So on the Islam tab nothing says "wrong" by
  color alone: it has a border, a cross and a word, and **an answer nobody has tapped yet is gray** (`StudyMotion.idleFill`).
- Yellow into green (`SettingsTint.brand`) is the whole app's, never a tab's: About You, the launch cover, the glow.
- Glass tints follow the reading theme at a quarter strength or less (`Settings.themeGlassTint`).
- In Multicolor the launch cover has a yellow light in the top left corner and a green one in the bottom right,
  whichever tab opens (Abu, 2026-12-25). With one accent it is that accent, over the whole screen.
- **A color dot is tapped by its whole cell**, 44 pt tall, and the ring around the one in use stands clear of the dot.
- Yellow and green never blend into each other over a large area: the middle is lime, and Abu called it "hideous".
  Keep them in separate places with plain ground between them, and let yellow fade through gold in the dark, where a
  yellow that only dims turns olive.

## 6. Sheets and screens

- A sheet is `SheetNavigationContainer` with `sheetDismissToolbar` (X at the leading edge), an inline title, the
  app's own bottom `SearchBar` where it searches, and `accentWashedBackground`.
- **How tall a sheet opens** (Abu, 2026-11-09: "if it can all fit ... it should open half, else ... open full screen"). A
  sheet you came to READ opens at full height: Tafsir, both comparisons, Similar Ayahs, Mutashabihat, Select Text, About this
  Surah, and the hadith's own (2026-12-31: at half height Tafsir showed none of the tafsir on 2:255); City Prayer Times, the Rakaah
  Guide, how Traveling Mode and Flight Mode work, the guides under the prayer list, a Name's page, About, Learn More (the three apps), a
  dua's source, a dua opened from a link, a vowel mark's and a shaddah's explanation, Summarize and the tips tour too
  (2026-12-31: at half height City Prayer Times showed one prayer of six, and the tips tour a tip's picture and title without its words). A sheet you came to ACT in
  opens as tall as it needs, and at full height when it needs more than half the screen.
- **An ayah is always shown whole, its English too** (Abu, 2027-01-01: "hold down ayah has show more don't do that always show
  everything"). The fold of 2026-12-31 is gone from the ayah's sheet and from Tafsir; a long ayah opens its sheet at full height
  and its buttons come after the words.
- **The sheet of a held ayah and of a held hadith is in sections, each under its name** (same day: "divide it into different
  section"): LISTEN (an ayah), MARK (Bookmark and Note, with the highlight dots under them), COPY AND SHARE (Copy, Share, Select
  Text, Select Ayahs), STUDY (Tafsir, Compare and the rest), then what the ayah is about. `ActionSheetSection` draws the name and
  the space; one glass panel a section. A new action goes into the section it belongs to, never beside them.
- **A sheet whose title is only a reference says what it is under it** (`sheetSubtitle`): "Tafsir" under "Al-Baqarah 2:255",
  "Chain of Narrators" under the hadith. The ayah's and hadith's own sheets need no line, and neither does a title that already says it.
- A note about the app itself ("Built Into the App") is the last thing on a page, never between the title and the text.
- A screen with modes shows them as a segmented control: in the toolbar's principal slot when the screen's band
  already says where you are (the Qiraat Explorer), or at the top of the pinned band when the title carries the
  context (the Qiraah Comparison sheet). Options go in the toolbar menu, never in single-switch sections above
  the content. Applied so far: the Qiraat Explorer, the Qiraah Comparison sheet, Select Text, the three share
  sheets (ayah, hadith, name: what to INCLUDE stays under the preview, what shapes the card is in the menu) and
  City Prayer Times (2026-10-27); the Qiraah Comparison's are in its ⋯ since 2026-12-29. A choice of CONTENT (which riwayah, which tafsir) stays a row or a control.
- **Every Share opens one screen** (Abu, 2026-12-29: "we need to redo all places with share"), `ShareSheetFrame` in
  ShareSupport.swift, top to bottom: the ✕ at the left, "Share Ayah", "Share Article" in the middle and the options at the right;
  Image, Text or Link; the preview in all the room that is left, the card at its real size; the card's design as painted swatches
  (`ShareStyleRow`), never captioned chips; what to include as chips (`ShareIncludeChip`: filled is on, the last one on stays on);
  then Copy in plain glass beside Share in tinted glass. What shapes the card (the font, the signs) is an option, never a chip.
  Ayahs, hadiths, Names, letters, duas and words have sheets of their own on that frame, for they have parts of their own to choose.
  Share Ayah's two translations share one chip that opens their switches; Share Hadith's chips are the narration's parts, then
  More (its tags, chapter, the book's full title, the compiler, similar hadiths) and Chain. Each remembers its own design.
  Everything else is a `PageShare` (AppLink.swift: a link, a name, where it is from, a few words, the whole text) shown with
  `ShareScreen.present(_:)`: an article, a lesson, a surah, a hadith book or chapter, a tafsir, a comparison, a date, a calculator's
  result, a journal entry, an answer of Ask AI, a chart. It works from a menu, a row or a sheet alike. **Never
  `presentSystemShareSheet` for something the app can draw**: iOS's own sheet is only for a file (a PDF, a backup, a wallpaper).n, or the tree of every chain; vertical or horizontal).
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
- Dialogs are confirmation dialogs. The app has no alert left, on any device (section 26 says what is asked and what is only said).
- **A picture that fills the screen closes on a tap on its background** (2026-12-19), as well as on its X and on
  VoiceOver's escape: the Earth, the Moon, the Qiblah compass, the full sky, and everything the focus overlay
  shows (a Name, a letter, a surah, a diagram). A SwiftUI page uses `closesOnBackgroundTap`, and what it shows
  swallows its own taps (`isNotBackground`); a globe closes itself from its controller, which knows where the
  globe ends. Anything else a lone tap used to do there moves to a button (the sky's eye). A page you WORK in (a
  dua session, Pray with Counter) keeps its buttons only: a stray touch must not end it.
- **Words that come and go never move what they are about** (2026-12-19). The Qiblah compass lays out the longest
  thing it can say, hidden, and draws what it does say on top (`QiblaView.words`), so the dial stands still when
  a warning appears. Anything new said there goes into `widest` too.
- **The compass says it cannot be trusted at every size** (Abu, 2026-12-29: "whether small or big or biggest"). At 50 pt
  one word lies over the dial's foot (`lostStamp`), an overlay that moves nothing; larger, the words under the dial say
  why. VoiceOver says all of it at every size. It counts as lost when the heading does not follow the phone
  (`CompassFollow`) or when the phone rides in a car (`CompassRide`, by its speed). The needle takes every reading all the same.

### 6-0. What a picker opens on (2026-12-21)

- **A choice of how to look at something comes back as it was left**: the last one, kept between launches, with no
  setting for it and no counting of which is used most (a page that moves by itself has no reason a reader can see).
  The word card's tab, the Legend's page, the range picker, the Date Converter's direction, the spans of Insights and
  Your Stats. The key is a preference in `CloudManifest`.
- **A choice that hides things starts open every time**: a filter (Downloaded Only, the badges), or a reader finds
  things missing and no reason why.
- **A page with a job for today opens on today**: the Prayer Tracker's history is on Day.
- **A door named for one page opens that page** and leaves the remembered one alone (Repeated Phrases, Quran Words).

### 6a. Saying it worked, and making sure (2026-12-16)

One answer for each kind of moment, so the same thing feels the same everywhere (`ConfirmFeedback.swift`,
`BannerWindow.swift`, `RemovalConfirmation.swift`).

| The moment | What the app does |
| --- | --- |
| Something is saved or ticked (a bookmark, a favorite, a prayer, a kept reflection) | `noteSaved(_ mark:)` where it is saved, `.confirmPulse(mark, isOn:color:)` on the icon that shows it: one swell and one ring, under half a second, with the success haptic. Reduce Motion keeps the haptic alone. Never on something that happens all the time (a tasbih count, a tab, a toggle). |
| Something is copied | `AppClipboard.copy(_:)`, never `UIPasteboard.general` in a view: it says Copied at the top of the screen. A button whose own face turns to "Copied" keeps that instead, never both. |
| One small thing the reader made is deleted (a note, a reflection, a conversation) | Deleted at once, with `AppNotice.shared.removed(_:undo:)`: an Undo for five seconds, twenty with VoiceOver. The Undo never writes over something newer. |
| A bookmark or a favorite is removed, or anything else that is easy to do by accident | The confirmation dialog, as before. |
| An erase that takes a lot and that nothing brings back (Erase Everything, a progress reset, Delete All) | `.holdToConfirm(...)`, in the place of the dialog and with the same words: held until its ring closes, let go early to cancel. VoiceOver, Switch Control and the watch get the plain dialog. Keep it to these few; a hold in front of a small delete is a chore. |

Haptics say what happened, so a call names its meaning: `hapticSuccess` (it took), `hapticWarning` (a question before
an erase), `hapticSelection` (moving through values: a rail, a picker), `hapticFeedback` (an ordinary tap).

The app icon's menu (`QuickActions.swift`) holds four places and no more, each opened through `AppLinkRouter`, so it lands
where a shared link to the same place does.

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

1. **The master switch**, if the page has one (Allow Notifications, Traveling Mode), in a section
   of its own, as the iOS Settings app does.
2. **ESSENTIALS** on an area page, the **everyday settings** on a sub-page: what most people come for, three to
   five rows (`EssentialsSection`).
3. **The doors**, in two or three groups, each under a header that names what is in it. **Never MORE**
   (2026-12-21, Abu: "I'm not a huge fan of that"): the word says only that something is left over, so a
   reader has to open every door to learn what is there. A door that fits no group joins the nearest one.
   A group holds at least two doors.
4. **ON THE X TAB**, the switches that decide what the tab shows (`TabSectionsSettingsSection`).
5. **More Options** on a sub-page that runs past about one screen (`MoreOptionsSection`): an `ellipsis` chip in
   the area's tint and a caption naming what is behind it. Always the last section above Help & Tips. On the
   watch, which has no doors, the same sections stay inline.
6. **Help & Tips**, one row, last (`HelpAndTipsRow`). Its page holds the tutorial, Tips & Tricks and the
   area's answers; no settings page carries a DISCOVER, LEARN MORE or NEED A HAND? card of its own.

| Page | ESSENTIALS | Doors | Controls |
| --- | --- | --- | --- |
| Notifications | Prayer Notifications, Iqamah, Adhan Sound, Sunnah Reminders | | ADHAN, ALERT TONE, THE ISLAMIC CALENDAR |
| Prayer Settings | Notifications, Calculation Method, Asr Time, Adhan Sound, Layout | PRAYER TIMES, SKY AND TRACKERS | ON THE ADHAN TAB |
| Quran Settings | Reciter, Layout, Show Translation, Tajweed Colors | READING, LISTENING AND PRACTICE, SAVED AND REMINDERS | |
| Hadith Settings | Show English, Chain of Narrators, Show Hadith of the Day | READING, SAVED | ON THE HADITH TAB |
| Islam Settings | Text Size, Arabic Font, Article Length, Grid Mode | READING, FOR YOU | |

- **A page is titled as its door is named.** The Prayer Settings door opens "Prayer Settings", Notifications
  opens "Notifications". The search breadcrumbs and the page's own search field use the same name.
- **Headers are plain text on every pushed page** (section 1). `SectionIconHeader` is for the Settings home and
  the other tab roots only; Widgets and All Widgets lost theirs on 2026-12-13.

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
| A switch that changes how a screen looks | The switch, then a small drawing of that screen Off and On. | `SettingsPictureToggle(picture:)`, one case a switch in `SettingsPicture` |
| A choice between looks | A tile per choice, each a small drawing, the chosen one ringed. Replaces a segmented picker or a menu of names (prayer Layout, Skyline, Article Length, Chain of Narrators). | `SettingsChoiceTiles(selected:choose:)`, which `SettingsPreviewTiles` is built on |
| The same, five to a row | Narrower tiles, each name on one line, the checkmark in the tile's corner; three to a row at large text, then one. The color themes (`ThemePicture`) and the Arabic font, the same word in each face (`ArabicFaceTiles`). | `SettingsChoiceTiles(compact: true)` |
| A line of the reader, told apart by its words | The switch, then one short ayah as that line writes it, on a soft card (Show Transliteration, Saheeh International, Clear Quran). | `SettingsSampleLine` |
| A stepper that moves a time or a date | The prayer's symbol in its color, its name, then today's time with the offset in it and the offset in the accent ("+5 min"). Zero needs no words. A red Reset action under the section while any is moved. | `OffsetStepperLabel` |
| An action on a pushed page | Accent symbol and accent title, an optional gray caption; no chip, no chevron. Red when destructive. | `SettingsActionLabel` |

- **Three kinds of row, three looks.** A chip, a primary title and a chevron open a page. An accent symbol and
  title do something here (Refresh Widgets, Back Up Now, Play the Launch Screen, the About page's
  Website and Contact). Plain text is information you cannot tap (the Widgets page's how-to steps). On
  2026-12-13 Refresh Widgets and the how-to rows above it looked the same, and so did the About page's links
  and its doors. iOS Settings draws an action as tinted text, and the HIG keeps colour for "elements that truly
  benefit from emphasis, such as ... primary actions" (`color.md`).
- **The Settings home's cards** (2026-12-28): the profile tiles, Notifications on a card of its own in purple, a color no
  tab wears (Abu: "Make notifications distinct"), the four areas with no header (SETTINGS under a page titled Settings
  named nothing), GENERAL for how the whole app looks and reads, HELP, and THE APP for the app itself
  (About, Leave a Review, Storage, Open App Settings, and Reset All Settings last). A new door joins GENERAL only if it
  changes how the app looks or reads. The bar's two buttons are in the neutral ink, as on every tab.
- **The Settings home keeps chips on its action rows** (Language, Open App Settings, Leave a Review, Reset All
  Settings): it is a tab root, where every row is a chip row.
- **A row that holds one place or thing shows the thing itself** (Home City, 2026-12-23): chip, "New York, NY",
  "Change Home City", chevron, under a header that says what it is. Not a green action beside a capsule holding the
  value: that was two looks in one row.
- **A panel over a map is a material, not glass** (`mapPanel` in `MapView.swift`): over a city centre the glass let the
  streets and their names through, across the words on it. The search field and the round buttons stay glass.
- **A file the Widget target also compiles cannot use `SettingsActionLabel`** (`SettingsControls.swift` is not in
  that target). `CustomPrayerNames.swift` left that target on 2026-12-23 and uses the shared controls.
  `SettingsQuranView.swift` is compiled by the watch, so it may use the iOS-only parts (`SettingsActionLabel`,
  `SettingsPreviewTiles`) only inside `#if os(iOS)`; `SettingsPreviewToggle` is safe everywhere (the watch draws
  the switch alone).
- **Menu or door.** A menu when the choice is a short list that needs no explanation (Asr Time, Adhan Sound). A
  door when the choice needs its own page (the twenty calculation methods, the reciters with their downloads) or
  is between looks, shown as tiles (prayer Layout, since 2026-12-14). A door's gray value and chevron say "opens
  a page"; a menu's accent value and ⌃⌄ say "choose here".
- **One chip style in a card.** Every row in an Essentials card carries a chip; a chipless switch is never mixed
  into it.
- **An Essentials row is a shortcut.** Each one keeps its home on its full page (Adhan Sound stays on
  Notifications; Asr Time stays on Calculation Method). Both read the same setting.
- **A card holds doors or controls, never both.** A door among switches moves to the page's door card or gets a
  section of its own (RECITER over Choose Reciter, with RECITATION under it). Appearance is THEME, COLORS, then one card
  of doors (2026-12-28; it was one long card of both). The one exception is a door that
  only customises the switch directly above it (Customize Tajweed Colors under Show Tajweed Colors).
- **One control a row.** Two switches never share a row in a `VStack`. A switch that belongs to the one above it
  is still its own row, with `.settingsDependent()`. A size block is one control and stays one row: the preview,
  the `FontSizeSlider` and Use Device Text Size.
- **The same switch has the same name on every page:** Show Arabic, Show English, Highlight Allah, Use Device
  Text Size, and SIZE over every size block. A switch the reader's own menus also offer takes their name (Hide
  Tashkeel and Signs, Hide Dots). Row titles are in Title Case.
- **Tashkeel and Marks says what shows, not what is hidden** (2026-12-24). It is the one page over the three areas'
  Hide Tashkeel and Signs, so its switches read as the places the marks are on (Quran, Hadith, Everything Else).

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
- **Words, a row, or a drawing** (2026-12-14, "make sure we have previews for all relevant settings"). A setting
  about text shows the text (`SettingsPreviewToggle`). A setting about one row shows that real row, changing as
  the switch does (Show Full Surah Details, the Hadith Reading View's hadith). A setting about a whole screen
  shows a drawing of it (`SettingsPictures.swift`), in the reader's own accent, colours and sky, sized 124 by 70
  (78 wide where three stand side by side). A switch with nothing to see (a sound, a reminder, Keep Screen On)
  gets no picture.
- **Tiles line up at the top.** The pictures of a row stand level however many lines a name takes
  (`SettingsChoiceTiles`), and a row that is only a picture starts its separator at the margin
  (`rowSeparatorAtTitle(inset: 0)`): the List hangs it on the row's first text, which is in the middle.
- **A list of names leads with the name.** Prayer Calculation's methods are the name, who uses it, then the
  angles and today's times (2026-12-23); the angles led in a gray pill, and the list opened with a column of them.
- **Every page wears `applyConditionalListStyle()` and `themedListRowBackground()`**, iCloud Backup's three
  included (2026-12-23): without them a page loses the glow, the reading theme and the top spacing.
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

### 8e. A variant of a setting lives with the setting (2026-12-22)

Abu, 2026-12-22: "Nagging mode is too confusing and too seperate from normal prayer time notifications". It had a page
beside Prayer Notifications with a second list of the same prayers, so one question ("what will Dhuhr send me?") had two
answers on two pages.

- **One subject, one page.** A louder, stricter or longer form of something is a switch under it, never a page beside it.
- **For all, then for one.** The page sets the choice for the five prayers at once; each prayer's page repeats the same rows
  for that prayer. Setting it for all lets go of the ones set apart (`setNaggingStartForAll`, as Remind Before does), and
  the shared row says "Differs by Prayer" while they disagree.
- **A switch changes only what it names.** Nagging Mode no longer turns every prayer's own notification on.
- **Show the result when a page schedules something.** Prayer Notifications opens with today: a line for each prayer, a
  column for each kind of notification (`PrayerNotificationsPreview`, from `Settings.notificationDay(on:)`), and a prayer's
  page draws its own day in full (`PrayerNotificationDay`). Both are built from the scheduler's own functions, so a page
  cannot promise something else. A column nobody uses is not drawn.
- **A preview can be put away.** Its header carries Hide (`NotificationPreviewHeader`); hidden, the header stays with Show,
  so the way back is where the preview was. One choice for every preview of the same thing.
- **None is "Off", not "At the time".** A reminder stepper at 0 says Off, and a row's read-out names only what is sent.
- **The rarely touched rest is one door** under the switch (`NaggingOptionsView`), not a Show Advanced Settings switch.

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
4. **IN PICTURES** (2026-12-16): one section, one row, the door to the resource's page of drawings and charts
   (9e). On a **calculator the answer comes first** and the door follows it (Zakah's, Inheritance's, the Hijri
   converter's).
5. **The content**, under its headers.
6. **ALSO IN THE APP**: every door to another screen of the app, closest first, in one section
   (`AlsoInTheAppSection(doors:)`; `AlsoInTheAppHeader` over rows of a page's own, like Tajweed's legend). Each
   row says where its page lives, so no "Learn more under ..." pointer follows. Never a card of buttons.
7. **FURTHER READING**: links that leave the app (Proving Islam's).
8. **Sources and credits**: the last section's plain footer.

### 9b. Headers

`ResourceSectionHeader(title, count:, icon:)` on every section of a resource's own screen: a symbol always, a count
where the section lists things you open, none for controls or prose; `accentTitle` for a section that is yours
(START HERE, CONTINUE, a last result); on the Adhan tab every header is gray, the PRAYER TRACKER with the rest
(Abu, 2026-12-19). A header with a control (a shuffle, a fold) is a `SectionPillHeader` with
the same title, symbol and count. Search results use `magnifyingglass`. A section of one (ASK AI's banner on the
root, the Alphabet's SAY IT FAST) has no count, and START HERE and CONTINUE never have one.
Dua, Dhikr and Hisn al-Muslim follow it since 2026-12-26: a bare `Text` is never a header.

### 9c. Rows

- **A reading library's page** (Pillars & Beliefs, How-To Guides, the Sunnahs, the six libraries, Proving Islam
  and the three signs libraries) is a `ResourcePageRowLabel`: a 32 pt tile in the chip's gradient, the title in
  subheadline semibold and the primary colour, the Arabic name trailing, one caption, the tags.
- **The tile by meaning**: a number where the library is read in order (the six libraries, Proving Islam), the
  group's symbol where you look things up (Pillars, How-To, the Sunnahs, the signs libraries). A row that opens
  a list of pages carries their count (`count:`, Miracles of the Quran's subjects).
- Search results keep their highlighted rows.
- **A page of Arabic to practise** (Arabic Practice, 2026-12-14) is full-width rows, never the alphabet's shelf
  tiles: `ArabicTopicLinkLabel(wideSpecimen: true)`, an 88 by 56 pt plate that holds its word whole at one size,
  the title and a caption beside it, and `nextStep:` in the accent on the START HERE row. Two tiles across, each
  was a box inside the section's box with its caption broken mid-phrase.

### 9d. Controls

- **One "show more"**: `ShowMoreRow`, "Show All 12 Prophecies" and "Show Fewer", the arrow leading.
- **One top bar on every page of the Islam tab** (Abu, 2026-12-29, layout A of three shown on the phone: "all places where share
  exists I want consistency between all of them and between Islamic resources"): back, the whole name in the middle, and **one ⋯ in
  the right corner with everything else in it**. Nothing stands beside it: no gear, no eye, no sparkles, no Share. Its rows are
  always in one order, and a row a page has no use for is left out:

  1. Share and Copy Link, side by side.
  2. Summarize with AI and Ask AI, side by side.
  3. The page's own (New Entry and Export in the Journal, New Rows, Reset).
  4. Hide English or Show English, where there are readings to hide.
  5. Show as Slides.
  6. Under a line, Islam Settings, last.

  It is `PageBar` (SettingsIslamView.swift). An article gets it from `selectableArticleList` or `searchablePage`; any other page
  writes `.islamPageBar(resource: "zakahCalculator")`, whose name and link Share then sends. A page adds what it has **outside** that:
  `.pageBarShare(_:)`, `.pageBarHidesEnglish()`, `.pageBarSlides`, `.pageBarSummarize`, `.pageBarItems { }`. Never a `.toolbar` button
  of its own at the right. The tab's first page keeps the ⋯ at the left and the gear at the right, as the Quran and Hadith tabs do,
  and the Quran's readers keep their own bars. A sheet over a page (a tafsir, a comparison) has the same ⋯ from `.pageBar(share:)`,
  without Islam Settings. The Qiraat Explorer's two modes need the width, so its bar is its own (Abu, 2026-12-29: "look at how
  crammed it gets").
- **A long name is shown whole** (Abu, 2026-12-29: "what about long article names what do we do there"): at full size where it fits,
  else a little smaller, else on two lines, never under 11 points and never cut (`PageTitleFit`). It is measured from the page's own
  `.navigationTitle`, in whatever language, so a page does nothing for it.
- **One bottom bar**: the page's main tool, and nothing beside it but Previous and Next. The tool is a search field on everything
  with something to look for (the libraries, foundations, courses, practices, the Alphabet, the 99 Names, Dua, Dhikr, Hisn, and
  "Search this page" on whatever you read: `PageSearchBar`, or `pageFindBar` on a page that lists its parts itself),
  and the letter size on an Arabic study page (`ArabicSizeSlider`). **Previous and Next stand at the two ends** of it, on a lesson
  as on a letter (`PageSteps`, `PageStepButton`), never at the top. They step aside while something is typed.
  A test in progress, a calculator, a map and a page of pictures have nothing to look for, and no bottom bar.
- **How a list is ordered is a pill beside its title** (`ListSortPill`): the Quran's surahs, the Alphabet's letters
  (Alphabetical, Similar Shapes, or by tajweed) and the 99 Names (By Number, Alphabetical, By Theme). It says the order in use,
  and its menu has the others. Never a toolbar button, never beside the search field.
- **A toolbar menu** of options is `slider.horizontal.3` (a share screen, a sheet of filters); a menu of actions is the ⋯.
- **The Quran reader's bar**: the back button, the title beside it, then the Legend, Reading Options and the gear,
  the three in one glass (Abu, 2026-12-26: "put all three together"; from 2026-12-23 each had its own, "make the buttons
  separate instead of one"). They are ONE toolbar item, 42 pt a button: as three items iOS spreads them so wide that the
  shared glass takes more of the surah's name than three separate ones. The middle one is **how the Quran
  looks**, in one menu (`readingOptionsButton`), under the open `book` in both readers, never the symbol of a layout (Abu,
  2026-12-29: "Instead of aa top right make it back into the book"): List, Pages and Printed PDF in one row, what goes with the one
  in use (the list's texts, sizes and Compact, a page's Language, the print's Appearance and edition), the Arabic Font, and the Background, the
  app's own or one of four for the Quran alone, as dots (`ReaderBackgroundRow`, section 24). A hold turns the list into the pages and back. From 2026-12-25 it was a button that
  only switched (Abu, 2026-12-29: "I don't mean a button to switch between the two but rather a button edit what Quran should
  look like with reading options there as well as maybe background color"). Under the bar is nothing but the thin progress bar, and that only
  where no scroller stands on the right edge (section 30).
  The title always says six things (Abu, 2026-12-24: "it must always have English transliteration Arabic revelation and
  #ayahs"): the number, the name and the Arabic name, then what it means, how many ayahs, and the city's sign. A long one
  gets narrower letters, then both lines a little smaller together (`TitleFit`); nothing is left out. The revelation
  number joins the sign when its switch is on and there is room. It opens a menu, with no arrow to say so, which holds
  everything about the surah: Choose Surah and Select Ayahs in one row, Favorite Surah and Surah Info in the next, then Test Mode
  (Abu, 2026-12-29; "shouldn't be hidden"). Right above Test Mode stand the way back and on (`ReaderStepRows`, same day: "have a button two one
  left one right left and right Surah left and right juz and only on list left and right page"; 2026-12-30: "put that at the bottom other
  than test mode"): a pair for the surah, one for the juz and, in the list, one for the page. Each side says where it leads, a surah
  by its number too ("3 Āli ʿImrān", "Juz 4"), so the menu shows the place as well, and it stays open for the next tap. All three are the
  menu's ordinary row, the arrow over the words ("make juz and Surah look similar"). At an end of the mushaf that side stays, dimmed.
  **The arrows point the way the text moves**: a mushaf turns to the right, so in Pages and the print what is next stands on the left
  ("if I go left it pushes my page right"); the list moves up and down, so there they are up and down, the one before first.
  How it is read is the button beside it, never both.
- **What stands on each ayah of the list is chosen in Reading Options** (Abu, 2026-12-30: "for list mode turn off and customize clear
  Quran saheeh transmit etc"): Arabic, Saheeh, Clear Quran, Transliteration, with the names, symbols and places of a page's Language, but
  switches, any of them together (`ReaderListLinesRows`). The menu stays open under them, and the last one on cannot be turned off.
  Customize, under them, opens the English Text page, where each line that is on has a Size of its own, so many points from the rest
  (`saheehSizeStep` and its two neighbours). Another riwayah has only its Arabic, so there the rows are gone. Customize, Arabic Font (a
  menu of its own, each face drawn as its ع) and Compact share one row: on lines of their own they pushed the Background off the screen,
  and the menu had to be scrolled. **No menu here is taller than it can be on a phone**: measure it on the iPhone 17 Pro before adding a row.
- **The Quran reader's chrome** (2026-12-23): the list and the pages have one layout, point for point. At the bottom, one
  row: search, the place, play (search took the Legend's seat on 2026-12-24, "could we find a way to put the search button at
  the bottom"; the Legend is a tap for its sheet and a hold for a peek, in the title bar). The place (`ReaderPlaceBar`) is the page and how much of the surah is read, the juz
  and how much of it is, each with a small ring, and the qiraah as a third part with
  Show Riwayah / Qiraah on. A tap opens the page and juz card over it (`ReaderJumpCard`), a hold opens Choose Surah, and one
  touch never does both. The search button opens the same `SearchBar` in both, over the keyboard, with the row to itself
  until its ✕.
- **The page has one size.** The arrow that folded the page's controls away went on 2026-12-24 with everything it did:
  it hid search, the Legend and play for letters 7% larger.
- **A page or a juz that begins shows its divider**, the first ayah of a surah too, in the color of the side it is on
  (Abu, 2026-12-24: "Bring back Surah beginning juz/page divider with the color"). A tap opens `BoundaryDividerCard`: what began here, which page and
  juz of the surah this is, Previous Page and Next Page, and what the two colors mean, each beside a piece of the divider drawn in
  it: in color a new one starts here, in gray the same one goes on (Abu, 2026-12-29: "explain what gray versus accent color
  means"). **It is one capsule on a fading line** (`PageJuzDivider`; Abu, 2027-01-01: "make page/juz dividers better looking ... and
  clearer", then "a little prettier" and "mention how far we are for juz too"): "Page 22, 21 of 48" and "Juzʾ 2, 1 of 20", each in
  its half on one line with the small ring of the bar at the bottom (Abu, of four drawn looks: "Use look 1"); the line ends in a
  small diamond on either side, and there is no card around it. Larger text puts the count under the name, then one half over the other. The half that is new is filled and written in the page's ink, the other is gray; the two halves stack where a line has no room. The previous and next surah stand over the first ayah as well as
  after the last one; a hadith chapter has the same pair in both places.
- **What is read from top to bottom shows how far it is read**: a 3 pt bar in the accent under the title, over the content's own top
  air so nothing moves for it. The list reader's is the surah (`listProgressBar`), the page reader's the mushaf, from the right
  (`mushafProgressBar`), a hadith chapter's the chapter (`ChapterProgressBar`), and articles and lessons have it through
  `ArticleSearchChrome` (`scrollProgressBar(_:following: nil)`). A search hides it. Rings beside a name do not replace it: it went
  with the reader's banner on 2026-12-26 and was missed at once (Abu, 2026-12-29: "Yooo what happened to progressview").
- **A search inside a text has its arrows from the first letter** (`ReaderFindStepper`), over the keyboard, in the list and on the
  pages; a step puts the keyboard away. Rows that repeat an ayah in one list need ids of their own, or a step stops at the twin.
- **Two texts side by side can step** (Abu, 2026-12-24): both comparison sheets end in `AyahStepRow`, the previous and
  next ayah with the place between them. It stops at the surah's ends.
- **What a change must never drop**: counts and the ways to the next and previous thing. Chapters and hadiths on a book, the
  pair around a chapter, the opening divider and the qiraah comparison were each taken out for calm and each asked back.
- **The bottom row's rules**: a change to a bar's ground is checked with a tap (`testReaderPlaceTapAndHold`), not a picture:
  iOS 26's `safeAreaBar` once left its buttons dead.
  Round controls hold a symbol alone, as large as the play triangle: a word under it was cut by the
  circle. Controls beside the text wear `readerControlInk`, so the text keeps the color. Two buttons on each ayah of the list, ▶ and ⋯
  ("we should bring back the play button for list mode").
  A new reader control goes into one of the menus, not into a second row.
- **An ayah's ▶ plays it, its ⋯ does the rest** (Abu, 2026-12-25: "that's all for the play button and in the play button I
  want play from here"). ▶ (`AyahPlaybackMenuItems`): the reciter and Repeat Ayah, then
  Play From Ayah, a menu of its own, and at the foot Play This, By Word and Range in one row, nearest the thumb (Abu,
  2026-12-29: "Play from ayah should probably just be a menu ... and play this and range and whatnot should be at the
  bottom"). ⋯ (`AyahRow.menuBlock`): Bookmark, Copy, Share, the six colors, the
  note, See Tafsir, Study Ayah, More Actions. Where no ▶ stands beside the ayah (the Quran tab's hold menu, the history
  rows), the one menu has both. The two sizes tried before were ten lines and, from 2026-12-23, two rows and See Tafsir.
- **The play menu is one flat list** (`SurahPlaybackMenuItems`): Choose Reciter, the special ways, then the plain ones
  nearest the thumb. Two rows that look alike say in a few words how they differ (Play Ayah by Ayah "Follows along on the
  page", Play Surah "One full recording"). Nothing sits under a door called Other Options, which says nothing.
- **A limit is said in words, on the rows that have it** (the reciter list, 2026-12-21): a dot of its color and a few
  words under the name. Nothing marks a row where everything works, and no list needs a color key.
- **The screen's title is the tile's** ("Islamic Wallpapers", "Hijri Date Converter"); the spellings of
  2026-12-01 (TasbeeH Counter, Zakaah Calculator) stay.

### 9e. Pictures (2026-12-16)

Abu: "do as much as u can artwork graphics diagrams charts". The drawings have a page of their own, one tap from
the resource, so the resource's first layer stays the simple one.

- **The name** (Abu, 2026-12-16: "a consistent name for it everywhere", then "maybe call it charts or stats"): a
  page of numbers and charts is **Stats** on its capsule, with `chart.bar.xaxis`, and "<Whose> Stats" at the top
  of the page: Quran Stats, Hadith Stats, Adhan Stats, Islam Stats, Qiraat Stats, Grammar Stats, Your Stats. **In Pictures**
  is a resource's page of drawings, this section's. No third name ("In Numbers" and "Day and Night" are gone).
- **One Stats page leads to all of them** (Abu, 2026-12-20: "Allow me to switch to all different stats no matter
  where I am"): every door to one opens `StatsHost`, whose title is a menu of the others; a pick swaps the page in
  place, and a page already open further back is greyed there. A new tab's Stats page joins `StatsPage`.
  Grammar Stats is a lesson of the course, so it is not in the menu: Islam Stats has the door to it.
- **Islam Stats** (Abu, 2026-12-20: "have an Islam stats too to see all that stuff") counts what the tab holds in
  four parts: Overview, Articles, Duas, Pictures. Pictures is one list of every resource's In Pictures page under
  the tab's own section headers, so a new In Pictures page adds its row there. Quran verses and hadiths are counted
  from the citation index, never by a pattern of digits, which would count Bible verses as ayahs.
- **A tab's Stats page begins with the person**: `TabProgressSections(tab:door:)`, three figures and three badges
  of that tab, each header with a View All into Your Progress, then the charts. Opened for its charts (a day
  tile, the sky), the charts come first. The numbers are `ProfileStats` and the badges `AlIslamBadge`, never
  counted again for the page. The List wears `.tabProgressDoors($door)`, which holds the pushes and the sheet.
- **A Stats page comes in parts** (Abu, 2026-12-23: "for qiraat and Hadith there's like different sections can we add
  the same for adhan and Quran"): chips in its hero (`StatsTopicChips`), one part shown at a time, and a door to the
  next part at its foot (`StatsNextSection`). The parts are an enum that is a `StatsTopic`: `QuranNumbersTopic` is
  Mushaf, Surahs, Ayahs, Revelation; `AdhanStatsTopic` is Today, Prayers, Calendar. The person's progress and badges
  stand on the first part only, and a page always opens on its first part.
- **The door** is `InPicturesSection` holding a `PictureDoorLabel(title:caption:)` with a small plate of the
  page's first picture. The plate is drawn, never a symbol.
- **The page** is a list of sections, each a `ResourceSectionHeader` over one `DataChartBlock`: a title that says
  what to see, the picture, and a note only where the picture needs one. A hadith or an ayah a picture rests on
  is a `PictureSource` under it, and opens.
- **A picture answers a finger**: `PictureScrub` (or the charts' own `.dataChartScrub`) reads the part under it,
  and a tap opens that part where it is a page. What colour says is said in words too, in the legend or the callout.
- **Text in a drawing** (a letter on a stone, a name in a ring) wears `.insidePicture()`: it stops growing a step
  past the standard size, because its shape cannot grow. Titles, legends, rows and notes grow as usual.
- **A word in a small shape is measured, never guessed**: `WordFit.size` finds the size at which its longest word
  stays whole (German's "Verstorbene", Tamil's anything), `DataTextWidth` sizes a label column, and
  `WordShareRow` shares one row between pills by how much each has to say. A range or a citation that Arabic and
  Urdu would turn round takes `.interfaceParagraph`; a figure a translation wrote out takes `.localizedDigits`.
- **An Arabic name alone** in a drawing is `.arabicName`, in every language; turned on its side it adds
  `.uprightArabic()`, or Urdu's slanted script loses strokes.
- **Check it with the phone on its side.** A screen whose picture must stay in view (Make a Wallpaper) puts it
  beside its controls when `verticalSizeClass` is compact; stacked, the picture had no height left at all. A
  diagram of two columns keeps a width limit, or its threads cross an empty card.
- **Names over their bars at the accessibility sizes**: `DataRowChart` gives a name a line of its own once the
  column would cut it, by itself.
- **Counts come from the text or the pack at run time**, never typed into a caption, and `IslamPicturesTests`
  counts them again.
- **A map has no list to hold a door**: the two locators open theirs ("Around You") from a round button in the
  results panel's header. The wallpapers' is MAKE YOUR OWN, since it makes something.
- No one unseen is drawn, and no people: a prayer is a line at the height of the head, a family is names.

### 9f. Pictures inside the articles (2026-12-21)

Abu: "we need way more diagrams and artworks and charts, there's barely any and a lot of them suck". They sucked
because nearly every one was words in a tinted box. A figure now shows something words cannot: where, how long,
how many, who from whom.

- **An article opens with a scene** (`ArticleSceneCard`, `ArticleScenes.opening` by its catalog id, a sunnah's by
  its group): a painted place or thing with one line under it. `ArticleLengthSection` puts it there for every page,
  so an article never adds its own. A new Faith & Knowledge article adds its line to `ScenePlaces.swift`.
- **A figure is data, written once** in `Figures/Figures*.swift` and named by its key: `.figure("nuhMap")` in a
  data-backed page, `ArticleFigureCard("nuhMap")` in a view-based one (under `#if os(iOS)` where the watch compiles
  the file). The kinds are `map`, `lives` (spans of years on one scale), `ring` (a day or a year), `kin` (a family),
  `steps`, `bars`, `dots`, and `special` for a drawing of its own. A new figure takes the kind that shows its point;
  a new kind only when none does.
- **Where it goes**: the figure that sums the page up ends its SUMMARY, so all three versions show it; the others end
  the section they belong to, before its doors.
- **What is never drawn**: a prophet, a Companion, an angel, anything unseen, any person or animal; and nothing stands
  beside a Name of Allah. Places, dates, counts, names and objects only.
- **A date or a lineage the scholars differ over says so in the note**, and a hadith a figure rests on is cited there
  by its book and number, sahih or hasan.
- **The old cards draw too**: a timeline whose stops say their years has them on a ruler, true to scale
  (`ArticleYearRuler`), and a table's column of small counts has its dots (`ArticleCountDots`).
- **On an In Pictures page the same figures are doors**: `FaithFigure(key, opens:)` gives a part's name the article it
  opens (`figureDoor`). On a map that is a dot or a shaded people alike, and either needs its `note`: with none a
  finger finds nothing there. `IslamPicturesTests` checks every key, scene, scale and door.
- **On a phone held sideways the scene is a 130 pt band** (`SceneCanvas(band:)`), so the article starts on the screen.
- **A place with a 3D model shows the model, not a picture of the place** (2026-12-29): `HolySiteCard("kaaba")`, or
  `.holySite("kaaba")` in a data-backed page. It stood in for the paintings of the three mosques, which left the app
  (`Docs/Retired Art`), and is on the Hajj and Umrah pages too. It covers the page instead of being pushed.
- **Arabic quoted in English keeps the English lines** (Abu, 2026-12-29: "do not mess up the spacing between lines"). It
  stays in its sentence, in an Arabic face and a little larger, and comes down in size (`ArabicInline.fit`) before it may
  open a line. A line of its own was built first and he took it back; Arabic a page sets apart itself is `ArticleArabic`.
- **A page opens the tool it needs** where its text needs it: `ArticleDoorRow(door: .resource("zakahCalculator"))`, by the
  resource's raw value in `IslamDestination`. A tool a build does not list leaves no door.
- **Proofs & Dawah follows the same rules** (2026-12-22). Its generated pages (a prophecy, a prophet's miracle, a miracle
  of the Quran) take a scene by their id, or their group's (`ScenePlaces.swift`), and their figures as
  `.card(.figure("key"))`; the miracles of the Quran, whose text is a pack, as `MiracleArticle.figures`. The kinds it
  added: `dominoes`, `grid` (who holds what; neutral, never a tick for right), `dial` (a number on its true scale),
  `reach` (rings) and `nature` (the sea, the air, a mountain, to true scale).
- **A figure with no parts to tap names its pages under it**: `FaithFigure(key, reads:)` draws a capsule for each. A part or
  a capsule can open a generated page by `Prophecy-`, `ProphetMiracle-` or `Miracle-` and its id (`PicturePage`).
- **What is never drawn, here too**: nothing of a sign of the Hour that has not come. Its page opens on a sky at last
  light, and it is given no date. Another religion is drawn from its own dates and its own words, a disputed one saying so.
- **Science is drawn as science**: the note gives the ayah and says no more than it says; the meaning rests with tafsir.

### 9g. Pictures in the duas, the tajweed pages, the stats and the wallpapers (2026-12-22)

Abu: "I meant in terms of pictures and diagrams and charts and artworks and stats". Every resource had its page of
pictures by then; what was bare was the pages one level in.

- **A page of duas opens on where they are said** (`DuaScenes`, `SceneBanner`): a wide band of a painted scene, with the
  chapter's Arabic title or the collection's line standing on it. Every Hisn al-Muslim chapter, shelf and collection has
  one (`HisnDuasTextTests` checks). The rule of 9f holds, and one more: a chapter on the grave, on Dajjal or on a bad dream
  gets a quiet place, never a picture of what it speaks of. The scenes of daily life are in `LifeScenes.swift`.
- **A tile with a scene** (`DuaShelfTile(scene:)`) wears it across its top in place of the symbol, its count on a dark capsule.
- **A grade is the shelf's own** (`DuaGradeLine`): a Hisn dua shows the hadith rows' grade line, read from the same pack by
  the same grader (`Scripts/hisn_grades.py`). One al-Albani graded weak stays in the book under that grade and is never the
  Dua of the Day. Words that are not a hadith carry no grade line; their note says whose they are.
- **A tajweed page draws its rule** (`TajweedArt(.madds)`): the drawings of Tajweed in Pictures stand on the page that teaches
  them, and the rest are in `TajweedRuleArt.swift`. A number is counted from the Hafs text when the page opens; a drawing that
  is only a drawing says so ("not a recording").
- **The Atlas** (`AtlasView`) is read off the articles' maps: a map added to an article is on it with nothing written there.
  `Scripts/build_islam_corpus.py` writes which pages each figure is in (`FigureHomes.swift`).
- **A painted wallpaper** is the whole of a computer's screen, and on a phone it is seen through a window under the clock.
  A scene joins `WallpaperDesign.scenes` only if it stands without its story.

### 9h. More kinds of figure, and two on every article (2026-12-22)

Abu: "Now go add more diagrams in all articles". The first round leaned on icon tiles, the kind that says least, so this
one brought kinds that have a shape of their own (`FigureKindsMore.swift`) and drawings by hand (`FigureDrawings.swift`).

- **Pick the kind by the shape of the thing.** A ruling reached by questions: `ask`. What comes round: `cycle`. Ranks, a
  narrowing, an order: `stack` (`.pyramid`, `.funnel`, `.wall`). What two things share: `overlap`. The middle between two errors:
  `between`. Dates and the gaps between them: `years`. Parts of a whole: `share`. How far something reaches: `bands`. Who stands
  where: `plans`. Two sides in numbers: `sides`. A chain with a link missing: `links`. Kinds of one thing: `split`. Where the Quran
  says a word: `mentions`. If a plain list would do as well, it is not a figure. `steps` is the last choice, not the first.
- **Every article has at least two**, every prophecy and miracle at least one (`IslamPicturesTests`), and none repeats a card
  already on its page. A page with nothing that can be drawn honestly is left alone and named in the test.
- **Two in the Short version, not only in the Full.** An article opens Short unless the reader chose otherwise, so a figure in an
  `ArticleOnly(.long)` or `only: .long` section is one most readers never see. Put it in a section both versions show, or in the
  Short one too (`Scripts/verify_islam_corpus.py` counts).
- **An `ask` gives a ruling, so walk it with real people** before it ships: someone at home, someone sick, a woman, someone in
  doubt. The fact-check of this round found seven paths that ended wrong for one of them.
- **An `overlap` claims that a side is only that side's.** If the other holds it too, it goes in the middle, or the figure is a `split`.
- **A `mentions` chart is counted, never typed** (`Scripts/build_quran_mentions.py`), in ayahs, and an ayah where the word means
  something else is listed in the script and left out.
- **No mark stands for the Prophet ﷺ**: a plan of a prayer he led shows the rows and not his place.
- **A sign of the Hour that has not come** is drawn in words only: what the hadith says of it, and what it does not.
- **Check at the iPhone's text sizes.** The Mac draws `.caption` at 10 points and the phone at 12, so a sheet rendered on a Mac hides words
  that will not fit.
- **The heads of a `split` are one height**, as its cards are.

### 9i. Charts on the working screens (2026-12-22)

The pages where a reader does something, not only the ones where they look at figures.

- **Every chart can be sent.** `DataChartBlock`, an article's figure, table, tree and timeline end their title in one
  small grey share button (`ShareChartButton`). A block becomes shareable with `.sharesChart(_:)`; the picture is a
  photograph of the block as it stands on the page (its picker's choice, its text size, its colors), never a second
  drawing. `shares: false` for a block that is a door or tiles. A new chart uses `DataChartBlock` and gets it for free.
  A chart on a card whose sections have their own headings (Surah Info's themes card, 2026-12-23) keeps that
  heading, ends it in `ShareChartButton()`, and wraps its block in `.sharesChart(_:)`.
- **Where a thing falls along a run is a row of marks.** `DataTickRowChart`: a name, a thin track for the whole run
  (a surah's ayahs), a block for each stretch the thing names, and its count at the end. A surah's topics on Surah
  Info use it; the passages over them are one `DataSplitBar`, a part for each passage in the color Highlight Themes
  gives it. The held ayah's THEMES card carries the same rows for its own topics, with the pin's place marked on each
  (`DataTickRowChart.marked`, 2026-12-29). A share of the surah by a color's MEANING is never drawn: a passage the guide cannot read gets its
  color by rotation.
- **One picture of a thing, wherever the thing is shown.** A surah's passages are `SurahThemeRibbon` in all three
  places (2026-12-24): Surah Info, the theme legend's PASSAGES over the rows it stands for, and the held ayah's
  THEMES card. Where a screen is about ONE place in the run, the bar takes a pin (`DataSplitBar.marker`): a rule
  through the bar with a head over it, the part holding it in full color and the others pale, and the held part
  named in a line underneath, since a color is never the only word for a thing. A ribbon with a pin does not open
  anything on a tap: it says where you are.
- **A chart over a list leads into it.** Where a set of ayahs is long enough to be lost in, the 114 surahs stand over it
  (`SurahSpread`, from three surahs up) and a tap goes to that surah's first row; a hadith topic does the same by book.
  Under that size the list is its own picture and gets none.
- **A choice shows what it does to the reader's own day.** A calculation method is drawn at the reader's place, today,
  with their minutes beside every method's name. Never a sample city.
- **A page of explanations opens each part with its picture**, then the rows that say it in words.
- **A badge is a medal** (`BadgeMedal`): its family's shape and enamel in a gold rim, the same medal in grey until it is
  earned. The accent stays on the ring and the bar round it.
- **A tip shows where it is** (`PlacePicture`; small, beside its words, where the feature has its own picture, section 28), read off its own place line. A place that is no screen has no picture.
- **Numbers about a thing wait behind a door on its page** (2026-12-29, "the stats for surah info is very long"). Surah
  Info keeps the surah's row, two doors and the reading; Surah Stats and Qiraah Stats (`SurahInfoStats.swift`) hold
  what is counted. A door's caption says the two or three figures most people came for, so most need not open it.
- **A rule another riwayah has of its own is told beside Hafs's** (`QiraahHafsLine`): what this reader does, then a
  small Hafs pill and what Hafs does there. A name for a rule explains nothing to someone who has read only Hafs.
- **Readers and riwayat are named as pills** (2026-12-28), wherever a page lists who reads a thing: `QiraatReadersFlow`,
  the Explorer's own, `compact: true` in a row of figures. A tap opens the reader's card. In a sentence they stay words.

### 9j. Foundations, Course, Practice (2026-12-24)

Letters, grammar and tajweed each come in three resources, and each resource does one thing (the whole design:
`Docs/Product/Foundations Course Practice Design.md`).

| | Explains | Teaches | Asks |
|---|---|---|---|
| Letters | Arabic Alphabet | Quran Words | Arabic Practice |
| Grammar | Grammar Foundations | Grammar Course | Grammar Practice |
| Tajweed | Tajweed Foundations | Tajweed Course | Tajweed Practice |

- **Foundations** is one idea to a page, in any order: the idea in a sentence, one picture, a few ayahs, what to watch for.
  No quiz, no progress, no lesson number. If a page needs a second idea, that is a second page or a lesson.
- **The Course** is the same ideas in order and in full, with START HERE or CONTINUE, a check after each step, and one row at
  the foot of each lesson to test the chapter.
- **Practice** only asks: the scored test under START HERE, then DRILLS (one skill over every chapter), nothing to read.
  Its search finds the test, its chapters and the drills.
- Each page's ALSO IN THE APP opens with its other two. A new subject takes the same three names.
- **Show as Slides** (`.lessonSlides`, `LessonSlides.swift`) is in the ⋯ of every Foundations page: one picture or ayah to a slide, in
  larger type, to show a student. A slide is made from what the page already has and never adds anything of its own.
- **A test never marks a right answer wrong.** Wrong answers in the Grammar Test come from a list written for each job
  (`GrammarRole.testRivals`), which leaves out every job the word could also be said to do. A new lesson's parts are held to it
  by `GrammarTestTests`.

## 10. The watch (2026-12-15)

The watch app is the phone's own files compiled for watchOS, so a page is designed twice: once for each. The
same order, words and colours; less of each. A 40 mm face is 162 by 197 pt and a 46 mm one 208 by 248.

### 10a. Sizes

- **Text**: `.caption2` (14 or 15 pt) is a row's name and a page's prose (`Font.prose`), `.footnote` (12 or 13) is
  everything under it: captions, values, headers, citations. Nothing smaller. The one exception is AM and PM after a
  time (`ClockText(period: .small)`, 9 pt), a mark beside digits that carry the meaning. `.body` and `.headline` are for one
  thing on a page, its hero. `.caption` is a step LARGER than `.caption2` there: never use it for a caption.
- **Metrics**: `WatchMetric.pick(phone, watch:)` where one number differs, `WatchScreen` for the shared ones (chip
  20 or 22 pt, gap 6 or 8, row 36). `WatchScreen.isNarrow` is the 40 and 41 mm faces.
- **The reader's Arabic and English** are the phone's synced sizes times `WatchScreen.arabicScale` and
  `englishScale`; a size preview draws at the same scale.

### 10b. Pages

- A tab's title is `tabRootTitle`, small on the clock's own line (before watchOS 26, in the bar's leading slot),
  on the side the clock is not on when the app and the watch read in opposite directions. Its container is
  `WatchTabNavigation`: inside a `NavigationView`, `navigationDestination` and every door built on it silently do
  nothing. The Quran tab's is the same stack with a path, which is what `push(surahID:ayahID:)` writes.
- A page's frame reads 0 while it is first laid out under the launch cover. Never keep the first position a page
  reports, or the smallest, without a floor.
- A header that repeats the page's title, or the one row under it, is the phone's (`Text.phoneHeader()`).
- A hero is one row: a tile, the name, the Arabic. Its paragraph moves to the foot or to the page it describes.
- The four tab dots show on a tab's first page only (`watchTabRoot`, `WatchTabDots`). watchOS never fades them, so
  on a pushed page they sat over the last line of the surah being read.
- A list of things under headers: the header is the name and its count, the Arabic name under it. No pill, no
  essay: what explains the list is one footer sentence or a door at its foot (the reciters page).
- A footer that explains how to tap, or what a control plainly says, is the phone's. A ruling, a source and a
  safety note stay.
- What stands by itself (a hero, a picture, a grid of tiles) is a bare row: `watchBareRow`.
- Every search prompt is `Text("Search")`: a longer one stretches the page sideways.

### 10c. Rows

- Never a fixed tile, words and a button on one line without a set width for the tile and
  `.frame(maxWidth: .infinity)` on the words: the words wrap to a letter a line.
- A stepper's label is `SettingsStepperLabel`, its name over its value between the two buttons.
- A settings switch draws no caption there, so two switches that differ only by caption need different titles.
- A text field is the row (clear background, no insets): the system gives it a platter of its own.
- A door row is `SettingsRowLabel` or `WatchIndexRow`; tiles are `WatchTile` in a `SummaryTileGrid`.
- A long index is a `WatchIndexGroup` a group: its row opens the pages in place, the first group (or the chapter a
  course has reached) already open. Sixty pages in one run were thirteen screens.
- A dialog's two buttons carry short names ("Use ISNA"): the message over them says the whole one. The same for a
  label and its value: side by side only when both fit, else the value goes under (`BesideOrBelow`).
- Two things side by side on the phone are one over the other there (`ArticleVersus`): half a face broke a label
  into "MAKHAAR IJ".
- Tiles across the face: at least 4 pt inside each on both sides, and columns that share out the spare width
  (`EvenMarginColumns`), not equal ones: "Shurooq" was pressed against its edges beside a "Fajr" with room to spare
  (Abu, 2026-12-22: "too squished and chopped"). A tile's corner is 10 pt; 14 cut into the words.
- Words inside a drawn curve take their width from the curve (`SkyArc.inset`), never a fixed margin: the moon sat on
  the countdown's first digit.
- Numbers worth seeing are a line each, figure then words. Three tiles across broke the words in pieces.
- No web page opens on the watch: a tap draws "URL failed to load" over the face. A link there is `WebLink` (its
  words alone), and a section that is only a link or a video is the phone's.

### 10d. Checking it

Both faces, every page, scrolled to its end. `-launchTabQuran`, `-launchTabIslam` and `-launchTabSettings` open a
tab directly. One small UI test that reads its commands from a file can tap, scroll and photograph both simulators;
a screenshot of the first screen alone says nothing about the four under it.

## 11. Arabic (2026-12-15)

No Arabic the app writes is drawn in the system's Arabic on a Quran, Hadith or article screen (Abu, 2026-12-15: "for
all Arabic in Quran and Hadith make sure to stick to Arabic font"). The reader has two faces: the Quran's, and the one
for everything else (a riwayah, a rule, a narrator, a book, a grade, a tafsir). Both follow the settings, on the watch
too, and Basic is the system's own. In an Arabic or Urdu interface the interface's words stay the system's.

| What is written | What draws it |
| --- | --- |
| A short Arabic name by itself or beside its English | `.arabicName(_:face:weight:)`, or `PairedName` for the two |
| A title that may come in either script (a chip, an edition) | `EitherScriptTitle`: one line height for both |
| English that quotes Arabic: a caption, a rule, a note, a header | `QuotedArabicText` |
| An article's paragraph | `ArticleParagraph` (TextKit on the phone, `QuotedArabicText` on the watch) |
| A passage that is Arabic: a tafsir, a surah's introduction | `ArabicPassage.apply`, inside `SelectableAttributedProse` |
| A segment of a segmented control | `ArabicSegmentLabel`: the control draws text in its own font, so it is a picture |
| A title with its Arabic name across from it | `ArticleNameBesideArabic`; in a course's list `LessonTitleLine`, which is that |

- **Never the face on digits, brackets or quotation marks.** Uthmani draws a number as an ayah's ring, and IndoPak
  draws a bracket as nothing. The views above set it on words only.
- **Lines stay even.** The faces declare a line box of 1.76 em, so one quoted letter used to push its line down.
  `QuotedArabicText` sets the spaces in the same face at an English width and fixes the pitch from iOS 26.
- **An Arabic name beside a title never shrinks to fit.** It goes under the title when the line has no room for both.
  `minimumScaleFactor` with the title's `layoutPriority` made it a speck, and then "...", in both courses' lists.
- **Menus and wheel pickers are the system's**: they take no font. Give such a choice its English name.
- A word with the mushaf's own marks (the small alif, the open tanween) is in Uthmani whichever face is chosen: the
  others have no glyph for them.

## 12. The Quran's meaning, in the reader's language (2026-12-15)

A reader may choose ONE translation in another language beside the two English ones (Other Languages, in Quran
Settings). `Settings.otherMeaning(surah:ayah:)` is that translation's ayah, nil while there is none or its text is
not on the device yet. `Settings.oneMeaning(of:surah:)` is the single meaning to show where only one fits.

- **It comes with the reader's language** (`QuranTranslation.own`: the interface's, or the phone's first where only the
  Quran has it). A new reader starts with it in place of the English, which stays until the text has arrived; in
  Arabic, with the Arabic alone. It follows a change of the app's language until a translation, or none, is chosen by
  hand. Someone who already had the app is asked once, on the Quran tab (`quranLanguageQuestion`), and nothing changes
  by itself. The audio is never chosen for anyone.
- **To such a reader the page is called Translation** and is one of Quran Settings' essentials, in Show English's
  place; to everyone else it is Other Languages, under READING (`SettingsQuranPage.otherLanguages.title`).
- **The full reading row shows every translation that is on**, the English first and the chosen language last.
  Anywhere with room for one line (a compact row, a search result, a widget, a daily card, a sheet's heading, the
  watch's basmalah) shows `oneMeaning`: the chosen language wins. Never read `textEnglishSaheeh` for such a place.
- **English has five more to fetch** (2026-12-16, `QuranTranslation.english`), behind More English Translations on
  English Text. They take the same one place as another language, so choosing one lets go of the other, and both
  pages say so first (`TranslationReplacedNote`). They stay out of `QuranTranslation.all`: English is nobody's "own
  language", and the 63 languages are counted without it. Show English speaks for the fetched one too.
- **Saheeh International and the Clear Quran are the recommended pair** (Abu: "both are good and using them both
  together complement each other perfectly"). English Text names each switch by its translation and says what it is
  good at; its footer says why to read both. Never rank a fetched translation above them.
- **It follows Hafs numbering**, as the English does, so it shows only where `isHafsDisplay` holds.
- **`.contentDirection(of: text)`, never `.leftToRightContent()`**, on any text that may be in the reader's
  language: eight of the 63 are written from right to left. `.leftToRightContent()` is for text that is always
  English.
- **The words are shown exactly as published**, their `[1]` marks included: it is what QuranEnc's terms ask. The
  notes open under the ayah in the full row (`OtherTranslationLine`). Search alone leaves the marks out.
- **Footnotes have one look** (2026-12-25, redrawn 2026-12-29; `iPhone/Helpers/UI/Footnotes.swift` is the text side and
  `FootnoteViews.swift` the views): a small raised number in the accent color where the mark stood, and a "Footnotes 2 ⌄"
  chip (`FootnotesDisclosure`, with how many when there is more than one) that unrolls the notes in a quiet panel of the
  accent (`FootnoteList`), each number in a column of its own. **A tap on a raised number opens that one note** on a card
  that points at it (`.opensFootnotes`): the number is a link, and so is the word before it, because a raised number is
  too small for a finger. The same for Saheeh International and the Clear Quran in a full
  ayah row and on the ayah sheet's card, a downloaded translation, the English hadiths, and Bulugh al-Maram's Arabic. Never in a compact
  row, a search result, a widget, a shared picture or on the watch, and never in what is copied. The notes open by
  themselves in two cases only: a search found its words in them, or the note is a caution (the hadiths on contagion).
- **Saheeh International's notes** are `SaheehNotes.bin` (`Scripts/build_translation_notes.py`, 1,901 on 1,610 ayahs), from
  QuranEnc.com, behind Quran Settings › English Text › Footnotes (`showTranslationFootnotes`, on). The words are as
  published, numbered from 1 in each ayah, which Credits says. QuranEnc wants its latest version shown:
  `Scripts/qa/quran_translations_check.py --texts` says when there is a newer one.
- **The Clear Quran's notes** are `ClearQuranNotes.bin` (`Scripts/build_clear_quran.py`, 1,334 on 1,148 ayahs), with
  permission (Abu, 2026-12-25), behind the same switch. 64 of them are the book's notes on a passage's heading, which the
  app does not show: they come first under the passage's first ayah, led in by "On the passage “…”:", with no number in
  the text and none in the list, so the ayah's own notes still count from 1. Their words, and the few additions in square
  brackets, are in `Scripts/clear_quran_passages.json`. The same script keeps the translation's text in `quran.qpk` to the
  words of the publisher's ebook and stops if one letter differs. After it changes the text, run
  `Scripts/build_word_alignment.py` and `Scripts/export_precomputed_packs.sh`.
- **The hadiths' notes** are `HadithNotes.json` (`Scripts/build_hadith_notes.py`, read by `EnglishHadithNotes`): places only,
  counted in words. After any change to the hadiths' English run it with `--check`; an entry whose word counts no longer
  fit is ignored, and that hadith shows its notes run in, as it is stored. A mark can stand in the chapter's heading
  instead (an-Nasa'i's "[1]"): `HeadingNoteMarks` raises it there, and hides the marks whose note the source lost.
- **The editors' notes in the Arabic tafsirs** (2026-12-26, `TafsirNotes`): Ibn Kathir has 31,203 and al-Tabari 20,625, stored as
  `[[ ]]` in the middle of the sentence. The page lifts them out as it is drawn, so the packs keep them where the edition has them.
  The same number and button, with one thing more: a passage can have two hundred of them, so a tap on a number opens that note
  alone in a small sheet. The number's link lies under the word before it too, for a finger to find. `AyahTafsirEntry.prose` is the
  passage without notes: use it, not `content`, for anything copied, shared, compared or given to the AI.
- **Search reads a copy of its own** (`QuranTranslationText.foldedForSearch`): folded like a typed query, made once as
  the text arrives, kept beside it as a mapped file and compared as bytes. It is made again by itself when the text or
  the folding rules change. Never fold the translation in a search's loop or hold it in an array.
- **Wherever it leaves the app it is named**, translator and source (`QuranTranslation.creditLine`).
- **What stays English:** articles and their quotes, Ask AI, the qiraat pages, and the daily cards whose headline
  is cut from Saheeh International by word numbers (`shortWords`).
- **A view that draws it observes `QuranDisplay`**, whose `quranTranslationStamp` changes when the text arrives,
  is updated or is removed. A cache of anything made from it carries the stamp in its key.
- **Translation Audio is never called a recitation.** The Quran is recited in Arabic; this is its meaning read out.
- `Scripts/qa/quran_translations_check.py` asks the sources for every text and voice in the tables. Run it before
  a release.

### A path of steps (Start Here, 2026-12-19)

Steps taken in order are drawn as a path, not as five equal rows: one line runs down through them, a done step is a
small check with its title in the secondary colour, the next one alone has its icon chip, a semibold title and a
caption, and the ones ahead are numbered. The header is `SectionHeaderLine` with the count pill ("4 of 5") and Hide.
Each row draws its own half of the line, so the halves only meet if the row's label fills the row: give it
`.frame(maxHeight: .infinity)` (the List's row floor, about 52 pt on iOS 26, is taller than a one-line step) and draw
the line with square ends. A label that stopped at its words, or rounded ends, made the path read as dashed.

The study ladders (Reading Test, Tajweed Test, Quran Words) are the same path since 2026-12-20: `StudyTierRow(path:)`
draws the line through its 46 pt tiles, one run per stage, and the row takes `studyPathRow()`. Their tiles, NEXT
badge and checks stay as they were; only the line is added. Both paths join their rows from iOS 26 only, and draw the
line in the app's accent where the step above is done (a Tajweed tier's own colour stays on its tile).

## 13. Big screens: iPad and Mac (2026-12-16)

The rule: **the width a view is given decides, never the device.** An iPad window dragged narrow is a phone, and a
Mac window can be any size. Nothing here reaches an iPhone. Most of it is in `Helpers/UI/WideLayout.swift`; what the
watch also compiles (`DetailColumn`, `WideColumns`, `ReadingColumn`) is in `Helpers/ViewExtensions.swift`.

### 13a. The shape of a tab

| Window | Adhan | Quran, Hadith | Islam, Settings |
| --- | --- | --- | --- |
| 960 pt and wider | Two lists side by side (`SideBySideColumns`, `AdhanColumnPlan`) | Sidebar and page | Sidebar and page |
| An iPad upright | One centered column | The system's rule: on a mini the page takes it all | Always both (`ListFirstSplitView`) |
| Narrow | The iPhone's page | The iPhone's stack | The iPhone's stack |

- **The sidebar is as wide as the window allows** (`SplitSidebarWidth`: 320 to 400), and at an accessibility text
  size up to two fifths of the window. At the old width a heading broke inside a word.
- **Text keeps to 840 pt, centered** (`ReadingColumn`). Lists get it from `applyConditionalListStyle`; a page that
  scrolls by itself, a bar or a header asks with `.heldToReadingColumn()`, so a bar lines up with its rows.
- **Short cards go wider instead of longer:** `SummaryTileGrid(wide: WideColumns(6, tile: 110))` is the most
  columns and the narrowest tile. A board of letters takes seven, six or five across, whichever leaves the fewest
  gaps in its last row (`WideColumns.letters`).
- **No column is ever empty.** Before anything is read the Quran opens on al-Fatihah and Hadith on the first chapter
  of al-Bukhari, and neither is saved as a last read.

### 13b. Opening a page from the sidebar

**Never push from a sidebar.** A `NavigationLink` there replaced the wide column for good: every tile tapped after it
changed nothing until the tab was left. A door in a sidebar is a `ColumnLink` (or `detailColumn.open { ... }`), which
opens the page over the column's own with a Back button, and any new choice in the sidebar closes it. Where there is
no wide column, `ColumnLink` is an ordinary push. Choosing a search result puts the keyboard away and keeps the
results.

One page replaces another IN PLACE (`DetailPages.follow`). A pop and a push a few milliseconds apart leave the stack
showing an empty page with a Back button, because the pop is reported after the push is up. Only when something is
pushed over the page does it go back to the root first, and the next one waits for the root to appear.

A picture made of a fixed number of dots to a row takes twice as many on a wide page (`DotField.across`), so a dot
keeps its phone size and the field its height.

### 13c. Resizing a window keeps the reader's place

- A tab moves between its two layouts in `ColumnLayoutMigration`, and only there. An `onChange` closure belongs to the
  view as it WAS: read the new value from the closure's argument, never from `self`.
- What is open comes from the reader itself (`AyahVisibilityModel.tabReader?.readingPlace`,
  `ChapterVisibilityModel.openPlace`), not from the route that opened it.
- A List lays itself out again at every width of a drag, so "the topmost row" is the one from before the drag.
- A page opened over the column is carried into the stack by `detailPagesInStack`.
- **Never publish from `onDisappear` to something the leaving views observe.** A registry of hosts that was
  `@Published` crashed the app when a narrow window with a surah open was made wide.
- A reader being taken down loses its rows one at a time. Save the place it stood at before that
  (`anchorBeforeLeaving`), and, if nobody scrolled since it landed, the ayah it landed on.

### 13d. Keyboard, pointer and words

- The menus are `AppCommands`: Command-1 to 5 for the tabs, Command-F for the search field of the page in front (again
  for the sidebar's), Command-plus and minus for the text size, Space, Command-period and Command-arrows for the
  recitation. A menu item does only what a button on screen already does.
- Anything that can be tapped and is not a system button takes `.pointerHighlight()`.
- A sentence that says "iPhone" or "your phone" ends in `.namingThisDevice`. The key keeps the iPhone's words, so its
  translations carry over. Leave it off where an iPhone is meant (a watch pairs with one).

### 13e. Checking it

A 13-inch, an 11-inch and a mini, both ways up (`xcrun devicectl device orientation set`), in light, in Arabic and at
the largest text. Then drag the window's corner from wide to narrow and back with a surah, a hadith, an article and a
settings page open: it must come back to the same place.

## 14. Search settings (2026-12-20)

Abu, 2026-12-20: "change search settings all over. REMEMBER our motto make things easy to understand." The Quran,
Hadith and Islam searches each open a Search Filters sheet from the sliders chip. Each was one long page: the Quran's
ran fifteen sections and about forty captioned rows, every choice of every filter spelled out at once. Now the three
are one screen with different content, built from one kit (`SearchSettings…` in `QuranSearchFilters.swift`) out of
the Settings rows of section 8b.

### 14a. One order on every sheet

A sheet leaves out what it does not have; it never reorders.

0. **Word | Root** (Quran sheets only, 14d): the switch, alone at the top, with one line saying what each finds.
1. **WORDS**: how what was typed is matched. Match, Exact Letters, Several Words, Without, Search In. Under Root,
   Match and Exact Letters leave the card: they are rules about a word's spelling, and a root is not a spelling.
2. **WHERE TO LOOK**: the part of the library a search is held to. Bookmarks and Favorites, Revelation, Juz, Surahs
   (Quran); Bookmarks, Books (Hadith); Search In, Topics (Islam).
3. **WHICH HADITHS** (Hadith only): Grading, Narrowest Point, Attribution.
4. **RESULTS**: Order and Show. Footer: "Remembered between searches."
5. **More Options** (`MoreOptionsSection`): what few searches need. Go To, Open On, The Row Over the Results.
6. **Reset All Filters**, red and centred (`SearchSettingsReset`). It clears everything the sliders chip counts,
   the order and the kinds shown included, on all three tabs: the Islam tab's once skipped those two, so the
   button stayed gray while the chip read 1.

A search inside one surah, page or article shows the WORDS card and Reset only (and Word | Root, in the Quran's).

### 14b. Rows

| Row | Look | Part |
| --- | --- | --- |
| A short choice (Match, Several Words, Search In, Revelation, Order) | Chip, title, a menu showing the value in the accent | `SearchSettingsMenuRow` |
| On or off (Exact Letters, Bookmarks, Favorites) | Chip, title, the switch | `SettingsToggle(chipTint:)`, `SearchSettingsLettersRow` |
| Words typed in (Without) | Chip, title, the field at the trailing edge; under the title at the accessibility sizes | `SearchSettingsWithoutRow` |
| A list (Juz, Surahs, Books, Grading, Topics, Show) | Chip, title, what is chosen in gray, chevron | `SearchSettingsDoor` |
| A choice on a page behind a door | Title, one line saying what it does, a check | `SearchSettingsOption` |

- **Every row on the first page says where it stands.** A door reads "All" with nothing narrowed, the one or two
  chosen by name, then a count ("3 Chosen", "2 of 5"): `SearchSettingsValue`. Nobody opens a door to learn whether
  a filter is set.
- **A menu's value is drawn by the row, not by a menu `Picker`.** A sheet opens at its half height, where iOS 26
  draws it as glass, and there a picker's value came out white with only its chevrons in the tint (measured
  2026-12-21 on the Quran sheet: white at the medium detent, the accent at the large one). A white value reads as
  plain text. `SearchSettingsMenuRow` is `SettingsMenuRow` to the eye, told the chosen name so it can colour it.
- **At the accessibility text sizes a row stacks, and its value starts where its title starts.** A menu's value
  and the Without field go under the title, beside the chip (`SearchSettingsStackedRow`), exactly as a door's
  value does in `SettingsRowLabel`. Under the chip instead, the value read as a row of its own, and a value of
  two lines ("Makki and Madani") wrapped against the trailing edge.
- **Menu or door, as in section 8b.** A menu for a short list whose names explain themselves; a door for a list that
  is long (the surahs, the books) or whose choices each need a line (the gradings, Narrowest Point).
- **The first page explains one thing at a time.** The WORDS footer reads the chosen Match and Exact Letters
  (`SearchSettingsWordsFooter`); it never lists every choice. The line for each choice lives on the page behind the
  door, or in the menu's own names.
- **Headers are plain gray**, as on every sheet (section 1). Chips wear the tab's colour: `SettingsTint.quran`,
  `.hadith`, `.islam`.
- **A page behind a door** is a `SearchSettingsPage` titled with the row's own name, so the back button and the
  title say where the reader is. A list that can be emptied carries "Clear N Chosen".
- **The row of buttons over the results is unchanged**: it is the shortcut, the sheet is the full set.

### 14c. Adding a filter

Put it in the card it belongs to, with the look its kind has in 14b, on all three sheets if all three searches have
it. A filter that needs more than a line of explanation gets a door. Nothing new goes on the first page as a section
of its own.

### 14d. Word or Root, and where a search looks (2026-12-21)

Abu, 2026-12-21: "shouldnt word and root also be at the top? by default word?" and "can we make mushaf search better
whether searching on page or surah or global?"

- **Word | Root is the first thing under the search, everywhere the Quran is searched.** One segmented switch
  (`QuranWordRootSwitch`), Word by default, with its caption (`QuranWordRootCaption`): the first row of the Quran
  tab's results, straight under the filter chips (it sat under Ask AI, Roots and Words, and Topics, off screen with
  the keyboard up); the first row of the surah search's results; in the page find's card; and alone at the top of
  every Quran Search Filters sheet.
- **The switch is there as soon as Arabic is typed** (`QuranWordRootSwitch.offered`), never waiting on the lookup of
  the word's roots. The first rule waited, so the row left and came back about 200 ms after every keystroke, and
  as the first row it moved the whole list each time. A first row must be decided by what is typed, in the same
  update, or it does not belong first. A word with no root says so under Root ("No root is known for ...").
- **Root is a way of searching, not a filter.** It is not in the Match menu (Match lists the five word rules,
  `Match.wordCases`), it raises no chip and no Reset, the Filters button does not count it, and Reset leaves it where
  it is. The model keeps it in `match` for the engines; the UI reads and writes `byRoot` and `wordRule`, which
  remember the word rule to go back to.
- **While Root is in force the two spelling rules step aside**: Match and Exact Letters leave the chip row
  (`QuranSearchFilterBar.rootInForce`) and the sheet, and are not counted, since a root is not a spelling and a
  button that changes nothing is worse than none. Back on Word they return as they were left.
- **Root lights words by place wherever it lists them**: the Quran tab, the surah search (`AyahRow.searchWords`,
  `AyahSearchRow.litWords`) and the page (`MushafLiveSearch.words`, painted by `placeRanges`).
- **The reader's search says where it looks, as a state**, and it is one search for the list and the pages
  (`ReaderFind.swift`; Abu, 2026-12-24: "For list search have it be the same as page"). One switch, Page | Surah | Quran,
  each segment carrying its match count, in one glass card over the field with the filters button and Word | Root
  (`ReaderFindCard`). The pages open on Page and turn to a match; the list opens on Surah and lists them, with the
  surah named on each row under Quran. What a typed place means ("2:255") is one rule too (`ReaderReference`).
  Both switches in the card are `DrawnSegmentedSwitch`, a SwiftUI drawing of the native control: the card hangs
  over the page, outside the bar it belongs to, and a native segmented `Picker` took no touches there (the
  SwiftUI button beside it did). Everywhere a native one works, use the native one.
  `searching.md`: "Clearly display the current scope of a search"; `search-fields.md`: "Use a scope bar to filter
  among clearly defined search categories". It replaced two buttons named for the scope you were NOT in, one of
  which left the reader, and a row of filter chips.
- **All three scopes behave the same.** The arrows step through the matches in place, turning pages as they go,
  starting from the page the reader is on (the first match on it or after it), never from the far start.
  `segmented-controls.md`: "Don't assign actions to segments in a control that otherwise represents selection
  state", which is why Quran is a scope and not a hand-off; "See All as a List" is the separate, named way to the
  Quran tab's list.
- **The find opens on Page, in the page reader.** The HIG's "Default to a broader scope and let people refine it" is not followed here on
  purpose: a wider scope turns the page under the reader while they type. The counts on the other two segments give
  the broader picture without moving anything.
- **With the keyboard down the card is away**, and the bar alone stays. A scope that came up empty then shows one
  button that widens to the nearest scope holding a match, with its count ("Search this Surah (7)"), and it shows
  beside a "Go to" row too (`offersWiden`): رحم on a page without it offers both Surah Ar-Rahman and the surah's
  seven matches. The "No matches" note shows only when no "Go to" row stands in for it. With the card up there is
  neither: "Page 0" on the switch already says it and the switch is the way to widen.
- **A phone in landscape gets one chip, not the card** (`ReaderFindMenu`): the bar's row there is about 240 pt, and
  the switch, the filters button and the field do not fit it together. The chip is the scope's own symbol (its
  name would cost the field a third of what is left), the row loses its magnifier, and the chip's menu holds the
  three scopes by name with their counts, Word or Root, and Search Filters. `pop-up-buttons.md`: "Consider
  using a pop-up button when space is limited and you don't need to display all options all the time."

### 14e. How a search moves (2026-12-21)

Abu: "when I search something it turns black for a second then sometimes scrolls sometimes doesn't sometimes smooth
sometimes buggy".

- **Typing is never animated.** `SearchBar` drops whatever animation its binding carries. A letter swaps most of a
  list's rows, and faded, the old and new rows lay over each other with the bare background between them.
- **New words start at the first result.** `SearchBar` sends the list on its page to the top when the words change
  (`SearchedList.showTop`). A page that answers a beat later passes `answeredText`, the words its list is showing.
- **Never an empty page while an answer is coming.** The Quran tab keeps the browsing page up until the first ayahs
  are in, half a second at most (`holdsBrowsePage`). "No ayahs match" is said only after a search has said so
  (`ayahSearchReturned`), and two engines that answer the same letter land together.
- **A tapped result lands, it does not slide.** The list has only just come back whole and nothing in it is measured:
  one animated `scrollTo` across it showed black and stopped up to 50 ayahs off. Clear the search inside
  `CompactSwitch.hold`, then use the page's own landing (`scrollToAyah`, the hadith chapter's `land(on:)`) from
  `onChange(of: searchText)`, once the rows are back. Slide only between rows near each other (`SurahView.glide`).
- **Cancelling goes back to where the reader was** (`placeBeforeSearch`), taken as the first letter goes in: a moment
  later the rows on screen are the matches.

### 14f. The two city signs have their own colors (2026-12-21)

Abu: "Use color for the svgs for Mecca and Medina". The Kaaba and the Prophet's Mosque (`makkah`, `madinah`) are the
one pair of symbols in the app that does not take the accent or the text's color: a black kiswah with its gold band
and door, the Green Dome alone over its stone drum (no minaret and no arcade: Abu, 2026-12-22, "look more like just the
dome rather than just the emoji"). The kiswah is black in both appearances ("darker and blacker"); on a dark screen a thin
lighter edge (`SignKiswahEdge`) keeps it from vanishing. Draw them through `SacredCitySign` (or `Surah.revelationSymbol`), never
`Image("makkah")`, which has no color and shows the Kaaba as a solid block; in a menu, which tints its symbols, through
`SacredCitySign.picture`. Each layer names a Sign color set in
Assets.xcassets, and each set has its own value for a dark screen. The watch has the
lighter value under its own idiom: its build drops the dark appearance.

### 14g. A word's Simple tab: one row for each way of reading (2026-12-22)

Abu: "show what it looks like word alone if u keep going compared to word when u actually keep going ... khayrul and
khayrun", and of a card as tall as the two beside it: "why are these different heights? I thought we said never to do
that".

- **Rows, not columns:** Word Alone (khayrun), Keep Going (khayrul lakum), Stop Here (khayr), always in that order. In a
  row, Normal and Simple stand side by side. Every card on the page is one height; one that stands for both spellings
  takes the row's width, never two rows' height.
- **What comes out the same is shown once**, the letters and, while the tajweed colors are on, the colors: Normal and
  Simple in one card (`WordSimplifier.isDrawnAlike`; a last yaa keeps them apart, since only the simple word's face gives
  it dots), Keep Going or Stop Here in one row, Word Alone or Stop Here in one row. The word alone has a row only
  where the next word changes it.
- **The next word is shown, dimmed, only where it changes this one.** An ayah's last word is read into the next ayah, a
  surah's into the basmalah and on, and al-Anfaal's into At-Tawbah, which has no basmalah
  (`TajweedStore.wordReadInto`). Joining a surah's end to the basmalah and stopping there is not allowed, so the line
  says "and on into the next surah".
- **Stop Here says what the mushaf says of it**, with the Legend's own words and card (`StopSignInfo.gist`): the pause
  sign, "Fine to stop" at an ayah's end, or that there is no sign. A short pause belongs to Keep Going.
- **What each way has of its own is underlined in that way's color** (2026-12-30: "more underline for simple mode, like difference
  between stop here and keep going, different color obviously"): Keep Going green, Stop Here red, in both spellings
  (`WordSimplifier.parted`), with the color on the row's title and in the key under the words. Beside an accent that is a
  green or a red they are blue and orange (`WordSimplePage.wayColors`). On one letter they win over the accent's underline,
  which says what Simple writes differently.
- `WordSimplifier.Juncture` names what the next word does, and the line under Keep Going says it. A new case needs its
  line: `testEveryJunctureInTheQuran` fails when a word changes and nothing is said.

### 14h. Scroll Down (2026-12-23)

Abu: "Add scroll down to other places in the app that it applies to". A result of a search over a list can leave the
search and be read in its place, among its neighbours.

- **It applies where the results are rows of the same list**: they have a place in it to go to. Results that come from
  somewhere else (the encyclopedia's, a narrator's), a list read a page at a time and a picker have none.
- **A full swipe from the leading edge, and a row of the hold menu**, both `ScrollDownButton`. It stands first in the
  swipe, so in a search the full swipe is Scroll Down, and the star it shares the swipe with is one tap away.
- **Two lines for a new list**: `.scrollDownHost($searchText)` on the List and `.scrollDownRow(id)` on each result, with
  the id its row has in the full list's `ForEach`. `isResult: false` while nothing is searched for, `prepare:` to open
  what the row is folded into.
- **The id is handed over as its own type.** In an `AnyHashable` it matches no row and the list stays at its top.

## 15. Times, and the Adhan tab's looks (2026-12-21)

- **Every time of day goes through `ClockFormat`** (AdhanStructs.swift): `settings.formatDate`, `ClockFormat.string`,
  `ClockText` in a cell, `ClockFormat.hourFormat` on a chart's axis, `ClockFormat.locale` on a time `DatePicker`.
  Never `Text(_, style: .time)`, `.formatted(time: .shortened)` or a `DateFormatter` of its own: those keep to the
  phone's clock and disagree with the time beside them once a reader has chosen 12 or 24 hours, or hidden AM and PM.
  VoiceOver and Siri use `ClockFormat.spoken`, which always says AM or PM.
- **AM and PM are never dropped for room.** Where the whole time does not fit, they go small beside the digits
  (`ClockText(_, period: .small)`, the watch's tiles too) or on a line of their own (`.under`). Only the lock screen's
  narrowest rows leave them out.
- **The current prayer wears the same well in every layout** (`PrayerCellWell`). What tells the layouts apart is the
  arrangement and whether the other cells have a ground: Filled Cards do, Simple Grid has hairlines, Compact Rows and
  Two Columns nothing.
- **Columns fill in reading order, the first one first.** An odd count leaves its gap at the end of the last column.
- **A row of cells is equal until one needs more** (`BalancedLinesLayout.columnWidths`): then each takes what it needs
  and the rest is shared, before anything moves to a second line. A shorter second line sits in the middle under the
  first (Abu, 2026-12-22, from a picture of both; it started at the edge for two days before that).
- **Weather is drawn on the countdown card alone.** The whole-tab sky takes its colours and hides its stars for it, and
  nothing falls or drifts behind the rows' words.
- **The whole-tab sky is never shaded with black, nor with any one colour** (2026-12-22, Abu: "make it look really damn
  nice"). A colour too light for white text is turned down with its strength kept (`SkyGradient.pageTones`): mixing a
  shade in made the day mauve and brown. Orange turned down is brown, so a warm sky leans to rose as it darkens, and
  blue goes to gold by way of lilac. The light is laid over it from where the sun is (`SkyPageLight`).
- **The phone's clock and battery are white over the page's sky, day and night** (2026-12-31), like the title under
  them. The page asks for it (`WhiteClock`). Left to itself iOS goes by how light the picture is and keeps what it last
  chose, so a noon sky was black after a light tab and white after a dark one. Light and Dark are pinned on the window
  (`windowAppearance()`), never by `preferredColorScheme` at the root, which colors the clock for every page.
- **What stands on the page is made of the page.** Its cards wear the sky's own deep colour (`SkyPageCard`), as thin as a
  grey caption at 4.5:1 allows over the lightest of it (`SkyGradient.pageCard`, held by `SkyWeatherTests`, a sky the reader
  made white included), and by night they are lighter than the sky, not holes in it. The countdown card has their corner
  and their shade. A header there is white at 0.82.
- **The countdown says the weather and the UV index, and nothing else** (Abu, 2026-12-29: "on the countdown only weather
  and uv"). Rain, humidity, wind and visibility are in At a Glance and in the sheet a tap on the weather opens. The UV
  index is there in daylight while it is above 0 (`SkyWeather.countdownUV`), so never at night.
- **They are two pills, each on a tint of its own colour** (Abu, 2027-01-01: "if we could color them so I can take one
  look and see hot or cold", then "don't make it full red or full orange make like opacity"). The temperature runs from
  violet through blue and green to amber and red, the UV index wears the World Health Organization's five colours
  (`SkyHeat`): under a third of the colour over the card's own dark well, and the edge and the words in it, light enough
  for 4.5:1 (`SkyWeatherTests`). The number is always there, so the colour is never the only thing that says it. In Horizon
  they stand side by side between the eyebrows with room over the prayers' names, and the UV index goes where a long
  eyebrow leaves no room; in Dial they are one column over the button, evenly apart and clear of the ring.
- **Heat and cold show in the air and on the land, never in the sky's own colours** (Abu, 2027-01-01, of three ways drawn:
  the air and the land together; the one that tinted the sky turned it mauve). From 28° the air shimmers over sunlit
  sand, full at 40°, and only while the sun is up. At freezing and below there is snow on the hills, the pyramids and the
  masjid, with ice glittering in the air: one soft gray however cold it is, as a hard white outline was "horrible" (Abu).
  Between the two there is nothing (`SkyHeat.feel`), so a cool clear day never wears snow.
- **A caption inside the full-screen sky's arc finds its own place** (`SkyArch.room`): between the two sides of the path,
  over the land, and clear of the prayers' names, which move with the season. Narrower where it must be, and left out
  where there is no room.
- **The two prayers' names are one size.** The header is drawn at its natural size whenever that fits (`SkyPrayerColumns`):
  a text with a `minimumScaleFactor` shrinks with room to spare, so "Dhuhr" stood at 17 pt beside "Asr" at 20.
- **The countdown has three looks** (`SkyCountdownStyle`): Horizon, Dial and None, the plain card. All three are the
  same height or near it and keep the same words in the same corners, so the button in the bottom trailing corner
  (`SkyCountdownSwitch`, between Horizon and Dial and never to None, wearing the next one's symbol) never moves from under the finger. Wherever they
  are listed they stand in one row: low in the ⋯ menu, under Prayer Times Layout (never at its top), and three tiles under Layout in Settings. None is
  `showSkyView` turned off, not a stored value of its own, so Show Sky brings back the look that was on.
- **A handful of choices people switch between often is one row of a menu, not a submenu**: section 16.
- **A notice about a journey is a `JourneyCard`** (2026-12-24, Abu: the Flight Mode section "lowkey doesn't match the rest
  of the app"): an ordinary row under the countdown, never a slab of accent. Icon chip, a title, one line on what it
  changes, the way between the two places (`JourneyRoute`), then its buttons, the one that turns the mode on filled.
  On, the whole card opens its settings page; asking, it has an X.
- **The card's buttons fill its width** (Abu, 2026-12-29: "make it take up the whole row"): two share the row as equals,
  the filled one has a row of its own over the other two, and at the accessibility sizes they stand one on another. Always
  one height.
- **Traveling is a suitcase, flying is a plane** (2026-12-29), everywhere: both had the plane, side by side.
- **A distance is drawn to a scale, a bent one** (`TravelScale`: the 0.35th power of how many times 48 miles it is). On a
  true scale the 48-mile line would touch the house at 8,000 miles; on none, 8,000 looked like 100. The line moves
  toward home as the road gets longer, and a round distance is marked only where its number has room.
- **Asking is not doing.** The Automatic switches of Traveling Mode and Flight Mode decide what happens unasked (the mode
  turning on, a notification). With them off the tab still asks, and the card offers the switch. What takes the card off
  the tab is its own "Show on the Adhan Tab" (`TabSection.adhanTraveling`, `.adhanFlight`), also behind the X on Traveling's.
- **An accent darkened for white text is worked out where it is drawn** (`TravelingModeBanner.fill`, a dynamic color).
  Resolved once, Multicolor answers with the tab the app was on, and a badge came out green on the gold tab.

## 16. Menus (2026-12-21)

Abu, on the reader's List / Pages / Printed PDF row: "thats lowkey goated can u use the two/three buttons for all show as
grid/list too and can u use that anywhere else it applies and other menu stuff to make things look organized and cooler
and better". The parts are in `iPhone/Helpers/UI/MenuRows.swift`; the system draws them (`menus.md`: "medium" for three
important actions, "use the same layout for the same kind of thing").

- **Two or three ways to show one thing are a row**, the one that is on lit: `MenuChoiceRows`. List or Grid is
  `MenuGridSwitch` on every tab. More choices are rows of three (the six prayer layouts, the five Arabic faces). Never a
  line whose name is the state you are NOT in ("Show as Grid").
- **A line between two rows says a new group begins.** The system draws one there and nothing removes it, so four rows
  with no captions read as four unexplained lines (the sorts, 2026-12-22: "organize it better make the lines better if
  not maybe we should revert"). Choices that fall into kinds get a `MenuChoiceRows` each, with a caption: Browse By,
  Other Orders, Surah Length, Special Ayahs. A name too long for a third of the row goes in a group of two.
- **Six choices or fewer stand open in the menu**, never behind a submenu (a page's Language, the prayer layouts, Arabic
  Font, Edit and Remove Note, Play Hadith's two languages). A door to more of them is the last button of the row
  (`MenuMoreChoices`, "Other Languages…"). A submenu is for a list that is longer, or a group used once in a while (Study
  Ayah, Repeat Ayah).
- **An item's menu opens on the two or three things done most to it**, a `MenuRow` in one order: mark it (Bookmark,
  Favorite), Copy, Share. They are lit or filled when on, and keep one name in both states. Next is the highlighter, six
  dots on one line under the name of the color it wears (`HighlightMenuRow`), and the note, then study, then playback,
  then the rest. A tile or a bar button that is only the highlighter opens the colors with their names.
- **Copying several parts of one thing is a captioned row of their names**, "Copy" said once (`CopyPartsMenuRow`; a calendar event's
  Name, Description, Hijri, Gregorian): never a column of lines that each begin with "Copy". Four parts are two and two. One long
  word has no space to break at, so it needs a row of two ("Translitera-tion" in a third of the row, 2026-12-31).
- **One Copy line needs no "Copy" caption over it**, and a menu does not open on a grey line that repeats the row's own title.
- **Scroll To comes last**, under a line, on a search result's menu: the row's tap and its swipe already do it.
- **What stays a line**: a choice whose name is a sentence or a person (a riwayah, a translation, a search rule), anything
  that opens a submenu, a destructive action, and an action met once in a while. A row of symbols nobody knows by heart
  is slower than three lines.
- **The lit one holds its whole name.** The system lights it in a shape whose round ends eat into the words, and a name on
  two lines makes that shape taller than its neighbours' (Abu, 2026-12-23: "the roundness is different and it cuts it off
  and looks ugly"). So in a row of three each choice is one short word (Glass, Filled, Grid, List, Columns, Compact), at
  most 66 pt in the row's font; what they are is the caption's job. Where a translation is longer, six choices go two to a
  row by themselves (`MenuRowTitle.choiceRows`). A row's names all take one line or all take two.
- **At most three in a row** (the system drops a fourth to a line of its own), one or two words each. A name in three
  columns has about 79 pt, 68 before iOS 26; `MenuRowTitle` breaks a name at its space where the system would hyphenate
  it ("Two Col-umns").
- **A caption goes through the row** (`MenuRow("Copy") { ... }`): a `Section` title or a `Text` before it is lost.
- **Symbols alone** only for a pair or two of smaller and larger (`MenuTextSizeRow`), and that menu stays open.
- **A row's button cannot open a submenu**, and below iOS 18 the system does not light the chosen one, so its symbol
  becomes a checkmark there. At the accessibility text sizes every row turns into lines by itself.
- **A button that flips one thing in one tap stays a button** (the Names' grid button): a menu there costs a tap.

## 17. The Legend (2026-12-23)

Abu: "tajweed legend and the other legends are chopped ... whether it's grid or not it's chopped and ugly". The parts
are in `iPhone/Quran/Tajweed/LegendKit.swift`; Tajweed, Signs and Themes are built from them and nothing else.

- **One surface each.** A tile is one surface, a card is one plain page, and nothing in either has a box of its
  own: no plate under a letter, no capsule round a number, no wash behind an example. Rows of a card are parted by a
  hairline. (Letters in a plate in a card in a sheet came to ten boxes on one rule.)
- **A tile wears its color (2026-12-25).** Abu: "make tajweed legend and stop sign and theme legend look better and
  prettier". The tile's own surface takes the color of its rule, sign or theme (`LegendWash`, `LegendTint`), strongest at
  the edge its mark stands at and fading to the plain tile at the far one. It is still one surface: the color is the
  tile, not a box inside it. **The color is taken at the tile's own lightness**, never laid over it as a tint: a plain
  26% tint took a letter from 4.8:1 to 3.2:1 and a blue one under 3:1, and at the tile's lightness every letter, name
  and count measures what it did on the plain tile. A tile with no color of its own stays plain: a rule the mushaf
  leaves black, a grey one (silent letters), one whose color is switched off, and every tile under Increase Contrast.
- **Two pages, both kept** (`LegendPages`): the short one is every color on one screen (`LegendKeyTile`), the full one is
  every rule in its group (`LegendWordTile`, two a row). A switch is one fade out and one fade in, never a page sliding
  under another, and each page stays where it was left. The switch's binding is never animated.
- **The full page's tile leads with a word of the Quran** in its colors, so a color is learned where it is read. A dot
  before the name holds the mushaf's own shade; a ring means the mushaf gives the rule no color, an eye that its color is
  switched off.
- **A tile that shares its row is centered; a tile as wide as the page is not (2026-12-26).** Abu: "should for legend it
  be centered rather than leading?", then, shown both on real screens, "yes keep going centered". The word is already in
  the middle of a half-width tile, so its name, dot and line stand on the same axis under it (`LegendWordTile.words`,
  from the number of tiles in its row). The dot stands with the name's own words. A sign's count stands beside its line, and
  under it where larger text wraps the line. What keeps the near edge: a sign's
  tile on the full page, an odd last tile, and every tile at the accessibility text sizes, where each has the row to
  itself and a longer line; and the short page's key tiles, whose name stands beside their letters, not under them.
- **One card per rule, the same from both pages**: its word, its name, what to do, its letters, then Show More. **One
  example is on a card, and the others wait behind that button**, unless the rule is several things (the raa's four
  cases): then one of each kind. The color is changed or hidden at the foot.
  An example colors only what its rule is about: أَنۢبَتَتۡ for iqlab, not أَنۢبِئۡهُم, whose last meem wears the same color.
- **Two colors where the page has two.** A letter that has a color of its own in the mushaf keeps it in an example: the
  heavy letter after a hidden noon is blue, and the card says what each color is (`LegendRule.parts`). A letter the
  mushaf leaves black stays black.
- **Colors as text are deepened to read** (`LegendInk`): 4.5:1 for small text and letters, 3:1 for large words. The dot
  is never deepened.
- **A sign's tile is two halves**: the sign, large, and the word it stands on (Abu: "half of it is just big sign the
  other half is the example").
- **What acts on the whole page is one ⋯ menu** on its first card (compare, show all, hide all, reset), and the riwayah is
  picked on that card too. No rows of buttons over the rules.
- **A switch that is still in beta says so beside its name (2026-12-26).** `LegendLeadRow(beta: true)` sets the app's
  `BetaBadge` after the row's name, and the row's line says in plain words what may be wrong ("They are worked out
  from the spelling instead of taken from a print, so they may have mistakes."). The matching heading on a word's card
  wears the same badge. Reading Rules is the one such row; the print's own colors are not beta and carry no mark.
- **A card opens at its control, and the app draws it (2026-12-29).** Abu: "Tajweed popover still mad broken and laggy
  and stupid". `cardPopover` (GlassEffect.swift) is no longer UIKit's popover. One stage per screen (`CardStagePresenter`)
  is kept after its first card, so a card is a change of state in a view that is already there: it opens in one short
  spring, the next card takes its place in the same tap, and a touch anywhere else closes it and still reaches what it
  touched (a scroll scrolls, a tile opens its own card). Measured on the simulator before the change: of 28 taps from
  one card to another, 5 did nothing, and each open and each close was a presentation of its own, about half a second
  apiece; after it, 12 of 12 switched, and the app's own work for a switch fell from about 590 samples to about 39.
  Three rules came out of it. **The control owns "is my card up"** (`@State` in `LegendCardTile` and `ExplainButton`):
  held by the page, every tap redrew the page's whole grid. **Nothing is chained to a dismissal**: the old close, wait,
  open sequence is where taps were lost. **Check it with pictures, not the accessibility tree**: a card on the stage is
  modal to VoiceOver, so a test driver sees only the card.
- **On a word, the card leads with the kind the word is (2026-12-29).** Abu, of ءَآللَّهُ: "the madd al farq is really down
  in the list to find ... make the focus madd farq and explain it is part of madd lazim? Do that for all others?" A row
  of the word card passes the kind (`LegendRuleFocus`, from `TajweedRuleCause.legendFocus`): a kind with a name of its
  own (Madd al-Farq) becomes the card's heading, with "A kind of Madd Lāzim Kalimī" under it and the parent rule's line
  after its own; any other kind stands first among the card's rows. The other kinds wait behind Show More. From the
  Legend itself, where no word is in hand, the card is the rule's as before.
- **Highlight Allah sits in the first card, beside or under the colors' switch (2026-12-29).** Abu: "should be at the
  top of tajweed legend say it controls it for everything though". On the short page the first card is one row of two
  halves, Tajweed Colors and Highlight Allah, each with its own switch and a one-line caption (`LegendLeadHalf`): a
  second full row would push the tiles down and the short page must never scroll. On the book page, which scrolls
  anyway, it is a second row under the first. It sets the Quran's, the hadiths' and the Islam tab's setting together
  and its line says so ("In the whole app"); each area keeps its own switch in Settings, one level down. It is not a
  tajweed color, so the colors' switch does not grey it. A half's words never wrap: wrapped, the card stood 16
  points taller than the row it replaced and the page scrolled (measured 2026-12-29; "Highlight Allah" missed its
  room by one point). `ViewThatFits` shows the two as full rows wherever they do not fit on one line each: a narrow
  phone, a long language, a large text size. A word added to either half is checked at 402 points wide.
- **A word card's Reading Notes stand right under Tajweed in This Word (2026-12-29)**: the rules that paint nothing
  under the ones that do. They were three cards down, so the note that the first laam of Allah's name is not read
  was off the screen. If You Start and If You Stop on This Word stay at the foot.
- **Grey means not read at all (2026-12-29).** The ط of بَسَطتَ, أَحَطتُ, فَرَّطتُمۡ and فَرَّطتُ (Idghām Nāqiṣ) was grey in the
  reader and is not any more: it is half read, and two public tajweed texts modelled on the printed tajweed mushaf
  leave it unmarked in all four places. Before a letter is greyed or un-greyed, look at what a print does.
- **A question about a rule is answered on the rule's own card.** "Doesn't Hafs have madd lin?": the tile for the madds
  at a stop is named for both (ʿĀriḍ & Līn), and Madd Līn's card says Hafs has it, at a stop, and what Warsh adds. "Why
  does the laa sign have no count?": its tile shows 0× and its card says the print this text follows does not use it.
- **A word is read with a finger the way a chart is (2026-12-29)**: `WordUnderFinger` (WordLetterWalkthrough.swift), on
  the charts' own `DataScrubSurface`, callout and tick. Folded, Letter by Letter shows the word in its colors; the
  letter under the finger stays lit, and the callout names it and the rules on it. Open, the same slide moves the step.
  Letters are as wide as the face draws them (`WordLetterSpans`), and the whole row answers the finger.
- **A letter's step says how the letter sounds, and the letter is the door to its page (2026-12-29)**: the sound is the
  Arabic Alphabet's own line (`LetterData.englishSound`), on a tile as wide as a mark's, above the marks. Nothing is
  said for a letter that is not read there. The Simple page has the same card over the simple word
  (`WordLetterWalkthrough(plain: true)`): no rule is painted on a simple word, so it speaks of letters and marks only.
- **The word stays in sight (2026-12-29)**: once the word's own card has scrolled off, a small row stands over the tab
  pills: next word, Listen, the word with its meaning (a tap goes back up), Share, previous word. The next word is on
  the left, where the line has it. The row lives in a band of the safe area that is always there and always as tall
  (`WordPreviewBand`), clear until needed: a band that appeared pushed the pages down by its height. It comes in only
  when the card's words are under the bar, because the bar material shows large text through.
- **Simple has Beginner Mode's letters (2026-12-29)**: Letters Apart, first under How Simple, follows Arabic Beginner
  Mode until it is switched there (the Tajweed Colors switch works the same way). Only the simple spelling is set
  apart; the mushaf's word beside it stays joined, so the two can be compared.
- **A word before a connecting alif is shown with the next word (2026-12-29)**, even when nothing happens to the word
  itself: the two are read as one and that alif is not said, which only the pair shows.

## 18. Letters: heard and written (2026-12-24)

Abu picked both from a list of ideas: letters from a reciter, and tracing them with a finger.

- **A word of the Quran is heard from the reciter, never from the iPhone's voice.** Give `PracticeListenButton` the place
  (`RecitedPlace`: surah, ayah, words). Words nobody recites, such as drills and made-up syllables, keep the voice.
- **Files are named by the word's position in the ayah, pause signs not counted.** The Quran.com API's own `audio_url`
  counts them and points at the wrong word after one.
- **A letter's page opens with six recited words** (`LetterRecitedSection`), one for each vowel, the sukoon, the shaddah
  and the long aa. A form the Quran does not have for a letter has no tile.
- **Tracing is one page with one canvas** (`LetterTracingView`). Forms of the letter over it, Show Me, Start Over and Hide
  Letter under it, previous and next at the bottom. The canvas owns every touch inside it: a stroke never scrolls the page
  or goes back.
- **The judge is forgiving**: the pen may lift and go on from where it stopped, and only the start, the way round and the
  order (body first, then dots) are asked for. A hint says what to do next, and nothing is ever marked as wrong.
- **The strokes are made by `Scripts/build_letter_strokes.py`** from the app's own Quran font, so the letter traced is the
  letter read. Do not draw one by hand.

## 19. Khatm on the Quran tab (2026-12-29)

Abu: "Make khatm surha look better list and grid. Not just the row but also everything else regarding it".

- **One picture of being read: a ring that fills** (`KhatmRing`), a checkmark in it when done. The card has the large one, every
  surah's number stands in a small one, in the list and in the tiles, and each of the thirty juz fills its own square
  (`KhatmJuzBoard`). A surah not begun has an empty ring, never a different row.
- **The card answers "where do I read next?"** (`KhatmCard`): the whole of it is one tap to that ayah, a juz is a tap to read
  on in it, and the counts are under them. Everything else (pages, words, letters, Reset) is one level down, in Khatm Details.
- **A surah is marked read by holding it**, as everything else about a surah is. No pencil, and no reset button on each row.
- **Every juz holds a row.** Juz 2 and 5 have no surah that opens in them, so they show the one they begin inside, with the ayah
  they begin at. "Starts" and "ends" lines name the juz and the ayah in a sentence, beside a flag.

## 20. Rows that open where they stand (2026-12-29)

Abu: "when I open anything and it expands within a list row it does a weird animation". A List gives a row its new height in
one frame while `withAnimation` goes on moving what is inside it, so lines fall over each other for a third of a second.

- **A row that opens never uses `if isOpen { … }` inside `withAnimation`.** The part goes under the view above it with
  `.opensBelow(isOpen, spacing: 8) { … }`, or beside it with `.opensBeside(…)`, and the state flips in
  `RowGrowth.toggle { … }` (`iPhone/Helpers/GrowsInPlace.swift` says why, and what it costs).
- **Rows that add rows of their own** (Show All 25 Prophets, a quiz's answer) stay as they are: those are the List's to animate.
- Checking one: film it and lay the frames side by side. A still picture shows nothing wrong.

## 21. Planner: surahs and pages first, and choosing where to start (2026-12-29, redone 2027-01-01)

Abu, 2027-01-01: "make it by Surah and page takes more precedence than ayahs we need to show it like diagrams make the default like
12 pm ... and I can choose where to start". Before that, 2026-12-29: "I can select whole juz and then deselect naba", "I accidentally
clicked marked as revised ... how do I unrevise??", and "remind me every day read these surahs (x-y pages) and show em everything I
need to read and I can click on it and mark each surah as done or each page as done or each juz as done ... be smart about it too".
The design is `Docs/Product/Quran Planner Design.md`.

**Words**

- **A day is its surahs, then its pages, then, rarely, an ayah** (`PlannerWords`, the one place that writes them). The surahs are
  the title; under it "Pages 65 to 74 · 10 pages"; and only when the day begins or ends inside a surah, small and on its own line,
  "From ayah 121". An ayah count is never a headline and never stands beside a button. The planner, the Quran tab's row, the
  reminder and the You page all take their words from there.
- **The pages are named, never only counted** (2026-12-31: "tell me what pages to read too"). Surahs that are apart give each
  stretch, "pages 440 to 445, 531 to 537 and 562 to 564". A day that runs past An-Nas says "Pages 601 to 604 and 1 to 6".
- **Progress is a share of pages**, not of ayahs, wherever the plan is what is shown. Your activity elsewhere still counts ayahs.

**Where it starts, and where a day ends**

- **Where I Am, The Beginning (or The First Page Not Read), or a surah and a page in it** (`QuranPlan.start`; nil is the first
  unread, which is every plan saved before this). It reads to An-Nas and then from Al-Fatihah up to where it began
  (`PlannerBook.turned`). Lists keep the reading order, so never sort a day's ayahs.
- **Starting anywhere else asks What Comes Before**: Read It at the End, or Already Read. Already Read is ONE mark
  (`PlannerMark.isBefore`), and its Undo takes all of it back.
- **A day ends with a surah when one is near, else at the foot of a page** (`PlannerPortions.cut`), and inside a page only when the
  plan asks for less than a page a day. Days are made equal in pages, never in ayahs: no day is much more than a third longer than
  the usual one. `PlannerStartTests` measures 30, 60 and 90 day plans from the beginning and from Ya-Sin; run it after any change there.
- **A missed day is caught up gently**: a revision asks for at most twice its usual day, however late it is. A khatm with a finish
  date keeps the date.

**The page**

- **Today first, as pages** (`PlannerPageStrip`): one small page for each page of the day, ten to a row, solid when read, half
  tinted when partly read, a tap opens it. Then Start Reading and Mark All as Read, equal in height, then the day's list. Done, late,
  finish date passed, khatm complete and no plan yet each have their own top.
- **Then the whole Quran on one map** (`PlannerMap`): read, today, left, and a flag where the plan began. The same map stands on the
  setup page and redraws with every choice. Today is ringed as well as tinted, so it is not told by color alone.
- **Then three days to come**, each with its own row of pages; Every Day opens the rest.
- **Everything else is a door** under those: Progress, What You Have Read, Reminder, Adjust Plan. End Plan stands alone.
- **The setup works untouched**: The Beginning, two months, a reminder at 12:00 PM. Start Plan asks for permission; a no leaves the
  plan running without a reminder.

**Marking and taking back**

- **The day's list holds still** (`PlannerPortion`, saved with the plan). What is done stays on it, checked, and reading elsewhere
  does not change it. It is made again when the day changes or the goal does.
- **The circle marks, the rest of the row opens.** The circle leads (44 points), checks by surah, page or juz (one segmented
  switch over the same ayahs), and a second tap takes the mark back.
- **A tap that marks many ayahs says which, before and after.** The list names what the tap will mark, and What You Have Read takes
  back anything older, one surah at a time.
- **Every surah stands under its juz** (`RevisionPicker`): the juz's own header takes all of it or none, a row leaves one surah
  out, and the header says how many are in. A surah that runs into the next juz is listed in both. The thirty squares on the setup
  page are the quick way to the same choice, and the plan is named by what was left out ("Juz 30 except An-Naba").

**The reminder** (`QuranPlannerReminder`)

- **It says the reading itself**: the surahs and pages still left, "Mark as Done" and "Remind Me in an Hour" under it, a tap opens the
  planner, and nothing comes once the day is done. It is seven requests, one a weekday, so it goes on naming the right ones when the
  app is not opened for a week.
- **Noon is the default.** It was 6 PM, so a reminder that was on with no time saved has 6 PM saved for it first
  (`keepOldTime`): a default never moves someone's reminder.

**Also**

- **A summary row stands for each running plan** on the Quran tab, second, and it opens the planner.
- **A page that replaces another in the same list opens at its top** (`.id(pageShown)`). Start is the last button of its page, and
  the plan it began used to open scrolled past Today.
- **At the largest text sizes the Arabic name goes under the English one**, and a number is never allowed to wrap.
- **To photograph a plan**: `-openQuranPlanner -seedPlannerDemo middle` (or `none`, `turned`, `late`, `passed`, `done`, `big`, `small`,
  `complete`, `revision`, `revised`). It replaces the khatm's marks and both plans, so a simulator only, never a phone.

## 22. A surah's title in Pages (2026-12-29, one row since 2027-01-01)

Abu, of the title with its name in the printed frame and the basmalah in a panel under it: "I was wondering why the text for Surah
header seemed so [small], it's because it used to be horizontal. Could we do that a fancier version but horizontal and get rid of
ayah number that's why it was so small".

- **One row** (`SurahHeadingPlate`): the surah's number in its medallion and its name where the line starts, the basmalah at the
  other end. Both about as large as in Al-Quran (the name a quarter larger than the two rows had it, the basmalah a third), in a box that is lower than the two were.
- **The ayah count is not in it.** It stands in the page's own title, where it follows the riwayah (286 in Hafs, 285 in Warsh).
- **Fancy at its ends only**: the carving of the printed mushaf's frame (the glyph U+E000 of `quran-common`), cut to a strip, and
  between the strips a field that bulges into each of them. Whole, the two ends are half the row and squeeze the words again.
- **One quiet box, round on every corner** ("it's too green", "something about the top being rectangular and the bottom being
  round I don't like"). The carving is the accent at half, the ground the accent at 6%, the name and the number in the page's own
  ink. The basmalah is in the accent, and so is the isti'adhah of al-Fatihah and at-Tawbah, as in Al-Quran.
- **Every heading is one size** ("I don't like how Surah headers can change size"), a part of the page's width and not of its
  letters (`SurahHeadingPlate.unit`). The basmalah is one length on every page, whatever the name beside it measures.
- On an English page the row runs the other way, and what the name means is under it, small.
- Name and basmalah are each centered in the box by their own ink, not by their line boxes, which leave far more air over Arabic
  letters than under them. Any taller and every letter on the page pays for it: page 604 opens three surahs.
- It is drawn behind the text by the page's layout manager, so the name is still text: it can be searched, read by VoiceOver
  and held for Choose Surah.

## 23. The qiraat: one picker, one picture, one rule (2026-12-29)

Abu: "I want consistency between all qiraah changes ... no matter how I open it I still see the same thing", and "add a custom
qiraah picker instead of just a menu ... the picker is messy and gross".

- **A riwayah is picked on one card** (`QiraahPickerCard`, raised with `.qiraahPicker(isPresented:current:…)`): the ten readers
  down it, each with his city, his year and his two narrators, one tap to choose. Never a menu of twenty names. Its header holds
  a small sort menu, the chain of the riwayah in use (`RiwayahChainSheet`, 2027-01-01) and the (i), the qiraah's own card. A page
  of figures, which shows no riwayah's text, offers all twenty with `everyRiwayah: true`. Since 2026-12-30:
  - **A reader's color is his city's, everywhere** (`QiraatRoster.color(ofReader:)`, words on it `ink(onReader:)`): the picker, and
    every picture of the qiraat. Never a second set of colors for the ten. **In a picker only the leading side wears it**, the
    reader, and his narrators' buttons stay plain (2027-01-01: "don't color all the buttons ... less overwhelming"). The sides of
    a comparison wear the same color at their leading edge.
  - **Hafs has a ring and "Default" under his name**, chosen or not, in every order.
  - **The beta riwayat are set apart in the Default order alone.** An order of years or names is not cut in two by it: there each
    beta reader carries `BetaMark`, or each narrator where there is no reader's row.
  - **Beta Riwayat is a switch on the card**, with what beta means under it. Quran Settings has no switch for it, and there is no
    Comparison Mode.
  - **A finger slides over the names** (`slideToChoose` and `slideChoice`, `GlassEffect.swift`): each lights with a tick, and lifting
    chooses. Any card of small choices can take it. Where the card has to scroll (`scrolls: true`) a finger that moves at once
    scrolls it, and one that rests a moment (0.18 s) slides.
  The door to it on a page of figures is one row, `QiraahChoiceRow` (the name at the end, with the up and down arrows): never a
  menu, and never a side-scrolling strip of nineteen names (2026-12-30).
- **A word's readings are drawn in one set of pieces** (`QiraatReadings.swift`), behind every door: the threads that part at the
  word and meet again (`QiraatThreadsBlock`), then a card for each word (`QiraatReadingCard`) with who reads it each way, what it
  means, Letter by Letter and Qiraah by Qiraah. The Explorer, the comparison sheet, All Readings and Notes, a held ayah, a
  double-tapped word and the articles all use them. A held ayah and an article show the card `brief`, without the two folds. A
  new page that shows readings uses these pieces and adds none of its own.
- **Every page about one ayah has the same parts in the same order** (2026-12-30): what changes, the threads, a card for each
  word, the recordings, the rules, the madds (`QiraatSiteCards`, `QiraatListenSection`, `QiraatHabitSections`). When nobody
  differs it says so (`QiraatAlikeNote`), the held ayah's block too: a block that vanishes looks broken. The two riwayat under
  Compare Two are one choice for the whole app (`QiraatPair`), and so are the three tiers and what is folded.
- **Hafs is a riwayah like the others.** What the Legend has for any reader it has for him, his Own Ways too, and that stays
  with Show Riwayah / Qiraah off, where his notes name no other riwayah.
- **Words before pills keep one column** (`QiraatLabelledReaders`): the pills of every row start on one line, however long each
  row's words are (Abu, 2026-12-29, over "6 counts long" and "4 or 5 counts long": "make them align"). Beads and bars drawn
  beside a label do the same (`beside:` in `QiraatMaddWaves`): one size through the whole page, not card by card.
- **What a reader does all through the Quran is one card for each rule** (`QiraatRulesInAyah`, over the madds of the same ayah
  and built like them): the rule and what is heard in one line, the words in the text of whoever says them so, then the readers
  as pills. It lists only what the readers compared do not all do. `QiraatRuleFinder` reads each rule off the reader's own text
  beside Hafs's, or off his printed mushaf's color, never from memory, and one rule's work on a word is not listed as another's
  (a joined mīm is no merge left out). The page behind it is The Rules of the Ten; its counts come from the finder itself:
  after a change to it, run `-exportQiraatRules` and `Scripts/build_qiraat_rule_counts.py`.
- **Three tiers of difference, one choice for the whole app** (`QiraatTier`, 2027-01-01), each holding the one before it. **Real** is
  the rule below. **Every Sound** adds what is heard by a rule while the text is the same: an imālah, a joined mīm, a merge.
  **Every Mark** adds what sounds the same and is only written another way, such as a joining alef with a small ṣād in one print
  and a dot in another. Two words are one in Every Sound once each print's signs are turned into the same signs
  (`QiraatLetters.soundsAs`). Every place that compares shows the three, a held ayah too.
- **A word of another reading never stands without its English** (2027-01-01: "please say what the word means"), on the closed row
  of a list as on the open one. One sense for all of them is said once.
- **A riwayah's double-tapped word has a card like Hafs's** (`RiwayahWordSheet`), made of the same parts (`WordCardKit.swift`):
  Meaning | Simple | Tajweed | Qiraat, and the ayah's words above to go from one to the next. It says how the word stands beside
  Hafs's and has a door to the Hafs word's grammar and root. What it means is the Hafs word's English, or the reading's own from
  the published comparison. **No whole ayah is translated from another riwayah**: nobody has published one, and the card says so.
- **Playing a riwayah that is not the one on the page asks first** (`RiwayahQuestion`): change the text too, or keep it. So does
  choosing a reciter of another riwayah, and both are one card at the finger (`CardAtTouch`), never a dialog. "Keep" holds until the
  text or the reciter changes. The queue, Next, Siri, CarPlay and a random reciter never ask.
- **A pill that raised a card puts it away with a second tap**, and so does a word in the threads (2027-01-01).
- **One rule for Real Differences** (`QiraatLetters.isHeardApart`): the word is heard to differ when it is said on its own. A
  hamzah eased inside it is real (muʾminūn, mūminūn). How a print writes the joining alef is not, nor what a word only takes
  from its neighbors: a joined mīm, a hamzah that gives its vowel away, a letter merged in. Those are Every Sound. After a
  change to the rule, re-export `QiraatPlaces.json.xz`. A print's own spelling is not one either.
- **Three kinds of color on a word, and what each says** (2026-12-30). Another TEXT is the accent, on the letters that differ, in
  every reading: Hafs's word wears the letters the others answer to, as theirs do (Abu: "you only highlight one, highlight
  both"). The SAME text by another rule of tajweed is that rule's own Legend color, lightened (`ReadingRuleTone.light`), on both
  sides too, never the accent; beside an accent of its own hue it is lighter still. A CITY's color is for readers alone: their threads, beads and pills, never a letter of a word.
  - What is tajweed and what is text is one test, `QiraatChange.tajweedRule` (`QiraatLetters.sameButForTajweed`): the same letters
    and the same vowels. A hamzah that is gone or another vowel is the text, whatever the scholars file it under.
  - The words say it as well as the color: the chip "Same text, different tajweed" (`QiraatSiteTerm.tajweed`) over a card where it
    is all there is, the same words on one reading of a mixed card, `QiraatTintKey` under a whole ayah that wears a rule's color,
    and "The text is the same in every riwayah" where Real Differences has nothing to show.
  - One source for all of it, `QiraatTint.Spec` (words, letters, rules). A page never works out its own marks: a place has them
    (`hafsTint`, `tint(_:)`, each reading's `tint`), and two whole texts take `QiraatPairMarks`.
- **A riwayah's ayah is set beside a Hafs ayah through `QiraahAyahResolver`, never by number.** At 16 places its ayah ends inside
  the Hafs one and runs on past it (71:23, 18:86); both sides are taken whole there, or it looks as if words were missing.
- **One date in a small place, both in a big one** (Abu, 2027-01-01: "having two dates is lowkey overwhelming ... for small things we
  need to pick just one"; "for stuff like grids just AH"). In a row, a tile, a grid, a picker, a pill, a tree or a caption: the year
  he died, in hijri, "d. 156 AH" (`eraShort` for a book). On a man's or a book's own page: birth and death, in both calendars
  (`QiraatProfiles.lifespan`, `HadithCatalogBook.eraDisplay`). The death, because it is known for all of them and an order by date
  goes by it. **A rough year says "about"**, never "c.", which nobody could read. A birth no book gives is left out. A reign or two differing reports go in a sentence on his page, never in the years: Asim "while
  Mu‘awiyah ruled", Khallad "119 and 130". Six reciters have no birth in any book read, and are left at "d.".
  On an opening card the years stand under his name, not among the card's figures, where two calendars broke over two lines.
- **"Most different" and "most unique" have one measure**: the places of the readings table, the only one that holds between any
  two of the twenty. Whether the meaning changes there is the table's own mark, never ours. Counts taken from the printed texts
  stand under their own names beside it (`QiraatFurthest.swift`).

## 24. The player, the find bar and the Quran's own ground (2026-12-29)

- **The Now Playing bar has two sizes, and both stop.** Open (the default) is the card with its controls; folded is one
  line: ✕, what plays and who recites, the speed when it is not 1x, play or pause, the arrow, and a hairline of progress. The arrow at the
  corner switches them (`nowPlayingExpanded`), and every door the bar has (the tab, the readers, sheets) shows the same one.
- **A bar over a list changes its height with its own `.animation(_:value:)`, never inside `withAnimation`** (the Tasbih
  Counter's card, 2026-12-30). `withAnimation` also animates the room the list leaves for the bar, and until it settles
  iOS draws nothing behind the bar: a black box that comes and goes. Change the value plainly, put the animation on the
  card, and clip the card to its shape so the words going out never hang over it. Record it and look at the frames
  (twelve ways were tried on iOS 27: every one inside `withAnimation` had the box, every one outside was clean).
- **A press on play answers at once.** Until the first sound the player says Loading with a spinner in the play button's
  place, and the tile that was pressed (Play This) does too. A bar that waits for the sound looks like a press that missed.
- **A count that is not known yet is a small turning mark, never 0.** `Segment.counting` in the find card, `counting` in
  the arrows. A 0 says "none", which is an answer.
- **A search closes in one move.** On ✕ the bar and the keyboard leave together with the typed text still in them; the text
  is emptied after, out of sight (`closeFind` in the pages, `closeListSearch` in the list). Emptying it first makes the ✕
  wait for whatever the text was filtering.
- **The Quran has its own ground** (`quranBackground`, `QuranGround`): the book's Background changes the readers alone, and
  the row under it leads to Appearance for the whole app. A view inside the reader takes its colours from
  `\.appearance` in the environment, never from `Settings` directly, or it keeps the app's ground.
- **Words typed as they are heard** (`HeardSearch`): asked only when the typed letters find nothing. One word typed alone has
  to cover a whole word of the ayah.

## 25. From the App Store suggestions: fasting, iqamah, a city, one surah (2026-12-29)

- **The Fasting Tracker is the Prayer Tracker's sister** (`iPhone/Adhan/Fasting`). Today first with one main button,
  then the Hijri month, what is coming, what is owed. A day is marked from its menu, never by a double tap. The
  rulings and the reminders are sub-pages. Every rule names its hadith, and the pages it was checked on are listed at
  the top of `FastingLog.swift`.
- **An iqamah is never worked out, only copied in** (`iPhone/Adhan/Iqamah`). No number of minutes is proven from the
  Sunnah, so the page says "copy the times from yours" and the steppers only start somewhere. Three ways per prayer:
  minutes after the adhan, the same time every day, none. Jumuah and a journey's combined prayers have none.
- **What runs for a few minutes is a row, not a part of the sky.** The counter after the adhan stands under the
  countdown in the event row's shape (`IslamicEventBanner`), appears with the adhan and leaves when its count is over.
  The countdown itself always runs to the next prayer.
- **A reminder says the true number of minutes.** One asked for ten minutes ahead of an iqamah that is ten minutes
  after its adhan comes halfway, and says five.
- **A permission has a way around it beside it.** "Choose a City" stands next to "Turn On Location", in the same size,
  and the city can be changed from the same place for as long as location is off.
- **One of many before all of them.** Downloading offers the surahs one by one (`ReciterSurahsView`) as well as the
  whole reciter, in the same dialog. A row shows what it holds: a cloud, a running count, a minus to remove. Removing
  asks first.
- **The top of a page keeps iOS's own edge.** The soft fade (`.scrollEdgeEffectStyle(.soft, for: .top)`) was tried on
  every list and taken out: the line under the title goes, but the row sliding behind the title is almost readable
  beside it, worst in light mode. Apple keeps the automatic style for exactly this, a title that is not on glass
  (Scroll views, June 2026).

## 26. Asking, saying, explaining; and the Credits page (2026-12-29)

- **Three shapes, chosen by what the reader has to do.** A question with a real answer (it removes, resets, downloads,
  or picks one of several ways) is a confirmation dialog on the control that asked. News with nothing to answer is a
  notice (`AppNotice`, section 6a). An explanation is a card at the thing it explains (`cardPopover`, section 17).
  A dialog whose only button is OK is one of the last two.
- **No alert, on any device, and nothing that looks like one.** Since iOS 26 a question is a card that points at what
  asked, and a UIKit sheet that names no place is drawn exactly as an alert (measured 2026-12-30, iOS 27). So every
  question names its place, in one of three ways:
  - on the one button that asks: `.confirmationDialog` on that button;
  - held by a whole page (its trash button, its X, a menu's item): `.questionDialog`, the same call, which stands where
    the finger last was. A `.confirmationDialog` on a page or a List points at the middle of it;
  - raised in code (a bookmark or a favorite removed from a menu, a swipe or a tile): `RemovalConfirmation`, which uses
    the same place (`LastTouch`). The two nobody asked for ("Did you pray?" and Update Available) stand at the foot of
    the iPhone's screen and in the middle of the iPad's and the Mac's, with no arrow.
  A card has no Cancel: a tap beside it is the way out. `addWayOut` adds Dismiss or Later where that has to be said.
- **What the app changed by itself is asked on the app's own card** (2026-12-30: Traveling Mode on or off, a new
  country's method, Flight Mode): `AutomaticQuestionCard` in `TravelingModeBanner.swift`, at the city on the Adhan tab or
  at the switch in Prayer Settings, never over another page. A touch anywhere closes such a card, so closing it answers
  nothing: the same card waits under the countdown until one of its two buttons is taken (`AutomaticQuestions`).
- **A line that opens something under it is `FoldOut`** (`GrowsInPlace.swift`), never the system's `DisclosureGroup`,
  whose arrow points sideways and whose part jumps in a List row.
- **A tip is its first sentence**, with the rest behind Show More (`AppTip.parts`). Write that sentence so it says the
  whole thing by itself.
- **The title names the thing, the button names the deed.** "Remove Ayah of the Day?" with Remove; "Convert Qiraah to
  Hafs an Asim?" with Convert to Hafs. Never "Are you sure?", Yes or No.
- **Remove and Delete.** Remove (`minus.circle`) takes something off a page or a list and it can come back. Delete
  (`trash`) erases something the reader made. Nothing says Forever.
- **Copy is always `doc.on.doc`**, whatever is copied.
- **One arrow out.** A row that leaves the app ends in `arrow.up.forward`; a button that opens another place in the app
  wears `arrow.up.forward.app`. Never the `.right` ones, which do not turn round in Arabic.
- **Credits** is a first page of doors, one card per tab, and one short page per part (`CreditItem.Part`). A row says
  what it is, whose it is, the full sentence, the license and the site. A new credit names its `part`, and its title
  keeps the colon between the two halves (`CreditsTests`).
- **A row that asks stays put.** The list drops a row the moment a `.destructive` swipe button is tapped, and
  `.onDelete`'s own button is one: the row was gone before the answer, came back a line lower, and the question
  pointed at its neighbour. A list whose removal may ask puts `.swipeToDelete(asks:perform:)` on the row, which
  is the same red button without the role, and keeps `.onDelete` for the minus signs of editing.


## 27. While a page opens (2026-12-30)

- **A quick page opens whole. A slow one comes up at once on its skeleton**: soft bars where the words will be, in the
  cards they will stand in, in the place's own color. The app times its pages and knows which is which on this phone
  (`PagePace`, 0.15 s), so there is nothing to decide. Gray in front of a page that needs no time is a hiccup of its own.
- The title and the buttons are the page's own from the first frame. Never a spinner on a page, never a page that slides
  in empty.
- **Nothing to do for a list.** Every push and sheet has it through `LazyDestination` and the sheet presentation. A link
  whose destination is written out goes through `LazyDestination { }`, always.
- **What a stack's `navigationDestination(for:)` gives back must compare as the same for the same value**: a small view that
  holds the value alone (`IslamView.ResourcePage`, `StackReader`, `StackBook`), never a closure. The stack asks again each
  time one of its pages says where it can lead, and a page made new says it again: with a slow page coming up over it
  the two went round for minutes (2027-01-01, `testASlowPageOverTheExplorerComesUp`).
- **The outline looks like the page**: `.list` (cards of rows), `.resource` (the same under a top card), `.article`,
  `.ayahs`, `.hadiths`. Set `\.skeletonShape` where the default is wrong; naming one also marks the page as a long one
  until it has been timed. A page that knows what it will hold draws its own (`.drawn`), as a mushaf page does.
- **Arabic is drawn as words**, from the right, uneven as words are, with a small ring in the reader's color where an ayah ends
  (`SkeletonLine`). Never one long bar.
- **A soft light passes over it**, the way the page is read: from the right for Arabic. It is the only motion.
- **Rows still being read** (a pack being opened) are `LoadingRows`, the same bars in the card the list draws; a whole
  page of them is `LoadingPage`, a picture being made to share `LoadingPicture`. Ayahs a search will find are
  `LoadingRows(ayahs: true)`. A small spinner is for a button that is working, a sound being fetched and a count.
- **A mushaf page waits on its own lines** (`MushafOutline`; Abu, 2026-12-31: "any time it does need progress view instead
  show the skeleton lines and make them pretty"): its words as long as they are, a ring for each of its ayahs, the frame of
  each surah that begins on it, in about as many lines as it will have; the printed mushaf inside its border. A page that is
  ready, or can be made in a frame or two, is shown as itself, and a page that has been read is never taken away for its lines.
- It stands still under Reduce Motion, turns round in Arabic, and VoiceOver skips it.

## 28. A feature has one picture (2026-12-30)

Abu, on the welcome's last page: "previews would make a huge difference damn that looks so beautiful I want more previews
and artwork and graphics and diagrams and charts everywhere". The pictures are `FeatureArt` in
`iPhone/Settings/Pages/FeaturePictures.swift`, drawn in code.

- **One feature, one picture, everywhere it is spoken of**: the welcome's last page, Tips & Tricks, Unique Features,
  Beginner Features, Need a Hand? and the tutorials. A tip, a tutorial card and a question find theirs by id (`byTip`,
  `byTutorial`, `byDoor`). A new unique or beginner feature, tutorial card or question needs one: `FeaturePictureTests`
  fails without it, and when one list shows the same picture twice.
- **What it shows is true.** The Quran is the Quran's own text, tajweed is painted by the reader's painter, a sky is the
  reader's sky, shares add up, a chain ends at the Prophet ﷺ. No words but the app's own names, so there is nothing to
  translate. No person is drawn beyond a plain symbol.
- **The look**: the place's color as a wash, paper cards on it, one strong shape. `ink` is the color made readable, in the
  light and in the dark. Every length goes through `s`, for 150 by 68 points; never a `scaleEffect`.
- **As a tile** it is `FeatureTile` in a `FeatureTileGrid`: picture, name, one line, and the setting's state in a pill
  where it has one. Two to a row, one at the accessibility sizes, more on an iPad; one height to a row; an odd last tile
  takes the whole row on a phone.
- **On a card of its own** (a tutorial, the tour) the picture leads at 146 points and the small phone that says where the
  setting is stands beside its words, under "Where to find it".
- **In What's New** each note has its picture, 104 points tall, over a title and one or two lines, found by the note's id
  (`byNote`). At most ten notes a release, the big things only (`WhatsNewTests`); older releases fold to their number.
- **One push for a grid** (`pushDestination(item:)`): several links in one List row all open on any tap.

## 29. A painting at the top, and a picture before the paragraph (2026-12-30)

Abu: "More charts diagrams stats graphics artworks everywhere ... For each graphics and artwork maybe put an actual graphic
or artwork too at the top similar to duas in a huge fan of that lowkey". The list of every page, and what each got, is
`Docs/Product/Pictures Everywhere List.md`.

- **The test**: somebody understands the page faster with it. A picture stands in place of a long paragraph or a table of
  numbers, never as one more thing on a full page. A page that does not need one is left alone, and the list says why.
- **A page of numbers opens on a painting.** `ResourceHero(...).scene("name").folding(.message)`: the painting runs across
  the card's top with the eyebrow and headline on it in white, the parts' chips under it, and the paragraph folds away. A
  page with parts names a painting for each on its topic (`var scene`), and two parts of one page never share one. At the
  accessibility sizes the words stand under the painting.
- **A page of drawings opens on one too**: `SceneSection(scene:)`, first in the list, without words (the bar names the page).
- **The paintings** are `ArticleScenes`: the pages' own are in `PageScenes.swift`. Things and places only, never a person, an
  animal or anything unseen; beside the Names of Allah only a sky. A painting cut wide is taken near its foot; one whose
  subject stands higher says so in `ArticleScenes.cut`. `SeasonsTests` fails when a page names one that is not drawn.
- **Two of the same thing side by side** (the longest day and the shortest, two cities): `DataPairRowChart`, a row for each
  prayer with two dots on one run of hours. Never two columns of clocks to take away from each other.
- **A stretch of time with an end** (a fast, the daylight, an adhan to its iqamah): `DataStretchBar`, the two ends named with
  their hours, the part gone by filled, and what is left in words.
- **Which days of the year**: `FastingYearMap`, a month to a line and a day to a square. A day that is not allowed is struck
  through as well as red.
- **A number with a top to it** (humidity, the UV index) stands on its scale; one without (the wind) stays a row.
- **Numbers on a model's picture** are worked out from the model itself (`SitePicture.places`), so they move with it.
- **The five prayers round a day** are `FivePrayersRing` in the app's pages (the reader's own times, noon at the top) and
  the article drawing where an example is enough. The bars under it wear the ring's colors, so a color means one prayer.
- **How far from one place**: a round map with that place in the middle, rings for the distance and straight lines out
  (`FlightReachMap`). Closer in than 600 km it has no coast, because the one the app carries is too rough there, and says
  where north is instead.
- **The Learn More of a page's card lands on a picture**, right under its opening words, never on paragraphs alone.
- **A caption under a mark has a lane of its own** and goes to a second line inside it; two centered captions near each
  other meet as soon as the words are longer.
- **The seasons** (Adhan Stats, Seasons) come from the sun's own arithmetic (`Celestial`) for the city chosen. In the south
  the longest day is December's; by the equator no day is called longest; past the polar circles a day may have no sunset.

## 30. One way to scroll, to number, to pick several, and to come back (2027-01-01)

- **One sign of where you are.** A page with the numbered scroller on its right edge has no progress bar at the top; a page
  without one, or with its switch off, has the bar (Abu: "Don't put a top progress view unless there is no progress view
  scroller on the right"). `WithoutJumpRail` holds the bar for the readers and a hadith chapter, `scrollProgressBar` for lists.
- **A number comes before its name with a period, always in the rounded figures**: "2. Al-Baqarah" (`Surah.numberedName`,
  `Surah.numbered`), "1. Ṣaḥīḥ al-Bukhārī" for a hadith book and "3. Knowledge" for its chapter; never "2: ", "2 · ", "Surah 2: " or
  the number after the name. Where the number needs its word, a dot parts it from the name: "Juz 2 · Sayaqūl", "Chapter 3 · …",
  "Stage 1 · …". An ayah is "Al-Baqarah 2:255", a hadith "Ṣaḥīḥ al-Bukhārī 1". Only what is spoken says "Surah 2, Al-Baqarah". A place
  reads from the large to the small: "Page 22 (21 of 48) · Juz 2". A surah typed into a reader's find, by number or by name, is offered
  as "Go to 14. Ibrāhīm (Page 255)", an ayah as "Go to Al-Baqarah 2:255 (Page 42)" (`ReaderReference.title`). The title over the page moves to the next surah with the page
  (`surahTitlePill`), and stands still for a reader who turned motion off.
- **Marking by hand works in Pages too.** With Automatically Mark Ayahs off and a khatm counting, the ayah's sheet has Mark as Read
  (then Mark as Unread) under Mark, and in its ⋯. The list has its circle on the row; the page itself shows nothing.
- **The page picker is a real wheel** (`PageWheel`, UIKit's), tall enough to show whole rows, and the page is opened when the wheel
  has come to rest or on Go, never on every number that passes.
- **The basmalah of the list is the mushaf's own drawing**, as in Pages. A search still finds it as words. Its card, the
  transliteration and the meaning with it, is in the accent, as in Al-Quran: it opens the surah and is not one of its ayahs.
- **A search held to your bookmarks or favorites says so and is left in one tap**: the field reads "Search your bookmarks", the
  first chip over it is "Bookmarks" with an ✕, and the field's own ✕ leaves too. It is no sheet and no mode of its own.
- **Several at once: the checklist in the header** of every list of bookmarks or favorites with two things or more
  (`SavedSelection.swift`): ayahs, surahs, hadiths, books, resources, the 99 Names, letters, reciters, riwayat. A tap on a row or a tile
  ticks it; where the search field stood is the bar: how many, Select All, the red button that takes them off the list, and an ✕.
  Nothing on the page moves. It asks once for all of them, and says so when notes or highlights go too. A new list of saved things
  gets a case in `SavedKind`, `selectButton:` in its header, `.picksSaved` on its rows and `.givesWayToSavedSelection` on its field.
- **Searching, then picking.** Two bars never share a row: when Select Ayahs starts over an open search, the search's bar and keyboard
  give way and its words stay lit to pick by, in the list and on the page. Done brings the search back where the reader has got to.
  A search of the sūrah or the Quran leaves its two arrows beside the picking bar; there they go from page to page, since everything found on
  the page in front is already there to be tapped. A finger on the page puts the search's keyboard away, and a tap on the āyah the
  search has just lit keeps its light (`SurahPageReader.applySelecting`, `goToMatchingPage`, `MushafPageContent.onTouch`).
- **Coming back is not a new visit.** iOS closes an app in the background when it needs the room. Opened again within four hours,
  the app is on the tab it was left on (`TabReturn`), whether iOS closed the whole app or only its window (no launch screen then); after that on the one chosen in Open the App On. A link and a tapped
  notification go where they point either way.

- **A letter typed on another seat is the same letter.** A hamza is one letter however it is written (أ إ آ ؤ ئ ء, or floating as
  the mushaf has it), and a last ي may stand for ى. `SpelledOtherwise` is that rule, tried when the letters as typed find nothing,
  by the whole Quran, the surah and the page alike, so the three counts agree and the word is lit in every riwayah (Abu,
  2027-01-01: "ويسئلونك ... doesn't highlight on other qiraat"). Exact Letters still means the letters typed.
- **A mark typed on a letter is a question about that letter.** Typing انْ لا asks for a nūn with a sukūn, so ٱلۡقُرۡءَانِ لَا, whose nūn
  has a kasrah, is not an answer and is left out of the results, the counts and the painting (`TashkeelRank.verdict`). A letter the
  mushaf writes bare counts as having a sukūn (أَن لَّا), since that is how it writes one that runs into the next letter. Letters with no mark
  typed on them ask nothing. Where no place in the Quran has the marks as typed, they are ignored and the letters alone are
  looked for: a slip of a vowel must never end in "no results". One rule for the page, the surah, the whole Quran and the
  painter, and it is asked of the whole Quran, so the three counts agree. Exact Letters has its own, stricter rule.

## 31. Words in a widget (2027-01-01)

A widget is a fixed card: it cannot scroll, and nobody can hold it closer. Abu, 2027-01-01: "make all widget texts
good."

- **Never gray while it loads.** From the moment a widget is added, or the app updated, until its first timeline is
  ready, the system draws the provider's `placeholder` with every word and picture turned into a gray block. The shared
  background takes that off (`unredacted` in `widgetContainerBackground`, `PrayerSkyChrome` and the Watch's
  `ComplicationChrome`), so the stand-in is seen as it is. It therefore has to be **true**: a provider's `placeholder`
  is the reader's own entry (their city's times, their last ayah), and the sample is only for the widget gallery. A new
  provider does the same.
- **Words that stand as equals are one size** (`WidgetShrinkTogether`): the rows of a day's list step down together.
  Where a traveler's combined name ("Maghrib/Isha") fits at no size that can be read, each name stands over its time
  (`PrayerStackedRow`), in Prayer List, Current Prayer and Prayer Split alike.
- **A time is never cut.** "Next: Maghrib/Isha at 12:..." drops its symbol, then its "at", then takes a second line.
- **Headings keep their height** (`fixedSize(horizontal: false, vertical: true)`), and the drawing beside them gives way
  (`layoutPriority(-1)` on a solar arc). A line that may shrink is the one a full stack squeezes: the prayer's name was
  set at 11 points where it asked for 17.
- **The Arabic and its whole meaning, if any size allows it** (`WidgetArabicThatFits`): the Arabic steps down a little
  before the meaning is cut. A meaning is in the color of reading, a reference or a source in `.secondary`, and nothing
  that has to be read is in `tertiaryLabel` (about 2 to 1 on the card).
- **One title line for every Quran, hadith and daily widget** (`QuranWidgetTitle`): one line, in the accent, in
  ordinary capitals.
- **Words stop growing where the card is full**: `xLarge` for the prayer widgets, `large` for the Quran, hadith and
  daily ones, where one point more cut the end of the meaning (`widgetContainerBackground`). A new widget gets it there.
- To see them all at once, in dark, light, over the sky and at any text size: the widget gallery (`-widgetGallery`), or
  the drawing tool described in the memory note `adhan-widgets`.

## 32. A page of study cards: the word card's Grammar page (2027-01-01)

Abu: "Order it in most important and most relevant to least relevant like I like the word breakdown and analysis also make
it all look pretty".

- **The order is by how much a card helps**, never by when it was built: what the word is (Word Breakdown, Analysis), why
  it ends so, how it is read, then other words. The list is in `Docs/Product/Quran Words Design.md`.
- **Past about four cards, group them.** A group has a title in title-style capitals (`StudyGroupTitle`, `.title3` bold), a
  level above the cards' own small ones. The first group needs none. No title stands without a card under it.
- **One card a page may be the lead** (`StudyCard(isLead: true)`): the one that answers the page's question, on a light
  wash of the accent. Why It Ends This Way is the only one.
- **A wash of the accent means "this word"**: the part that is lit, the word's own row, the lead card. A line of Arabic
  shown as an example stands in the middle of a gray band (`studySpecimen`), its word in the accent.
- **Every line of a card starts at one edge.** A lit row reaches past its words (`endingRowGround`); its words do not move
  in. What a fact means runs under its name, from the leading edge, not under its value.
- **A value starts with a capital** (Past tense, Active), as on the chips at the top of the card.
