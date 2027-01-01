# Motto Redesign Handoff

Written 2026-12-25, brought up to date 2026-12-30, for the chat that takes the redesign over. It says what Abu wants, what is done, what is next, and what to watch out for. Everything listed as done is in the commit "Version 4.7.0 - Save 6" (2026-12-26), except the Settings home and Appearance (2026-12-28, not committed yet).

## In one minute

- **The goal.** Simple Mode is gone (2026-12-30). Every screen follows Abu's motto by itself instead: simple on top, powerful underneath. One screen at a time.
- **Done:** Multicolor as the default accent, the Adhan tab, the Quran tab, both Quran readers, the Hadith tab with its book and chapter pages, the hadith card, the summary on both tabs, the Islam tab with every page in it, and the Settings home with Appearance.
- **Next:** sheets and menus. The welcome was redone on 2026-12-29 and no longer asks Simple or Full.

## Read first

1. The motto, in Abu's own `~/.claude/CLAUDE.md` ("Design motto for every app").
2. [Motto Redesign Research](Motto%20Redesign%20Research.md): the brief in Abu's words, each finished screen and why it looks the way it does, the decisions not to undo, the proposed rules, and every color number.
3. [Motto Redesign Screen Inventories](Motto%20Redesign%20Screen%20Inventories.md): every element of each screen. It is from 2026-12-22, so check it against the code.
4. [Design Grammar](../Engineering/Design%20Grammar.md): section 3b (what the finished tabs share), 9 and 9j (resource pages), 16 (menus).
5. The memory note `motto-redesign-no-simple-mode-2026-12-22`: Abu's reactions, round by round, and the traps.

## What is done

| Screen | What it became | Abu's last word on it |
|---|---|---|
| Accent color | Multicolor by default: Adhan gold, Quran green, Hadith blue, Islam red (since 2026-12-26) | "by default make the app multicolor" |
| Adhan tab | The calm layout | "let's do multi color. Okay next" |
| Quran tab | Version B, with the sort as a pill beside SURAHS | "Up to u", then kept Last Listened |
| Both Quran readers | One look: search, page, juz and play at the bottom, the Legend and gear on top | "Yes remove collapsed mode" |
| Hadith tab, book, chapter | The Quran tab's form | "I don't like u getting rid of chapters and Hadiths numbers", so they are back |
| Hadith card | One line of facts, the rest behind a door; One-Line Chains is a setting | "Maybe do B but have a setting for A" |
| Summary, both tabs | One row shape: tap opens, ▶ plays, a hold has the rest | "Start from scratch", then no further comment |
| Hadith names | Marked, and spelled one way in every book | "Yes" |
| Islam tab and every page in it | Red, one top bar, one bottom bar, sort pills, one grid choice | Not seen yet |
| Settings home and Appearance | Neutral bar, no SETTINGS header, THE APP card; THEME, COLORS, then the doors | Not seen yet |

The names and marks have their own document: [Transliteration Handoff](Transliteration%20Handoff.md).

## Landed on the evening of 2026-12-25

- **The surah's menu** ends with Favorite Surah, then Test Mode under it. It said "Favorite".
- **The chapter pinned under a hadith reader's title** opens Choose Chapter.
- **Show Riwayah / Qiraah** has the Off and On picture in Quran Settings (it was Comparison Mode's until 2026-12-29): with it on, the reader's bar shows the qiraah on Hafs too.
- **The launch screen** is yellow and green in Multicolor, on every tab.
- **The title's background** is the color of the round buttons beside it (`barTitleGlass()`), in every theme.

**Settled the same night.** Search, the page and the juz stay where they are in both Quran readers ("lowkey list and page today look good"): do not build the search move. The list and pages button went in beside Settings. The hadith chapter's pinned header was redrawn (Design Grammar 4a). The green words on the blue Hadith tab are fixed: until then no color had ever been told which tab it stood in.

## Waiting for Abu's word

The qiraah picker is answered: "I thought I told u to add a custom qiraah picker instead of just a menu" (2026-12-29). It is one card, `QiraahPickerCard`, behind all seven copies of `ArabicTextRiwayahPicker` and the Legend's own.

Each was tried on real screens. The pictures and the reasons are in the Research file, "Search, titles and rows, tried on real screens". Build none of it before they answer.

| Question | Claude's recommendation |
|---|---|
| Title in the middle or on the left | Leave it: left in the Quran readers, middle in Hadith |
| Pages in the title | Not in the title. The first page and the count go inside its menu |
| Bring collapsed mode back | No |
| Prettier surah, book and chapter rows | Version A, the mushaf's eight-pointed star around the number |

## The Islam tab, done on 2026-12-26

Abu asked for it in one message ("get started on and finish Al Islam Islamic resources") and for "consistency everywhere whether top bar bottom bar everywhere articles foundations courses practices". The rules are in Design Grammar 3b, 5, 9d and 9j.

- **Red.** "Make Islam tab red?" Yes: a deep crimson (215, 38, 61), so the four tabs have four colors (Islam and the Quran were the same green). Its chip in Settings, its tips and its tutorial are red too. Yellow into green is now the whole app's pair, for About You, the launch cover and the glow.
- **One top bar** on every page: back, title, the page's own button if it has one, and the gear always in the corner.
- **One bottom bar** on every page: search in the middle and Share beside it, on the practices and Quran Words too. Previous and Next are at its two ends, on lessons as on letters.
- **Sort is a pill beside the title**, as on the Quran tab: the letters (Alphabetical, Similar Shapes, by tajweed) and the 99 Names (By Number, Alphabetical, By Theme).
- **One grid or list choice for the tab**, in its ⋯ menu. The Alphabet, the 99 Names, Dua and Hisn al-Muslim follow it. In the same way the hadith chapters follow the books.
- **Calmer root:** neutral ⋯ and gear, no counts on the subject headers, a star only on a favorite.
- **The Quran readers' three buttons share one glass** ("put all three together"), as one toolbar item so the surah's name keeps its room.

Kept as decided earlier: TODAY in one compact row, resources by subject in rows of three, the short ⋯ menu, and Tutorial, About and Need a Hand? first among the capsules.

## The Quran, second look, done on 2026-12-29

Thirteen notes from Abu after using the redesigned Quran. The rules are in the [Design Grammar](../Engineering/Design%20Grammar.md), sections 9d and 19.

- **The book beside Settings is Reading Options**: List, Pages, Printed PDF, text sizes, language, lighting and background. A hold switches the list and the pages. The surah's name no longer holds any of it.
- **The progress bar is back** under the title of the list, the pages and a hadith chapter, and is new in articles and lessons.
- **The Quran tab's ⋯**: help first, then Random Surah and Random Ayah, then how the tab looks. Today is gone. Switching to the pages there no longer asks, and the pages are made ready ahead of the tap.
- **Khatm is redrawn** in the list, the tiles, by juz, on its card, on its details page and inside a surah.
- **Juz lists**: each juz's first and last ayah in words, a popover for its info, and juz 2 and 5 are never empty in Simple Juz.
- **An ayah's ▶** has Play From Ayah as a menu and Play This, By Word and Range at the bottom. The hold sheet has Word by Word after Play From, and its topics as a chart.
- **Tried and turned down before, so do not bring back**: a button that only switches list and pages, Today in the ⋯ menu, a question before switching, a ring in place of the progress bar.

**The same evening, ten more notes** (Design Grammar 20 to 22, and the footnotes in 12):

- **Footnotes**: a chip with how many, a quiet panel, and a tap on a raised number opens that one note.
- **Rows that open in a list**, on every tab, unroll in one motion (`.opensBelow`, `.opensBeside`).
- **Planner**: surahs are chosen juz by juz. Each day is a list of what to read, checked off by surah, page or juz; the daily reminder names it, and the Quran tab's summary carries it (Design Grammar section 21).
- **Pages**: a surah begins in one round box with the printed mushaf's carved ends, its number, its name and the basmalah on one row (Abu, 2027-01-01: "a fancier version but horizontal"), and the letters are larger. The earlier looks are out of the code.
- **Smaller**: Choose Surah has no sort bar, Surah Info's ▶ offers only that surah, every ayah of a repeated phrase is colored, a topic filed under several names is shown once, and a typed hamza lights only the words that have it.

## The whole-app look, 2026-12-29

Abu: "Look at all old and legacy stuff we have in the app", "make sure no alerts", "check all confirmation dialogs maybe some of them should be popovers", "update credits view make it split up". The rules are in the [Design Grammar](../Engineering/Design%20Grammar.md), section 26.

- **Credits** is a first page of doors and one short page per part.
- **No alert is left**, on any device. Dialogs that only explained became a card or a notice; "Are you sure?", Yes and No are gone.
- **Copy, Remove, Delete and the arrow out** look and read the same everywhere.
- **English counts read the right way round again**: 55 lines ("25 matches found", "3 days ago") began with an invisible right-to-left mark and were drawn back to front. The catalog's save takes such a mark off, and `EnglishDirectionTests` fails if one returns.
- **The two range sheets** wear the plain uppercase headers every other sheet has.
- **The ranked list, built 2026-12-30** (Abu: "Yes", then "we can't make traveling mode a popover by the way with buttons?"): the traveling question is a card at the city (Design Grammar 26), a tip is one sentence with Show More, the Tasbih Counter's panel is a slim bar once the list is scrolled, and Your Progress keeps the prayer streak in the Prayer card and names the activity streak.
- **Questions that looked like alerts, 2026-12-30** (Abu: "when I remove a bookmark it seems like there is an alert"): they did, on iOS 26 and later. Every question now names its place (`LastTouch`, `questionDialog`).
- **Left as a dialog on purpose**: a recitation that will not play. CarPlay and Siri read the same flag (`showInternetAlert`), so it has to change in all three at once.

## Simple Mode, deleted on 2026-12-30

Abu: "Get rid of simple mode now?" The switch, its page, its 31 trims, their check and their tests are gone. What was left of its file is `iPhone/Helpers/UI/TabDoors.swift` (the ⋯ menu and the capsules). The four Simple Mode documents in this folder are history.

Nothing was dropped, and nothing changed for anyone who had it off. What became of each trim, for those who had it on:

| Trim | Now |
|---|---|
| needAHand | Shown. Need a Hand? is a capsule until it is opened once, then a line in the ⋯ menu |
| sectionCounts | Shown: Abu asked for the numbers back |
| sectionSearch, sectionShuffles | Shown beside their titles, on the pages that have them |
| outlineStar | Shown on the tiles where a tap on it makes a favorite |
| heroStats | Shown on the resource pages' first card |
| quickSearchHelp | Shown while the search is empty; it folds, and its trash puts it away for good |
| optionalTimes | Shown beside Rakaah Guide under the prayer times |
| atAGlance | A switch, On the Adhan Tab. **Stays off** for them |
| prayerTracker | Shown once a prayer or a fast is marked, as for everyone; the same switch puts it away |
| qadaRow | Shown in the tracker, so it too waits for the first mark |
| travelFooter | Shown while traveling: View Full Prayers |
| calendarFootStepper | Shown: the year can be changed at the end of the list too |
| lastListenedTiles | Shown: Abu asked for Last Listened back |
| juzRail | Shown; Quran Settings has its switch |
| legendPill | Shown always |
| findWholeQuran | Shown: a search in a surah can look in the whole Quran |
| playRandomAyah, playOtherOptions | In the play button's menu, one level down |
| hadithNarrators | A capsule |
| hadithGrades | A switch, On the Hadith Tab. **Stays off** for them, with The Shelf |
| bookStats, chapterStats | Shown: "I don't like u getting rid of chapters and Hadiths numbers" |
| foldedGroups | Tools and Ask AI stand on the Islam tab; the More Resources page is gone |
| prophetQuote, appsSection | Shown at the foot of the Islam tab |
| cardTodayPills, dailyHubShuffles | Shown on the daily cards and the Today page |
| spotlightCards, pageTipsRows, pageHelpDoors | Shown on the Tips & Tricks page and at the foot of the settings pages |

An app that still has the key loses it at its first launch (`Settings.retireSimpleMode`), which writes the three "stays off" choices where the reader had made none.

## Six notes, 2026-12-30

- **One look for a button in a card**: `.cardButton` (Design Grammar 4). Change Home City and View Full Prayers were two different buttons; about thirty files now share one.
- **View Full Prayer Tracker** is the name of the row that said History & Insights.
- **The Arabic Alphabet** has one sort pill and one card with one row of chips. **The 99 Names** keep their sort while searching, and their themes in every order. The AI matches, which a search opens on, have a sort of their own: Best Match first, then By Number and Alphabetical.
- **The Tasbih Counter's black box** is gone (Design Grammar 24). The Select Ayahs bar and the three hadith searches were filmed too, and draw none.
- **A sheet's bottom bar stands on the sheet's own ground** (Design Grammar 4): on a half-height sheet the search field sat in a band of whatever was behind the sheet.

- **Tested on the build of 23:30**: all 17 tap tests of the round pass. Four unit tests failed, each in work other chats had in progress (page 602's closing line and its highlight, the count of articles, two bare symbols), and each chat was told. The count of articles and the two symbols were put right the same night; page 602 is still open.

## Next

Sheets and menus, split between two chats since 2026-12-30 so nothing is done twice:

| Chat | Its part |
|---|---|
| This one | The Adhan tab, the Islam tab, Settings, and what the tabs share (the summary, the player, tips, tutorials) |
| Quran tab, readers and ayah menu | The Quran tab, both readers, the ayah and surah sheets, Reading Options, the Hadith tab's menus and sheets |
| Qiraat and Surah Info | The word card and the qiraat sheets |
| Toolbars and Share | Share |

Done in this chat's part on 2026-12-31:

- **The three apps** (Abu: "the learn more about the 3 apps both the sheet itself and the section look so chopped let's make it pretty please"): the section is the list's own card with three upright icons, each with what it is for, and Learn More opens a page about the apps (`FamilyAppsSheet`, IslamView.swift): a row each, a table of what each one has, what all three promise. It was the welcome's first page. Six of its lines wait for the translation round: "Al-Islamic Apps", "WHAT EACH ONE HAS", "ALL THREE ARE" and the three descriptions.
- **Sheets to read open at full height** (Design Grammar 6): thirteen places, the list is there. Prayer Calculation, Traveling Mode's own page, Weather, the language list, Attach, the search filters and Ask AI still open at half on purpose.
- **Menus** (Design Grammar 16) of the Adhan tab, the Islam tab and Settings, all read, these changed: a calendar event (five Copy lines are two rows), a resource (Favorite beside Share), a quote in an article (Copy beside Share, then study, then Play), a dua found by search and every dua's Copy (two and two, with All), a Qada row (Made Up 2 beside 5), a wallpaper, a masjid, the Gregorian date (as the Hijri one above it), the compass row's coordinates, an article found by search, Leave a Review (it copied an address only the App Store app opens). The ⋯ menus were right already.
- **A badge's sheet** scrolls and grows: at the largest text sizes its date was cut.
- The test is `testHoldMenusAreRowsAndTheTourShowsItsWords` (MottoUITests).
- Full build of 2026-12-31, 18:04: 10 of 10 tap tests, and 2,400 unit tests with one failure (the three-apps sheet was not named in the bar rule's list of sheets), put right and passing since. The two page 602 tests pass again.

That is this chat's whole share of the sheets and menus. Left, with "Arabic letters": the vowel mark's and shaddah's sheets open at half (`ArabicLetterViews.swift`).

## How Abu likes this done

- **Show, do not describe.** Real screenshots, labelled, side by side, with one recommendation. "Up to u" means decide, and say what was decided.
- **Calming a screen never means losing something they use.** Counts, Previous and Next, colored dividers, Last Listened and the ▶ on each ayah were each removed and each asked for back. Move things one level down instead.
- **Few buttons on a row.** Three designs with Open, Play and More buttons on the summary failed. A row has one obvious tap.
- **The same thing looks the same everywhere.** Quran and Hadith are compared with each other constantly; the Islam tab will be too.
- **Search stays easy to reach, at the bottom.**
- Read the comment beside a thing in the code before moving it. Abu's reasons are often quoted there.

## Tools

Kept in `~/.claude/al-islam-motto/`, outside the project:

- `rig.sh <workdir> snap | build | test <name> <tests> | install | release` builds from a copy of the project, so another chat's half-finished edit cannot break a run. `<workdir>` is a folder in the chat's own scratchpad.
- `shot.sh <file.png> <seconds> <launch arguments>` takes one picture and a small copy to look at. For the Islam tab: `shot.sh islam.png 14 -launchTabIslam`.
- `side-by-side.py <out.png> <height> "Label::path" ...` puts pictures next to each other with labels.

The simulator used so far is iPhone 17 Pro (Claude About Page), already slim. After a change, run the unit tests and the tap tests in `UITests/MottoUITests.swift`. The full unit run was 2,022 tests in about 13 minutes on 2026-12-25.

## Loose ends

- **The working tree holds other chats' work.** Do not discard, stage or tidy files you did not change.
- **Translations are behind.** 29 lines of What's New for 4.7.0, from several chats, are not in the catalog yet, and neither are some English lines from the readers and tutorials. They wait for a translation round before release. Only one chat may save `Localizable.xcstrings` at a time.
- **Not looked at by this chat:** the finished screens on iPad or a real phone, and the latest hadith names in light mode.
- **The sibling apps** (Al-Adhan, Al-Quran) have none of this. See the [Sibling Sync Guide](../Engineering/Sibling%20Sync%20Guide.md).
- **Two bugs were seen and not fixed here.** Check whether they still happen: green accent text on the Hadith tab after opening the app cold from a hadith link, and a crash reading the word by word JSON.
- **Another chat is changing the hadith search text** (evening of 2026-12-25): "Quranic orthography for font compatibility" is fixing Arabic searches like رضي الله inside every hadith book. Ask it before writing any `.hpk` file, `HadithFold.swift`, the search vocabulary or `hadith-all.svec`.
- **Older hadith data.** The books as they were before the names were unified are in `~/.claude/al-islam-translit/before_names/`. Git does not have that stage.

## Rules that catch people out

- Commit or push only when Abu asks for it in that same message, and only after repeating back exactly what will happen and getting a yes.
- Every change a person can see gets its line in `iPhone/WhatsNewNotes.swift`, under 4.7.0, in the same round. Extend a line rather than adding a second one.
- No em dashes anywhere.
- `-displayQiraah` saves the riwayah. Put Hafs back with `-displayQiraah ""`, or the revision plan tests fail.
- Tap tests must match words with `[cd]`, because the labels carry marks (ā, ṣ, ʿ).
- A new Swift file needs its entries in `project.pbxproj` by hand; the project does not sync folders.

## To start the next chat

Paste this:

> Read Docs/Product/Motto Redesign Handoff.md and the files it lists under "Read first". Then start on the sheets and menus: list them, take before pictures, and show me real screens with your recommendation. Don't commit anything.
