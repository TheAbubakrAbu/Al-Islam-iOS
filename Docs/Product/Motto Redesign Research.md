# Motto Redesign Research

**Taking the redesign over? Start with the [Motto Redesign Handoff](Motto%20Redesign%20Handoff.md): what is done, what is next and what is still open.**

Started as research, 2026-12-22. Now real in the app: Multicolor (the default accent), the calm Adhan, Quran and Hadith tabs, both Quran readers, the hadith card and the summary (see What is built). This file also records the brainstorm in two rounds, so that any later session can pick the redesign up where it stopped. The element-by-element inventory of each screen is in [Motto Redesign Screen Inventories](Motto%20Redesign%20Screen%20Inventories.md).

## The brief

Abu, 2026-12-22:

> Make simple mode look better. How we do this is by getting rid of simple mode. Look at the motto I sent u. That's what I want to focus on. That's what I want. So use the Apple skill and think about this smart. I want to redesign the whole app starting one screen at a time. I don't want confusion. I don't want overwhelming. I want my motto. Everywhere.

> Experiment with using multi color by default with no accent color each tab is different and has different things and isn't bound to one accent color but not just that each tab has its own though each tab should have its own main but rather even inside use different make it look nice and unique and distinct. But then u can change that to have one main color as ur accent color

> Explore optimizing iPhone app using Apple skill

> Don't work yet I want a huge brainstorming

Later the same day: "Can we make Islam gold and green or nah? Would that not work?" and "Okay do some more research keep going".

The motto: simple, straightforward, easy, clear, beautiful and pretty; following Apple's Human Interface Guidelines; standardized and consistent. And at the same time: lots of features and deep customization, all of it secondary.

## Where it stands

- Two research rounds were given on 2026-12-22.
- Abu approved the pilot the same day ("Okay sure let's do it do whatever u think is best"), then picked: "And about? Sorry and sure let's do multi color. Okay next". So Multicolor and the calm Adhan tab are the app, their switches are gone, About is back up front, and the Quran tab is the next screen.
- Every other proposal below is Claude's, not Abu's decision.
- Simple Mode still exists in the app. Do not extend it or add trims to it.
- He left the Quran tab's A or B to Claude ("I don't know A or B?? Up to u"), with two notes: the sort's Ascending and Descending have to be seen, and Last Listened Surah and Ayah have to stay. B is the tab, with both (see The calm Quran tab).
- The two Quran readers are built (2026-12-23), after a trial of two versions and then his own mix of three more options (see The calm readers).
- The calm Hadith tab is built (2026-12-24): the Quran tab's form, which he had already approved, so it was not proposed again.
- The hadith card is built (2026-12-24): B, with A as a setting (see The hadith card). The summary on both tabs was started over the same day.
- The Islam tab and every page in it are built (2026-12-26), in red: see The Islam tab.
- The Settings home and Appearance are built (2026-12-28): see The Settings home and Appearance.
- Next: sheets and menus.

## What is built

All uncommitted on 2026-12-22.

**Multicolor** is an accent like the others (`AccentColor.multicolor`), the default for anyone who never chose one, and the first row over the swatches in Settings › Appearance. It is one dynamic color that answers with the tab it is drawn in: `AccentPlace`, carried by the environment and by a UIKit trait, both set once per tab root in iPhone/Al-IslamApp.swift. So nothing that reads the accent had to change.

- Adhan gold, Quran green, Hadith blue, Islam red, Settings the app's green. (Islam was green with a gold and green icon and glow until 2026-12-26.)
- A sheet, an alert or a picture drawn off screen sits outside every tab's traits. It wears the tab the reader is on (`AccentPlace.current`).
- Below iOS 17 it is not offered. The widgets and the watch wear the app's green under it, and CarPlay too.
- Colors inside a tab: `adhanInk` for the Adhan tab and for the kinds of door, `quietInk` for help and resources on every tab.

**The calm Adhan tab** is the layout described under The calm layout, for everyone, with three changes made when it became real: About leads with Tutorial and Need a Hand? again (the app-wide order in `TabCapsuleRow.allDoors`); a calendar button beside PRAYER TIMES brings the day stepper back when it is wanted; and the tracker waits for the first marked prayer (`TabSection.waitsForUse`).

## The calm Quran tab

Built 2026-12-22, for everyone, after a trial of two versions beside the old tab. The trial's switch is gone.

- **The summary** goes from what he comes back for to what is new: Continue Reading (green), Last Listened Surah with its play button and Last Listened Ayah (both the History door's night blue), then the Ayah of the Day (gold) with its verse. The first trial left the two Last Listened lines out; he noticed the same day ("where is last listened Surah and ayah"), so they stay.
- **The sort** is a pill beside SURAHS. It wears the usual two sort arrows with the one in use lit, and its menu holds the order and the twelve sorts. The bottom of the tab is search and play alone, so a third row of surahs shows. This undoes his 2026-12-13 "just keep it at the bottom", with his leave. Choose Surah keeps its row at the bottom.
- **Fewer marks**: a star only on a favorite surah (the hold menu adds one), no count and no shuffle beside SURAHS, no + at the end of a summary line. What the + unfolded is the History door's page. Random Surah and Today are in the ⋯ menu.
- **Color**: the ⋯, the gear and the juz numbers are neutral. The doors wear the Adhan tab's colors by kind: Stats gold, History night blue, Topics green, Planner coral.

**A tap on a summary line gives it the focus** (2026-12-23), in the Quran and the Hadith tab: its text opens under it, with ▶ and ⋯ at the end of the line, and a second tap opens it ("have that take focus not open it then have an open button and a play and ellipses button"). The first build had them as wide buttons ("wayyy too big"); the second had them as the small pills of the section headers, which still took a row ("take up so much space maybe we should get rid of it", 2026-12-24). Now they are the two circles of an ayah's card, on the line itself, and Open leads the ⋯ menu. The Hadith tab's + and Today pill went with it (Today is in its ⋯ menu); its outline stars and counts followed on 2026-12-24 (see The calm Hadith tab).

## The calm Hadith tab

Built 2026-12-24 ("Okay when done let's move on to Hadith"). It is the calm Quran tab with books in it, so nothing here is a new idea:

- **The books**: a star only on a favorite, and a tile says how many chapters, how many hadiths, and when. The chapters left the tile for a day and he wanted them back. A group's header is its name alone.
- **Random Hadith** joined Today in the ⋯ menu, as Random Surah did. It replaces the shuffle on each group's header, which opened a random book.
- **The book's page**: CHAPTERS carries its counts. They went for a day and he asked for them back ("I don't like u getting rid of chapters and Hadiths numbers").
- **A chapter** opens on its first hadith. The Previous and Next pair is over the first one and under the last one ("as well as previous and next chapter"), as in the surah reader.
- **Color**: the ⋯, the gear and the list button are neutral, as on the Quran tab, and so is the ⋯ of a hadith and of an ayah a search found.
- **The chapter's title** makes room as the surah's does: a long book's name (the Forty of Imam an-Nawawi) ran under the gear.

- **Choose Chapter** shows tiles when the book's page does, with the open chapter ringed.

## The hadith card

Built 2026-12-24. Two layouts were shown; he said "Maybe do B but have a setting for A".

Before, up to seven chips stood in two or three rows, then each chain in full, before the hadith's own words. Now:

- **One line of facts**: the grade in its color, Agreed upon (or Qudsi) where it is true, and at the end "24 chains · 7 books ›".
- **That door opens a sheet** (`HadithFactsSheet`) with every fact the chips said, each with what it means in plain words, and each opening the explanation the chip opened. The Tree of Narrators is in it.
- **The chains stay whole.** That is B, and the default.
- **A is a setting**: One-Line Chains, in Hadith Settings (`hadithChainOneLine`). Each chain is then one line and a tap opens it.

## Your Summary, started over

2026-12-24, "Your summary for Quran and Hadith needs to be reworked the play and open buttons it's just all horrible. Start from scratch." Three builds of buttons had failed the same way: a row that needed a first tap to show its buttons, and buttons that took more room than the text. The new one has a single rule: tap opens, ▶ plays, hold has the rest. The rules are in the Design Grammar, 3b.

## The Islam tab

Built 2026-12-26, for everyone. What it holds is in the [Handoff](Motto%20Redesign%20Handoff.md) and its rules are in Design Grammar 3b, 5, 9d and 9j. Why red, and which red:

- Until then the Quran and the Islam tab had the same green, so only the icon told them apart.
- Red also means "delete" and "wrong". The system red (255, 59, 48) would be the same color as both, and to the worst-off color-blind reader it sits 6.8 from the Quran's green. The crimson (215, 38, 61) sits 14.5 away, and white on it reads at 4.96 to 1 (system red: 3.55). A deeper red (193, 18, 31) scores higher on both, but is dimmer on a black page (3.4 to 1, against 4.2).
- Quiz answers were pale tiles in the accent. On red they looked wrong before they were tapped, so an answer is gray until it is settled.

**One glass for the reader's three buttons costs room** unless they are one toolbar item: three items in a shared glass measured 165 pt across, three separate glasses 157 pt.

## The Settings home and Appearance

Built 2026-12-28, for everyone. The home had been redone on 2026-12-13 (Abu: "I like A"), so this was a tidying, not a new design. What was wrong, and what it became:

- **The bar's ⋯ and ⓘ were green**, when the four other tabs' had become neutral. Now all five match.
- **SETTINGS stood under a page titled Settings.** Gone.
- **Notifications was one of five in the tabs' card**, in a red beside Islam's new red (Abu, 2026-12-28: "Make notifications distinct"). It has its own card, the same row as a list and as a grid, and purple: 8.4 from the nearest tab color for the worst-off reader, where the red was 5.7.
- **GENERAL had grown to seven rows**, half of them about the app and not about how it looks. Storage and Open App Settings went to the last card, which is THE APP (it was ABOUT). Open App Settings and Leave a Review say where they lead.
- **Appearance was one long card** under a header that repeated its title, with controls, doors and a five-line hadith in the middle. Now it is THEME, COLORS and a card of doors, and the doors start on the first screen. The hadith on green stays, as the page's last line.
- **The twelve colors took three rows of four**, 100 pt apart, and only the 30 pt dot took a tap. Two rows of six now, each cell 44 pt tall.
- **With a color or a background of your own, nothing on the page said so.** Custom Colors shows On, and THEME's footer says why no theme is ringed.
- **The Al-Islamic Apps card** ran yellow into green, the olive that rule 5 of the Design Grammar forbids. It has the launch cover's two corner lights.

Left alone on purpose: Look and Feel and its More Options (the opening tab lives there at Abu's word, 2026-09-25), and the Simple Mode row, which goes when Simple Mode does.

## The tab bar's colors

2026-12-24, "Glitch where when switching tabs the accent color bleeds half green half blue going from Hadith to Quran". With Multicolor each tab has its own color, but the glass that slides along iOS 26's tab bar draws a second copy of the icons in the one color the bar had, the old tab's, until the page changed. `TabBarPlaces` (Al-IslamApp.swift) tells each button which tab it is, so it answers with its own color in both copies.

## The calm readers

Version B of the trial below went to everyone on 2026-12-23, and Abu changed it twice the same day. What the readers are now:

- **The two readers look the same.** Top: back, the surah, the Legend, the gear, and nothing under them. Bottom: search, the page and the juz (with the qiraah when another one is being read or comparison is on), play. Search opens over the keyboard and takes the bottom row until its ✕.
- **The second change.** He asked for "the old model we had that i liked where search is top right next to settings", the place at the bottom and no banner, with a Reddit screen as the picture, and "a button to switch between the two and I'll test". The switch (`readerSearchOnTop`) lasted a day: on 2026-12-24 he asked for the search button "at the bottom like qiraah", so it changed places with the Legend for good, and the switch went. A book button came back for an hour and left again ("maybe no book and make the buttons separate instead of one").
- **▶ is back on every ayah of the list**, beside its ⋯; a hold on it opens Custom Range.
- **Each place has a small ring** and a pair of small arrows, so it is clear it can be tapped. They wear the tab's color.
- **The play menu** is one flat list. "Other Options" is gone.
- **Folding the page's controls away is gone** (2026-12-24: "Yes remove collapsed mode"). The small arrow over the tab bar made the text about 7% larger and hid search, the Legend and play.
- **The title is always whole** (2026-12-24: "it must always have English transliteration Arabic revelation and #ayahs"). A long name used to lose its meaning, then its Arabic, and the small arrow at its end took room from both ("Get rid of the collapse button at the top"). The arrow is gone, and a long title gets narrower letters, then smaller ones.
- **The list's search is the pages' search** (2026-12-24): the same card over the field, with the filters and Page, Surah, Quran, each with its count. The pages start on Page, the list on Surah. The filter chips and Search the Whole Quran went.
- **The order of revelation** is a number after the city's sign ("#87"), off by default: Show Revelation Number, at the end of the sort menu beside Surahs and in Quran Settings. The reader's title shows it when there is room.
- **How it came about.** He found the round buttons "chopped" (a word under the symbol ran into the circle), page mode "uneven one button on right two in left", and missed the name's meaning, the length and the place. Claude built three options (A, B, C). He asked for "a mix of a and c": C's list with the revelation sign, the book button gone into the title's menu, and the qiraah somewhere better than over the search. Of search at the top he said "it's annoying to go all the way up", so the first build kept it at the bottom.
- **The opening divider is back** (2026-12-24): the colored page and juz line over a surah's first ayah, and the previous and next surah above it. A tap on any divider opens a card with where you are and the page before and after.
- **Both comparison sheets step** to the previous and next ayah at the bottom (2026-12-24).
- **An ayah's menu** had Play This, Range and By Word in one row ("we need play this and custom range at least"). Since 2026-12-25 they are in its ▶ alone, with Play From Ayah open beside them, and the ⋯ has the highlight colors, the note and Study Ayah back: the short ⋯ was "worse than what it was before can we find a good in between".
- **Test Mode** has a line of its own in the surah's menu, in both readers. The first build had it inside Reading Options: "Test mode shouldn't be hidden". Simple Mode no longer hides it either.

**Search, titles and rows, tried on real screens** (2026-12-25. Search is settled: it stays where it is, in Abu's words "lowkey list and page today look good". The rest has not landed)

Abu, the same day: "search at the bottom for list and at the top for page", "Don't do it yet let's think about this", "Hadith has the top floating thing and I want it to match", "I always have qiraah on". The pictures are in `~/Downloads/claude-screenshots/Al-Islam-iOS/reader-and-rows/`.

- **Search.** The list with a search field at the bottom, as every other list has, and a slim strip with the page, juz and qiraah on top, as the hadith chapter's header is. It takes about one line of text. The pages keep the page, juz and qiraah at the bottom and get search on top. Nothing moves when it opens, since the field sits over the keyboard. With three buttons on top the longest names (Al-Mumtahanah) shrink, and the page's own counts get room for "41 of 48 in surah". Moving the Legend to the bottom in its place was tried too, and only makes the Legend the thing that moves between the two readers.
- **Title.** With two buttons on the right, a centered title has about 162 points and most names would shrink. On the left it has about 210. In Hadith the title already fills its bar, so left and middle look the same.
- **Pages in the title.** "48 Pages" fits beside Al-Baqarah. With the first page added, or on a long name, both lines shrink, and three buttons leave no room at all. The page button already says "41 of 48".
- **Qiraah picker.** One card: ten readers with their city, two buttons each, one tap instead of two menus. `ArabicTextRiwayahPicker` is used in seven places, so all seven change together. The page and juz already have a picker of their own (`ReaderJumpWheel`). **Landed 2026-12-29** in all seven (`QiraahPicker.swift`), after Abu asked for it a second time.
- **Collapsed mode** gave the text about 7% more room, hid search, the Legend and play, and caused three bugs where the tab bar stayed hidden.
- **Rows.** Today the number is there twice (a pill, and a small Arabic ring), a surah's row does not say how long it is, and book rows are two or three lines for no reason. Version A puts the number once, in the eight-pointed star, makes the Arabic name larger and gives the facts one line. Version B is a plain number with no shape. A's surah rows are about a fifth taller, so tighten them before landing.
- **Settings that still have no picture:** One-Line Chains, Footnotes, and Tap a Word for Its Meaning.

The rest of this section is the trial Version B came from. "Today" in it means the readers before it, and its room figures are from before the strip.

**Both versions**

- One row of controls at the bottom instead of two. List: Legend, search, play. Pages: Legend, Search, the place (two rings: page of 604, juz of 30), play.
- The controls are gray and the text keeps the color: the book, the gear, the ⋯ on an ayah, the similar ayahs chip, the numbers down the side. Green stays on play, the ayah numbers and the progress bar. With one accent color chosen, everything wears that accent as before.
- The translator's name comes once, at the end of the surah, instead of under every ayah.
- The Global button returns while searching, as "Search the whole Quran". The riwayah picker keeps a small row of its own, only for readings other than Hafs.

**Where they differ**

| | Version A | Version B |
|---|---|---|
| Under the title, list | One line: the city, the place, the star | Nothing. The place takes the line under the name, where "The Cow" was |
| Under the title, pages | The strip "286 Ayahs, 48 Pages" stays | Only on a folded page |
| Play on each ayah | Beside the ⋯ | Inside the ⋯ (Play This Ayah), or a double tap on the text |
| Favorite | The star in the line | In the title's menu; a favorite surah shows a star beside its name |

**Room for the text**, measured on an iPhone 17 Pro as the share of the screen between the top and the bottom controls:

| | Today | A | B |
|---|---|---|---|
| List | 57% | 64% | 69% |
| Pages | 63% | 68% | 69% |

What today's page footer says in words, "Surah page 5 of 48" and "Juz page 6 of 21" with two percentages, becomes the rings in both versions. That and the ▶ on each ayah are the two things he is most likely to miss; the full playback menu is under More Actions.

**Checked** in the simulator: dark and light, one accent color, Arabic, very large text, landscape, Warsh, searching, selecting, playing an ayah, folding. **Not checked**: iPad, a real phone, playing a whole surah (the network this Mac was on blocks mp3quran.net).

**Still to do**: translate the new English lines (What's New, one tip, the Legend tips and two tutorial steps).

## The pilot

Built 2026-12-22 on the Adhan tab, in DEBUG builds. History now: Multicolor and the calm layout were picked, One Gold and Living Sky were dropped, and the switches are gone. Kept for what it taught.

**Checked**: with every switch off, seven screens match the untouched app except for what moves by itself (clouds, the plane, the countdown). A release build succeeds and carries none of the trial. Also looked at: dawn, noon, sunset and night; light mode; Increase Contrast; very large text. Not checked: iPad, right-to-left, the page reader's tab bar.

### The looks

In all three, words stay neutral and only symbols, bars and outlines carry color.

| Look | What wears color | Verdict |
|---|---|---|
| One Gold | Only what is on now: the current prayer, the countdown's bar, the tab icon | The calmest. Least distinct, and gold all night looks out of place against the night sky |
| Multicolor (picked) | Each prayer's symbol wears its own hour (rose, peach, gold, amber, coral, night blue); the calendar is coral, the place green, stats gold; help stays neutral; the tab icon is always gold | The color says something: the row of times reads as a day |
| Living Sky | Everything wears the current hour's color, the tab icon included | Prettiest at dawn and sunset. At noon it is almost One Gold, and the tab icon changing color all day costs it its place |

### The calm layout

A separate switch, so it works with any look. In order: the place, the date and the compass on one row, with the tab's doors right under it in the same card; the countdown; the six times with Optional Times and Rakaah Guide; the tracker once a prayer has been marked; At a Glance behind one row that opens in place.

The doors read Tutorial, Need a Hand?, Stats, Prayer Calendar, Hijri Calendar, Adhan Resources, About. They sat under the times, with help last and off the screen, until Abu tried it (2026-12-22): "I like trial but I feel like the the stats and other stuff should be under qibla and also where is tutorial and need a hand". About moved to the end so the three he named share the line without scrolling, and he asked for it back the same day ("And about?"). Tutorial and Need a Hand? still leave the row once opened, as on every tab, and stay in the ⋯ menu.

- The times start 60% of the way down the screen instead of 67% (54% while the doors sat under them). The doors, the countdown, the times and their two buttons fit the first screen on an iPhone 17 Pro, with At a Glance showing at the edge.
- The day stepper is not on the page until the calendar button beside PRAYER TIMES is tapped.
- The Arabic Hijri date is not on the first layer.
- In flight the tab keeps today's order.

### What building it taught

- **Never wash a card in gold over the sky's navy: it turns olive.** The current prayer and the At a Glance tiles looked muddy until the grounds went clear and only the outline and the symbol kept the color. This holds for every tab with a colored ground.
- **Marks and words need different light mode shades.** Gold dark enough for small text (4.5:1) is brown. A symbol or a bar only needs 3:1, and there it is still gold. With words neutral, marks can use the brighter shade.
- **Lilac did not work for dawn**: too close to the night blue for red-blind readers (1.7). Rose does.
- **A pale night blue did not work on the tab bar**: the selected tab nearly matched its white neighbors.

| Hour | Dark mode, and icon grounds | Light mode marks | Increase Contrast, light |
|---|---|---|---|
| Fajr | 246, 140, 190 | 231, 81, 160 | 170, 6, 109 |
| Shurooq | 255, 180, 124 | 210, 112, 0 | 136, 71, 3 |
| Dhuhr, stats | 250, 191, 46 | 175, 131, 1 | 113, 83, 2 |
| Asr | 255, 163, 58 | 199, 119, 1 | 129, 75, 2 |
| Maghrib, calendar | 255, 128, 98 | 242, 84, 47 | 168, 39, 1 |
| Isha, night | 126, 142, 255 | 111, 125, 255 | 67, 69, 202 |
| Place, tracker | 72, 208, 112 | 4, 159, 71 | 1, 102, 43 |

Light mode marks are 3.45:1 or better on white and 3.09:1 or better on the grouped background. The dark shades are 5.5:1 or better on a row.

### The two tab bar questions, answered

- **A gold and green Islam icon works**, in light and dark, but only drawn into a picture first. Handed the two-color symbol itself, the bar draws it plain white. Only the selected icon can carry it, and the label under it stays one color (green).
- **A tab bar that shrinks while reading works too, and gains nothing yet.** It shrinks on scrolling down and comes back at the top of the page, not on a short scroll up. But the reader's search strip stays at its old height, so the space only becomes an empty band. It is worth doing only if the search strip moves down into the bar's own accessory slot. The page reader was not tested.

### What the pilot leaves out

- Living Sky follows the clock, not a finger dragging the sun.
- The tab goes back to its top when the prayer changes, since it is drawn again. A real version should not.
- Prayer layouts other than Compact Rows and List keep one symbol color.

## Already decided by Abu

These touch the redesign. Ask before undoing any of them. His reasons are often quoted in the code comment beside the thing, so read that comment before proposing to move it.

| Decision | When | Where it is recorded |
|---|---|---|
| The GRADES chart is on the Hadith tab ("that is so sick that should be on the main page") | 2026-12-20 | comment on `HadithGradesChart` in iPhone/Hadith/Views/HadithBookPictures.swift |
| Tutorial and Need a Hand? are both in every tab's ⋯ menu | 2026-12-02 | comment on `TutorialMenuItem` in iPhone/Settings/Pages/TabTutorials.swift |
| Compact Rows is the default prayer layout | 2026-12-14 | comment on `PrayerDisplayMode.standard` in iPhone/Adhan/Prayers/PrayerList.swift |
| At a Glance was redone to be "pretty and simple", one tile per thing | 2026-12-14 | comment in iPhone/Adhan/GlanceCard.swift |
| Stats is a capsule at the top of each tab, under one name | 2026-12-14 and 12-16 | comment on `calendarCapsules` in iPhone/Adhan/AdhanView.swift |
| The Quran sort menu shows all twelve sorts in four named groups | 2026-12-22 | comment on `sortModeMenu` in iPhone/Quran/QuranView.swift |
| The ⋯ menu holds as few options as the tab allows | 2026-11-24 | comment on `islamMoreMenuItems` in iPhone/Islam/IslamView.swift |
| The page reader never hides the shared tab bar | 2026-10-07 | comment above `MushafPagerSizeReader` in iPhone/Quran/Mushaf/MushafReader.swift |
| The hadith card's header pills and chips are recent work of his | 2026-12-20 and 12-21 | memory note exact-letters-graders-dials-2026-12-20 |
| Design options are shown to him as real screenshots, never as descriptions | standing | his working rule |

## Open decisions

1. Settled 2026-12-22: Multicolor, and the calm layout is the Adhan tab. Settled later the same day: the Quran tab is version B.
2. Settled 2026-12-26: red ("Make Islam tab red?"), one color, and gold and green stay with what belongs to the whole app. Before that: its two-color tab icon was built. Abu, 2026-12-22: "Maybe we shouldn't do light/green unless we can make use of both colors better but we can worry about that later". So nothing changes now; when the Islam tab has its turn, either gold and green each get a real job on the page, or the tab is one color.
3. Settled by how it is stored: anyone who never picked an accent moves to Multicolor, and a picked color stays.
4. Five judgment calls on what stays on the first layer: the play button on each ayah, the juz rail, At a Glance, the page reader's meters, the Prophet quote card.
5. One release for everything, or screen by screen with Simple Mode still working on untouched screens meanwhile.
6. Settled 2026-12-22: both. Tutorial, About and Need a Hand? lead the capsule row.
7. Settled 2026-12-24: one line of facts, and the rest behind its door.
8. Whether Proofs takes teal, which is already the Hasan grade's color, or indigo. Found in the last check: see Corrections to round two.

## Corrections to round one

Round two changed five things. Read round one with these in mind.

| Round one said | Now |
|---|---|
| The grades chart is an open judgment call | Settled: Abu put it on the Hadith tab on 12-20, so it stays |
| Hadith: each collection gets a spine color | Withdrawn. 19 books cannot each have a color; color goes by shelf (four) or not at all |
| Islam's color is open: indigo, teal or rose | Gold and green as Islam's frame, with its shelves in the subject colors |
| Tuned shades each need a hand-made light, dark and increased-contrast version | Wrong. `AccentContrast.legibleColor` already builds all four shades of any color |
| Chips with white glyphs should go dark | Only gold needs a dark glyph (1.67 to 1). White on bright green is 2.2 to 1, and the deep green lifts it to 5.0 |

## Corrections to round two

One thing, found in a last check on 2026-12-22 after round two was given. Read round two with it in mind.

| Round two said | Now |
|---|---|
| Proofs takes teal | Teal is already the Hasan grade's color (system teal, in `HadithVerdictTier`). Either the two share it, the way green is already shared by the Quran and the Sahih grade, or Proofs takes indigo: clear of every grade color, but closer to its neighbors (7.4 at worst, against teal's 10.3). The numbers are under Subject colors beside the grade colors. Open decision 8 |

## The proposed rules in one place

**The test every screen has to pass**

1. One job: can the screen's purpose be said in one sentence?
2. First glance: does the first screenful show only what most people came for?
3. Named doors: is everything else behind a door whose name says what is inside?
4. Same parts: is every row, header and control a part used elsewhere?
5. Earned place: can one more thing go?
6. One door: does each place have one visible door on this screen, plus at most one shortcut?

**Four ways to go deeper, each with one job**

- A door (a row or a capsule) opens a place.
- The ⋯ menu changes how this screen is shown.
- A hold acts on one item.
- A fold puts a section away.

**Four fates for each of Simple Mode's 45 trims**

- Door: one level down, for everyone (about 21).
- Earned: appears once it is used and stays until folded (about 10).
- Dropped: gone, because it repeats something (about 8).
- Abu's call (five left).

When the list is empty, the switch, its welcome step and its Settings page are deleted.

**Color**

- Three jobs: place (the tab), kind (areas inside a tab, on chips and symbols), meaning (red, green, orange, tajweed, grades: never themed).
- Words stay neutral.
- One color means one subject everywhere in the app.
- A subject and a grade share a color in one place today: green is the Quran and the Sahih grade. Teal for Proofs would make a second, with Hasan (open decision 8).
- No more than six colors that have to be told apart.
- Gold and green side by side go on fills, with the deep green (0, 129, 47).
- Nothing is shown by color alone.

**The loop for each screen**

1. Audit it with the test and the HIG, starting from its inventory.
2. Give every first-layer element a fate.
3. Build two or three real versions behind a debug switch.
4. Abu picks or mixes from screenshots.
5. Land it with its Design Grammar and What's New lines, and cross off that screen's Simple Mode trims.

**Order**: the rulebook page first, then the Adhan tab as the pilot, the hadith card (the densest unit in the app), the two Quran readers, the Quran tab, the rest of the Hadith tab, the Islam tab, the Settings home and Appearance, sheets and menus, and the welcome. Simple Mode is deleted last.

The three write-ups follow as they were given, with chat-only lines removed.

## Round one: the brainstorm

Nothing in the app changed: this is the brainstorm only. I read Simple Mode's code and catalog, the accent color model, the tab roots, the Design Grammar, today's saved screenshots, and 14 HIG pages. The work is architectural, so it ends in separate designs you approve before anything is built.

### What I heard

- Simple Mode goes. The whole app becomes simple on top and powerful underneath, redone one screen at a time.
- Try Multicolor as the default: each tab has its own main color and different colors inside it. One accent color stays available as a choice.
- Use the HIG to tune the iPhone app.

My assumptions (correct me): nothing is removed, only moved one level down; current users may see things move; "optimizing" means how the app looks and works, not speed, which has its own plan in the Performance Guide.

### The short version

Simple Mode is a second app bolted onto the first, and the motto asks for one app that is calm by default. Multicolor serves the same goal only if each color means something; otherwise it adds noise. Both can be proven on one pilot screen, the Adhan tab.

### 1. Retire Simple Mode by making it unnecessary

**Why a switch can't deliver the motto**
- It asks a brand-new person "Simple or Full?" before they have seen either, with Full preselected, so most people land in the busy version. HIG Onboarding › Additional requests: "Postpone nonessential setup flows or customization steps."
- It forks every screen. Today that is 45 hidden items, about 94 places in code that ask whether Simple is on, about 2,200 lines of tests, and a Settings page that explains where things went.
- HIG Design principles › Agency: "Let them move through your interface and access features without being locked into specific flows or modes."

**The catalog is already the to-do list.** Simple Mode's list in [SimpleTrims.swift](../../iPhone/Settings/Model/SimpleTrims.swift) is a finished audit of what is secondary, with each item's door already named. My first sort of the 45:

| Fate | Meaning | About | Examples |
|---|---|---|---|
| Door | One level down, for everyone | 21 | Need a Hand?, shuffles, Today pills, Optional Times, book stats, Other Options in the play menus |
| Earned | Appears once you use it, stays until you fold it | 10 | Prayer Tracker after you mark a prayer, the Qada row once set up, the Legend when something is colored, the date stepper while another day shows |
| Dropped | Gone, because it duplicates something | 8 | The top Previous/Next pair, count pills, the second year stepper |
| Your call | Real judgment | 6 | The play button on each ayah, the juz rail, At a Glance, the grades chart, the page reader's meters, the Prophet quote card |

When the list reaches zero, the switch, its welcome step and its Settings page are deleted.

**"Earned" as an app-wide rule.** The best idea inside Simple Mode is its second rule: a control shows while it is in use. Generalized, the app starts calm for everyone and grows where you engage. It never guesses: a section appears for a reason you can name ("you marked a prayer"), and it carries the fold and trash controls you already built for tab sections.

**One way to go deeper.** There are about nine ways to show less or more today: Simple Mode, the Advanced switch (one screen left), More Options doors, the ⋯ menus, capsule rows, section folds, the On the X Tab switches, Need a Hand? cards, and the grid and compact switches. That variety is confusing in itself. I'd keep four patterns, each with one job:
- A **door** (row or capsule) opens a place.
- The **⋯ menu** changes how this screen is shown.
- A **hold** acts on one item.
- A **fold** puts a section away; the On the X Tab switches stay in Settings as the full list.

**A test every screen has to pass** (it would open the Design Grammar):
1. One job: can the screen's purpose be said in one sentence?
2. First glance: does the first screenful show only what most people came for?
3. Named doors: is everything else behind a door whose name says what is inside?
4. Same parts: is every row, header and control a part used elsewhere?
5. Earned place: can one more thing go?

HIG Designing for iOS › Best practices: "Help people concentrate on primary tasks and content by limiting the number of onscreen controls while making secondary details and actions discoverable with minimal interaction."

**Each tab's one job**

| Tab | The question it answers | First layer | One level down |
|---|---|---|---|
| Adhan | What is the next prayer, and how long do I have? | Countdown, today's times, Qibla | Rakaah guide, optional times, other days, tracker, At a Glance, layouts |
| Quran | Continue reading, or find a surah | Continue card, surahs, search, play | Sorts, planner, history, topics, stats, Qiraat |
| Hadith | Today's hadith, or open a book | Hadith of the Day, books, search | Grades chart, narrators, encyclopedia, history |
| Islam | Learn, make dua, use a tool | Today, Start Here, four or five named categories | Every resource, inside its category |
| Settings | Change something | Already redone on 12-13 | |

Tap a prayer on the Adhan tab today and one screenful holds seven time tiles, that prayer's panel with three rakah tiles, a hadith, a tracker line, two pills and a date stepper. They are all good features, and most belong one level down.

One trade-off: HIG Settings › Best practices says "Minimize the number of settings you offer", and your motto keeps them all. I'd keep the motto and answer Apple's concern (approachable, findable) with the doors and the settings search you already have.

### 2. Multicolor

**Your instinct matches Apple's text.** The accent is read about 2,000 times, and in today's screenshots it paints nearly everything: icons, section headers, titles, values, switches, chevrons, pills.
- HIG Branding › Best practices: "Apply your app’s accent color judiciously. Using your brand color too broadly can overwhelm your interface and dilute its impact."
- HIG Color › Best practices: "Avoid using the same color to mean different things." Today green means tappable (the Today button), decoration (the YOUR SUMMARY header), a value (Al-Baqarah 2:163), and right or done.

**The exact setting has a precedent.** macOS has an accent choice called Multicolor: each app keeps its own color until the person picks one (HIG Color › App accent colors). So the Appearance picker becomes Multicolor first, as the default, then your twelve colors and Custom. One level down, a door lets you pick each tab's color yourself.

**The catch.** Swapping one green for five colors still paints each tab wall to wall. The win needs both fewer colored things and more kinds of color. I'd give color three jobs:
1. **Place**: the tab's own hue, on the selected tab icon, the one main button, and a glow in the content behind the glass. Branding names "an icon for the selected tab in a tab bar" as a right use.
2. **Kind**: different hues inside a tab, on icon chips and symbols only, the way iOS Settings rows work.
3. **Meaning**: red for wrong or destructive, green for right or done, orange for a warning, plus the tajweed, theme and grade colors. These are never themed and never reused.

Words stay neutral: titles and values use the normal text colors.

**The seed already exists.** Settings, Tips and What's New already give each area a color (Prayer gold, Quran green, Hadith blue, Notifications red, Sky orange). Multicolor means a tab wears everywhere the color it already wears in Settings. The code also still carries a dormant second accent for the Adhan tab.

**Tab colors to react to**

| Tab | Hue | Why |
|---|---|---|
| Adhan | Gold, or the live sky | The sun, and already Prayer's color. Option: it follows the sky you already paint, from dawn rose to night indigo |
| Quran | Green | Already its color, and the brand |
| Hadith | Blue | Already its color, and it stops colliding with the green that means right or done |
| Islam | Open: indigo, teal or rose | Today it borrows gold and green; it needs its own |
| Settings | Graphite | Reads as "not content", like iOS Settings |

There are two ways to render them:
- **Stock iOS colors**: familiar, and the dark and high-contrast versions come free.
- **Tuned "manuscript" shades**: drawn from illuminated mushafs and tile work (gold leaf, malachite, lapis, turquoise). This is the look nobody else has; it costs a light, dark and increased-contrast version of each shade.

**Inside each tab**
- **Adhan**: each prayer wears its time of day, with prayer symbols in their natural colors. HIG SF Symbols › Rendering modes says multicolor applies "intrinsic colors to some symbols to enhance meaning".
- **Quran**: one hue each for read, listen, memorize and plan, on the capsules and summary tiles. The reader's chrome stays plain, because the text carries the tajweed colors.
- **Hadith**: each collection gets a spine color, like books on a shelf.
- **Islam**: each category gets a color, which makes its long grid scannable. It has the most to gain: 741 of the 2,000 accent reads are there.

**Risks**
- **Color blindness**: red with green and blue with orange are the hard pairs (HIG Accessibility › Vision); blue with purple is close too, in my judgment. Tabs and chips always keep their icon and word.
- **Gold as text**: system yellow is 1.5 to 1 on white. Your contrast code already moves any hue to 4.5 to 1, and gold stays on fills.
- **Bars**: over bright content, HIG Tab bars › Best practices says to "prefer a monochromatic appearance for tab bars". So the ⋯ and gear lose their tint.
- **Existing choices**: anyone who picked an accent keeps it.
- **Widgets and the watch**: they need a rule, for example a prayer widget takes Adhan's color.
- **A bonus**: Al-Adhan becomes the gold app and Al-Quran the green one, each matching its tab here.

### 3. Tuning the iPhone app with the HIG

The most promising, from the screenshots and code:
- **The Quran tab's bottom**: the sort row, search with play, and the tab bar make three floating layers. With the Earned rule, the sort row shows only while the sort is off its default.
- **Bars**: HIG Toolbars › Best practices: "Reduce the use of toolbar backgrounds and tinted controls."
- **Help**: there are Need a Hand? cards, 179 tips, tutorials, search help and spotlight cards. A calmer first layer needs less explaining: one Help door per tab, and tips at the moment they apply. HIG Onboarding › Best practices: "Consider providing a collection of context-specific tips instead of a single onboarding flow."
- **Long menus**: the Quran sort offers twelve choices at one level. Three, then More Sorts, is easier.
- **Titles**: "Al-Adhan" and "Al-Quran" are names, not information (HIG Toolbars › Titles: "Don’t title windows with your app name"). The Adhan title could be your city, as Weather does. This is low priority and my judgment.
- **Reach**: each screen's most used action sits in the lower half; rare ones (⋯, gear) can stay on top.

### How I'd run it

Each screen goes through the same loop:
1. Audit it with the test and the HIG.
2. Give every first-layer element a fate.
3. Build two or three real versions behind a debug switch.
4. You pick or mix from screenshots.
5. Land it with its Design Grammar and What's New lines, and cross off that screen's Simple Mode items.

Order: the rulebook page first (the test, the four patterns, the three color jobs), then Adhan as the pilot, the Quran tab, the two readers, Hadith, Islam, Settings home and Appearance, sheets and menus, and the welcome. Simple Mode is deleted last.

### Yours to decide (none needed today)

1. How strong the color is, which is best chosen from real screens.
2. The Islam tab's color, and whether Adhan follows the sky.
3. Whether people still on the default green move to Multicolor, or only new installs.
4. The six judgment calls in the first table.
5. One release for everything, or screen by screen with Simple Mode still working on untouched screens meanwhile.

## Gold and green for the Islam tab

Gold and green works for Islam, and it is already Islam's color in four places. It only works in certain spots, though.

**Why it's the right color**
- The app icon is an orange-gold to green gradient.
- The glow at the top of every screen is yellow and green by default (the Al-Islam Glow setting).
- On the Settings home, Islam Settings and About You already wear a gold-to-green chip, next to Prayer's gold and Quran's green, and it reads as its own thing there.
- Al-Adhan's default accent is yellow and Al-Quran's is green, so Islam wearing both says "the whole".

**Where it works and where it can't**
- **Works** where both colors have room: the glow, hero art, icon chips, one main button.
- **Probably works** on the selected tab icon (moon one color, stars the other), but that is unproven. An Apple engineer confirms a tab bar takes one tint for the selected tab; I found nothing on two colors, so it needs a quick device test.
- **Can't work** on small one-color things: a switch, a chevron, a link, a line of Arabic. A gradient can't tint those, and using one end alone makes Islam look like Adhan or Quran.
- **The fix** is to give each color a job: green does the working parts (Arabic, links, switches, as today) and gold is the ornament (chips, markers, the stars).

**What the numbers say** (distance between the two colors; bigger is easier to tell apart)

| Pair | Typical vision | Protan (red-blind) | Deutan (green-blind) |
|---|---|---|---|
| Gold + today's bright green | 21.6 | 5.2 | 13.3 |
| The same in dark mode | 21.2 | 3.2 | 10.7 |
| Gold + the deep green you already use for light-mode text | 35.2 | 25.3 | 33.2 |

- **Scale**: you couldn't tell the yellow and green highlight washes apart at 3.1, and the October fix moved them to 6.0. So for red-blind readers today's pair nearly collapses into one color.
- **Green end**: running bright gold into the deep green fixes that for everyone, and it is what the icon does (light into dark).
- **Glyphs**: white on gold is 1.67 to 1 and white on bright green is 2.22 to 1; black is 12.6 and 9.5. Today's Prayer and Islam chips use white glyphs, so they should go dark.

**My recommendation:** use gold and green as Islam's frame (glow, tab icon, hero, main button), and give each subject inside the tab its own color. Islam holds everything, so it should be the most colorful tab inside. Today its grid is a wall of identical green chips.

Sources:
- [Apple Developer Forums: tint applies only to the selected tab](https://developer.apple.com/forums/thread/803940)

## Round two: what each screen holds, and what the numbers allow

Round two is in. Five readers went through every tab's first screen, both Quran readers and the three Hadith screens, one element at a time. I checked their main claims against the code and today's screenshots. Nothing in the app changed.

### Three things that change the plan

1. **Most of the clutter is repeats.** On the busiest screens the same place opens two to five ways. One door per place removes controls without removing a feature.
2. **The two busiest spots are the Adhan tab and a single hadith card.**
3. **Only about six colors can be told apart by everyone.** Multicolor needs a small fixed set, each color tied to a subject.

### 1. What each first screen holds today

Counted from the code for a new install with every default, before any menu is opened.

| Screen | Things to tap | Places with more than one way in |
|---|---|---|
| Adhan tab | about 55, in 5 sections | 11 |
| Hadith reading | up to a dozen on every card | 7 |
| Islam tab | about 44, in 8 or 9 sections | few |
| List reader | 24 to 27, and 3 or 4 more per ayah | not counted |
| Quran tab | about 23, plus 114 surahs | 10 |
| Hadith tab | about 24 kinds, plus 19 books | 6 |
| Page reader | about 13 | not counted |

**Adhan tab** (the pilot)
- **Order.** In today's screenshot the date, city, compass and capsules fill the first 22% of the screen, and the countdown starts 38% of the way down. HIG Layout › Visual hierarchy: "Order content by relative importance."
- **At a Glance.** 12 of its 14 tiles open a place that already has a door higher up: the city pill, the compass, the moon, the Stats capsule, the Rakaah Guide pill, the date row and the gear. The values on the tiles are new; the doors are repeats. It is the clearest candidate to move one level down, and still your call.
- **Tracker.** 15 controls show from day one. Simple Mode already keeps it only for people who marked a prayer in the last 14 days; that rule would become everyone's.
- **Qiblah.** The full-screen compass opens by holding the small one, or from two At a Glance tiles. If At a Glance moves down, it needs a plain tap up top.

**Quran tab**
- It is already the closest to the motto: two sections, the surahs, search and play.
- Its repeats are small: a surah can be favorited two ways (four in list mode), the last surah played three ways, and history opens two ways.

**Quran readers**
- **One ayah, ten ways to act on it**: tap, double tap, double tap a word, hold, pinch, swipe either way, the number pill, the play button and the ⋯ button.
- **Three copies of one list.** The ⋯ menu (12 rows), the hold sheet (about 22 controls) and the sheet's own ⋯ menu repeat much of the same list.
- **Simple Mode already holds the fix.** Its short ⋯ menu ends in "More Actions…", which opens the sheet. That becomes everyone's menu.
- **Room for the text.** Estimated from today's screenshots, bars and headers take about 42% of the list reader's height and about 36% of the page reader's. The tab bar alone is 9%.
- **The tab bar has to stay.** [MushafReader.swift](../../iPhone/Quran/Mushaf/MushafReader.swift) records three stuck-bar bugs from hiding it in October. HIG Tab bars › Best practices agrees: "Make sure the tab bar is visible when people navigate to different sections of your app."
- **Apple's answer is a tab bar that shrinks as you scroll**, with the mini player beside it. HIG Tab bars › Phone (iOS): "you can choose to minimize the tab bar and move the accessory inline with it". The app uses neither yet; its bars shrink through its own code.
- **It needs a device test.** A forum post from the iOS 26 betas says it failed inside some navigation stacks, and the page reader turns sideways, so nothing scrolls down there.

**Hadith**
- **The card.** It holds the citation pill, the "3 of 51" pill, up to seven chips, ⋯, two chain cards and the grade line. The chain sheet opens five ways from one card, bookmark five ways, share four.
- **The chips are a week old and yours**, so this is the screen I most want your eye on.
- **The GRADES chart stays.** Stats shows the same chart, but you put it on the tab on 12-20 ("that should be on the main page"). That takes it off my list of six open calls.

**Islam tab**
- **The structure is right**: 31 resources in five even shelves (6, 6, 6, 7, 6) under TODAY, plus Ask AI.
- **What is missing is a way to tell them apart**: grid tiles carry no caption and every chip is the same green.
- **The subjects already cut across tabs**: 18 of the 31 are also listed on another tab's Resources page.

### 2. The same patterns on every tab

- **The frame is already consistent**: ⋯ on the left, the gear on the right, a capsule row, search at the bottom. Keep it.
- **Help leads every capsule row.** Tutorial, About and Need a Hand? come first, so the tab's own doors (calendars, History, Topics, Planner) start at the edge or past it.
- **Help is also in every ⋯ menu**, which you asked for on 12-02. I'd let the tab's doors lead the row and keep help in the menu.
- **One hold, different results.** Holding ⋯ switches grid and list on a tab, but shares on an ayah or hadith. Holding play opens Choose Reciter on the Quran tab, but Play Custom Range in the reader. HIG Gestures › Best practices: "People expect most gestures to work the same regardless of their current context."

### 3. Color: what the numbers allow

- **Six is the ceiling.** Of Apple's 13 system colors, only six stay apart for every kind of color vision at a comfortable distance. At the level of your October highlight fix it is eight in light mode and still six in dark.
- **So color follows the subject.** One color means one subject everywhere in the app. The Settings home already works this way.

| Subject | Color | Islam shelf that wears it |
|---|---|---|
| Prayer and worship | Gold | Worship & Remembrance |
| Quran and Arabic | Green (the deep green on fills) | Arabic & Tajweed |
| Hadith and the Sunnah | Blue | Faith & Knowledge |
| Proofs | Teal | Proofs & Dawah |
| Tools | Gray | Tools |

- **These five hold.** Their weakest pair is 10.3 for every vision type, on the scale where 3.1 was the washes you couldn't tell apart. With today's bright green, gold against green caps the set at 5.2.
- **One idea from round one goes**: a spine color for each hadith collection. There are 19 books, so color goes by shelf (four) or not at all.
- **Where color sits today.** By my rough sort of about 1,940 uses in the phone app, 344 color words and 268 color symbols. Keeping words neutral is the "fewer colored things" half of Multicolor.
- **Cost.** About 59% of those uses read the color straight from settings, so a per-tab color means rerouting them: wide but mechanical.
- **New hues are cheap.** Your contrast code already builds the light, dark and Increase Contrast shade of any color. That corrects my round-one note about hand-made shades.
- **The tab bar.** iOS 26 tints the selected tab only. A two-color icon for Islam is still unproven: the one related report is from iOS 18 and doesn't settle it.
- **A glass bug to watch.** The bar can keep the previous tab's look until you scroll, which matters once tabs differ in color.
- **Adhan and the sky.** Its background changes all day, so any Adhan color has to be checked against the sky at dawn, noon, sunset and night. I have not measured that.
- **A correction on chips.** Gold is the weak one: a white glyph on it is 1.67 to 1, so it needs a dark glyph. White on bright green is 2.2 to 1, the pairing iOS Settings uses itself; the deep green lifts it to 5.0.

### 4. HIG tune-up, measured

- **Small text.** About 104 places set words below 11 points, the iPhone minimum in HIG Typography › Ensuring legibility. Many sit in drawn figures, charts and setting previews, so this rough count needs a look at each.
- **Color alone.** The app answers Reduce Motion, Reduce Transparency and Increase Contrast, but never reads Differentiate Without Color. HIG Accessibility › Vision: "Convey information with more than color alone." It matters more once color carries subjects.
- **Text size.** By the same rough sort, 184 fixed point sizes sit on words. Each screen's redesign should include one pass at the largest text size.

### What I'd change in the plan

- **A sixth test for every screen**: one visible door per place, plus at most one shortcut.
- **Order**: Adhan first as before, then the hadith card moves up because it is the densest, then the Quran readers.
- **The pilot build also answers two tab bar questions**: the two-color icon, and the shrinking tab bar in the readers.
- **Two more calls for your list**: where help lives (capsules, the ⋯ menu, or both), and how much of the hadith card's chip row stays on top.

Sources:
- [Apple Developer Forums: tint applies only to the selected tab](https://developer.apple.com/forums/thread/803940)
- [Apple Developer Forums: palette symbol in a tab label (iOS 18)](https://developer.apple.com/forums/thread/773181)
- [Apple Developer Forums: Liquid Glass tab bar keeps its background until you scroll](https://developer.apple.com/forums/thread/834761)
- [Apple Developer Forums: tab bar minimize not triggering inside a navigation stack (beta 7)](https://developer.apple.com/forums/thread/799604)

## Reference numbers

Everything here was measured or computed on 2026-12-22. Re-measure before relying on a number: the screens change.

### Simple Mode's footprint

- 45 trims in the catalog (`enum SimpleTrim` in iPhone/Settings/Model/SimpleTrims.swift).
- About 94 places in code ask whether Simple is on (`settings.hides(` and `.hiddenInSimple(`).
- About 2,200 lines of tests: UnitTests/SimpleModeTests.swift (363), UITests/SimpleModeUITests.swift (1,733), UnitTests/SimpleTrimCatalogTests.swift (87).
- A welcome step ("Simple or Full?", with Full preselected), a Settings page (`SimpleModeSettingsView`) and a checker script (Scripts/check_simple_trims.py).
- Nine ways to show less or more today: Simple Mode, the Advanced switch (one screen left, prayer calculation), More Options doors, the ⋯ menus, capsule rows, section folds, the On the X Tab switches, Need a Hand? cards, and the grid and compact switches.
- Other sizes: 142 stored settings keys, 107 settings switches, 179 tips, 13 settings page files.

### How the accent color is used

- About 2,005 reads in all: 1,940 in the phone app, 52 in the widgets, 8 on the watch and 5 in its complication. Recount with `python3 Scripts/audit_accent_colors.py --uses`.
- 799 go through the environment (`appearance.accent`); 1,141 read it straight from settings (59%).
- One seam decides the color: `AccentColor.color` in iPhone/Settings/Model/Globals.swift, built into the environment by `AppearanceEnvironment.snapshot` in iPhone/Helpers/ViewExtensions.swift.
- By folder in the phone app: Islam 741, Quran 503, Settings 206, Adhan 202, Hadith 157, Helpers 102, and 29 elsewhere.
- By use, a rough sort by script: 344 on words, 268 on symbols, 79 on labels, 244 as a tint, 186 as a fill, 46 as a stroke, 42 as a background or wash, 632 passed along as a value, 99 unclear.
- The area colors already exist as `SettingsTint` in iPhone/Settings/SettingsSearch.swift: notifications red, prayer gold, Hadith blue, Quran green, Islam gold with green as its second color, sky orange, credits gray.
- `AccentIconChip(tint:secondaryTint:)` already draws a two-color chip. `accent1` and `accent2` resolve to the same color today: the second accent's wiring is dormant.
- The top glow is yellow and green by default (the Al-Islam Glow setting) and sits behind about 90 screens.
- Default accents: Al-Islam green, Al-Quran green, Al-Adhan yellow.
- `AccentContrast.legibleColor` builds four shades of any color: light, light with Increase Contrast, dark, dark with Increase Contrast. Text is held to 4.5 to 1, and to 7 to 1 under Increase Contrast.

### How the color numbers were computed

- **Contrast** is the WCAG contrast ratio.
- **Separation** is the distance between two colors in OKLab, times 100, after simulating each kind of color vision with the Machado, Oliveira and Fernandes (2009) matrices at full severity. "Worst" is the smallest of the four: typical, protan (red-blind), deutan (green-blind) and tritan (blue-blind).
- **Scale**: Abu could not tell two highlight washes apart at 3.1. The October fix moved them to 6.0.
- **Grounds**: light (242, 242, 247) and the dark row (28, 28, 30).
- **Script**: [audit_accent_colors.py](../../Scripts/audit_accent_colors.py) prints every table below. Give it colors to check a new set, `--uses` to recount where the code reads the accent color, or `--system-colors` to read the system values again.
- **Limit**: these are raw values. The app passes most colors through `AccentContrast.legibleColor`, which shifts a color until it reads as text, so a set that passes here still has to be looked at on real light and dark screens.

### Color values

| Color | Light | Dark |
|---|---|---|
| System red | 255, 56, 60 | 255, 66, 69 |
| System orange | 255, 141, 40 | 255, 146, 48 |
| System yellow | 255, 204, 0 | 255, 214, 0 |
| System green | 52, 199, 89 | 48, 209, 88 |
| System mint | 0, 200, 179 | 0, 218, 195 |
| System teal | 0, 195, 208 | 0, 210, 224 |
| System cyan | 0, 192, 232 | 60, 211, 254 |
| System blue | 0, 136, 255 | 0, 145, 255 |
| System indigo | 97, 85, 245 | 109, 124, 255 |
| System purple | 203, 48, 224 | 219, 52, 242 |
| System pink | 255, 45, 85 | 255, 55, 95 |
| System brown | 172, 127, 94 | 183, 138, 102 |
| System gray | 142, 142, 147 | 152, 152, 157 |

The app's own: gold (250, 191, 46), Hadith blue (61, 143, 245), notifications red (237, 92, 82), sky orange (250, 148, 61), credits gray (140, 140, 140), and the deep green (0, 129, 47), which is where green lands as light-mode text at 4.5 to 1.

### Contrast

| Color | Fill on the dark row | Fill on the light ground | White glyph on it | Black glyph on it |
|---|---|---|---|---|
| Deep green | 3.39 | 4.50 | 5.02 | 4.18 |
| App gold | 10.17 | 1.50 | 1.67 | 12.56 |
| Hadith blue | 5.22 | 2.92 | 3.26 | 6.45 |
| System indigo | 3.34 | 4.56 | 5.09 | 4.13 |
| System teal | 7.87 | 1.94 | 2.16 | 9.72 |
| System gray | 5.22 | 2.92 | 3.26 | 6.44 |
| Notifications red | 5.07 | 3.01 | 3.36 | 6.25 |
| Sky orange | 7.59 | 2.01 | 2.24 | 9.37 |
| System green | 7.66 | 1.99 | 2.22 | 9.46 |

The midpoint of a gold-to-green gradient (#97C344) carries a white glyph at 2.06 and a black one at 10.21.

### Gold beside green

| Pair | Typical | Protan | Deutan | Tritan |
|---|---|---|---|---|
| App gold and system green | 21.6 | 5.2 | 13.3 | 24.3 |
| System yellow and system green | 22.3 | 8.2 | 16.6 | 23.9 |
| The same pair in dark mode (gold and the dark green) | 21.2 | 3.2 | 10.7 | 23.9 |
| App gold and the deep green | 35.2 | 25.3 | 33.2 | 34.8 |
| System yellow and the deep green | 37.5 | 28.8 | 36.4 | 36.0 |
| The two ends of the app icon | 23.8 | 5.4 | 15.1 | 27.2 |

### How many colors can be told apart

The largest set of the 13 system colors in which every pair stays at least this far apart for every kind of vision:

| Worst-case distance | Light | Dark |
|---|---|---|
| 4 | 9 colors | 9 colors |
| 6 (the October fix) | 8 colors | 6 colors |
| 8 | 6 colors | 6 colors |
| 10 | 6 colors | 6 colors |
| 12 | 5 colors | 4 colors |

A six-color set that holds at 10 in light mode: red, orange, yellow, teal, blue, gray. In dark mode: red, orange, yellow, mint, blue, gray.

The pairs that collapse for someone (light values, worst vision type): red and pink 0.3, mint and teal 0.8, teal and cyan 0.9, mint and cyan 1.6, green and mint 3.3, indigo and purple 3.3, green and teal 3.8, pink and brown 4.1, green and cyan 4.6, blue and indigo 5.9, blue and purple 6.2, red and brown 6.4, green and pink 6.5, red and green 6.5.

### Subject color sets

| Set | Weakest pair |
|---|---|
| Gold, bright green, Hadith blue | 5.2 (gold and green) |
| Gold, deep green, Hadith blue | 14.2 (deep green and Hadith blue) |
| Those three with cyan and gray | 10.7 |
| Those three with teal and gray | 10.3 |
| Those three with orange, teal and gray | 8.1 (gold and orange) |
| The Settings home chips today (red, gold, blue, green, orange, gray) | 5.2 (gold and green); red and green 5.7; green and orange 6.0 |

These use the light-mode system values. Recheck them on real dark-mode screens. Teal only works beside the deep green: beside the bright green it falls to 3.8.

### One color for the Islam tab, if it had a single hue

The worst distance from each candidate to the other tabs' colors (Adhan gold, Quran green, Hadith blue, Settings gray): indigo 8.8, brown about 7.2, orange 6.6, pink 6.5, red 5.7, cyan 4.6, teal 3.8, purple 3.6, mint 3.3. In every set, the weakest pair for red-blind readers is Adhan gold against Quran green at 5.2.

### Hadith blue beside the grade colors

The grade ladder is system green (Sahih), teal (Hasan), orange (Da'if) and red (MawDoo'): `HadithVerdictTier` in iPhone/Hadith/Views/HadithComponents.swift, each passed through `AccentContrast.legibleColor`.

| Hadith blue against | Typical | Protan | Deutan | Tritan |
|---|---|---|---|---|
| Sahih green | 30.7 | 29.1 | 28.8 | 8.6 |
| Hasan teal | 16.7 | 16.4 | 16.1 | 10.3 |
| Da'if orange | 35.4 | 29.2 | 35.0 | 29.0 |
| MawDoo' red | 36.8 | 27.3 | 29.5 | 36.9 |

Light values. With the dark values: Sahih 32.7, 31.0, 30.5 and 11.0; Hasan 19.5, 19.5, 18.9 and 14.6; Da'if 35.2, 29.0, 35.1 and 28.5; MawDoo' 35.9, 26.0, 29.1 and 36.9. Blue's closest grade is Sahih green for blue-blind readers. Today's green accent is the same color as Sahih green.

### Subject colors beside the grade colors

Two of the proposed subject colors are also grade colors: green (the Quran, and Sahih) and teal (Proofs, and Hasan). Green is shared today already. A fifth subject color beside gold, the deep green, Hadith blue and gray:

| Fifth color | Weakest pair in the set of five | Nearest grade color |
|---|---|---|
| Teal | 10.3 (Hadith blue and teal) | Hasan: the same color |
| Cyan | 10.7 (Hadith blue and cyan) | Hasan, 0.9 |
| Mint | 9.6 (mint and gray) | Hasan, 0.8 |
| Indigo | 7.4 (deep green and indigo, for blue-blind readers); next 8.8 (Hadith blue and indigo, for green-blind readers) | Sahih, 20.0 |
| Brown | 6.5 (deep green and brown) | MawDoo', 6.4 |
| Pink | 7.4 (deep green and pink) | MawDoo', 0.3 |
| Purple | 3.6 (Hadith blue and purple) | Da'if, 12.6 |

No color is both 8 apart inside the set and clear of the grades. Indigo is the only one clear of all four.

### The tab bar on iOS 26

- A tint on the tab view colors the selected tab only, and unselected tabs cannot be colored: [Apple Developer Forums thread 803940](https://developer.apple.com/forums/thread/803940), answered by an Apple engineer.
- A two-color selected icon works on iOS 26 when it is drawn into a picture first (built 2026-12-22, see The pilot). The one report found beforehand was from iOS 18: [thread 773181](https://developer.apple.com/forums/thread/773181).
- The glass bar can keep the previous tab's look until the new tab scrolls (June 2026, iOS 26.5.1, no reply): [thread 834761](https://developer.apple.com/forums/thread/834761).
- A beta-era report says the shrinking tab bar did not trigger inside a navigation stack with a path: [thread 799604](https://developer.apple.com/forums/thread/799604). It does trigger in the list reader (tested 2026-12-22, see The pilot).
- The app sets no tab bar minimize behavior and does not use the bottom accessory slot. Its own bars shrink through a scroll watcher in iPhone/Helpers/ViewExtensions.swift.

### Measured on screenshots

iPhone 17 Pro simulator, default text size.

- Adhan tab: the date, city, compass and capsules fill the first 22% of the height. The countdown starts 38% of the way down.
- List reader: bars and headers take about 42% of the height (21% at the top, 21% at the bottom).
- Page reader: about 36%, or about 41% with the find bar open.
- The tab bar alone is about 9%.

### Text size and accessibility settings

- 379 fixed point sizes in the phone app. By a rough sort, 184 sit on words and 118 on symbols.
- About 104 of those on words are below 11 points, the iPhone minimum. By folder: Islam content 19, You in Numbers 14, Islam figures 12, Arabic 9, Beliefs 8, setting previews 7, Qiraat 7, Adhan calendar 6, Tajweed 6, Hadith 4.
- 58 scaled metrics and 122 checks for an accessibility text size.
- Reduce Motion is read in about 21 places. Reduce Transparency and Increase Contrast are handled centrally in iPhone/Settings/Model/Globals.swift. Differentiate Without Color is never read.
- Every navigation title mode set in the phone app is inline (183 of them).

### HIG pages read

Design principles, Branding, Designing for iOS, Settings, Color, Tab bars, Onboarding, Layout, Toolbars, SF Symbols, Accessibility, Search fields, the Liquid Glass guide, Typography, Offering help, Buttons, Menus, Widgets, Dark Mode, Sidebars, Motion, Context menus, Pull-down buttons, Gestures, Scroll views, Collections, Lists and tables. They are in the apple-design skill's references folder.

## Notes not yet discussed with Abu

**Ideas**

- One Edit door on each tab to choose and order its sections, the way Health edits its summary. HIG Settings › Task-specific options: "When possible, prefer letting people modify task-specific options without going to your settings area."
- Rules for when a tip shows. HIG Offering help › Creating tips: "Define rules to help ensure your tips reach the intended audience." The app has 179 tips.
- One filled main button per screen. HIG Buttons › Style: "Keep the number of prominent buttons to one or two per view."
- Check the Appearance page against HIG Dark Mode › Best practices: "Avoid offering an app-specific appearance setting."
- HIG Motion › Best practices: "In apps, generally avoid adding motion to UI interactions that occur frequently."
- HIG Context menus › Best practices: "Always make context menu items available in the main interface, too." Several things are reachable only by a hold.
- HIG Pull-down buttons › Mobile: a More button "can also hinder discoverability", because "the ellipsis icon doesn't necessarily help them predict its contents."

**What has felt overwhelming before, from earlier project notes**

- The ayah ⋯ menu at 16 rows, to Abu and to a user. It has about 12 now.
- Flight Mode: "too overwhelming too much info".
- The Islam tab, once: "so cluttered and ugly and confusing".
- The reciter color dots: "kind of confusing".
- Play Custom Range: "too confusing".

Testers mostly ask for more options, not fewer: see [Tester Requests 2026-12](Tester%20Requests%202026-12.md). That is why nothing is removed, only moved one level down.
