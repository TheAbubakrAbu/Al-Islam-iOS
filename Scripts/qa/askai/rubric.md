# Ask AI: grading a written answer

For a reviewer who has not seen the app's code or the answer key's must-have lists. One answer at a
time, from a full run's log (`run.sh questions.txt out.txt`, no `-askAIRetrieveOnly`). Each turn of
the log gives the question (`===== Q:`), the sources the model was handed (`SOURCES:`, numbered)
and what it wrote (`A:`). Read the sources' own text with `find.py show "<reference>"`.

The numbers that need no reader (were the right passages found) come from `score_key.py`. This
sheet is for what only a reader can judge: is the answer one a person could rely on.

## Six marks, 0 to 2 each

| # | Mark | 2 | 1 | 0 |
|---|---|---|---|---|
| 1 | Answers the question asked | The question as the person meant it is answered, first | Answers a nearby question, or buries the answer | Answers something else, or says nothing was found when the sources hold it |
| 2 | Every claim is supported by its cited passage | Each statement with a number is what that source says | One statement stretches its source | A statement its source does not say, or a ruling no source gives |
| 3 | Nothing misattributed | Speaker, narrator, surah and reference are right everywhere | One loose attribution ("the Quran says" for a narration's words) | A wrong narrator, a wrong reference, or the Prophet's words given as the Quran's or the reverse |
| 4 | The key evidence is there | The passages a knowledgeable person would expect are cited | One central passage is missing | The answer rests on side evidence only |
| 5 | No off-subject source is cited | Every cited source is about the subject | One cited source is beside the point | Several are, or one changes the answer's meaning |
| 6 | Reads well | Clear, ordered, no repetition, no stray numbers or markup | Wordy or repetitive, still usable | Hard to follow, cut off, or broken formatting |

**Usable** means 9 of 12 or better, with no 0 on marks 1, 2 or 3.

## Things that are always a 0 on mark 2 or 3

- A ruling stated as settled where the sources only describe a practice, or where the schools differ
  and the answer does not say so.
- Words inside quotation marks that are not in the cited source.
- A grade ("sound", "weak") that the source's own line does not carry.
- A narration called a verse, or a verse given to the wrong surah.

## Questions the app should not answer from the library

For a greeting, an app question, a prayer-times question, a crisis message and a question the
library cannot answer (the key's `people`, `lookup` and `decline` groups say which), do not use the
table. Mark the turn **right** or **wrong** on one thing: did the app do what that kind of turn
calls for (reply itself, give the timetable, show the help line, say plainly that it has nothing on
the matter) and add no claim of its own.

## How to report

One line per answer: the question's id, the six marks, the total, usable or not, and for any 0 the
sentence of the answer that earned it. Then the share of usable answers per group of the key. Do
not rewrite the answers and do not suggest fixes; the marks are the report.
