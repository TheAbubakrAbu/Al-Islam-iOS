# Settings Redesign Implementation Plan (phase 1)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The Settings home in its option A shape, and ESSENTIALS plus one Help & Tips row on the five area pages.

**Architecture:** Three shared pieces (a chip switch, a chip menu row, the ESSENTIALS section) in `SettingsControls.swift`, and one Help & Tips row and page beside `TipsSection`. Each area page's root then swaps its tips and Need a Hand? sections for that row and opens on ESSENTIALS. The home loses its inline Appearance, Simple Mode, Widgets, spotlight and credits sections for three short cards of doors (GENERAL, HELP, ABOUT).

**Tech Stack:** SwiftUI (iOS 15+, the watch untouched), XCTest, the string catalog `Resources/Localizable.xcstrings` (14 languages).

**Spec:** `Docs/Product/Settings Redesign Design.md`

## Global Constraints

- iOS only: every new row sits inside `#if os(iOS)`; the watch's lists keep their current layout.
- The per-app flags gate each row as they gate its door today: `HAS_ADHAN`, `HAS_QURAN`, `HAS_HADITH`.
- ESSENTIALS rows have no caption. Doors below keep their one-line caption.
- Pushed pages use plain `Text` headers; `SectionIconHeader` only on the Settings home.
- Every new user-facing string goes into the catalog with all 14 languages; reuse existing keys where the words match. One session saves the catalog at a time.
- No em dashes anywhere, code comments included.
- The `-settingsProbe` code (three DEBUG extensions and their call sites) is deleted.

## Review Focus

1. **Simple Mode hides the tips rows** (`.pageTipsRows`): the Help & Tips page must never open empty. On Notifications, which has no Need a Hand? section, the row is left out in Simple Mode.
2. **The iPad and Mac split view**: every home door that pushes is a split selection (`splitResourceLink`), and Prayer Settings' Notifications row always shows, as the old section did (`showNotifications` is stored but never read).
3. **A riwayah other than Hafs**: Show Translation is dimmed, as the English Text page's switch is.
4. **Simple Mode on the home**: the spotlight cards stay hidden on the Tips & Tricks page (`.spotlightCards`), and Tips & Tricks and Tutorials stay on the home.
5. **iOS 15** (no programmatic push): the spotlight cards fall back to rows on the Tips & Tricks page, as they did on the home.

---

### Task 1: Shared rows

**Files:**
- Modify: `iPhone/Settings/SettingsControls.swift` (`SettingsControlLabel`, `SettingsToggle`; new `SettingsMenuRow`, `EssentialsSection`)

**Interfaces:**
- Produces: `SettingsToggle(_ title: String, caption: String? = nil, systemImage: String? = nil, chipTint: Color? = nil, isOn: Binding<Bool>)`; with `chipTint`, the symbol draws as an `AccentIconChip` in that tint.
- Produces: `SettingsMenuRow<Selection: Hashable, Options: View>(_ title: String, systemImage: String, tint: Color, selection: Binding<Selection>, @ViewBuilder options: () -> Options)`: a `.menu` Picker whose label is the chip and title, accent tinted, a haptic on every change.
- Produces: `EssentialsSection<Content: View>(@ViewBuilder content: () -> Content)`: `Section(header: Text("ESSENTIALS"))`, accent tinted.

- [ ] Build. Expected: `** BUILD SUCCEEDED **`, existing `SettingsToggle` call sites unchanged.

### Task 2: Help & Tips

**Files:**
- Modify: `iPhone/Settings/Pages/TipsAndTricks.swift` (new `HelpAndTipsRow`, `HelpAndTipsView`; `TipArea.helpDoorArea`; the tip and tutorial entries' paths)
- Modify: `iPhone/Settings/SettingsView.swift` (`Destination.helpAndTips(TipArea)` and its icon)
- Modify: `iPhone/Settings/SettingsSearch.swift` (scope, `view(for:)`)
- Modify: the four "Need a Hand? on the X Tab" entries (Adhan, Quran, Hadith, Islam pages) to `.helpAndTips(area)`, path "X Settings → Help & Tips"
- Test: `UnitTests/TabTutorialsTests.swift` (added to the existing file: a new test file must be registered in the project file, which other sessions edit at the same time)

**Interfaces:**
- Produces: `HelpAndTipsRow(area: TipArea, resolve: (SettingsSearchEntry.Destination) -> AnyView?)`, a section holding one door: chip `questionmark.circle.fill` in `area.tint`, title "Help & Tips", caption "Tips, the tutorial, answers". Empty in Simple Mode when `area.helpDoorArea == nil`.
- Produces: `HelpAndTipsView(area:resolve:)`, titled "Help & Tips": `TipsSection(area:resolve:)` then `HelpDoorsSettingsSection(area:)` when the area has one.
- Produces: `extension TipArea { var helpDoorArea: HelpDoorArea? }` (adhan, quran, hadith, islam map across; notifications and app are nil).

- [ ] **Write the failing tests** in `TabTutorialsTests`:
  - `testHelpDoorAreaMapping`: `.adhan`, `.quran`, `.hadith`, `.islam` map to the same-named `HelpDoorArea`; `.notifications` and `.app` map to nil.
  - `testNeedAHandEntriesOpenHelpAndTips`: every `SettingsSearchEntry.all` entry whose English title starts with "Need a Hand? on the" has a `.helpAndTips` destination and a path ending in "→ Help & Tips".
- [ ] Run them (`-only-testing:UnitTests/TabTutorialsTests`). Expected: they fail to compile (`helpDoorArea`, `.helpAndTips` missing).
- [ ] Implement the interfaces above.
- [ ] Run them. Expected: PASS.

### Task 3: The five area pages

**Files:**
- Modify: `iPhone/Settings/Pages/SettingsQuranView.swift` (`rootSections`; `readingModeSection` deleted)
- Modify: `iPhone/Settings/Pages/SettingsAdhanView.swift` (`SettingsAdhanView.rootSections`, `NotificationView.enabledNotificationSections`)
- Modify: `iPhone/Settings/Pages/SettingsHadithView.swift` (`settingsList`)
- Modify: `iPhone/Settings/Pages/SettingsIslamView.swift` (`settingsList`)

**Interfaces:**
- Consumes: Task 1's three pieces, Task 2's `HelpAndTipsRow`.

Each root is: ESSENTIALS, the doors it has today (minus the door Essentials now holds), ON THE X TAB where it has one, `HelpAndTipsRow`. The rows, in order:

| Page | ESSENTIALS |
|---|---|
| Quran | Reciter › (name before its parenthesis), Layout (Text List, Mushaf Pages), Show Translation (the page's `includeEnglish`, disabled off Hafs), Tajweed Colors |
| Prayer | Notifications › (On, Off), Calculation Method › (the name in its parenthesis, "ISNA"), Asr Time (Standard, Hanafi), Adhan Sound (Tones, Adhans), Layout (the prayer display modes) |
| Notifications | Prayer Notifications › (`prayerNotificationsSummary`), Adhan Sound. The ADHAN section keeps the preview and the two play switches; Nagging Mode and Sunnah Reminders move to MORE |
| Hadith | Show English, Chain of Narrators (Above, Below, Hidden), Show Hadith of the Day |
| Islam | Text Size › (the size's name, or "Device"), Arabic Font (Uthmani, IndoPak, Hijazi, Kufi, Basic), Article Length (Short, Full, Diagrams), Grid Mode |

- [ ] Build and run the app; screenshot each page from the top (`-launchTabSettings -settingsOpen <page>`). Expected: ESSENTIALS first, Help & Tips last, no DISCOVER or NEED A HAND? on the page.
- [ ] Run `SimpleModeTests`, `SimpleTrimCatalogTests`, `TabTutorialsTests`. Expected: PASS.

### Task 4: The Settings home

**Files:**
- Modify: `iPhone/Settings/SettingsView.swift` (`settingsSections`, `SettingsDestination`, `settingsSplitDetail`, the spotlight push, `-scrollToCredits`; the probe extension deleted)
- Modify: `iPhone/Settings/Pages/TipsAndTricks.swift` (`SettingsSpotlightSection` becomes the cards alone; `TipsHubView` opens on them)
- Modify: `iPhone/Settings/Pages/CreditsView.swift` (`AboutAppView(presentedAsSheet: Bool = true)`)
- Modify: `iPhone/Settings/Pages/WidgetsSettingsView.swift` (`WidgetsSettingsSection` becomes a row)

**Interfaces:**
- Produces: `SettingsDestination` gains `appearance`, `tips`, `tutorials`, `about`; loses `spotlight(String)`.
- Produces: `AboutAppView(presentedAsSheet: false)`: the same list, pushed, with no sheet container or dismiss button.

The home, iPhone and split alike: profile tiles; the five areas; **GENERAL** (Appearance ›, Language, Widgets ›, Simple Mode › with On or Off, Open App Settings); **HELP** (Tips & Tricks ›, Tutorials ›, What's New); **ABOUT** (About Al-Islam ›, Leave a Review, Reset All Settings with both of its confirmations); Al-Islamic Apps. The watch keeps its current sections.

- [ ] Build, run, screenshot the home in grid and list mode and in Simple Mode, the Tips & Tricks page, and the About page pushed. Expected: about 4 to 5 screens; the cards lead Tips & Tricks; Simple Mode shows no cards.
- [ ] Build the iPad simulator and screenshot the split root. Expected: each GENERAL, HELP and ABOUT door fills the detail column.

### Task 5: Strings, What's New, the probe gone

**Files:**
- Modify: `Resources/Localizable.xcstrings` (through `Scripts/localize_catalog.py`)
- Modify: `iPhone/WhatsNewNotes.swift` (release 4.6.9)

- [ ] `grep -rn "settingsProbe\|probeAreaSections\|readingProbe" iPhone` prints nothing.
- [ ] Add every new key with 14 languages. Run `LocalizationCoverageTests`. Expected: PASS.
- [ ] One What's New line for the redesign, in plain words.
- [ ] Full build plus the unit tests named above; before and after screenshots of every page touched.

## Phase 2 (done 2026-12-13)

Followed spec section 5, Sub-pages, which records what was built. Moved search entries keep resolving through `SettingsSearchEntry.movedDown`, since each path only grew by " → More Options". New DEBUG keys for `-settingsOpen`: `quranReadingMore`, `quranArabicMore`, `prayerRemindersMore`, `appearanceLookMore`. Strings: about 100 new keys, all 14 languages, through `Scripts/localize_catalog.py`.

## Phase 3 (done 2026-12-13)

Followed spec section 7, phase 3, which records what was built. New shared parts: `SettingsActionLabel` (SettingsControls.swift) and `ReplayLaunchRows` (TabTutorials.swift); `WidgetsSettingsSection` became `WidgetsSettingsDoor`, and `AllWidgetsView` is new. New DEBUG key for `-settingsOpen`: none (All Widgets opens from the Widgets page). Strings: 21 keys merged through the catalog lock, 8 of them new, all 14 languages. `TipsCatalogTests` expects the new Simple Mode tip text.
