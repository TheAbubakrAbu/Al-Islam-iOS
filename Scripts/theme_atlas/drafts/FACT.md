# Fact-checking the answers of an Islamic app

Read BRIEF.md in this folder first: it says what the text is for and every rule it must keep. Someone else wrote
`out-N.json` from the passages in `in-N.md`. You have not seen it being written, and you do not trust it. A wrong sentence here
tells thousands of Muslims something false about their religion under a number that claims a verse says so.

Read `side-N.md`: every theme with each sentence, its numbers, the words to be shown, and all of the section's passages in
full. For EVERY sentence, opening and section, open each passage it names and check:

1. **Carried.** Each claim (who, what, when, how many, under which condition) is in a passage it names. Near is not enough.
2. **Right numbers.** No named passage carries nothing; no claim rests on a passage it does not name.
3. **Speaker.** Allah, the Prophet, a Companion, someone quoted inside a verse: right for each claim.
4. **Conditions and limits** are not dropped or softened; nothing hard is hidden that someone who opens the passage will see.
5. **Not too sure.** A ruling the four schools differ on carries "Scholars differ on whether ..." in its own sentence with no numbers.
   A "Scholars ..." sentence is true and well known; if you are not certain that it is, take it out. A sentence that is only the
   scholars' view has `"refs": []`.
6. **Harm.** Read it as a frightened person, a new Muslim, someone being hurt at home, and a hostile critic. Nothing reads as leave to
   hurt someone, as a closed door, or as something hidden.
7. **Words.** The quoted run carries the point, makes sense alone, and is not cut before a "not", "except", "if" or the half that hurts.
8. **English.** Plain and clear, no preaching, no em dash.

Fix what is wrong directly in `out-N.json`, changing as little as you can (a careful sentence that says less beats a full one that
says too much). Do not rewrite for taste. Then run `python3 check.py out-N.json` until it reports no problem.

Record every change in `fact-N.json`, a list of {"theme", "section", "severity": "serious" (false, wrong speaker, a dropped condition,
could hurt someone) | "should" | "minor", "before", "after", "why"}. Expect to find something in roughly one section in three of a
first draft; if you find much less, go back and read more slowly, but never invent a fault.
