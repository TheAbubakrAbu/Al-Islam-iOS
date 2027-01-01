# Quran Planner: surahs and pages first

Design of 2027-01-01, **approved by Abu the same day, and built 2027-01-01.** How it works now is in Design Grammar section 21.

**The map is by surah** (2027-01-01: two real screens were shown, and Abu left the choice to us). The one by page is deleted.

What came out differently from the plan below:

- The setup offers **The First Page Not Read** in place of The Beginning when the khatm already has marks.
- The longest day of a 30, 60 or 90 day plan is about 1.24 times the usual one, from the beginning and from Ya-Sin.
- Already Read earns its achievements without their banners, which would stand over the new plan for half a minute.
- New words are English only until the next translation round.

Abu, 2027-01-01: "Quran planner we have to make it better let's brainstorm this like make it by Surah and page takes
more precedence than ayahs we need to show it like diagrams make the default like 12 pm I don't know we need to make
it better and I can choose where to start and whatnot". On what a plan does after An-Nas when it starts in the middle:
"Ur choice".

## What it should feel like

Open the planner and see, without reading a sentence, which pages are today's, how much of them is done, and where
that is in the Quran. Simple on top; the charts and the numbers one level down.

## Words: surah, then pages, then (rarely) ayahs

- A day is named by its surahs, large. Under it, "Pages 65 to 74 · 10 pages".
- Ayah numbers show only when a day begins or ends inside a surah, small, as their own line: "From ayah 121". Never an
  ayah count ("66 ayahs") as a headline or beside a button.
- One place writes these words (`PlannerWords`), so the planner, the Quran tab's row, the reminder and the You page
  agree.

## Where to start

- Setup asks for it first: **Where I Am** (the last read place, when there is one), **The Beginning**, or **Choose** (a
  surah, then a page inside it if wanted). An ayah is never asked for. Chosen already: the first page not read yet when
  the khatm has marks, else The Beginning.
- The plan reads from there to An-Nas, then from Al-Fatihah up to where it began. A khatm is the whole Quran.
- Starting anywhere but the beginning asks one more thing, **What Comes Before**: *Read It at the End* (the default) or
  *Already Read*. Already Read marks those pages as one mark that can be taken back whole (`PlannerMark`), and the plan
  then ends at An-Nas.
- Pages already marked as read are skipped, as now.
- A revision gets the same choice inside its own set: which surah the cycle begins with.

In code: an optional start on `QuranPlan` and `QuranRevisionPlan` (nil is the first unread, which is every plan saved
before this), and `PlannerKind.left` turned so that it begins there. Today's list, the days to come and the reminder all
read `left`, so they follow. `AyahRuns.runs(of:)` sorts by surah number, so the day that goes past An-Nas would list
Al-Fatihah first: its parts must stay in reading order.

## Where a day ends

- At the end of a surah whenever one is near: within about a quarter of the day's pages. Otherwise at the foot of a page.
- Inside a page only when the plan asks for less than one page a day.
- The finish date is still a promise: days are evened out over what is left, as now.

Today `PlannerPortions.cut` already leans this way, but only slightly (0.15 for the foot of a page). Raise that, and
check a 30, 60 and 90 day plan from the beginning and from Yasin: no day may be more than about a third longer than the
others, except where a date close by forces it.

## The page, top to bottom

1. **Khatm | Revision**, as now.
2. **Today.** The surah's name, its pages, and one small page for each page of the day, ten to a row, filling as they
   are read. It takes the place of the ring. A tap on a page opens it. Under it Start Reading and Mark All as Read, equal
   in height, then the day's list with its circles (Surahs, Pages, Juz), as now.
3. **The whole Quran.** One map: read, today, left, and a flag where the plan began. A tap names the surah there.
4. **Coming Up.** Three days, each with its surahs, its pages and its own small row of pages. "Every Day" opens the rest.
5. **Doors:** Progress (the week, the streak, the line to the finish, the percentage), What You Have Read, Reminder,
   Adjust Plan, End Plan.

Done for today, late, finish date passed, khatm complete and no plan yet each need their own look at the top.

## Setup

One page, three steps, each with sensible defaults, so Start Plan works without touching anything:

1. **Start:** see above.
2. **Finish:** a date (1, 2 or 3 months, or any day) or pages a day.
3. **Remind me:** 12:00 PM, on. Start Plan asks for permission if it was never asked; a no leaves the plan running
   without a reminder.

The map from the plan's page sits above the three and redraws with each choice, with "10 pages a day, done on February 26".

## The reminder's new default

`QuranPlannerReminder.defaultMinutes` goes from 18:00 to 12:00. Someone whose reminder is already on and who never
touched its time has no time saved, so the new default would move it from 6 PM to noon without a word: save 18:00 for
them first. A time anyone chose stays.

## Build it in this order

1. Two real screens of the whole-Quran map for Abu to choose from, before the rest: **by surah** (each surah a block as
   wide as its pages, flowing like lines of text) and **by page** (today's grid, a row for each juz, with surah names and
   today marked). The surah one is closer to what was asked; the short surahs of juz 30 are where it may fail.
2. The start, the turn past An-Nas and where a day ends, with tests first.
3. Today, Coming Up, setup, the doors, the reminder.
4. The Quran tab's row, the notification and the You page in the same words.

## Tests

The turn past An-Nas; marks skipped on both sides of the start; Already Read and taking it back; a plan saved before
this opens unchanged; the 18:00 rule; days that end with a surah in 30, 60 and 90 day plans; a revision that begins in
the middle of its set; iCloud merge of a plan with a start and one without.

Check with the largest text, a long surah name, a 60 page day, a one page day, iPad, Arabic (right to left), light and
dark.

## Not in this

A widget, two khatms at once, sharing a plan. Al-Quran gets it only when Abu asks for a sync.
