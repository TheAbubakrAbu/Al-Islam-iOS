# Settings Redesign: simple on top, everything underneath

Design written 2026-12-13. Built from three rounds of real-screen previews (the throwaway `-settingsProbe` code, DEBUG only), compared in `~/Downloads/claude-screenshots/Al-Islam-iOS/settings-redesign/`. The plan to build it will be `Docs/Product/Settings Redesign Plan.md`.

## 1. Why

Abu, 2026-12-13: "Consistency between all settings pages... reorganized and better improved and be simpler and pretty and clear and organized." And: "I also want it to have a lot of features and customizations... all of it secondary... maximize customizable... without being overwhelming."

That is the app's motto (`~/.claude/CLAUDE.md`, "simple on top, powerful underneath"). The December sweep of every settings page found where the pages break it:

- **The settings themselves come late.** On every area page the DISCOVER and NEED A HAND? sections take about half the page (3 of 6 screens on Prayer Settings). Four of the DISCOVER rows (the tutorial, Tips & Tricks, Unique Features, Beginner Features) repeat on six pages.
- **The everyday choices are one push down.** Changing the reciter, the Quran layout or the Asr time means opening a page of fifteen options to find one.
- **The home page is long.** It runs about 8 screens. Appearance (the theme segment, 12 swatches, a hadith quote, two tiles) and the credits are drawn inline on it.
- **Captions run long.** Most are 2 to 4 lines; Test Mode's is 7. The Uthmani script history (about 15 lines) is printed under the font picker on three Arabic Text pages.
- **The grammar drifts.** Simple Mode and Widgets use tab-root icon headers on pushed pages. The Need a Hand? rows look like rows but cannot be tapped. The help card is called DISCOVER, LEARN MORE or ABOUT depending on the page. Action rows mix icon and no icon.

Nothing is removed. Every setting stays, as capable as it is today; most of them move one level down.

## 2. Decisions

| Question | Answer |
|---|---|
| Settings home | Option A (Abu, 2026-12-13: "I like A"): no Essentials card on the home. Profile tiles, the five areas, GENERAL, HELP, ABOUT, the Al-Islamic Apps. |
| Essentials | At the top of EACH area page, not on the home (Abu: "at the top of EACH settings like for quransettings at the top of that"). |
| The area pages | They all stay: Notifications, Prayer, Quran, Hadith, Islam (Abu: "I still want settings for adhan Quran Hadith Islam"). |
| Long sub-pages | Option A of the Reading View preview: the everyday settings, then a More Options door to a page holding the rest (Abu: "do whatever u think is best"). Chosen over expanding in place (B) because a door is the pattern every other level already uses, and over showing everything (C) because C only shortens the captions. |
| Help | One Help & Tips row at the foot of each area page, in place of DISCOVER and NEED A HAND?. It opens a page holding exactly what those two sections hold today. |

## 3. The page pattern

Every area page and every sub-page keeps this order. A page leaves out what it does not have; it never reorders.

1. **The master switch**, if the page has one (Allow Notifications, Nagging Mode, Traveling Mode). A section of its own, as the iOS Settings app does.
2. **ESSENTIALS** (area pages) or the **everyday settings** (sub-pages): what most people change, three to five rows.
3. **The doors**, grouped under the headers each page has today (READING, PRAYER TIMES, MORE).
4. **ON THE X TAB**: the switches that decide what the tab shows (`TabSectionsSettingsSection`), where the page has them.
5. **Help & Tips**: one row, last.

Sub-pages with more than about one screen of settings split at step 2: the everyday settings stay on the page and the rest go behind a **More Options** door placed after them. A page that already fits on one screen stays as it is.

## 4. Row grammar

| Row | Look |
|---|---|
| Essentials, a door | Colored chip, title, the current value in gray, chevron. No caption. (`SettingsRowLabel` with `value:`) |
| Essentials, a short choice | Colored chip, title, a menu picker showing the value in the accent with ⌃⌄. No caption. |
| Essentials, a switch | Colored chip, title, the switch. No caption. |
| A door below Essentials | Chip, title, a one-line caption saying what is behind it, chevron. As today. |
| A switch or control on a sub-page | Title, at most one caption line. The longer explanation goes to the page footer or to Help & Tips. |
| Help & Tips | `questionmark.circle.fill` chip in the area's tint, "Help & Tips", caption "Tips, the tutorial, answers". |

- **Menu or door.** A menu when the choice is a short list that needs no explanation (Layout, Asr Time, Adhan Sound). A door when the choice needs its own page (the twenty calculation methods, the reciters with their downloads).
- **Doors and menus look different on purpose.** A door's gray value and chevron say "opens a page"; a menu's accent value and ⌃⌄ say "choose here". This is the HIG's split between a navigation row and a pop-up button, and the iOS Settings app draws them the same way.
- **One chip style in a card.** Every row in an Essentials card carries a chip. The plain accent symbol `SettingsToggle` draws today is not mixed into a card of chips; the build adds a chip option to `SettingsToggle` and a matching menu-picker row, both in `SettingsControls.swift`.
- **An Essentials row is a shortcut.** Each one also keeps its home on its full page (Adhan Sound stays on Notifications; Asr Time stays on Calculation Method). Both read the same setting.
- **Headers.** Plain uppercase text on every pushed page. Icon headers (`SectionIconHeader`) only on the Settings home, the tab root.

## 5. Each page

### Settings home

Changed 2026-12-28: Notifications has a card and a color (purple) of its own, the areas' card has no header, and Storage (added since), Open App Settings and Reset All Settings are on the last card, now THE APP. Design Grammar 8b has the rule.

1. Profile tiles, as now; since 2026-12-15 the Your Stats card (You in Numbers until 2026-12-16) (the week drawn small) sits under the three in the same row.
2. The five areas, as now (grid by default, list in list mode, the sidebar on iPad and Mac).
3. **GENERAL**: Appearance ›, Language, Widgets ›, Simple Mode › (value On or Off), Open App Settings (the Settings app's page for Al-Islam: permissions and the system's own language choice).
4. **HELP**: Tips & Tricks ›, Tutorials ›, What's New.
5. **ABOUT**: About Al-Islam › (the credits, website, contact and version, moved off the home), Leave a Review, Reset All Settings.
6. Al-Islamic Apps, as now.

What moves: the Appearance controls go behind the Appearance door (the page exists, `.appearance`). The ONLY IN AL-ISLAM spotlight cards move to the top of Tips & Tricks. About Al-Islam opens the same screen as the ⓘ in the toolbar (`AboutAppView`), pushed instead of in a sheet. The Simple Mode and Widgets sections become one row each. Estimated length: 4 to 5 screens, from 8.

### Notifications

1. Allow Notifications, its own section, as now. Off, the page is the switch alone, as now.
2. The permission card, only while permission is missing.
3. **ESSENTIALS**: Prayer Notifications › (its summary as the value), Adhan Sound (menu).
4. **ADHAN**: what the chosen adhan does (Preview Sound, Play Automatically, Play in Silent Mode), shown only when a recording is chosen, as now.
5. (Since 2026-12-22 there is no fifth section: Nagging Mode is a switch inside Prayer Notifications, with Nagging Options behind it, and Sunnah Reminders is an ESSENTIALS row.)
6. **ALERT TONE** and **THE ISLAMIC CALENDAR**, as now. Alert Tone stays here, beside its own preview: it is for prenotifications and the optional times, not an everyday choice.
7. Help & Tips.

### Prayer Settings (previewed)

1. **ESSENTIALS**: Notifications › (On or Off; it shows everywhere, as the old NOTIFICATIONS section did: `showNotifications` is stored but never read), Calculation Method › (the short name, "ISNA"), Asr Time (menu: Standard, Hanafi; keyed `asr.standard` and `asr.hanafi`, since a bare "Standard" means other things elsewhere), Adhan Sound (menu), Layout (menu, moved up from LAYOUT).
2. **PRAYER TIMES**: Traveling Mode, Flight Mode, Optional Prayers, Manual Offsets, Custom Prayer Names. (Calculation Method leaves this card: it is in Essentials.)
3. **MORE**: Sky, Prayer Tracker.
4. **ON THE ADHAN TAB**, as now.
5. Help & Tips.

About 3 screens, from 6.

### Quran Settings (previewed)

1. **ESSENTIALS**: Reciter › (the reciter's name), Layout (menu: Text List, Mushaf Pages; moved up from LAYOUT), Show Translation (off Hafs: dimmed, as the English Text page does), Tajweed Colors.
2. **READING**: Recitation, Reading View, Arabic Text, English Text, Test Mode.
3. **MORE**: Highlight Themes, Sunnah Reminders, Favorites and Bookmarks.
4. Help & Tips.

About 2 screens, from 4.

### Hadith Settings

1. **ESSENTIALS**: Show English, Chain of Narrators (menu: Above, Below, Hidden), Show Hadith of the Day.
2. **READING**: Reading View, Arabic Text, English Text.
3. **ON THE HADITH TAB**, as now.
4. Help & Tips.

### Islam Settings

1. **ESSENTIALS**: Text Size › (the current size as the value), Arabic Font (menu), Article Length (menu: Short, Full, Diagrams), Grid Mode.
2. **READING**: Arabic Text, Alphabet. (Text Size leaves this card: it is in Essentials.)
3. **MORE**: Libraries, Sunnah Reminders, About You.
4. Help & Tips.

### Sub-pages

Each family is done in turn (phase 2): the everyday settings on the page, the rest behind More Options, every caption cut to one line. Reading View is the model (preview A). What phase 2 built (2026-12-13):

- **Quran, Reading View**: ON THE QURAN TAB (Show Full Surah Details, Show Ayah of the Day), READING (Highlight Allah, Show Page and Juz Dividers, Show Similar Ayah Counts), then More Options holding DAILY CARDS (Turn Over at Fajr, where the prayer times ship) and AYAH ACTIONS (Keep Sheet Open, Keep Sheet Open While Playing, Keep Screen On). Three screens became one.
- **Quran, Arabic Text**: ARABIC TEXT, FONT (the picker and About the Scripts), SIZE, TAJWEED, LEARNING, then More Options holding the font details (Dots Under the Last Yaa, Letters Side by Side, Hijazi marks, Uthmani script style), PAGES (Fit Page, Two-Page Spread), LETTERS AND MARKS (Hamzat al-WaSl, Hide Tashkeel, Hide Dots, English Ayah Numbers) and RIWAYAH. Eight screens became three.
- **Notifications, Prayer Notifications**: the wording switches (Show English Meanings, Say When Each Prayer Ends, Isha Ends At) moved behind More Options.
- **Appearance, Look and Feel**: WHEN THE APP OPENS (Al-Islam only), HOW IT LOOKS (Show Liquid Glass with its Low Power switch, Show Juz Numbers), HOW IT FEELS, SCREEN, NEED A HAND?, then More Options holding LISTS (Default List View, Show Side Numbers), LIQUID GLASS (Liquid Glass Everywhere, while the glass is on) and REPLAY (the launch screen, the welcome). Its page is `SettingsAppearancePage.lookAndFeelMore`; Appearance lists only `rootPages`, so the case adds no row there.
- **Prayer, Hadith and Islam pages**: captions only. Their long pages (Prayer Calculation's twenty methods, Hadith Arabic Text) are long because of one list or picker, not because of rarely used switches.
- **The script history** that was printed under the font picker on the three Arabic Text pages (Quran, Hadith, Islam) is an **About the Scripts** door in the FONT section. It opens one page: the rasm that every face shares, then each of the five faces with the basmalah drawn in it and its history.

Rules this phase settled:

- **A caption is one line**, about 45 characters in English on an iPhone 17 Pro. The longer explanation becomes the section footer, or goes.
- **A segmented picker's footer reads the chosen value**, one line per choice (Article Length, Keep Screen On), rather than explaining every choice at once.
- **A privacy note stays visible**: the Weather switch lost its caption and its Apple Weather note became the WEATHER section footer.
- **The More Options row** is `MoreOptionsSection`: an `ellipsis` chip in the area's tint, "More Options", and a caption naming what is behind it. It is always the last section above Help & Tips. On the watch, which has no doors, the same sections stay inline.

The pages that already fit one screen (Recitation, Favorites and Bookmarks, Optional Prayers, Custom Prayer Names and others) only got the caption and header pass.

## 6. What follows a moved setting

Everything that points at a setting follows it in the same change, or the door lands on the wrong page:

- **Settings search**: `SettingsSearchEntry.all` and each page's scoped search (`resolveSearchDestination`). A setting behind More Options gets a destination that opens that page.
- **Tips and tutorials**: every `TipCatalog` and `TabTutorials` "Show me" destination, and the spotlight cards.
- **Help doors**: `HelpDoors.swift`, whose rows now live on the Help & Tips page.
- **Simple Mode**: the trims in `SimpleTrims.swift` that hide a row by name.
- **The iPad and Mac split view**: every new home row is a `splitResourceLink` there. The Prayer page's Notifications row shows there too, as the old section did.
- **Saved links**: Ask AI transcripts cite a setting by its id (path plus English title). An entry that moves one page deeper still resolves (`SettingsSearchEntry.movedDown`); any other move needs the old id mapped by hand. The on-device AI index carries a checksum of its texts in its version, so a moved entry rebuilds it.
- **The DEBUG launch arguments** (`-settingsOpen`, `-launchQuranSettingsReading` and the rest) keep landing where they say.
- **Strings**: reuse existing catalog keys where the words are the same ("Reciter", "Layout", "Adhan Sound" exist). New strings get all 14 languages (`Scripts/localize_catalog.py`). One session saves the catalog at a time.
- **The sibling apps**: Al-Adhan and Al-Quran share these files. The per-app flags (`HAS_ADHAN`, `HAS_QURAN`, `HAS_HADITH`) gate each Essentials row as they gate its door today.
- **The watch**: its settings lists keep their current layout; the Essentials cards are iOS only, like the doors' captions.

## 7. Phases

1. **The home and the five area pages**: the row components, ESSENTIALS, Help & Tips, the home's GENERAL, HELP and ABOUT, and the What's New line for 4.6.9. The throwaway preview code (`probeAreaSections`, `readingProbe`) is deleted here; the older DEBUG `-settingsProbe` argument is a different thing and stays.
2. **Sub-pages, one family at a time**: Prayer, Notifications, Quran, Hadith, Islam, Appearance. Everyday settings, More Options, one-line captions.
3. **The sweep**: headers, action rows, captions everywhere; `Docs/Engineering/Design Grammar.md` section 8 rewritten to this pattern. Dead code left by phase 1 goes: `SimpleModeSection`'s What Moves Where row (`showsCatalogRow`, `splitCatalogRow`, `catalogRowTitle` and the caption that names it; the page is the only user now), the watch-only branches of `creditsSection`, and `WidgetsSettingsSection`'s body.

What phase 3 built (2026-12-13):

- **Action rows have one look** (`SettingsActionLabel`): an accent symbol and accent title, an optional gray caption, no chip, no chevron; red when destructive. Used for Refresh Widgets, Back Up Now, Set Up iCloud Backup, Set Home City, Restore Default Colors, Reset to Default Names, Flight Mode's Open Settings and End Flight Mode, the About page's Leave a Review, Share, Website and Contact, and the two replay rows. Before it, Refresh Widgets looked like the how-to rows above it that cannot be tapped, and the About page's links looked like doors. The Settings home keeps chips on its actions, as a tab root.
- **Widgets** is three cards: an All Widgets door (how to add one, then the catalog of what each widget shows), WHAT THE WIDGETS SHOW (the two switches), MORE (the six doors) and Refresh Widgets. Twelve screens became three. The catalog's group symbols went with the icon headers.
- **Simple Mode** lost its icon header and the What Moves Where row; the switch reads "Keep each tab to its essentials" and the footer says the list below is where everything went. The surface headers are plain.
- **The replay rows** (Play the Launch Screen, Show the Welcome Again) are one shared view on Tutorials and on Look and Feel's More Options.
- **About Al-Islam**: View Credits is a door in its own card.
- **Captions**: the optional prayers, Remind a Day Before, the home's Tutorials row, About You's Start Here (whose footer now says it does not change which tab the app opens on).
- **Dead code gone**: `creditsSection` is watch only, the iOS credits tiles and `viewCreditsButton` are deleted, `WidgetsSettingsSection` is `WidgetsSettingsDoor` (the home row's title, symbol and caption).
- **Stale texts fixed**: the Quran tutorial's last card names Arabic Text's More Options for Show Riwayah / Qiraah; the Hamzat al-WaSl lesson and article give the path Arabic Text → More Options; the Simple Mode tip names the Simple Mode page.
- `Docs/Engineering/Design Grammar.md` section 8 is rewritten to this pattern.

Each phase builds, passes the unit tests that read settings (`SimpleModeTests`, `SimpleTrimCatalogTests`, `TabTutorialsTests`, `LocalizationCoverageTests`), and gets before and after screenshots of every page it touches.

## 8. Not in scope

- New settings or features.
- The readers' own sheets and menus (the Quran reader's title menu, the ayah sheet).
- The watch's settings layout.
