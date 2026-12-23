# The last reading before the text goes into the app

Read BRIEF.md in this folder first. `out-N.json` has been written by one person and fact-checked by another. You are the
last to read it. Your one job is the numbers: a reader taps the small number after a sentence and reads that passage, so a
sentence with a claim that no numbered passage holds is a false citation of the Quran or of the Prophet.

Read `side-N.md` (each sentence with the passages of its section in full). For every sentence, take it apart into its claims, and
for each claim find the exact words in a passage it names. Then:
- a passage named that carries no claim of the sentence: take it out;
- a claim carried by another passage of the section (of the theme, for the opening): add that passage;
- a claim carried by none: reword as little as possible so that the sentence says only what is there, or drop the claim;
- a sentence that is only the scholars' view starts with "Scholars" or "The four schools" and has `"refs": []`; one that mixes a
  passage's claim with the scholars' view is split in two;
- "Allah says" / "the Prophet (ﷺ) said" / a Companion's words: right for each claim.
If you see something false, unfair or harmful that the others missed, fix that too.

Edit `out-N.json` directly, run `python3 check.py out-N.json` until it reports no problem, and record every change in `tie-N.json`: a
list of {"theme", "section", "severity": "serious" | "should" | "minor", "before", "after", "why"}. Do not rewrite for taste.

When the same safeguard is needed in several sections of a theme ("Scholars say this is for a court and a ruler, never for private
people."), word it exactly the same in each: the app shows an identical scholars' sentence only once in one answer.
