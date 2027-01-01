# Foundations, Course, Practice

Decided with Abu on 2026-12-24. Letters, grammar and tajweed each get the same three doors, so the
reader learns the shape once.

| | Explain it | Learn it | Test it |
|---|---|---|---|
| **Letters** | Arabic Alphabet | Quran Words | Arabic Practice |
| **Grammar** | Grammar Foundations (new) | Grammar Course (was Arabic Grammar) | Grammar Practice (new) |
| **Tajweed** | Tajweed Foundations | Tajweed Course | Tajweed Practice (new) |

Three rows of three in ARABIC & TAJWEED, one subject a row, and the Qiraat Explorer's full row under them.

## Who each part is for

Abu, 2027-01-01: "explain foundations are mostly for those already familiar or who just want to skim and get a quick
overview or for teachers teaching their students while the course itself is a whole beginner course to actually fully
learn". So right under the card of both Foundations and both Courses stands **WHO IT IS FOR** (`WhoItIsForSection` in
TajweedFoundations.swift): one sentence, and the door to the other one. That door is not listed a second time in ALSO IN
THE APP. Letters have no such pair, so they have no such section. The watch has no cards and keeps the door in its list.

## What each part is for

- **Foundations explains one idea a page.** One picture, a few ayahs, no quiz, no order, no progress.
- **Course teaches in order.** Every detail, a check on every step, the place kept.
- **Practice only asks.** Nothing is taught there; a miss opens the lesson it came from.

A new page goes where its job is. If a page needs an order, it is a lesson. If it needs an answer, it is
practice. If it can be read alone in two minutes, it is a foundation.

This is not the 31-page grammar reference that was taken out on 2026-12-12. That one repeated the course,
topic for topic. This one is twenty-seven pages (thirteen until 2027-01-01), chosen because they are what a teacher explains out loud.

## How Abu uses Foundations

"I do a mix of all, I normally read it myself before and sometimes during and show them pics during."

1. Before: a page reads well alone, top to bottom, in about two minutes.
2. During: the idea is findable at a glance. The one-sentence answer is first, the picture is second.
3. Showing it: **Show as Slides** on every Foundations page. The picture, then each ayah, one to a
   screen, large, turned sideways or not, and the screen stays awake.

## Grammar Foundations: twenty-seven pages

| Group | Pages |
|---|---|
| Start Here | Overview; Noun, Verb, Harf; Roots and Patterns; What Changes, What Stays |
| Nouns | Gender and Number; Two of a Thing; Plurals by Ending; Broken Plurals; The and A; Pronouns; Numbers |
| How Nouns End | The Three Cases; Every Noun Ending; Nouns Without Tanwin; The Five Nouns; Endings You Cannot See |
| Verbs | The Verb Tenses; He, She, They; The Verb Forms; It Was Done; Weak Letters |
| How Verbs End | The Verb's Three Endings; The Five Verbs; A Kasrah on a Verb |
| Sentences | The Two Sentences; Idafah and Adjectives; Little Words |

Fourteen of them came on 2027-01-01 (Abu: "a little short ... double male double female in different forms, plural male,
plural females, different i'raab ... broken versus sound plurals ... when do verbs have kasrah").

Only in the course: the five objects, hal and tamyiz, derived nouns, exceptions, conditions.

**A kasrah on a verb.** The course used to say only that it "joins it to the next word", which left the other places a
reader meets one unexplained. The Present's Three Moods now has a step for them, and Foundations a page. A verb is never
majrur, for men or women; a kasrah at its end joins (98:1), is left from a dropped yaa (17:37), comes before the yaa of
"you" to one woman (3:43), or sits on a nun: of the two (55:6), or of "me" (26:78).

One page, top to bottom:

1. Hero: the title, its Arabic, and the whole idea in one sentence.
2. The picture.
3. The idea, two or three short paragraphs.
4. In the Quran: three or four ayahs, colored by job.
5. Watch for: the one or two mistakes learners make.
6. Remember: one line.
7. In the Grammar Course: the lessons that go deeper.

The ayahs are looked up from the course's own lessons by topic and reference, never typed twice, so a
correction in the course corrects the page. A unit test fails if one stops resolving.

## Practice

Both new pages copy Arabic Practice: hero, START HERE (the test, with its next step), DRILLS (one skill
across the whole course), ALSO IN THE APP.

- **Tajweed Practice** is mostly a move. The Tajweed Test and the Tongue Twisters leave the course's TEST
  YOURSELF; the course keeps one door to the practice, and each chapter keeps its Test This Chapter row.
  New: each of the test's seven skills as a drill over all ten chapters.
- **Grammar Practice** is new. The Grammar Test has a tier for each of the course's eight chapters, built
  from the lessons alone: their own checks, the job a colored word is doing, the word doing a job, and the
  Arabic terms. Nothing is typed for the test, so it can never disagree with a lesson.
- **Guess the Ending** (2027-01-01, GrammarEndingDrills.swift) is two drills over the whole Quran, not the lessons: an ayah of
  3 to 14 words with one ending hidden. The answer and the reason are the word card's own (`WordEndingStore`), so the two can
  never disagree. A noun is asked with six endings (three vowels, each plain and with tanwin: with four, the odd one out could
  never be right), a present verb with four, and a word whose state a letter shows (-una or -ina, the nun that stays or drops)
  in its two forms. A round mixes the kinds on purpose (`GrammarEndingDrill.deck`), or kasrah would be right for a third of
  the nouns. Left out: words that never change, two explanations, attached pronouns, hidden marks, the small meem, a hamzah
  whose seat gives the vowel away, and a word that stands elsewhere in the same ayah with its ending on show. About 11,800
  words can be asked. A test puts every one of them back together and compares it with the page.

## Kept as they were

`arabicGrammar` stays the course's raw value, so favorites, links and synced data keep working. Only the
name shown changed.
