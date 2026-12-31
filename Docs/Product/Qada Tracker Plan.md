# Qada Tracker Plan

As of 2026-12-04. Two testers asked for it (Tester Requests 2026-12, #5). Code references and merge rules rechecked 2026-12-05.

**Started 2026-12-06 (uncommitted).** Tasks 1 to 4 are built, without the At a Glance line. Tasks 5 and 6 are not started. See "What was built" at the end.

## What they asked for

Two separate messages, both asking for the same thing:

1. A tracker for qada (make-up) prayers.
2. Two ways to set the amount owed:
   - **By hand:** type how many of each prayer you owe.
   - **From a date:** pick a start date, and the app counts the prayers since then.
3. Log the prayers you make up every day.
4. Put it in the Liquid Glass tab bar. (Not for now: it lives in the Adhan tab, see decision 1.)

## What the app has today

- **Prayer Tracker** (Adhan tab): marks each day's five prayers as on time, late or missed.
- **Missed Prayers** (`MissedPrayersView`, PrayerTrackerPages.swift:553): lists every prayer marked *missed* in the tracker. "Prayed It Later" turns it into *late*. It only knows about days that were tracked, so it can't hold years of prayers from before someone started using the app.
- **How to Make Up Missed Prayers** article (`MissedPrayerView`, HowToGuides.swift:2331): the fiqh. Any copy in the new feature must agree with it.

The new piece is a **ledger**: a count owed per prayer that doesn't depend on tracked days, plus a daily log against it.

## Decisions to make first

### 1. Placement: decided

**Adhan tab only** (Abu, 2026-12-04). No tab bar change for now: a sixth tab would likely push tabs into a system "More" tab, and Qada sits naturally next to the Prayer Tracker. It gets a section on the tracker page, a row in the Adhan tab's PRAYER TRACKER section, and an optional At a Glance line (Task 4). It was a capsule in the row under the location for an afternoon; Abu, 2026-12-06: "nah put it in prayer tracker".

### 2. Witr

Witr is wajib in the Hanafi madhhab and sunnah in the others. Default: the five obligatory prayers only, with an "Include Witr" switch at setup.

### 3. "From a date" for women

Days of menstruation and postnatal bleeding owe nothing. The date setup needs an optional "days to subtract" field, or "average days per month" that the app multiplies out. The copy must stay neutral and not ask anyone to explain their situation.

## The feature

### Setup (first open, and "Recalculate" later)

A sheet with a segmented choice:

- **Enter Amounts:** a stepper and number field per prayer (Fajr, Dhuhr, Asr, Maghrib, Isha, and Witr if on). An "All the same" toggle fills all five from one number.
- **From a Date:** a start date, and an end date that defaults to today (or to the day they began praying regularly). It shows the day count and the total per prayer before saving, with the optional subtraction from decision 3. One owed prayer of each per day.
- **Bring in tracked misses:** a one-time switch that adds the current Missed Prayers list to the totals, so nothing is counted twice or lost.

### The page

- One row per prayer with the count left, and a **+1 Made Up** button. Long press opens a menu: "+2", "+5", "Custom…", "Undo Last".
- **Made up today** summary: one line, plus a ring or bar for total progress.
- **Pace:** "At 3 a day, you'll finish around March 2028." The pace comes from the last 14 days of logging, or from a goal they set ("I'll make up N a day").
- **History:** a day-by-day list of what was made up (the same month sections as `MissedPrayersView`).
- ⋯ menu: Recalculate, Edit Amounts, Daily Goal, Reminders, About Qada (opens the existing article), Reset (with a confirmation dialog, not an alert).
- When everything reaches zero: a quiet "All made up. Alhamdulillah." state, like the empty Missed Prayers list.

### Daily logging shortcuts

- An optional daily reminder at a chosen time ("Make up a prayer today?").
- Later, not v1: a widget, an App Intent ("Log a qada Fajr"), and a Watch view.

## Data

A Merge restore from iCloud Backup must combine two devices' logs without losing either, even when both logged on the same day. So don't store "remaining = 412". Store events:

- `qadaBaselineData`: one object, the owed amount per prayer from setup, plus a setup id and a `setAt` timestamp. The newest setup wins: `.newerObject(stamp: "setAt")`.
- `qadaLogData`: `[eventID: {date, prayer, delta}]`. A delta is +N made up, or a correction. The merge is `.newerPerKey(stamp: "date")`: an event this device lacks is added, so the result is the union by event id.
  - Not `unionScalarsPerKey`. That rule only merges `[key: [String]]` (the tracker's congregation and Sunnah data, `[day: [name]]`), and it skips any value that isn't an array of strings, so the other device's events would be dropped without a word.
- Remaining per prayer = baseline − sum of deltas logged after that baseline's timestamp. It's computed, never stored.
- `qadaGoalPerDay`: a plain setting. `qadaReminder*` comes with Task 5.
- No `qadaIncludeWitr` key: Witr is included when the baseline has a Witr count, so turning it on or off is part of setup, recalculation and Edit Amounts.

Every new key is classified in `CloudManifest.swift` and `CloudMergeRules.swift`, and `python3 Scripts/check_cloud_manifest.py` must pass.

## Tasks

### Task 1: The model and its rules
- New file `iPhone/Adhan/Prayers/QadaLedger.swift`, a pure value type: baseline, events, `remaining(for:)`, `madeUp(on:)`, `pace(lastDays:)`, `estimatedFinish(goal:)`, `days(from:to:subtracting:)`.
- New `Settings` storage in SettingsAdhan.swift (the Widget target compiles that file, so anything a widget will read goes there).
- Tests in `UnitTests/QadaLedgerTests.swift`: date math across DST and leap years, the subtraction, the merge of two devices' logs, a recalculation that drops earlier events, Witr on and off, and importing tracked misses without double counting.

### Task 2: Setup sheet
Both modes, the preview totals and the import switch. Sheet dismissal follows the toolbar check/X standard.

### Task 3: The Qada page
Rows, +1 and its long press menu, today summary, pace, history and ⋯ menu. All writes are plain (no animated list changes on this stack, the rule `MissedPrayersView` follows).

### Task 4: Doors into it (Adhan tab)
- A Prayer Tracker section next to TO MAKE UP. When a ledger exists, the Missed Prayers section footer points to it.
- A Qada Prayers row in the Adhan tab's PRAYER TRACKER section, under View Full Prayer Tracker. (First built as a capsule in `TabCapsuleRow`; moved on 2026-12-06.)
- An optional At a Glance line: "Qada: 412 left · 2 today".
- No switch of its own: it shows and hides with the PRAYER TRACKER section.
- (Simple Mode, which hid it until a ledger existed, went on 2026-12-30.)

### Task 5: Reminder
One daily local notification. It's skipped on days the goal is already met.

### Task 6: Polish and release
- A Tutorial and About page for it (the tab capsule pattern), plus a Tips entry.
- Localize every new string in all languages in the catalog.
- Accessibility: VoiceOver labels for counts ("Fajr, 120 left"), and Dynamic Type at accessibility sizes.
- iPad and Mac split view.
- Sibling sync: decide whether Al-Adhan gets it in the same release (it has the tracker too). See the Sibling Sync Guide.

## Constraints

- No commits or pushes unless Abu asks in that message. No em dashes in code, copy or docs.
- iOS 16 is the deployment floor. Keep `#available` checks, especially for the `Tab` API.
- Use confirmation dialogs, not alerts. Use the before and after screenshots recipe on the iPhone 17 Pro simulator.
- Fiqh copy: say that a forgotten or slept-through prayer is prayed when remembered (Bukhari 597), and that the scholars differ on prayers left on purpose, matching the article. The app keeps count. It doesn't rule on whether a prayer must be made up.
- The Salafi view comes first wherever the two views are listed (Abu, 2026-12-06: "put salafi sunni opinion as #1"): no valid make-up for a prayer left on purpose, only repentance and voluntary prayers (Ibn Taymiyyah, ash-Shawkani, Ibn Baz, Ibn al-Uthaymin, al-Albani); then most of the scholars and the four schools, who say make them up. Also say what counts as sleep or forgetting and what counts as on purpose.

## Decisions (were open questions for Abu)

Settled on 2026-12-07 (Abu: "ur choice"), so the defaults below are final:

1. **Witr:** a switch at setup, off by default.
2. **Watch and widget:** later, not v1.
3. **Al-Adhan:** after Al-Islam, not in the same release.

## What was built (2026-12-06, uncommitted)

The three open questions were answered with the plan's defaults, and Abu left them to that choice on 2026-12-07 (see Decisions above): Witr is a switch at setup, off by default; the Watch and a widget come later; Al-Adhan gets it after Al-Islam.

- **Model:** `iPhone/Adhan/Prayers/QadaLedger.swift`. `QadaBaseline`, `QadaEvent` (kinds: made up, undo, correction) and `QadaLedger`, a pure value with what is left, history, pace, the estimated finish and the date math. The `Settings` actions are at the end of the file: set up, log, undo, reset, and the tracker sync.
- **Storage:** `qadaBaselineData`, `qadaLogData` (content, in the Prayer Tracker category) and `qadaGoalPerDay` (a preference), in Settings.swift beside the tracker. They are in the PrayerTracker slice (regenerated with `Scripts/gen_settings_slices.py`) and have the merge rules in the Data section above.
- **Undo** is an event that cancels another. Nothing is ever deleted from the log, since a Merge would bring a deleted event back.
- **Tracker misses:** "Add My Missed Prayers" at setup puts the Missed Prayers list into the count and records each one (`importedMisses`). Making one up on the Qada page marks the oldest such miss of that prayer as prayed late in the tracker. Answering one in the tracker (`recordTrackerMark`) settles it in the count: prayed late counts as made up, and on time or cleared counts as a correction. Undo puts the tracker mark back. Nothing is counted twice.
- **Screens:** `iPhone/Adhan/Prayers/QadaViews.swift`.
  - The page: a ring and what is left, made up today, and the pace line (the daily goal, or the last 14 days).
  - One row per prayer with +1. Its hold menu has Made Up 2, Made Up 5, Other Amount… and Undo.
  - History.
  - WHAT THE SCHOLARS SAY, on the page in both states (before and after a count is set up): sleep or forgetting (agreed), left on purpose (differed over: 1. not made up, 2. made up), which one it was (sleep you caused is no excuse, Ibn Baz), and what is never owed (before puberty, before Islam, menses and postpartum). Then the article. Checked against Ibn Baz's fatwas 3911, 24773 and 10010 (open them by their full links: the bare numbers land on other fatwas) and IslamQA 13664 and 111783.
  - The ⋯ menu has Edit Amounts, Recalculate, Daily Goal, Undo and Reset (a confirmation dialog).
  - The setup sheet has Enter Amounts and From a Date, Include Witr, Add My Missed Prayers and the totals, and the standard X and checkmark.
- **Doors:**
  - QADA PRAYERS on the Prayer Tracker page, under TO MAKE UP.
  - A Qada Prayers row in the Adhan tab's PRAYER TRACKER section, under View Full Prayer Tracker (`QadaDoorLabel`, shared with the tracker page). Abu, 2026-12-06, moved it there from a capsule in the row under the location ("nah put it in prayer tracker"); the capsule's switch (`TabSection.adhanQada`) went with it.
  - Simple Mode hides that row until a count is set up (`SimpleTrim.qadaRow`; the Simple Mode Guide's table was regenerated).
- **DEBUG launch arguments:** `-openQada` makes the page the Adhan tab's root (as `-openPrayerTracker` does), `-openQadaSetup` opens the setup sheet over it, and `-seedQadaDemo` seeds a count and two weeks of history on a simulator with none.
- **Article:** How to Make Up Missed Prayers (`MissedPrayerView`, both lengths, and its diagrams copy in ArticleVisuals.swift) lists the "not made up" view first, names Ibn Baz, Ibn al-Uthaymin and al-Albani with it, adds "Was it sleep, or was it on purpose?" to its questions, and cites the three Ibn Baz fatwas and IslamQA 111783. The Ask AI corpus (`Scripts/build_islam_corpus.py`) still needs a rebuild: on 2026-12-06 it stopped on another chat's re-exported bukhari.hpk (ScienceOfHadith.swift's `bukhari:5472` range).
- **Tests:** `UnitTests/QadaLedgerTests.swift`. Pure ledger tests, plus `QadaTrackerSyncTests` against the real stores (restored afterwards).

Not done yet:
- The At a Glance line.
- The reminder (Task 5).
- Localization, the Tutorial and About page, the Tips entry, and checks for iPad, Mac and Dynamic Type (Task 6).

