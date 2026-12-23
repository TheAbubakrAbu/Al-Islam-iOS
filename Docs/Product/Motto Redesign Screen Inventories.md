# Motto Redesign Screen Inventories

What each screen shows on its first layer, element by element, as of 2026-12-22. It is the starting point for each screen's turn in [Motto Redesign Research](Motto%20Redesign%20Research.md).

## How to read it

- Five read-only readers went through the code, one screen each. Nothing was built or run.
- Every list is for a new install with every default and Simple Mode off, on iPhone in portrait.
- "Simple trim" is the name of the Simple Mode trim that hides the element, from iPhone/Settings/Model/SimpleTrims.swift.
- File and line numbers were right on 2026-12-22 and drift as the code changes. Search for the name beside them.
- Each reader lists what it could not settle at the end of its section.

## What was checked against the code afterwards

- The default settings each inventory quotes.
- Adhan: the capsule row, the ⋯ menu, the At a Glance tiles and what each opens.
- Quran tab: the sort menu, the capsule row, the ⋯ menu.
- Readers: the default reader, the hold shortcuts on the play and ⋯ buttons, the note on the tab bar.
- Hadith: the four shelves and their sizes (6, 3, 3, 7), the capsule row, the ⋯ menu, the grades chart.
- Islam: the five shelves and their sizes, the ⋯ menu.

Everything else is as the readers reported it.

## The counts at a glance

| Screen | Things to tap before any menu is opened | Places with more than one way in |
|---|---|---|
| Adhan tab | about 55, in 5 sections | 11 |
| Quran tab | about 23, plus 114 surahs | 10 |
| List reader | 24 to 27, and 3 or 4 more per ayah | not counted |
| Page reader | about 13 | not counted |
| Hadith tab | about 24 kinds, plus 19 books | 6 |
| Hadith book | about 11 kinds | 4 |
| Hadith reading | about 23 kinds, up to a dozen on every card | 7 |
| Islam tab | about 44, in 8 or 9 sections | few |

## Adhan tab root: inventory on a fresh install

All paths are relative to `/Users/theabubakrabu/Downloads/Islam/Al-Islam-iOS/iPhone/`. **AV** means `Adhan/AdhanView.swift`. **PL** means `Adhan/Prayers/PrayerList.swift`.

### Defaults this report relies on (declarations quoted)
- `@Setting("simpleMode") var simpleMode: Bool = false` (Settings/Model/Settings.swift:4693). With Simple off, every `hides(...)` check returns false (SimpleTrims.swift:216-224).
- `@Setting("showSkyView") var showSkyView: Bool = true` (Settings.swift:2319)
- `@Setting("skyFillsAdhanTab") var skyFillsAdhanTab: Bool = true` (:2327)
- `@Setting("skyCountdownStyle") var skyCountdownStyle: String = "horizon"` (:2332)
- `@Setting("skyShowsWeather") var skyShowsWeather: Bool = false` (:2339)
- `@AppStorage("prayerDisplayModeV2") ... = PrayerDisplayMode.standard.rawValue` (PL:57), and `static let standard: PrayerDisplayMode = .row` (PL:78). So the default layout is Compact Rows.
- `@Setting("tabSectionChoices") var tabSectionChoicesRaw: String = ""` and `@Setting("tabSectionsCollapsed") var tabSectionsCollapsedRaw: String = ""` (Settings.swift:4584-4585). Result: Tracker and At a Glance are both shown and open.
- `@Setting("helpDoorsHidden") var helpDoorsHiddenRaw: String = ""` (:4566)
- `@Setting("tutorialNudgesSeen") var tutorialNudgesSeenRaw: String = ""` (:4579)
- `self.travelingMode = appGroupUserDefaults?.bool(forKey: "travelingMode") ?? false` (:375)
- `@Setting("travelAutomatic") var travelAutomatic: Bool = true` (:2540)
- `@Setting("trackerSunnahEnabled") var trackerSunnahEnabled: Bool = false` (:1953)
- `@Setting("trackerCongregationEnabled") ... = false` (:1950)
- `@Setting("naggingMode") var naggingMode: Bool = false` (:2189)
- `@Setting("preNotificationFajr") var preNotificationFajr: Int = 0` (:2399); the other prayers are the same.

### 1. Root screen, top to bottom

| # | What the person sees | Controls inside | Shown when | Simple trim | file:line |
|---|---|---|---|---|---|
| 1 | Navigation title "Al-Adhan" | none | always | none | AV:547 |
| 2 | ⋯ button (top left) | opens the More menu | always | none | AV:555-557 |
| 3 | Gear (top right) | opens Prayer Settings as a sheet | always | none | AV:558-573 |
| none | Sky painted behind the whole tab | none | showSkyView and skyFillsAdhanTab | none | AV:285-287, 462 |
| 4 | Hijri date row: calendar chip, English Hijri date, Arabic date | tap pushes the Hijri Calendar; hold gives two Copy buttons | once the date is computed (normally always) | none | AV:1576-1630 |
| 5 | Location row: city pill plus a 50 pt Qiblah compass | tap pill: City Prayer Times sheet. Hold pill: Copy City Name, Copy Coordinates. Tap row: compass grows to 100 pt. Hold compass: Qiblah full screen | always ("No location" if none) | none | AV:1693-1873, 1657-1691 |
| 6 | Coordinates and elevation pill | hold: Copy Coordinates, Copy Elevation | only while the big compass is open | none | AV:1924-1987 |
| 7 | One row of capsules that scrolls sideways | Tutorial, About, Need a Hand?, Stats, Prayer Calendar, Hijri Calendar, Adhan Resources | Tutorial: until the tutorial is opened. Need a Hand?: while helpDoorsHidden is "". The rest: always | needAHand (Need a Hand? only) | AV:305-317, 382; Settings/Pages/TabAbout.swift:548-566, 297-302 |
| 8 | Flight Mode offer card | its button opens Flight Mode | only when the app thinks you are flying (FlightMode offer) | none | AV:1011-1021 |
| 9 | Sky and countdown card: CURRENT and UPCOMING at the top, sun arc over a skyline, big countdown, moon phase and percent, "until X" | tap anywhere: full-screen sky (it has a Stats button). Drag: scrubs through the day and moves the list highlight. Moon (bottom left): Moon viewer. Moon on the arc at night: Moon viewer. Round button (bottom right): switches Horizon and Dial. Weather chip (top): Weather sheet | showSkyView and times known. Weather chip only if skyShowsWeather (off). While the adhan plays, a stop/play button replaces the bottom line | none | AV:399-408; Adhan/Sky/SkyView.swift:725-754, 901-940, 994-1018, 1213-1223; Adhan/Sky/SkyDial.swift:68-97 |
| 10 | Countdown on its own card | none | only if showSkyView is off | none | AV:859-864 |
| 11 | Islamic event banner | tap: Hijri Calendar | an event today or within 7 days | none | AV:910-921 |
| 12 | Traveling Mode banner | Travel Settings | only while traveling mode is on | none | AV:938-947 |
| 13 | Flight banners (waiting, upcoming, paused, landed) | open Flight Mode, or dismiss | only in those flight states | none | AV:959-994 |
| 14 | "New to the Adhan tab?" card | Take the Tutorial, X | Simple Mode only | none | Settings/Pages/TabTutorials.swift:737-748 |
| 15 | Turn On Location / Turn On Notifications cards | Allow (or Open Settings), X | only if a permission is missing, so hidden here | none | Adhan/Location/PermissionsSheet.swift:277-318 |
| 16 | PRAYER TIMES header (Qasr badge while traveling) | none | always | none | PL:447-458 |
| 17 | Compact Rows: 6 cells (Fajr, Shurooq, Dhuhr, Asr, Maghrib, Isha), current one lit | tap a cell: opens its detail in place | default layout | none | PL:727-808 |
| 18 | Clock-change note | none | clock change within the week | none | PL:340-342 |
| 19 | "Paused until…" line | Resume | only while notifications are paused | none | PL:344-346; AV:2466 |
| 20 | Traveling footer | View Full Prayers, Travel Settings, Learn More | only while traveling | travelFooter | PL:1041-1084 |
| 21 | Two pills | Optional Times ▾ (3 switches: Duhaa, Islamic Midnight, Last Third), Rakaah Guide ▾ (guide opens in place) | always | optionalTimes (Optional Times pill only) | PL:370-421 |
| 22 | "Showing prayers for" with ‹ date › | back arrow, date picker, forward arrow. Compare Today and Back to Today appear when another day is shown | always | dateStepper (kept while another day is shown) | PL:1087-1125, 1179-1209 |
| 23 | PRAYER TRACKER header | fold arrow. Streak flame only when the streak is above 0. Trash only while folded | shown and open by default | prayerTracker (Simple keeps it if a prayer was marked in the last few days) | Adhan/Prayers/PrayerTrackerCard.swift:749-764; Settings/Pages/TabSections.swift:308-349 |
| 24 | Tracker card: 0/5 ring, "Today" and a line, 5 prayer circles, 7-day strip | 5 circles (tap marks, hold opens a menu), 7 days. A Today button appears only when another day is shown | with the section | none | PrayerTrackerCard.swift:798-879 |
| 25 | Sunnah row | none | trackerSunnahEnabled is off, so hidden | none | PrayerTrackerCard.swift:715 |
| 26 | History & Insights row | push | with the section | none | PrayerTrackerCard.swift:719-732 |
| 27 | Qada Prayers row | push | always in Full mode | qadaRow (Simple keeps it if a count is set up) | PrayerTrackerCard.swift:737-743 |
| 28 | AT A GLANCE header | fold arrow (trash while folded) | shown and open by default | atAGlance | AV:270-279, 430 |
| 29 | Glance tiles: Earth and Moon globes. "Here": Location, Time Zone, Qiblah, Home. "Today": Daylight, Fasting, Night, Last Third, Rakahs, Qiblah by the Sun, Next Islamic Date. Prayer Calculation tile at full width. A Weather group only with weather on | every tile is a button | a tile is dropped if it cannot be worked out | atAGlance | Adhan/GlanceCard.swift:108-128, 178-242 |
| none | Pull to refresh | gesture | always | none | AV:474 |

### 2. The ⋯ More menu, in order
1. Tutorial (TabTutorials.swift:716)
2. Need a Hand? (TabTutorials.swift:720)
3. Divider (AV:327)
4. "Prayer Times Layout": six choices in two rows of three. They are Glass Cards, Filled Cards, Simple Grid, List, Two Columns, Compact Rows (AV:329-335; names at PL:80-89).
5. "Countdown": Horizon, Dial, None in one row (AV:355-363).
6. Divider (AV:339)
7. Pause for Today ▸, a submenu headed "Pauses until <date>". Pause Nagging appears only if nagging is on, and Pause Pre-Notifications only if one is set. On a fresh install it holds just **Pause All Notifications** (AV:2416-2440).
8. Notification Settings, which opens a sheet (AV:343-348).

### 3. Tapping a prayer
The detail opens **in place, under the row of cells, inside the PRAYER TIMES section**. It is not a sheet on iPhone; the watch uses a sheet (PL:744, 999-1038, 1795-2019). Tapping again closes it, and only one is open at a time. Inside:
- Icon, name, and its meaning plus the Arabic.
- The notification bell at the end of the title line. Compact Rows cells draw no bell, so this is the only bell on the board.
  - Tap cycles Off, On Time, Also Before.
  - Hold gives those three, Pause for Today ▸, and Notification Settings (PL:1430-1496).
- The time window, and rakah counts (Sunnah Before / Fard / Sunnah After).
- The Jumuah note. For Asr, the other school's Asr time with an explanation.
- The hadith reference.
- Duhaa and Last Third get extra parts and a Learn More sheet. Shurooq and Midnight get a one-line note instead.
- A PRAYER TRACKER chooser with three chips (on time, late, missed), or "Can be marked once X begins" (PrayerTrackerCard.swift:215-259).

### 4. Counts
- **5 sections** are visible:
  1. Date, location and capsules
  2. Sky card
  3. Prayer Times
  4. Prayer Tracker
  5. At a Glance
- About **55 tappable controls** without opening anything:
  - toolbar 2
  - date and location 3
  - capsules 7
  - sky card 3, plus the drag
  - prayer cells and footer 11
  - tracker 15
  - glance 14-15
- Several more hide behind long presses.

### 5. Things you can reach from more than one place on this screen
- **Hijri Calendar:** date row, capsule, Next Islamic Date tile, event banner.
- **Stats:** capsule; the Daylight, Fasting, Night and Last Third tiles; and the full-screen sky's Stats button. The tiles and the sky open the same page with the day section first.
- **City Prayer Times sheet:** city pill, Location tile, Time Zone tile.
- **Full-screen Qiblah:** holding the compass, the Qiblah tile, the Qiblah by the Sun tile.
- **Moon viewer:** the sky card's moon, the moon on the arc at night, the Moon tile.
- **Rakaah Guide:** the footer pill (in place) and the Rakahs tile (sheet).
- **Prayer Settings sheet:** the gear and the Prayer Calculation tile (opens on its page).
- **Countdown look:** the sky card's button and the ⋯ Countdown row.
- **Tutorial and Need a Hand?:** a capsule each, and both in the ⋯ menu.
- **Pause for Today and Notification Settings:** the ⋯ menu and the hold menu on a prayer's bell.
- **Marking a prayer:** the tracker circles and the chooser inside a prayer's detail.

### 6. What I could not pin down
- Whether the event banner shows today. I did not work out today's Hijri date.
- Whether a "calculation changed" or traveling dialog pops up on first launch. I did not trace the defaults of `calculationAutoChanged` or the travel flags.
- Whether the 7 capsules fit or scroll on a given iPhone. That is decided at run time (`ViewThatFits`), but scrolling is very likely.
- Whether the Qiblah by the Sun and Home tiles appear. Qiblah by the Sun needs a sun moment to be found. Home appears once the first location fix seeds a home city, which should happen once location is granted (SettingsAdhan.swift:716-724).
- Whether onboarding marks the Adhan tutorial as seen. I found no such call, so I assumed the Tutorial capsule is visible.
- I did not look inside the screens that open from here (full-screen sky, Stats, the Need a Hand? sheet, the Tutorial).

## Quran tab root (QuranTabRoot → QuranView): inventory

On a fresh install the surahs show as a **2-column grid**, not a list (`@Setting("quranGridMode") var gridMode = true`, Settings.swift:3800). The sort defaults to Surah, ascending (`quranSortModeRaw: String = "surah"`, `quranSortDirectionRaw: String = "ascending"`, Settings.swift:3062-3063). Simple Mode is off (`@Setting("simpleMode") var simpleMode: Bool = false`, :4693). All file references below are under iPhone/.

### 1. Elements, top to bottom (QV = Quran/QuranView.swift)

| # | Element | Controls inside | Shown when | Simple trim | file:line |
|---|---|---|---|---|---|
| 1 | Title "Al-Quran" | none | always | none | QV:2566 |
| 2 | ⋯ More (leading) | tap opens the menu; hold switches grid/list | always | none | QV:129-130, 2579-2584; Helpers/UI/SimpleMode.swift:40 |
| 3 | Khatm Edit (trailing) | pencil/checkmark | Khatm sort only | none | QV:48-61 |
| 4 | Gear (trailing) | opens the Quran Settings sheet | always on iPhone | none | QV:64-79, 2663 |
| 5 | 3 pt scroll progress bar | none | whenever the juz rail shows | follows juzRail | QV:2412 |
| 6 | Floating juz pill ("Juz 1–2") | none (ignores touches) | once the surahs reach the top; gone while searching | none | QV:2418; Helpers/UI/JumpIndexRail.swift:767 |
| 7 | YOUR SUMMARY header (sparkles icon) | Today pill (opens the Today screen); fold arrow; trash only while folded, with a confirm | `tabSectionChoices` = "" and Simple Mode never hides quranSummary | Today pill: quranTodayPill | QV:3682-3695; Settings/Pages/TabSections.swift:193-194, 308-348 |
| 8 | Ayah of the Day line | tap opens the ayah; hold opens a menu; **+** unfolds the last 10 days. Under it: Arabic (tajweed) and Saheeh translation, 2 lines each | `showAyahOfTheDay: Bool = true` (:3226) and `ayahOfTheDayHiddenDate = ""` (:3269) | + : historyExpanders | QV:3522-3554, 3602-3608; Quran/Reader/QuranHistoryRows.swift:632 |
| 9 | Last Read Ayah line | tap opens the ayah; + only if reading history exists | after reading (`saveLastReadAyah = true`, :3222; last-read defaults to 0) | + : historyExpanders | QV:3609-3615 |
| 10 | Last Listened Ayah line | tap; + | after playing an ayah (`saveLastListenedAyah = true`, :3224) | lastListenedTiles | QV:3616-3622 |
| 11 | Last Listened Surah line | tap opens the surah; ▶ (tap: menu with reciter and time, Play Last Listened, Play from Beginning; hold: Play Last Listened); + | after playing a surah (`saveLastListenedSurah = true`, :3223) | lastListenedTiles | QV:3623-3629; QuranHistoryRows.swift:715-767 |
| 12 | Unfolded history rows | each row opens its ayah or surah; Today's row has a shuffle circle and a hold menu | only after tapping a + | historyExpanders | QV:3285-3364 |
| 13 | Capsule row (scrolls sideways) | **Tutorial** (until the tutorial is opened; `tutorialNudgesSeen = ""`, :4579), **About**, **Need a Hand?** (`helpDoorsHidden = ""`, :4566), **Stats**, **History**, **Topics** (if the topics pack is bundled), **Planner** (Hafs; `displayQiraah = ""`, :3311), Qiraat (off: `showOtherQiraatReciters = false`, :3342), **Quran Resources** | always; folding the summary hides it, removing the summary leaves it alone with no header | Need a Hand?: needAHand | QV:3503-3512, 3650-3675; Settings/Pages/TabAbout.swift:273-302, 548-566 |
| 14 | Tutorial nudge card | Take the Tutorial, ✕ | **Simple Mode only** | none | Settings/Pages/TabTutorials.swift:746 |
| 15 | BOOKMARKS section | header: count pill, magnifier, shuffle, fold; tiles: tap opens the ayah, hold opens the ayah menu | after bookmarking (`showBookmarks = true`, :2999) | sectionCounts / sectionSearch / sectionShuffles | QV:3809-3857 |
| 16 | FAVORITES section | same header; surah tiles with a star | after favoriting (:3000) | same | QV:3980-4021 |
| 17 | SURAHS header | "114" pill; Random Surah shuffle (opens a random surah's reader) | Surah sort (other sorts show REVELATION ORDER, JUZ n headers, etc.) | count: sectionCounts; shuffle: surahShuffle | Quran/Reader/SurahHeaders.swift:3-62 |
| 18 | Surah tile (×114) | tap opens the reader; hold opens a menu; corner star toggles favorite. Shows the Arabic number ornament, Arabic name, "N: Transliteration", meaning and a Makkan/Madinan glyph. Page and ayah lines are off (`showFullSurahRow: Bool = false`, :3611). A favorite tile is tinted | grid mode | outline star: outlineStar | QV:4723-4765; Quran/Reader/SurahRows.swift:522-644; Helpers/ViewExtensions.swift:4752-4782 |
| 19 | Juz rail 1–30 (right edge) | tap or drag to jump, with a bubble | `showJuzRail: Bool = true` (:4612), browsing, mushaf-order sorts | juzRail (kept in the Juz sorts) | QV:2406-2410, 5007-5041 |
| 20 | Mini player | stop, expand, tap opens the reader, menu | only while playing or paused | none | QV:2770-2799 |
| 21 | Sort row | Asc / Desc segments (3 segments in the length and revelation sorts; Surah/Juz in Khatm); sort menu button | hidden while the field is focused or a query is typed | none | QV:2902-3023 |
| 22 | Search field "Search the whole Quran" | the field; ✕ while focused | always. Focus also brings a Quick Search Help card with recent searches (QV:1618-1752) and a filter-chip bar (QV:2749-2766) | examples: quickSearchHelp | QV:3054-3089 |
| 23 | Play button ▶ | tap opens a menu; hold opens Choose Reciter. Becomes ✕ (or a spinner while loading) during playback; slides away while the field is focused | always | none | QV:3091-3143 |

A "Read the Meaning in Your Language?" dialog can appear on first visit, but only when the device language has a translation to offer (QV:1768; Settings/Pages/TranslationLanguagesView.swift:451).

### 2. Menus
- **⋯ More** (QV:3707-3728):
  - Today, only in Simple Mode or after the summary is removed
  - Tutorial
  - Need a Hand? (Settings/Pages/TabTutorials.swift:712-724)
  - divider
  - "Show This Tab As": List | Grid
  - "Read Surahs As": List | Pages | Printed PDF. Printed PDF needs the riwayah's PDF in the bundle; Pages is dropped while a beta riwayah needs consent.
- **Play menu** (QV:3122-3225):
  - "Quran Playback" caption
  - Choose Reciter (shows the current reciter)
  - divider
  - Play Random Ayah | Play Random Surah (Simple Mode: Random Surah only)
  - Play Last Listened Surah (Name), after listening
- **Sort menu** (QV:85-91, 2985-3023), 12 options in 4 groups:
  - Browse By: Surah, Juz, Pages
  - Other Orders: Revelation, Simple Juz, Khatm
  - Surah Length: Page Count, Ayah Count, Words, Letters
  - Special Ayahs: Sajdahs, Broken Letters

### 3. Long-press a surah (Quran/Reader/ContextMenu.swift:589-713)
- A row of three: Favorite | Share | View Fullscreen
- Play Random Ayah (Hafs only)
- Play Surah (shows the reciter)
- Add to Queue (only while something plays)
- Scroll To Surah

In List mode, which is not the default, rows add a few more ways in: tapping the number pill favorites, swiping from the leading edge favorites, and swiping from the trailing edge offers Play and Scroll To Surah. The last-read book and last-listened speaker badges appear **only on list rows**; grid tiles never show them (SurahRows.swift:262-286).

### 4. Counts (fresh install)
- **2 list sections**: YOUR SUMMARY (1 line plus 8 capsules) and SURAHS (grid).
- Around them: the toolbar, the juz rail, the progress bar, and a 2-row bottom bar.
- **About 23 tappable controls**: ⋯, gear, Today, fold, the Ayah of the Day line, its +, 8 capsules, Random Surah, one tile, its star, the rail, Asc, Desc, the sort menu, search, play.
- Plus 3 hidden holds: on ⋯, on play, and on the Ayah of the Day line.

### 5. Duplicates
- Grid/List: in the ⋯ menu and on the ⋯ hold.
- Choose Reciter: in the play menu and on the play hold.
- Tutorial and Need a Hand?: as capsules and as ⋯ menu items.
- Favorite a surah: tile star and long-press (list mode adds the number pill and a swipe).
- Play last listened surah: the summary line's ▶, its hold, and the play menu.
- Random surah: the SURAHS shuffle (read) and the play menu (listen). Random ayah: the play menu and long-press (within that surah).
- Reading and listening history: the + expanders and the History capsule.
- Stats: the capsule, and again on the About page ("Quran Stats", TabAbout.swift:218-225).
- Ayah of the Day shuffle: its hold menu and the shuffle circle on Today's row once unfolded.
- Search bookmarks/favorites: the header magnifiers and the search filter chips.
- Today: pill or ⋯ item, but never both at once, by design.

### 6. Not determined
- Topics and Quran Resources need their packs or resources in the build (`ThematicTopicsStore.isBundled`, `IslamDestination.available`). I assumed both present; I could not confirm it without running the app.
- Printed PDF needs the bundled PDFs. The files exist as .xz in Resources/Mushaf PDFs, but I did not verify they are in the app target.
- Whether the language dialog appears depends on the device locale.
- Exactly how the system menu lays out the 4-option "Surah Length" group (rows of 3 or 2+2) is not visible in code.

## Quran readers: inventory of the controls around the text (iPhone, portrait, new install, Simple Mode off, Al-Baqarah)

All files are under `/Users/theabubakrabu/Downloads/Islam/Al-Islam-iOS/iPhone/`. Short names used in the tables:
- **SV** `Quran/Reader/SurahView.swift`
- **AR** `Quran/Reader/AyahRow.swift`
- **SH** `Quran/Reader/SurahHeaders.swift`
- **CM** `Quran/Reader/ContextMenu.swift`
- **AS** `Quran/Sheets/AyahSheets.swift`
- **MR** `Quran/Mushaf/MushafReader.swift`
- **NP** `Quran/Playback/NowPlayingView.swift`
- **TM** `Quran/Reader/QuranTestMode.swift`
- **ST** `Settings/Model/Settings.swift`

**Defaults used (declaration lines quoted, in ST unless noted):**
- `@Setting("quranPageMode") var quranPageMode = false` :3004. A new install opens the list reader.
- `@Setting("simpleMode") var simpleMode: Bool = false` :4693
- `@Setting("showPageJuzDividers") var showPageJuzDividers: Bool = true` :3610
- `@Setting("showTajweedColors") var showTajweedColors: Bool = true` :3567
- `@Setting("showArabicText") var showArabicText: Bool = true` :3498
- `@Setting("showEnglishSaheeh") var showEnglishSaheeh: Bool = true` :3592
- `@Setting("showEnglishMustafa") var showEnglishMustafa: Bool = false` :3593
- `@Setting("showTransliteration") var showTransliteration: Bool = false` :3591
- `@Setting("quranTranslationID") var quranTranslationID: String = ""` :3596
- `@Setting("showSimilarAyahCounts") var showSimilarAyahCounts = true` :3051
- `@Setting("wordByWordMeanings") var wordByWordMeanings: Bool = true` :3552
- `@Setting("showMuqattaatHelper") var showMuqattaatHelper = false` :3046
- `@Setting("qiraatComparisonMode") var qiraatComparisonMode: Bool = false` :3336
- `@Setting("displayQiraah") var displayQiraah: String = ""` :3311 (this means Hafs)
- `@Setting("showOtherQiraatReciters") var showOtherQiraatReciters: Bool = false` :3342
- `@Setting("showJumpRail") var showJumpRail: Bool = true` :4607
- `@Setting("quranSortMode") var quranSortModeRaw: String = "surah"` :3062
- `@Setting("nowPlayingExpanded") var nowPlayingExpanded: Bool = false` :2784
- `@Setting("reciter") var reciter: String = "Muhammad Al-Minshawi (Murattal)"` :2791
- `@Setting("quranTestModeOn") var quranTestModeStoredOn: Bool = false` :4717
- `@Setting("mushafPageLanguage") var mushafPageLanguage: String = MushafPageLanguage.arabic.rawValue` :3017
- `@AppStorage("quranSurahSearchCompact") private var compactRows = false` SV:739
- Page reader fold: `return UserDefaults.standard.bool(forKey: mushafBarsCollapsedKey)` MR:499. This is false when unset, so the page reader opens unfolded.

---

### List reader

#### 1. Top bar (SV:5365-5401)
| Item | What it opens | Shown | Simple Mode trim | Where |
|---|---|---|---|---|
| Back | Pops the screen | always | none | system |
| Title pill ("2 Al-Baqarah", Arabic name, "The Cow") | Menu with one row of three: **Choose Surah · Surah Info · Select Ayahs**. Holding the pill 0.4 s goes straight to Choose Surah | always | none | SV:5167-5206 |
| Book button ("Reading Options") | Menu, in order: 1) Layout row **List · Pages · Printed PDF**; 2) four glyph buttons **Smaller Arabic, Larger Arabic, Smaller English, Larger English** (the menu stays open while you tap); 3) **Compact** switch; 4) divider; 5) **Test Mode** switch, plus **Hide All Again** while Test Mode is on | always. An eye-slash badge appears on it only while Test Mode is on | The Test Mode rows: `playTestMode` (kept while Test Mode is on) | SV:5122-5162, 5045-5061; TM:269-327 |
| Gear | Quran Settings sheet | always | none | SV:5341-5349 |

The Legend pill is not in the top bar. In both readers it sits in the bottom controls row.

#### 2. Bottom area, top to bottom (SV:3857-3914, 4808-4975)
| Item | Shown | Trim | Where |
|---|---|---|---|
| Mini player | only while playing or paused | none | SV:3872; NP:76-140 |
| **Legend** pill (five dots and the word "Legend"). Tap opens the legend sheet (Tajweed / Themes / Signs). Hold opens a small preview | always. The dots turn grey when no colours are on | `legendPill`, but only while nothing is coloured. Tajweed is on by default, so it would stay even in Simple Mode | SV:6197-6417, 4829 |
| **Global** button: sends what is typed to the Quran tab's search | whenever the controls row shows | `globalSearch` | SV:4837-4854 |
| Riwayah picker chip | hidden by default (needs comparison mode or a non-Hafs riwayah) | none | SV:4858 |
| Search filter chips | only while the search field is focused or has text | none | SV:4873 |
| Search field ("Search this surah") | always | none | SV:4890 |
| **Play** button (50 pt). Tap opens the menu below. Hold opens Play Custom Range. While playing it becomes ✕ (stop) | always (slides away while the search field is focused) | none | SV:4933-4975 |

**Play menu, top to bottom** (CM:369-499):
1. Choose Reciter, with the current reciter's name under it
2. divider
3. "Surah Playback" label
4. **Other Options** submenu (trim `playOtherOptions`): Play Custom Range; Play Random Ayah | Play Random Reciter; Repeat Surah submenu (2×, 3×, 5×, 10×, 15×, 20×, Repeat Forever)
5. Play Last Listened (surah name), only after something has been listened to, so not on a new install
6. One row: **Play Ayah by Ayah | Play Surah**

There is no previous/next button and no page/juz line at the bottom of the list reader. While scrolling down, the search/play row and the mini player shrink; the legend row stays (SV:3625, 3913).

#### 3. On the content

**Pinned header, always on screen** (SV:3777-3846, 4129-4160):
| Item | Shown | Trim | Where |
|---|---|---|---|
| 3 pt progress bar under the navigation bar | while not searching | none | SV:3810 |
| Surah header card: revelation symbol and "286 AYAHS - 48 PAGES" are both buttons that open a facts card (which links to Surah Info); ★ toggles favourite | always | none | SH:371-391, 505-517 |
| Page/juz line ("Page 2 (1/48) • Juz 1"). Tap opens a dialog explaining the divider colour | `showPageJuzDividers` | `pageJuzLine` | SV:3319-3320, 2429-2435 |

**Right edge:** an ayah index rail (1, 10, 20 … 280, 286). Tap or drag to jump; a bubble names the stop. Shown when the surah has 20 or more ayahs, nothing is searched, the phone is upright, and `showJumpRail` is on. No trim. SV:3144, 1877-1880, 3620

**List rows, top to bottom:**
- A khatm progress section appears only in the Khatm sort, and a riwayah notice only on a non-Hafs riwayah (SV:3381-3382). Neither shows by default.
- Top Previous/Next pair: "Previous: 1 - Al-Fatihah" and "Next: 3 - Al-Imran". Trim `topSurahPair`. SV:3418-3423, 5755-5799
- Basmala card. Holding it opens a menu titled "Ayah Actions" with Beginner Mode and Play Ayah. SV:3440-3456; SH:642-665
- Start-of-surah page/juz divider, plus inline dividers wherever the page changes. Tap opens the info dialog. SV:3518-3565
- The ayah rows
- End-of-surah divider, then the bottom Previous/Next pair. This pair is always shown; Simple Mode keeps it. SV:3572-3588

**One ayah row** (AR:1325-1543):
| Item | Behaviour | Shown | Trim | Where |
|---|---|---|---|---|
| "2:1" pill | Tap toggles the bookmark (asks before removing). Hold opens the actions sheet. A bookmark glyph appears in one corner when bookmarked, a speaker glyph when it was the last ayah listened to | always | none | AR:1330-1383 |
| Similar-ayahs chip ("N similar…") | Tap opens Similar Ayahs | `showSimilarAyahCounts`, Hafs, not Compact, count above 0 | none | AR:1390-1398 |
| Khatm ✓ button | none | Khatm sort only | none | AR:1411-1436 |
| ▶ button | Tap opens a menu. Hold opens Play Custom Range | Hafs | `ayahPlayMenu` | AR:1450-1467 |
| ⋯ button | Tap opens a menu. Hold opens Share Ayah | always | `ayahLongMenu` (switches to the short menu) | AR:1469-1496 |
| Note card | Tap opens the note editor | only when the ayah has a note | none | AR:1943-1952 |
| "ACTUAL PRONUNCIATION" strip with a chevron | The chevron opens or closes the letter breakdown (closed by default) | only on ayahs with opening letters, such as 2:1 | none | AR:898-960 |
| Saheeh translation, first line starting "1. " | none | `showEnglishSaheeh` | none | AR:2213-2240 |
| Caption crediting Saheeh International | none | only when Clear Quran is not also shown | `translationCaption` | AR:1939-1940, 2233 |

There are no drawn dividers between ayah rows; they are separate list cells.

**▶ menu** (AR:2324-2357; CM:240-326): "Ayah Playback" label; Play This Ayah | Play Word by Word; Choose Reciter; divider; Repeat Ayah submenu; Play Custom Range; Play From Ayah submenu (Until End of Page | Surah | Juz, then Until the End of the Quran).

**⋯ full menu, about 12 rows** (AR:2541-2633):
1. Bookmark | Copy | Share
2. Scroll Down to Ayah (only while searching)
3. Highlight palette of six colours (Remove Highlight when one is set)
4. Add Note (or Edit | Remove)
5. divider
6. See Tafsir
7. Surah Info
8. Study Ayah submenu: Similar Ayahs with count, Mutashabihat, Translation Comparison, Qiraah Comparison (only with qiraah details on), Summarize with AI (only on Apple Intelligence devices)
9. Apply Settings submenu: Beginner Mode, Tajweed Colors, Hide Tashkeel, Hide Dots, Highlight Allah, Word by Word, and Reset to App Settings when anything is changed
10. divider
11. Select Text
12. Select Ayahs

**⋯ short menu (Simple Mode)** (AR:2485-2532): Bookmark | Copy | Share; Play This Ayah | Play Word by Word; See Tafsir; More Actions….

#### 4. Gestures (list)
- **Tap a row:** marks the ayah grey; tap again clears it. While searching it jumps to that ayah; in select mode it toggles selection. AR:1583-1598
- **Double tap the text, off a word:** plays that ayah (Hafs only, not while searching or selecting). AR:284-302, 1540
- **Double tap a word:** opens the word card. It takes two taps because `tapsRequired: Int = 2` (Quran/Words/WordByWord.swift:2806), and needs `wordByWordMeanings`.
- **Long press the text or the pill (0.45 s):** opens the actions sheet. AR:265-275
- **Pinch:** zooms that ayah in place. AR:1542
- **Swipe right:** Bookmark. **Swipe left:** Share Ayah, Copy Ayah. AR:1606-1650

**Actions sheet** (the same sheet in both readers; AS:1860-1907):
- Top bar: Close, the ayah title, and a ⋯ menu that repeats the ⋯ menu above plus Keep Sheet Open While Playing and Keep Screen On (AS:1767-1858).
- Body, top to bottom:
  - Ayah preview card
  - Listen panel (Hafs only): Play This · Play From · Repeat Ayah · Custom Range · Word by Word, then a Choose Reciter row (AS:1505-1601)
  - Strip: Bookmark · Note · Copy · Share
  - Six highlight dots
  - STUDY pills: See Tafsir, Surah Info, Similar Ayahs (with a count badge), Mutashabihat, Compare Ayah, Summarize with AI (Apple Intelligence devices only), Apply Settings
  - TEXT pills: Select Text, Select Ayahs
  - Insights card at the end
- About 22 controls. No Simple Mode trims apply inside the sheet.

#### 6. Count
About **24-27 tappable controls** before opening any menu, at the top of Al-Baqarah:
- top bar: 4
- pinned header: 4
- ayah rail: 1
- Previous/Next pair: 2
- start divider: 1
- basmala (hold only): 1
- ayah 2:1: 4-5
- the next ayah, partly visible: 3-4
- bottom: 4

Each further ayah on screen adds 3-4. The app's tab bar also stays visible.

---

### Page reader

#### 1. Top
- **Top bar:** the same toolbar as the list reader (SV:5365). The navigation bar never folds (MR:896-907). Differences:
  - The book menu becomes: Layout row; Language row **Arabic · Saheeh · Clear Quran · Transliteration** with an "Other Languages…" link; divider; Test Mode (SV:5062-5092).
  - On Printed PDF the book menu shows an Appearance row, an Edition row (only if more than one Hafs edition is bundled), and Test Mode labelled "(Text Pages Only)", disabled unless already on.
  - On Printed PDF, Select Ayahs in the title menu is disabled.
- **Under the bar** (MR:2078-2096, 3345-3391):
  - A 3 pt progress bar through the whole mushaf, filling right to left. Trim `mushafMeters`. MR:4121-4131
  - A small surah strip: symbol, "286 AYAHS - 48 PAGES", ★. Tapping the strip opens Surah Info; ★ toggles favourite. It does not fold.

#### 2. Bottom area, top to bottom (MR:3708-3845; SV:4740-4782)
| Item | Shown | Trim | Where |
|---|---|---|---|
| Mini player | only while playing (stays when the page is folded) | none | MR:3737 |
| Legend pill (same as list) · **Search** pill (opens the find bar) · riwayah picker (hidden by default) | always | Legend: `legendPill` (only while nothing is coloured) | SV:4740-4782 |
| Footer info pill. Left: two rings, "Surah page 1 of 48" and "Juz page n of N". Right: jump buttons "Page 2 / 604  0%" (opens a Go to Page wheel) and "Juz 1 / 30  3%" (opens a Go to Juz wheel). Holding the pill 0.4 s opens Choose Surah | always | `mushafMeters`. In Simple Mode the rings and percentages give way to two large pills, "Page 2/604" and "Juz 1/30" | MR:3931-4097, 4150-4185 |
| Play button: the same menu as the list reader. If the page holds more than one surah, it asks which. Hold opens Play Custom Range; stop while playing | always | none | MR:4341-4420 |
| Chevron strip at the very bottom: folds the controls row and the footer. When folded, the top strip gains a page-line menu (Choose Surah \| Go to Page; Go to Juz submenu) and a small play button | always | none | MR:3568-3602, 3395-3490 |

- **Jump wheel:** ✕ · title · keyboard button (type a number) · ✓. Tapping the page closes it. MR:4190-4298
- **Find bar** (takes the controls row's place): field, match counter "n/m", up and down arrows, ✕. While typing, a card hangs above it with a filters button and a **Page · Surah · Quran** scope switch with counts; Word/Root for Arabic; "Go to …" rows for references; a no-matches note with a widen button. Trim `findWholeQuran` removes the Quran scope. MR:2935-3123

#### 3. On the page
- No page number and no side numbers are drawn on the page itself; the page number is only in the footer pill.
- The end-of-ayah ornament gets a bookmark glyph when the ayah is bookmarked (MR:11644-11654).
- The surah name and basmala in the page text are tappable (they open Surah Info).
- Marks, recitation, highlights and themes show as colour washes behind the text.

#### 4. Gestures (MR:11244-11300, 11658-11724, 5032-5087)
- **Tap an ayah:** marks it. The mark waits 0.25 s so a double tap can cancel it.
- **Double tap a word:** opens the word card. There is no double-tap-to-play here.
- **Long press an ayah:** opens the same actions sheet; in select mode it extends the selection.
- **Tap a surah heading:** opens Surah Info.
- **Pinch:** zooms the page like a PDF, and the zoom stays.
- **Swipe:** turns the page.

#### 6. Count
About **13 distinct controls**:
- top bar: 4
- surah strip and ★: 2
- Legend and Search: 2
- Page jump, Juz jump, pill hold for Choose Surah, Play: 4
- chevron: 1

The ayah and heading gestures on the page come on top of these.

---

#### 7. What I could not determine from the code
- Whether a Similar Ayahs chip appears on 2:1 and 2:2 (it depends on the index data at runtime).
- Whether Mutashabihat is offered (depends on bundled data) and whether Summarize with AI is (depends on the device).
- Whether Printed PDF appears in the Layout row, and the Edition row: it depends on the target's bundle. `Resources/Mushaf PDFs` holds `01-asim-hafs.pdf.xz` and `01-asim-hafs-islamweb.pdf.xz`, so both are likely shown.
- The exact wording of the start-of-surah divider.
- Differences before iOS 26: the toolbar spacing changes, and before iOS 17 the highlight palette becomes a submenu.

## Hadith tab: what each screen shows (new install, every default, Simple Mode off)

Unless noted, line numbers are in iPhone/Hadith/Views/HadithView.swift (HV), HadithBookView.swift (BV) or HadithComponents.swift (HC). Everything is in /Users/theabubakrabu/Downloads/Islam/Al-Islam-iOS/iPhone/.

**Defaults, quoted from their declarations:**
- `@Setting("simpleMode") var simpleMode: Bool = false` (Settings.swift:4693)
- `@AppStorage("hadithGridMode") private var hadithGridMode = true` (HV:161)
- `@AppStorage("hadithChapterGridMode") private var chapterGridMode = true` (BV:396)
- `@Setting("showHadithOfTheDay") var showHadithOfTheDay: Bool = true` (Settings:3229)
- `@Setting("showHadithArabic") var showHadithArabic = true` and `showHadithEnglish = true` (Settings:3688-3689)
- `@Setting("tabSectionChoices") var tabSectionChoicesRaw: String = ""` and `@Setting("tabSectionsCollapsed") var tabSectionsCollapsedRaw: String = ""` (Settings:4584-4585). With nothing chosen, YOUR SUMMARY and GRADES both show unless Simple Mode is on, and both start open (TabSections.swift:200-204, 263-291).
- `@Setting("helpDoorsHidden") var helpDoorsHiddenRaw: String = ""` (Settings:4566)
- `@Setting("tutorialNudgesSeen") var tutorialNudgesSeenRaw: String = ""` (Settings:4579)
- `@Setting("hadithGrader") var hadithGrader: String = "albani"` (Settings:3723)
- `@Setting("showHadithChainCounts") var showHadithChainCounts: Bool = true` (Settings:3709)
- `@Setting("hadithChainFirst") var hadithChainFirst: Bool = true` (Settings:3696)
- `@Setting("hadithChainHidden") var hadithChainHidden: Bool = false` (Settings:3703)
- `@Setting("showHadithArabicGrade") var showHadithArabicGrade: Bool = false` (Settings:3716)
- `@Setting("showHadithChapterHeadings") var showHadithChapterHeadings: Bool = true` (Settings:3728)

### A. Tab root (`HadithTabRoot`, Al-IslamApp.swift:1229, which hosts `HadithView`)

| # | Element | Controls | Shown when | Simple trim | file:line |
|---|---|---|---|---|---|
| 1 | Title "Al-Hadith" (no display mode set) | none | always | none | HV:1065 |
| 2 | Toolbar | ⋯ More (tap opens the menu; hold switches grid/list), gear (Hadith Settings sheet) | always | none | HV:25-35, 68-81 |
| 3 | YOUR SUMMARY header (accent title, sparkles icon) | Today pill (opens the Daily page), fold arrow. Trash appears only while folded | Hadith of the Day or Last Read exists, and the section is on | Today pill: hadithTodayPill | HV:1347-1358; TabSections.swift:308 |
| 4 | "Hadith of the Day" line: icon, title, reference, 2 lines of Arabic and 2 of English | tap opens the hadith; + expander; hold menu: [Bookmark, Copy], Hide for Today, Delete Forever, Shuffle | daily pick made at launch. The + shows from day 1 because today's pick is already in history (HadithStore.swift:1087) | + : historyExpanders | HV:1367-1403, 1573-1604 |
| 5 | "Last Read Hadith" line | tap; + (only once 2+ books have a saved place) | after use | + : historyExpanders | HV:1409-1427 |
| 6 | Unfolded history rows (date, reference, previews; today's row has a shuffle) | each row; shuffle | after a + is tapped | historyExpanders | HV:1439-1461, 1266-1330 |
| 7 | Capsule row, one line that scrolls sideways | Tutorial, About, Need a Hand?, Stats, History, Topics, Narrators, Hadith Resources (8) | summary open. Tutorial goes once the tutorial is opened; Need a Hand? goes after its first open | Need a Hand?: needAHand; Narrators: hadithNarrators | HV:1465, 1525-1537; TabAbout.swift:288, 549-565, 297 |
| 8 | Tutorial nudge card | Take the Tutorial, close | Simple Mode only | none | HV:794; TabTutorials.swift:746 |
| 9 | BOOKMARKS (count, magnifier, shuffle, fold) and its tiles | each control | after use | count: sectionCounts; magnifier: sectionSearch; shuffle: sectionShuffles | HV:844, 2757-2802 |
| 10 | FAVORITES (accent title, count, shuffle, fold) | none | after use | same as row 9 | HV:849-858 |
| 11 | Four group headers: icon, title, count pill | shuffle (opens a random book) | always | count, shuffle | HV:860-867, 2827-2843 |
| 12 | One book tile: Arabic-Indic number with the Arabic name; "N: English title" (number in accent); "N Chapters • N Hadiths"; calendar icon with "d. 256 AH / 870 CE"; star in the corner | tap opens the book; star toggles favorite; hold menu: [Favorite, Share, View Fullscreen], Scroll To Book | always. The counts line appears once the post-launch shelf sweep records it (HadithStore.swift:376-410) | counts and era: bookStats; outline star: outlineStar | HV:3141-3234, 2917-2939 |
| 13 | Footer under the last group: "The app holds N hadiths in 19 books." | none | always | none | HV:865, 2907 |
| 14 | GRADES header (gray title, checkmark seal) | fold arrow | `showsTabSection(.hadithGrades)`, so on by default | hadithGrades | HV:869, 1486-1494 |
| 15 | Grades chart: title "How each book's hadiths are graded", note, grader picker, color key, one bar per book ("N hadiths") | "Graded by Al-Albani" menu; each bar segment opens that grade's list | counted off the main thread after launch (HV:1201) | hadithGrades | HadithBookPictures.swift:604-639, 570, 434 |
| 16 | Floating search field at the bottom, "Search every hadith" | field | always | none | HV:1030-1064 |
| 17 | On focus: filter row on top, Quick Search Help card with recent searches | filters, −/+, trash | field focused | help text: quickSearchHelp | HV:1012-1022, 491-559 |

There is no About section on the root any more. About is a capsule that opens a page (HV:874-877).

**In list mode** a book is a row instead of a tile: a number pill (tap toggles favorite; badge for favorite or last read), title, counts, era, and the Arabic name with its number. Swipe toward the leading edge to favorite, toward the trailing edge for scroll-to (HV:3065-3117, 2876-2893).

### B. Book screen (`HadithBookView`)

| # | Element | Controls | Shown when | Trim | BV line |
|---|---|---|---|---|---|
| 1 | Inline title (book name) | Back | always | none | 959 |
| 2 | Toolbar | grid/list toggle, gear | always | none | 964; HV:36-65 |
| 3 | Opening card: group name on top, icon, title with Arabic, compiler (English and Arabic) | none | always | none | 36-77 |
| 4 | Card figures: chapters, hadiths, era | none | always | heroStats | 79-85; ArticleDesign.swift:2334 |
| 5 | Show More, then the story, THE NAME MEANS, FULL TITLE, and a NARRATORS IN A CHAIN chart | Show More; Stats (opens the book's Stats page) | not while searching | none | 87-133, 148-274 |
| 6 | LAST READ row (reference, time, previews) | tap | after use | none | 1103-1123 |
| 7 | CHAPTERS header with "N Chapters" and "N Hadiths" pills | none | always | chapterStats | 1530-1546 |
| 8 | One chapter tile: Arabic number with the Arabic name; "N: English title"; "8-58 • 51 Hadiths"; star | tap opens the chapter; star; hold menu: [Favorite, Share, View Fullscreen], [Copy Link, Copy Text], Scroll To Chapter | always | span and count: chapterStats; star: outlineStar | 2073-2268 |
| 9 | Chapter index rail down the edge | drag or tap | books with 30+ chapters | none | 2059-2068, 1295 |
| 10 | NARRATORS: everyone this book's chains name; the hadiths with the most chains | 2 doors | once counted, if the book has chains | none | 1270-1282, 290-312 |
| 11 | Search field, "Search this book" | field | always | none | 1448-1469 |

**In list mode** a chapter is a row: number pill (tap toggles favorite), title, count pill, Arabic name and span, plus the two swipes (1955-2032, 1844-1863).

### C. Reading screen (`HadithChapterView`)

| # | Element | Controls | Shown when | Trim | Line |
|---|---|---|---|---|---|
| 1 | Toolbar: Back; title pill (book in English and Arabic, "Chapter N of M"); gear | title menu: Choose Chapter, Select Hadiths, text size (Arabic A−/A+, English A−/A+), Compact | always | none | BV:3597-3610, 3889-3969 |
| 2 | Progress bar | none | not while searching | none | BV:3553 |
| 3 | Pinned chapter header: number, name, Arabic name, "HADITHS a-b", count pill | none | always | count: sectionCounts | BV:4669-4767 |
| 4 | Top Previous/Next pair (dimmed "First Chapter" at the start) | 2 | book has 2+ chapters | topChapterPair | BV:4075, 4781-4864 |
| 5 | Compilers' chapter headings | Show More, where a heading has opening words | headings on (default true) | none | BV:4384-4418; HadithChapterHeadings.swift:307 |
| 6 | **One hadith card, header line:** citation pill ("12 Sahih al-Bukhari"); "3 of 51" pill; chips: chains·hadiths·books, grade (colored, e.g. Sahih), Agreed upon, Qudsi, narrowness name with medallion, Marfoo‘/Mawqoof, "N narrators"; ⋯ at the top right | pill tap bookmarks (hold opens the actions sheet); each chip opens an explanation card; ⋯ tap opens the menu, hold opens Share | chips need showHadithChainCounts (true) | none | HC:1215-1241, 872-1002; HadithResolvedList.swift:1208-1410 |
| 7 | Card body: note card (after use); Arabic chain card above the Arabic text; English chain card, narrator line, English text; "Grade: …" line with a chain icon at the end | chain cards and grade line open the chain sheet; tap the card to mark it; pinch to zoom; hold opens the actions sheet; swipe one way to bookmark, the other way for Share and Copy | grade line not on al-Bukhari or Muslim; Arabic grade line off by default | none | HC:1243-1484, 681-764 |
| 8 | Narrators door at the chapter's foot | 1 | once counted | none | BV:4105, 347-359 |
| 9 | Bottom Previous/Next pair | 2 | always (2+ chapters) | none | BV:4110 |
| 10 | Hadith index rail | drag or tap | 20+ hadiths | none | BV:4225 |
| 11 | Search field, "Search this chapter" | field | always | none | BV:4185-4202 |

**The card's ⋯ menu** (HC:1643-1770):
1. [Bookmark | Copy | Share]
2. Highlight colors
3. Add Note
4. (divider)
5. See Explanation (if it has one)
6. Chain of Narrators (if known)
7. Study Hadith ▸ Tree of Narrators, Similar Hadiths, Open on Sunnah.com, Summarize with AI
8. (divider)
9. Play Arabic/English, or Stop Reading
10. Select Text

**Holding a card opens a sheet, not a context menu** (HadithActionsSheet.swift:428-449):
- the hadith text, with Show More
- a strip: Play, Bookmark, Note, Copy, Share
- 6 highlight colors
- Study: See Explanation, Chain of Narrators, Tree of Narrators, Similar Hadiths, Open on Sunnah.com, Summarize with AI (Open in Hadith appears only inside study sheets)
- Text: Select Text, Select Hadiths

### 2. ⋯ More menu on the root, in order (HV:1643-1656)
1. Today: only when the Today pill isn't on screen (Simple Mode, or no summary). Not shown on a new install.
2. Tutorial (TabTutorials.swift:716)
3. Need a Hand? (TabTutorials.swift:720)
4. Divider
5. "Show This Tab As": List / Grid (MenuRows.swift:242)

Holding the ⋯ button instead of tapping it switches grid/list ("Show as List"; HV:27).

### 3. Books
There are **19 books in 4 groups**, in this order: THE SIX BOOKS 6, EARLY COLLECTIONS 3, THE FORTY COLLECTIONS 3, OTHER BOOKS 7 (HadithModels.swift:20-26, 171-505). The code comments that say "17 books" are out of date. Favorites, once there are any, add a FAVORITES group above these.

### 4. Tappable controls before any menu is opened
- **A:** about 24 distinct kinds. Counting every one: about 59 (19 tiles × 2), plus the grade-bar segments.
- **B:** about 11 kinds (al-Bukhari has 97 tiles × 2).
- **C:** about 23 kinds, 10–12 of them on each card.

### 5. Same destination reachable twice on one screen
- **A:**
  - Tutorial and Need a Hand? are both capsules and ⋯ items.
  - Grid/list is both the ⋯ hold and a ⋯ item.
  - A book's favorite is both the tile star and the tile's hold menu.
  - The day's hadith opens from its line and from today's unfolded row, and the Today page also shows it.
  - The + history rows overlap with the History capsule.
  - The GRADES chart is the same view as the first chart on the Stats page (HadithBookPictures.swift:601-603). Its grader picker repeats the Hadith Grades setting behind the gear.
- **B:**
  - The chapter and hadith counts appear in the card figures and again in the CHAPTERS pills.
  - The title appears in the nav bar and in the card.
  - A chapter's favorite is both the star and the hold menu.
  - After use, the LAST READ row and that chapter's tile open the same chapter.
- **C:**
  - The chain sheet opens from up to 5 places on one card: both chain cards, the grade line, the ⋯ menu, the hold sheet, plus a chip card's open button.
  - Bookmark: pill, ⋯, swipe, hold sheet, and choosing a highlight color.
  - Share: ⋯ hold, ⋯ item, swipe, hold sheet.
  - Copy: ⋯, swipe, hold sheet.
  - Tree of Narrators: ⋯, hold sheet, counts-chip card.
  - Changing chapter: top pair, bottom pair, Choose Chapter.
  - Select Hadiths: title menu and hold sheet.
  - The chapter number shows in the title pill and the pinned header. The count shows in the pinned header and in each "N of M" pill.

### 6. What I couldn't determine
- How many books the grades chart draws. It depends on the shipped grade data (`isWorthDrawing`, HadithBookPictures.swift:419).
- The exact hadith total in the shelf footer. It comes from a data file.
- Which chips a given card shows. That varies per hadith.
- Whether the Hadith Resources capsule shows depends on `IslamView.resourceInfo` finding the linked resources; I assumed it does.
- I assumed the daily pick resolves at launch, as the code intends. If it doesn't, YOUR SUMMARY is hidden, the capsules stand alone, and Today moves into ⋯.
- The root title's large/inline mode isn't set in code, so it's the system default.

## Islam tab root: what it shows and how its destinations are organized

I only read code; nothing was built or run. The root is `IslamView` in /Users/theabubakrabu/Downloads/Islam/Al-Islam-iOS/iPhone/Islam/IslamView.swift (3,337 lines). `IslamTabRoot` (iPhone/Al-IslamApp.swift:1235) only wraps it. The Al-Islam iPhone target compiles with `HAS_QURAN HAS_HADITH HAS_ADHAN` (Al-Islam.xcodeproj/project.pbxproj:5484), so the locators, Quran Words, Word of the Day and the Tajweed Course (its pack ships in Resources/Data/Quran) are all present. File:line below refers to IslamView.swift unless another file is named. Another session has uncommitted edits in Settings.swift, so its line numbers may shift.

### 1. Root elements, top to bottom (fresh install, Simple Mode off, nothing favorited)

| # | Element | Controls inside | Shown when | Simple trim | file:line |
|---|---|---|---|---|---|
| 0 | Title "Al-Islam" | none | always (no display mode set in this file) | none | 1169 |
| 0a | Leading ⋯ More menu | menu; holding it switches grid/list ("Show as List") | always, except while a search query is typed | none (Simple adds "Today" to it) | 1175-1183 |
| 0b | Trailing gear | opens Islam Settings as a sheet | always | none | 1174; Settings/Pages/SettingsIslamView.swift:482-537 |
| 1 | "New to the Islam tab?" card | Take the Tutorial, × | **Simple Mode only**, until the tutorial is answered | `.needAHand` (this one is shown *because of* Simple) | 1053; Settings/Pages/TabTutorials.swift:737-750 |
| 2 | TODAY | Header: accent "TODAY" plus a **Show All** pill (opens the Today screen). One row: Dua of the Day (label, situation, 2 lines Arabic, 2 lines English, chevron; opens that dua's collection), a divider, then two tiles side by side: NAME OF ALLAH (opens 99 Names at that name) and WORD OF THE DAY (opens the word's detail). Then a sideways-scrolling capsule row: **Tutorial, About, Need a Hand?, Stats** | Always. Each piece appears once its data pack has loaded. Word tile needs `@Setting("showWordOfTheDay") var showWordOfTheDay: Bool = true` (Settings.swift:3232) | `.cardTodayPills` removes Show All; `.needAHand` removes that capsule | 1060-1067; Islam/Daily/DailyHub.swift:625-940 |
| 3 | START HERE (a guided path) | "n of N" count, Hide, 5–6 step rows (one jumps to the Quran tab) | Only if the welcome's About You question was answered Revert, Just getting started or Learning about Islam. Defaults: `@Setting("userBackground") var userBackgroundRaw: String = ""`, `@Setting("startHereHidden") var startHereHidden: Bool = false` (Settings.swift:4557, 4559) | none | 1764-1800; AboutYouView.swift:88-130 |
| 4 | FAVORITES | collapsible header with count; tiles | After use (at least one star). `@AppStorage("showIslamFavorites") private var showIslamFavorites = true` (877) | count pill (`.sectionCounts`) | 1427-1440 |
| 5–9 | ARABIC & TAJWEED, WORSHIP & REMEMBRANCE, TOOLS, FAITH & KNOWLEDGE, PROOFS & DAWAH | Header: icon, title, count pill. Grid of tiles | Always. In a non-English interface, FAITH and PROOFS headers also carry an "English only" tag | TOOLS: `.foldedGroups` | 1442-1456; groups 749-803 |
| 10 | ASK AI | one full-width row, no count | Only where Apple Intelligence is ready (`OnDeviceAsk.isAvailable`, 722) | `.foldedGroups` | 872 |
| 10b | More Resources row | opens a screen holding TOOLS and ASK AI | **Simple only** | `.foldedGroups` | 1458-1462, 1513-1531 |
| 11 | PROPHET MUHAMMAD ﷺ QUOTE card | long-press: Copy Text; one light sweep plus a turning ring | always | `.prophetQuote` (dropped entirely) | 1095-1098, 2824-2890 |
| 12 | AL-ISLAMIC APPS | 3 app cards (Al-Adhan, Al-Islam, Al-Quran; tap opens the App Store, hold offers Copy Link / Copy Icon) and Learn More (opens the welcome as a sheet). Yellow-to-green gradient | always | `.appsSection` | 1102-1105, 3065-3148 |
| 13 | Floating search bar at the bottom | "Search articles, duas and more"; shrinks while scrolling down | always | never hidden | 1189-1197 |
| 14 | Filter bar at the top | Search In, Topics, Match… | only while a query is typed | none | 1185 |

### 2. Every resource the root opens (grouped, grid, on-screen order)

| # | Title | Section | What it is |
|---|---|---|---|
| 1 | Arabic Alphabet | Arabic & Tajweed | Letters, forms, diacritics, signs |
| 2 | Arabic Practice | Arabic & Tajweed | Reading test, drills, tongue twisters |
| 3 | Arabic Grammar | Arabic & Tajweed | Nouns, verbs, endings |
| 4 | Quran Words | Arabic & Tajweed | The 500 most common words |
| 5 | Tajweed Foundations | Arabic & Tajweed | Every tajweed rule, one page each |
| 6 | Tajweed Course | Arabic & Tajweed | Lessons with quizzes |
| (7) | Qiraat Explorer | Arabic & Tajweed (full-width row) | Where the riwayat differ. **Off by default**: `@Setting("showOtherQiraatReciters") var showOtherQiraatReciters: Bool = false` (Settings.swift:3342) |
| 8 | Dua & Supplications | Worship & Remembrance | Authentic duas with sources |
| 9 | Dhikr & Remembrances | Worship | Morning, evening, daily dhikr |
| 10 | Tasbih Counter | Worship | Tap counter |
| 11 | 99 Names of Allah | Worship | Names with meanings |
| 12 | Islamic Journal | Worship | Notes from khutbahs and classes |
| 13 | Rakah Counter | Worship | Counts rakahs while praying |
| 14 | Zakah Calculator | Tools | What you owe |
| 15 | Inheritance Calculator | Tools | Quranic shares of an estate |
| 16 | Hijri Date Converter | Tools | Hijri ↔ Gregorian |
| 17 | Masjid Locator | Tools | Mosques nearby |
| 18 | Halal Food Locator | Tools | Halal food nearby |
| 19 | Islamic Wallpapers | Tools | Wallpapers to save |
| 20 | Pillars & Beliefs | Faith & Knowledge | Five Pillars, Six Beliefs |
| 21 | How-To Guides | Faith | Wudu, salah, Jumuah… |
| 22 | Sunnahs of the Prophet | Faith | His day, waking to sleeping |
| 23 | Stories of the Prophets | Faith (row of 2) | Adam to Isa |
| 24 | Sahabah, Ahlul Bayt & Salaf | Faith (row of 2) | The first generations |
| 25 | Preservation of the Quran | Faith (row of 2) | How the Quran was kept |
| 26 | Science of Hadith | Faith (row of 2) | How hadith are graded |
| 27 | Proving Islam | Proofs & Dawah | The case that Islam is true |
| 28 | The Domino Process | Proofs | From reality to a Creator to Islam |
| 29 | Refuting Religions | Proofs | Other faiths answered |
| 30 | Miracles of the Quran | Proofs | Signs in creation, science, history |
| 31 | Miracles of the Prophets | Proofs | Signs given to the prophets |
| 32 | Prophecies of the Prophet | Proofs | What he foretold |
| 33 | Ask AI | Ask AI (full-width row) | On-device chat |

**Total on a fresh install: 31 resources plus Ask AI = 32.** Without Apple Intelligence it is 31; with Qiraat switched on, 33. Items 20–32 (except none) read English only. Titles and subtitles are at 242-447; the section each belongs to is at 648-674.

TODAY's own doors open further pages: the Today screen, a dua collection, a Name, the Word detail, About Islam, Islam Stats, the tutorial and Need a Hand?.

### 3. "Group by Subject"

- **Groups in order, with counts:** ARABIC & TAJWEED 6 (7 with Qiraat) · WORSHIP & REMEMBRANCE 6 · TOOLS 6 · FAITH & KNOWLEDGE 7 · PROOFS & DAWAH 6 · ASK AI 1.
- **Default is grouped, as a grid:**
  - `@Setting("islamGroupResources") var islamGroupResources: Bool = true` (Settings.swift:3831)
  - `@Setting("gridModeIslamRaw") var gridModeIslamRaw: Int = -1` (3807), read as `get { gridModeIslamRaw != 0 }` (3822), which means grid. `migrateGridModes` also stores 1 on a new install (3864-3876).
- **Layout:** 3 tiles across, 2 across at accessibility text sizes.
- **Flat ("One Section"):** one ISLAMIC RESOURCES section in the same order. That gives 10 rows of 3, then Prophecies of the Prophet alone as a full-width row (the leftover rule), then Ask AI (823-874).

### 4. The ⋯ More menu, in order (1988-2016)

1. "Today": **Simple only** (1992-1998).
2. Tutorial (TabTutorials.swift:715).
3. Need a Hand? (TabTutorials.swift:719).
4. A divider (2000).
5. "Show This Tab As": List | Grid (2001; MenuRows.swift:242-258).
6. "Resources": One Section | By Subject (2004-2015).

Holding the ⋯ button itself toggles grid/list (1178).

### 5. What one resource shows

- **Grid tile:** a 32 pt icon chip in the accent colour, a two-line title with a chosen line break, and **no caption**. A star sits top-right: an outline in grey, filled in the accent once favorited (Simple hides the outline, `.outlineStar`). In a non-English interface an "EN" tag sits top-left. A favorited tile gets an accent tint (1701-1735).
- **Full-width row** (Ask AI, Qiraat, leftovers): chip, title, a one-line caption, the English-only tag and the star (1654-1698).
- **List mode:** a 29 pt chip, title and caption (up to two lines), with swipe-to-favorite (1577-1590).
- **Long-press:** Favorite/Unfavorite, then Share Link (Share Link is left off for the Journal) (884-903).
- There are no "new" or count badges on tiles.

### 6. Counts (fresh install)

- **Sections:** 8 visible: TODAY, five subjects, quote, apps. 9 with Ask AI, plus START HERE if About You put it on.
- **Resource openers:** 32 (31 tiles and 1 Ask AI row).
- **Other tap targets on top of that:** 4 in TODAY's row and header (dua, two tiles, Show All), 4 capsules, 4 in the apps card.

### 7. Overlaps

**On the root itself:**
- No resource sits in two subject groups.
- These repeat by design: FAVORITES; Start Here steps (Pillars, How-To, Alphabet, Duas; or Pillars, Miracles of the Quran, Prophecies, Proving Islam, 99 Names); TODAY's Name tile, which opens 99 Names; and Dua of the Day, which opens inside Dua & Supplications.
- The "Al-Islam" app card links to this same app.

**Close in subject:**
- Tajweed Foundations / Course; Dhikr / Tasbih; Alphabet / Practice.
- Proving Islam opens Miracles of the Quran and Prophecies articles (Proofs/ProvingIslamView.swift:213, 329-336).

**Shared with other tabs:**
- **Quran tab:** its Resources page lists Alphabet, Practice, Grammar, Quran Words, both Tajweed resources, Preservation and Miracles of the Quran (Settings/Pages/TabAbout.swift:407-410). Qiraat Explorer is also a Quran summary door (Quran/QuranView.swift:2088), and the Today screen opens from there too (2089).
- **Adhan tab:** Dhikr After Prayer, Dhikr, Tasbih, Rakah, Masjid Locator and How-To (TabAbout.swift:403-404). Its calendar opens the Hijri Converter (Adhan/Calendar/CalendarView.swift:189), and a prayer's detail opens How-To articles (Adhan/Prayers/PrayerList.swift:2130).
- **Hadith tab:** Duas, Science of Hadith, Sunnahs, Sahabah and Prophecies (TabAbout.swift:414-415).
- **Settings tab:** has its own copy of the AL-ISLAMIC APPS card.

On "gold and green": that pair is already Al-Islam's identity in the code. The Islam tint is gold `Color(red: 0.98, green: 0.75, blue: 0.18)` with `islamSecondary = Color.green` (Settings/SettingsSearch.swift:325-326), and the apps card uses a yellow-to-green gradient.

### 8. What I could not settle

- **Ask AI** shows or not depending on the device (iOS 26 with Apple Intelligence on).
- **START HERE** depends on how the welcome's About You question was answered; Skip saves nothing, so it stays hidden.
- **Title size:** no large or inline title is set here, so it falls back to the system default. I haven't confirmed that visually.
- **Rendered heights and spacing** are unknown because nothing was run.
