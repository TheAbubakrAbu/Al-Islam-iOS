# Grammar Course Design

2026-12-12. Abu: "Arabic grammar is so messy and all over the place. The info is great, the Quran is great,
the coloring/matching is mostly good but can be better. But everything is in the footnotes at the end with
short explanations, not super clear, and only really in English transliteration, so hard to make
connections. You kind of just throw me in there without understanding anything, even as an Arabic speaker.
Make it more like the tajweed course, easier and organized, and make the Quran stuff prettier, cleaner and
clearer."

## Decisions Abu made

| Question | Answer |
|---|---|
| Structure | **One course, in place.** Arabic Grammar (same Islam resource, same `arabicGrammar` id and link) becomes a course like the Tajweed Course. No separate reference copy of the 31 pages. |
| Terms | **English with the Arabic beside it.** Plain English in sentences ("the subject"), the Arabic term in Arabic script next to it (مُبۡتَدَأ), the Latin reading only as a small helper. |
| Quran card | **A: Word blocks.** Each part of the quote sits in a block tinted with its job's colour, labelled under it in English and Arabic. Chosen over B (underlined) and C (breakdown) from real screenshots. |
| Lesson flow | Hero, New Words, The Idea, numbered steps, Remember, Next, with **a one-question check after each step** (not one quiz at the end). |
| Design | Approved as presented (outline below, size slider and eye button dropped, English first). |

## What is wrong today (what this fixes)

1. The rule of each section is a grey List footer **under** its examples. A reader meets the examples
   before being told what they show.
2. Footers are one or two sentences. They assume the terms are known.
3. Terms appear only in Latin (mubtada', raf', naSb). An Arabic speaker knows مبتدأ and مرفوع but cannot
   connect them to the Latin, and an English speaker gets no plain English name.
4. Pages are reference pages in groups. Nothing says what to read first or what a page builds on.
5. Quran rows tint the whole focus phrase in the accent. They do not say which word does which job, and
   the translation is mixed into the note.

## The course

8 chapters, 37 lessons, in teaching order (35 until 2026-12-25, when The Five Verbs got a lesson of its own; 36 until 2026-12-30, when Numbers and Counting did). Each lesson keeps an old page id where it is the same page, so
old `grammar=` links keep working (see Links).

| # | Chapter | Lessons (old page it comes from) |
|---|---|---|
| 1 | First Steps | What Grammar Is (overview) · Noun, Verb or Harf (wordKinds) · Roots and Patterns (roots) · The Last Mark: Why Endings Change (new; from noun + basics) |
| 2 | The Noun | Masculine and Feminine (gender) · One, Two, Many (plurals, sound + dual) · Broken Plurals (plurals, broken) · Definite and Indefinite (definite) · The Three Cases (noun) · Nouns Without Tanween (diptotes) · The Five Nouns (fiveNouns) |
| 3 | Pronouns and Pointing | I, You, He (pronouns, alone) · My, Your, His (pronouns, endings) · This, That and Who (pointing) |
| 4 | Little Words | In, From, To (harf, jarr) · And, Then, Not (harf, the rest) |
| 5 | The Verb | The Past (verb) · The Present and the Command (verb) · The Present's Three Moods (moods) · The Five Verbs (new, 2026-12-25) · The Verb Forms (verbForms) · Weak Verbs (weakVerbs) · Nouns Made from Verbs (derived) |
| 6 | The Sentence | The Nominal Sentence · The Verbal Sentence · IDaafah · Adjectives · Kaana and Its Sisters · Inna and Its Sisters |
| 7 | Saying More | The Five Objects · Haal and Tamyeez · Numbers and Counting (new, 2026-12-30) · Exception with Illaa · Negation and Questions · If and Then |
| 8 | Reading the Quran | Al-Faatiha, Word by Word · Grammar Stats |

**Quick Reference** (not lessons): Grammar Terms (the glossary, now listing every term with its Arabic,
English and the lesson that teaches it), Quran Words, Default Tashkeel, Hamzatul WaSl. The old Basic
Grammar page folds into lessons 4 and 9; its link opens lesson 4.

Nothing in the 31 pages is dropped. Every example, table and diagram lands in a lesson; explanations are
rewritten to be longer and clearer where the footer was short.

## A lesson, top to bottom

1. **Hero** (`ResourceHero`, as the Tajweed lesson): eyebrow "CHAPTER 6 · THE SENTENCE", the English
   title, its Arabic name, the reading, one sentence of what you learn, "Builds on:" the earlier lessons
   it needs (tappable), the minutes. Toolbar: "Lesson N of M" and Previous | Next, which replace the
   lesson in place (the back button goes to the course).
2. **New Words**: one card per term this lesson introduces, two across: the Arabic term large in its
   job's colour, the English name, a short gloss, the reading small. Under them, "Also used:" terms from
   earlier lessons, with the lesson that taught each.
3. **The Idea**: the explanation in plain English, before any example, a few short paragraphs. May hold a
   figure (the subject + predicate formula, the case grid).
4. **Steps**, numbered. Each step: a bold title and one line saying what to look for, then its cards
   (Quran cards, made-up examples, a table or diagram), then **one check question**.
5. **Remember**: three or four points.
6. **Mark as Done**, then **Next Lesson** (and the chapter's next lesson from the last one).

Bottom bar: the page search with its share circle and the AI at the top right, as the Tajweed lesson
(`searchablePage`). The grammar pages' size slider and Hide English button go; Arabic size follows the
font settings.

## The Quran card (style A)

- Header: "QURAN" caps label, "Al-Ikhlaas · 112:2", a play button that plays the ayah in the user's
  reciter (as `TajweedExampleCard`). A made-up example says "EXAMPLE" and its button speaks it (the
  alphabet's text-to-speech).
- The quote split into its parts, right to left, wrapping to more lines when long. A part with a job is
  a rounded block tinted in that job's colour, its Arabic in that colour, and under it the English job
  name (bold, coloured) over the Arabic term (small). A part with no job (a joining waaw, a word the step
  is not about) is plain text with no block.
- A part may mark an ending inside it: only those letters take the full colour, the rest of the word a
  softer tint, so "the ending" is visible.
- The translation, with each job's words in the same colour as their Arabic block.
- The reading, small.
- "Why" line (lightbulb): one sentence on what to notice.
- The Quran text is the Hafs text at the reference, byte for byte, in the Hafs Uthmani face.

## One colour per job

Fixed across the whole course (cards, New Words, the formula, the glossary), defined once in
`GrammarRole`. Red stays reserved for the name of Allah (Highlight Allah), and a job's colour outranks
it inside a block, as the old tint did. Starting palette (tuned on screen in light and dark):

| Job | Colour |
|---|---|
| Subject (مُبۡتَدَأ), and the noun of kaana / inna | blue |
| Predicate (خَبَر), and the predicate of kaana / inna | orange |
| Verb (فِعۡل) | purple |
| Doer (فَاعِل) | teal |
| Object (مَفۡعُول بِهِ) | pink |
| Harf (حَرۡف) | grey |
| After a harf of jarr (مَجۡرُور), the second of an idaafah (مُضَاف إِلَيۡهِ) | indigo |
| The first of an idaafah (مُضَاف) | brown |
| Adjective (نَعۡت) | mint |
| Haal, tamyeez, and the other objects | cyan, and the lesson's accent where only one job is shown |

## How it is built

- **Lessons are data.** `GrammarLesson` values (metadata, terms, idea blocks, steps, checks, remember),
  every string `String(localized:)` as today. One renderer draws them on the phone (word-block cards)
  and a compact one on the watch (text and plain rows), and the page search and the AI read the same
  text. Custom figures (case grid, pronoun tables, plural recipe, i'raab grid, the diagrams) stay views,
  named by a `GrammarFigure` case.
- **Files**: `GrammarCourse.swift` (chapters, lessons' order and metadata, `GrammarRole`, progress,
  old-id map; phone and watch), `GrammarLessonKit.swift` (the lesson page and its cards; phone), one
  content file per chapter, the figures kept from `ArabicGrammarViews.swift`. The old page views are
  deleted once their content has moved.
- **Course page**: `ArabicGrammarView` becomes the course index in the Tajweed Course's look: hero with
  lessons, chapters and minutes and a chapter strip, Continue (the next lesson not done), chapters as
  sections of numbered lesson rows with a check when done, Quick Reference, Learn More, the search.
- **Progress**: `GrammarLessonProgress`, key `grammarLessonsDone` (a set of ids, as
  `tajweedLessonsDone`), classified in the iCloud manifest.
- **Links**: `grammar=<id>` and `OpenScreen.arabicGrammar` take a lesson id; every old page id maps to
  its lesson. The alphabet's grammar shelf lists the lessons.
- **Checks on content**: `Scripts/verify_grammar_quotes.py` learns the new example shape: every Quran
  quote byte-matches its reference, and every part is a piece of its quote, in order, with nothing left
  over but spaces.
- **Translations**: new and rewritten strings are English first; all 14 languages after Abu has read
  them. Until then those strings show in English.
- **What's New**: one line in 4.6.9 ("Arabic Grammar is now a step-by-step course ...").

## Build order

1. The kit, `GrammarRole`, the catalog and the course page; Chapter 1 and The Nominal Sentence as real
   lessons. Screenshots to Abu.
2. The other chapters, converted in parallel to the same pattern, then a review pass for consistent
   voice, colours and term use.
3. Quote verification, build, unit tests, screenshots of the course page and lessons; delete the design
   probe (`GrammarCourseProbe`) and the old page views.

## Out of scope

- New grammar topics beyond what the 31 pages cover.
- A scored chapter test (the Tajweed Test's kind). Possible later.
- Audio for single words inside a block (the play button plays the ayah).
