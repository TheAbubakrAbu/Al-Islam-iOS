# Tester Requests, December 2026

As of 2026-12-02, updated 2026-12-06. Six requests came in from four senders. Three are built (one of them differently than asked), one is in progress, and two are not done. The built ones shipped in the Version 4.6.7 commit (`3bbafe9`). None of them is in Al-Adhan yet.

| # | Request | From | Status |
| --- | --- | --- | --- |
| 1 | Prayer end times in notifications | Hashem | Done |
| 2 | Islamic midnight countdown widget | Hashem | Done, built differently |
| 3 | Option to hide the Tasbih stats | Hashem | Done |
| 4 | Bigger city name on the Prayer Grid widget | Nafis | Not done (built, then reverted) |
| 5 | Qada prayer tracker in the tab bar | Two messages | In progress (started 2026-12-06, in the Adhan tab) |
| 6 | Permission to use Quran Tajweed Engine data in the Ghiras app | Ghiras team (Arabic email) | Not done (needs your reply) |

Two changes came from you, not the testers:

- **Al-Islamic Apps layout:** the Islam tab's Al-Islamic Apps row now fills the whole row, like the Prophet Muhammad ﷺ quote does, instead of sitting in a card inside a card.
- **Countdown widget divider:** the small Countdown widget had a divider under its progress bar. It's gone, and the progress bar now acts as the divider.

## Done

### 1. Prayer end times in notifications

Each prayer's notification now says when its time ends, for example "Time for Dhuhr at 12:05 PM in Cairo [ends at 3:20 PM]".

- **When each prayer ends:**
  - Dhuhr ends at Asr.
  - Asr ends at Maghrib.
  - Maghrib ends at Isha.
  - Isha ends at Islamic midnight, or at Fajr if the person chooses that.
  - Fajr already said it ends at sunrise.
- **Setting:** "Say When Each Prayer Ends" in Prayer Notifications. It's on by default.
- **Isha's end is a choice (2026-12-07):** under that switch, "Isha Ends At" picks Islamic Midnight (the default) or Fajr. It changes only the notification; the Prayer Tracker still treats Isha as ending at midnight.
- **Not added to:** notifications for another city's times, Shurooq, and the optional times (Duhaa, Islamic Midnight, Last Third).

### 2. Islamic midnight countdown

**Hashem asked for:** a separate widget that counts down to Islamic midnight after Isha, then switches to Fajr.

**We built:** one setting instead of a new widget. The existing countdown widgets count to the optional prayers.

- **Setting:** "Include Optional Prayers in Widgets" in Prayer Settings → Optional Prayers. On by default since 2026-12-12 (it was off at first); it does nothing until an optional time is turned on.
- **It follows the person's own choices:** with the setting on, widgets count to whichever optional prayers the person has turned on (Duhaa, Islamic Midnight, Last Third).
  - With Islamic Midnight on, the countdown after Isha shows "Next: Islamic Midnight", and then Fajr.
  - With Duhaa on, it shows Duhaa after sunrise, and then Dhuhr.
- **The app already does this:** any optional prayer that is turned on is in the app's prayer list, so the in-app countdown already counts to it.
- **What stays the same:**
  - Widgets still don't list optional prayers as rows.
  - The current prayer stays the same, so Isha stays highlighted after midnight.
  - Notifications don't change.

**Why it changed from the ask:**
- Every countdown widget gets the behavior, so nobody has to swap widgets.
- One switch covers all the optional prayers.
- Three separate Midnight widgets (small, Sky and lock screen) were built first, then removed.

**Known quirks:**
- **The progress bar drops when an optional time passes.** For example, at midnight the bar goes from full to the Isha-to-Fajr fraction.
- **The Apple Watch follows it (2026-12-07).** The switch now syncs to the watch, and the watch complications count to the same optional prayers. The switch's caption says so.
- **Siri differs from the widgets.** Siri's "Next prayer" follows the app, so it says Islamic Midnight only when that time is shown in the list.

### 3. Hide the Tasbih stats

The Tasbih Counter's numbers can be hidden: today's count, day streak, best streak and lifetime total. They stay in Your Progress.

- **Setting:** "Show Tasbih Stats" in Islam Settings → Libraries, under Dhikr and Dua. It's on by default, so nothing changes unless someone turns it off.

## Not done

### 4. Bigger city name on the Prayer Grid widget

We built a larger city font, then reverted it at your request. The widget is unchanged. Nafis's note that the Hijri date changes at Maghrib on the lock screen was praise, so there's nothing to do there.

### 5. Qada prayer tracker

Both messages asked for a tracker for missed (qada) prayers in the tab bar, with two ways to log:
- enter a count for each prayer by hand
- count from a start date

You chose "Not now" at first. The plan was written on 2026-12-04 (`Docs/Product/Qada Tracker Plan.md`), and it goes in the Adhan tab, not the tab bar.

Started 2026-12-06 and not committed. Built so far:
- the count and its log
- the Qada Prayers page and its setup sheet
- doors on the Prayer Tracker page and in the Adhan tab's PRAYER TRACKER section (moved there from a capsule under the location, at your request)
- what the scholars say on the page: sleep and forgetting first, then the two views on prayers left on purpose, with the Salafi view first

Not built yet: the reminder, localization, and the Tutorial and About page. The plan's "What was built" section has the details.

### 6. Ghiras app: permission to use the Quran data

The Ghiras team (a free app with no ads, for Islamic learning) asked whether they can use the Quran Tajweed Engine's Quran text and tajweed data in an app on Google Play. They plan to credit the project.

The project is MIT licensed, so they can, provided they keep the copyright and license notice. A reply was drafted on 2026-12-02 in Arabic and English, pointing them to Al-Islam for newer data. No code change is involved.

**One caveat the draft missed:** it says MIT covers "the Quranic text". The engine's tajweed data is the project's own, but its Quran text is KFGQPC's (via quran-data-kfgqpc, `CREDITS.md`), and the engine's README says the other corpora keep their own terms. `CREDITS.md` doesn't state the KFGQPC text's terms, so check them before confirming the text itself is MIT.

## Answered questions (2026-12-07)

- **Should the Apple Watch complication get "Include Optional Prayers in Widgets" too?** Yes. Done: see request 2.
- **Should notifications let people choose Fajr instead of Islamic midnight as Isha's end?** Yes, as a setting, with midnight the default. Done: see request 1.
