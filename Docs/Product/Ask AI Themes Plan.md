# Ask AI Themes Plan

Written 2026-12-22, and approved the same day with one change: Abu answered the six decisions of
section 9 with "Do all of them but number 2", so the plan is being built and Apple is not asked for
Private Cloud Compute. **Section 11 (Progress) says what is built, what was measured and what was
decided while building.** It replaces Phase 2 of `Ask AI Fix Plan.md` (recommendations 9 to 14
there were never built; section 10 shows where each one lands here). `Ask AI Guide.md` stays the
map of how the feature works today until Phase 7 rewrites it.

## 1. The ask

Abu, 2026-12-22:

> Ask AI still sucks. How can we fix this. Again the problem is maybe that there's too much to
> read and scan and that it gets X amount of verses and Hadiths or whatever and bases it only on
> that. We also need the AI to be able to browse by theme and if I ask a question about mercy it
> can go see that.

Two things to check, and both are true:

1. **It reads a small fixed number of passages and answers from those alone.** Eight, every time.
2. **It cannot browse by theme**, even though the app already ships the themes.

The plan in one line: **find the theme first, read wide in small bites, and let the app write
every fact.** A scoreboard comes before any of it, because five rounds of fixes were judged by
reading a few dozen answers by eye.

### What "fixed" means

Every number is measured on the answer key (section 7). "Today" values marked * are from this
plan's tests on a busy Mac and are re-measured on the phone in Phase 0.

| Measure | Today | Target |
|---|---|---|
| Passages read closely for a broad question | 8 | 12 to 16, and 5 more per "Go deeper" |
| Passages looked through for a specific question | 8 | 24 to 36 sifted, the best 6 to 8 used |
| Right theme opened, on questions that have one | never opens one | 85% or better |
| Sources that are on the subject | baseline in Phase 0 | 85% or better |
| Key evidence present (2 or more of the must-haves) | baseline in Phase 0 | 80% of questions |
| Usable answers, by the rubric | baseline in Phase 0 | 80% or better |
| Wrong narrator or reference in the answer text | happens (seen in testing) | none, by construction |
| First words on screen | about 2 s * | 2 s or less |
| Whole answer to a broad question | 16 to 20 s * | 15 s or less on iPhone 17 Pro |

## 2. What happens to a question today

**The window.** Ask AI runs Apple's on-device model. On this Mac it reports itself as
"AFM 3 Core" with a window of 4,096 tokens: about 3,000 words for the rules, the question, the
conversation so far, the sources and the answer together. The rules take 1,026 tokens and 900 are
held for the answer. What is left holds **8 sources of 500 characters each**, plus 2,000 characters
of notes on 4 of them. Every line of the saved logs reads `window=4096 instructions=1026` and
lists exactly 8 sources. What Abu's iPhone 17 Pro reports is not known yet (Phase 0 reads it).

**What fills the 8 places.** About 20 search lanes each return 5 to 8 hits; they are merged by
rank into a pool of 40 to 50; the top 8 go in. Most lanes match words, so passages that share a
word but not the subject get in. Three cases from the saved log of 2026-11-22:

- "What is the name of the Prophet's mother?" was given 2:233, an article section "Jesus Is Not
  God", a story page about Ismail, Bukhari 4757, 4:11, 31:14, 80:35 and Bukhari 1358: eight
  passages that share the word "mother", none of which answers it.
- "Who was Imam Malik?" was answered from 43:77, the verse about Malik the keeper of Hell.
- "What is the mahr?" was given "How to Do Ruqyah, Step By Step" as its second source.

In all three the model wrote an answer anyway, because nothing told it the passages were beside
the point.

**The themes are in the app and Ask AI barely opens them.**

| Already shipped | Size | What Ask AI does with it |
|---|---|---|
| Quran themes (QSAC, the Browse by Theme data) | 323 themes covering all 6,236 ayahs, each with a description, in 18 domains and 70 categories | Never opened |
| Quran topic index (QUL) | 2,512 topics | First 3 verses of at most 2 topics per search word, in mushaf order |
| Passage themes | 1,049 | Same lane; 5 verses at most in total (8 in Quran-only scope) |
| Hadith chapter headings | 15,182 headings over about 42,000 narrations in 9 books | Never opened |
| Hadith Encyclopedia | 2,328 graded narrations, each with a scholar's explanation and benefits, under 452 topics | Word search only; the topic tree is never used |
| Curated hadith topics | 331 narrations in 21 subjects | Used, by title and tag words |
| Key evidence list | 1 subject (music) | Used |

Mercy is the plain example. The theme "Divine Mercy" lists **310 verses**. 37 hadith chapters have
mercy in the heading (151 narrations). The one lane that touches themes can add at most 5 of those
verses, picked by where they sit in the mushaf and not by how much they say.

**The labels already answer the questions that failed in earlier rounds.**

| Question | Chapter headings that match | Narrations under them |
|---|---|---|
| Combining prayers on a journey | 17 | 58 |
| Wiping over socks | 30 | 78 |
| Mahr | 38 | 106 |
| Istikhara | 6 | 10 |
| Cats | 11 | 32 |
| Singing and instruments | 11 | 26 |
| Apostasy | 15 | 65 |

Some headings are the answer in a scholar's own words: "It is permissible to combine two prayers
when traveling" (Sahih Muslim, 7 narrations), "He who makes peace between the people is not a
liar" (Sahih al-Bukhari).

**There is no scoreboard.** The answer-key set planned in November was never built.

## 3. What the on-device model can and cannot do

Tests run for this plan against the Mac's on-device model (the same model family the phone runs),
with real verses and hadiths exported from the app's own packs. The Mac was under heavy load from
other chats, so the times are from the calmer runs and are indicative only.

| Test | Result |
|---|---|
| One pass, the app's real rules, 8 hand-picked mercy sources (2 runs) | Readable. Used 6 of the 8. One run put the wrong narrator on two hadiths. 16 to 20 s |
| One pass, short rules, 12 sources (2 runs) | Touched 11 or 12 but shallow, and added points the passages do not make. 8 to 9.5 s |
| Small pass: 2 to 4 sources on one facet, rules of about 90 tokens (9 runs, two forms) | Nothing misattributed. One sentence per passage: faithful every time. A flowing paragraph: reads better, but one run garbled a sentence that merged two passages. 1.2 to 3.8 s |
| "Go deeper": 5 further sources, told what was already said (2 runs) | Faithful, one point per source. 4.4 s |
| Sift 10 to 12 mixed passages by subject, in one batch (4 subjects, 2 runs each) | Kept 16 of 18 right passages, dropped 18 of 20 wrong ones. About 1 s a batch |
| The same sifting one passage at a time, yes or no | 7 of 10 |
| Structured output with scripture in the prompt | Refused 3 of 3 ("may contain sensitive content") |
| Name the subject of a question in its own words (20 reworded questions) | 9 right, 5 too broad, 6 wrong ("Foot hygiene" for wiping over socks) |
| Browse freely: a tool that opens any subject it names (20) | 10 of 20 first picks right. When a browse came back empty it kept opening new subjects: dozens of calls (over 80 twice), more than a minute each, three times |
| Browse from a closed list: a tool whose subject must be one of 25 named (20) | **18 of 20 first picks right**, with no refusals ("my coworker got promoted and I feel bitter" went to Envy). It still looped twice after an empty browse, so only the first pick may count |
| Choose from the same list as structured output (20) | 11 right, 2 near, 1 wrong, 6 refused by the safety filter (wiping over socks was "unsafe") |
| Choose by number in plain text from 16 headings (10) | 7 of 10 |
| Plain word matching against the labels above, no model (48 questions, judged by eye) | 26 of 48: 19 of 28 plainly worded, 7 of 20 reworded |

The rules that follow:

1. **Sources decide the answer.** With the right 8 the model writes something usable even under
   today's rules. Most of the fix is getting the right passages in.
2. **Small bites beat one big pass.** Three to five passages on one point: faithful and fast.
   Twelve at once: shallow, with additions. The safest form is one sentence per passage, joined
   by the app.
3. **The model must not write provenance.** It swapped narrators when asked to name them. The app
   holds every reference, narrator and grade, so the app writes them.
4. **The model can sift a batch in plain text.** It cannot be trusted one at a time, and structured
   output refuses scripture.
5. **The model must not drive the browsing.** Left free it opens the wrong shelf or loops. But it
   is a good chooser from a closed list. So: the app shortlists, the model picks from the list,
   the app opens it and hangs up after that first pick.
6. **A random sample of a theme is weak evidence.** Twelve verses drawn at random from the 310 on
   mercy produced little more than "Allah is Forgiving and Merciful" restated. Key verses must be
   ranked ahead of time.
7. **Clip around the point.** A long hadith cut from the top lost the sentence that mattered (the
   sifter then could not tell it was on the subject).
8. **Style rules belong in code.** Told to write "Allah with capital letters" the model wrote
   "ALLAH'S". Capitals, spacing and marker placement are fixed by the app after the fact.

## 4. The design

### 4.1 The path of a question

```
question
  1. FIND THE THEME      app matches words and aliases; if unsure, the model picks from a short list
  2. OPEN IT WIDE        app gathers everything under the theme, key evidence first
  3. SIFT                model drops off-subject passages, a batch at a time (specific questions)
  4. READ IN SMALL BITES model reads 3 to 5 passages per pass and writes 1 to 3 sentences
  5. COMPOSE             app writes headings, quotes, references, narrators, grades, the count
  6. DOORS               Go deeper, Browse the theme, related themes
```

A question with no theme (a named verse, a person, prayer times, app help, a greeting) takes
today's path, unchanged, and the answer key guards it.

### 4.2 The Theme Atlas (new data, built offline)

One small pack that joins what the app already ships, so that "mercy" means one thing across the
Quran, the hadith books, the articles, the Names and the duas.

Sources joined: the 323 Quran themes, the 2,512 Quran topics, the 1,049 passage themes, the
surah sections, the 15,182 chapter headings, the Hadith Encyclopedia's 452 topics and 2,328
narrations, Riyad as-Salihin's 368 chapters, the 331 curated narrations, the 288 articles, the
Names of Allah and the Hisn al-Muslim chapters.

Each theme holds:

- **Title and one-line description** (taken from the source labels, never invented).
- **Aliases**: the ways people ask. "mom and dad", "temper", "songs", "talking behind someone's
  back", and the Arabic terms in Latin letters (sabr, tawakkul, ghibah, birr al-walidayn).
- **Place in the tree**: domain, category, theme, and finer subjects under it (the fiqh chapters:
  wiping over socks, dyeing the hair, istikhara).
- **Members**: every ayah and every narration under it, by reference to the packs (no text is
  copied). These give the counts and feed "Browse the theme".
- **Key evidence, ranked**: the 12 to 20 passages that state the teaching most directly.
- **Facets**: 3 to 6 groups of the key evidence, each with a short label ("Allah's mercy",
  "Mercy between people", "Mercy to animals").
- **Links**: related themes, the articles, Names and duas that belong with it.

Expected size: 500 to 700 themes, about 1,500 finer subjects, well under 1 MB.

**How key evidence is ranked** (signals, all from data the app holds):

- the passage states the theme in its own words (7:156 "My mercy encompasses all things" outranks
  a verse that only ends with "Forgiving and Merciful");
- it sits under few themes, not many;
- the app's own articles cite it;
- for hadith: it is in the Hadith Encyclopedia (graded and explained), in Riyad as-Salihin, in the
  Forty of an-Nawawi or the Forty Qudsi, in Bulugh al-Maram for rulings, in Section 1 of its
  Mishkat chapter, or recorded in several books (the Similar Hadiths pack);
- Sahih al-Bukhari and Sahih Muslim first; a narration graded weak by the app's grade data is
  never key evidence.

**Two cuts, so the content work never blocks the rest:**

- **Cut A, mechanical:** join the labels, rank by the signals above, facets are generic ("From the
  Quran", "From the Sunnah", then the theme's own sub-themes). No authored content at all.
- **Cut B, authored and checked:** aliases, facet labels, and a reviewed order of key evidence,
  drafted offline by a strong model that has every member of the theme in view.

**Checks on cut B, all of them:**

1. `Scripts/verify_theme_atlas.py`: every reference exists in the packs; every key passage is a
   member of its theme; no weak narration is key; no alias belongs to two themes unless marked
   shared; every theme with fewer than 3 key passages is flagged (it gets no theme answer).
2. A fresh fact-check by separate agents that did not write it: does this passage really speak to
   this theme and this facet? (Earlier content rounds found 25 and 88 errors this way.)
3. Abu's spot check of the 30 most-asked themes, on a debug page that lists a theme's facets and
   key evidence.

The Atlas holds references and labels. It holds **no rulings and no prose** (decision 3 in
section 9 asks about prose).

### 4.3 Finding the theme

1. **App first.** The question's words, through the app's existing synonym tables, against theme
   titles, descriptions, aliases and chapter headings. A strong exact hit ("mercy", "backbiting",
   "combine prayers") is accepted at once, with no model call.
2. **Model pick when unsure.** The app's top candidates go to the model as a closed list with
   "None of these", through a tool call whose argument must be one of the listed names. The app
   takes the first pick and ends the session there (no second call is ever allowed, which removes
   the loop). On an error or a timeout the app's own top candidate stands.
3. **No theme.** "None of these", or nothing scores: today's path.

Two ways to build the short list will be raced on the answer key, and the better one kept:
(a) aliases plus the existing word vectors, one pick from about 20; (b) walking the tree as a
person would, two picks, domain or category first and then the theme inside it.

The answer always shows which theme was opened, and offers the runner-up as a chip, so a wrong
pick is visible and one tap away from right.

### 4.4 A broad question ("What does Islam say about mercy?")

1. The app shows the theme's name and the first facet's quote cards at once (no spinner).
2. One small pass per facet: 3 to 5 key passages, each with its short tafsir line or the
   Encyclopedia's explanation where there is one, under rules of about 90 tokens. The model writes
   one plain sentence per passage (the form that stayed faithful in every test); the app joins
   them into a short paragraph and sets each passage's number at the end of its sentence. Phase 4
   races this against the flowing form on the rubric and keeps the flowing one only if it stays
   faithful. Three or four facets by default, streamed as each finishes.
3. One last pass turns the facet sentences into a two-sentence opening.
4. The app composes the card:

```
Mercy
  [two-sentence opening]

  Allah's mercy
    [1 to 3 sentences]  [1] [2] [3]
    7:156   "My mercy encompasses all things."
    39:53   "...do not despair of the mercy of Allah."
    Sahih al-Bukhari 3194   "My Mercy overpowers My Anger."

  Mercy between people
    ...
  Mercy to animals
    ...

  Read 14 of 310 verses and 9 of 151 narrations on this theme.
  [Go deeper]   [Browse the theme]
  Related: Forgiveness, Hope, Compassion for creation
```

5. **Go deeper** reads the next facets or the next 5 passages of one facet, told what was already
   said, and appends. **Browse the theme** opens the theme page (verses and narrations). The theme
   stays open for follow-ups: "what about animals?" goes to that facet.

### 4.5 A specific question ("Can I combine prayers when traveling?")

1. The theme or finer subject is found as in 4.3 (here: the 17 chapters on combining prayers).
2. The app gathers 24 to 36 candidates: the subject's key evidence, then its other members ranked
   against the question's words, then the best of today's lanes.
3. The model sifts them in batches of 10 to 12 (about 1 s each) and the app keeps what passes.
   Sifting is skipped when the app's own match is already strong (measured on and off).
   **If nothing passes, the app says so**: "The library has nothing on this", with the nearest
   matches as links. It no longer writes an answer from eight passages that only share a word
   (the Imam Malik and Prophet's mother cases in section 2). This covers questions with no theme
   as well.
4. One answer pass over the best 6 to 8, clipped around the matching sentence, under slimmer rules
   (Phase 5 tests how far the 1,026 tokens of rules can shrink once the app does the mechanical
   parts; every token saved is room for sources).
5. The card shows the chapter each narration came from ("Chapter in Sahih Muslim: It is
   permissible to combine two prayers when traveling") and a line such as "Looked through 58
   narrations and 3 verses on combining prayers", with a door to all of them.

Chapter headings are labelled as the chapter in the book, never as the imam's own statement (the
headings of Sahih Muslim are an-Nawawi's).

### 4.6 Who writes what

| Part of the answer | Written by |
|---|---|
| Theme name, facet headings, related themes | App (Atlas) |
| Quotations, references, narrators, grades, chapter names | App (packs) |
| "Read 14 of 310 verses" and every other count | App |
| What a small group of passages teaches, in 1 to 3 sentences | Model |
| The two-sentence opening | Model, from its own facet sentences |
| Which listed theme a reworded question belongs to | Model, from the app's list |
| Which candidates are off the subject | Model, in a batch |
| Capitals, spacing, where the markers sit | App, after the fact |

**Claim checks in code** (November's recommendation 12, now cheap because passes are small): a
sentence with no marker is dropped; a number in a sentence must appear in its passage; a person's
name in a sentence must appear in its passage. A dropped sentence costs nothing, because the
quotation under it still stands.

### 4.7 Screens

- The answer card gains sections, the count line and the two doors. It reuses today's source
  cards. Sections make the answer easier to scan, not longer.
- One theme page for "Browse the theme": verses and narrations of the theme, built from existing
  rows (the Quran half already exists as the Browse by Theme detail page).
- Simple on top (the answer), power behind named doors (Go deeper, Browse the theme). Checked
  against Apple's guidelines with the `apple-design` skill before and after building.
- Before building, the layout options are shown as real screens, per the standing rule.

### 4.8 Budgets

| Pass | Prompt | Output | Time in testing |
|---|---|---|---|
| Theme pick | 150 to 300 tokens with the list | one name | 0.5 to 3 s |
| Sift batch (10 to 12 passages, 260 characters each) | 650 to 720 tokens | a list of numbers | about 1 s |
| Facet pass (3 to 5 passages, 420 characters each, plus a short note) | 300 to 750 tokens | up to 120 tokens | 1.2 to 3.8 s |
| Opening | about 250 tokens | 60 tokens | about 1 s |
| Answer pass for a specific question | as today, with slimmer rules | up to 900 tokens | as today |

Each pass is its own session, so each has the whole window. A broad answer is 5 or 6 short calls
that read 12 to 16 passages closely; today it is one long call that reads 8.

### 4.9 A bigger window when there is one

- The engine already scales its budget with the window. Phase 0 logs the model variant and window
  on the phone; iOS 27 can report a larger one (`SystemLanguageModel.variant`, a dynamic
  `contextSize`). A larger window gives each pass longer excerpts and fuller notes. How many
  passages a pass can take is a property of the model, not of the window, so the bite size is
  tested again on the key for each variant and never assumed.
- **Private Cloud Compute** (Apple's private cloud model, about 32,000 tokens) would run the same
  pipeline with bigger bites and better prose, but it needs an entitlement only Abu can request
  from Apple. **Abu decided on 2026-12-22 not to request it**, so it is out of this plan: the
  compile flag stays off and nothing is built for it. Everything here runs on the device.
- Everything in the Atlas helps both: a bigger model with the wrong passages is still wrong.

## 5. What this plan does not do

- **Raise the 8.** There is no room in 4,096 tokens. The plan reads more by making several small
  calls, each with a fresh window.
- **Let the model browse on its own.** Tested: wrong shelf half the time, and a loop of 80+ calls.
- **Send questions to another company's model.** Ask AI stays on the device (or Apple's private
  cloud).
- **Train the model.** Apple retired custom adapters in iOS 27.
- **Put Arabic in a prompt.** The model does not support it; unchanged.
- **Write rulings.** The Atlas holds references and labels (see decision 3).

## 6. Phases

Each phase ends at a gate measured on the answer key. A phase that misses its gate is fixed or
dropped before the next one starts. Sizes are rough.

### Phase 0. The scoreboard (no change to how Ask AI behaves; about 1 session)

- `Scripts/qa/askai/answer-key.json`: 160 or more questions in seven groups (section 7), with
  Abu's own disappointing questions first.
- `Scripts/qa/askai/score_key.py`: scores a retrieve-only run (`-askAIRetrieveOnly`, no model, a
  minute or two for the whole set) and prints the table, per group, against the last run.
- `UnitTests/AskAIAnswerKeyTests.swift`: a 40-question core run in-process as a ratchet (a score
  that drops fails the test).
- `Scripts/qa/askai/rubric.md` and a fresh reviewer for the written answers.
- Log the model variant, window, first-word time and tokens per second on every turn; show the
  model and window on a small diagnostics line in Ask AI so Abu can read them off his phone (he
  runs TestFlight builds, so it has to be in Release).
- Rebuild the throwaway Mac probe used for section 3 in `Scripts/qa/askai/probe/` so prompt ideas
  can be tried in seconds without building the app.

**Gate:** the baseline table is written into this file, and two runs give the same numbers.

### Phase 1. Use the labels the app already has (no new content; 1 to 2 sessions)

- A chapter lane: the question against the 15,182 headings; the best headings' narrations become
  candidates, Bukhari and Muslim first, weak narrations never first.
- A Quran theme lane: open the 323 themes and take their mechanically ranked key verses, in place
  of today's 5-verse lane.
- An Encyclopedia topic lane: the topic tree, with the scholar's explanation as the note.
- Theme lanes outrank word-similarity lanes; a passage found by a theme lane and a text lane
  ranks first. The 60% family cap stays.
- Source cards show the chapter or theme a passage came from.
- Long passages are clipped around the matching sentence (`clip(_:to:around:)` exists).

**Gate:** sources on the subject up by 20 points or more on the theme and ruling groups; no group
worse; lookups unchanged.

### Phase 2. The Theme Atlas (2 to 3 sessions, mostly offline data work)

- `Scripts/build_theme_atlas.py` and `Scripts/verify_theme_atlas.py`; the pack in
  `Resources/Data/AskAI/`; `iPhone/Helpers/AskAI/ThemeAtlas.swift` reads it lazily.
- Cut A (mechanical), then cut B (aliases, facet labels, reviewed key evidence) with the three
  checks of section 4.2.
- A debug page that lists a theme's facets and key evidence, for the spot check.
- The one-subject key evidence list (music) moves into the Atlas.

**Gate:** the verifier passes with no errors; the fact-check is signed off; Abu has looked at the
top 30 themes.

### Phase 3. Finding the theme (about 1 session)

- `AskAIThemeResolver.swift`: the app-side match, the closed-list pick, the hang-up after the
  first pick, the fallbacks.
- Race the two short-list builders (aliases plus vectors, against walking the tree).
- The opened theme is logged and scored.

**Gate:** the right theme is opened for 85% or more of the questions that have one, and "no theme"
questions are sent to a theme less than 5% of the time. If the gate is missed after both builders
are tried, decision 6 (a small sentence-matching model) comes into play.

### Phase 4. Theme answers (about 2 sessions)

- Layout options as real screens first.
- `AskAIThemeReader.swift`: facet passes, the opening pass, Go deeper, follow-ups inside a theme.
- Sections on the message (saved chats keep opening), the count line, the doors, the theme page.
- Claim checks and style fix-ups in code.

**Gate:** 80% or more of broad questions usable by the rubric; no wrong narrator or reference in
any answer; first words in 2 s or less and the whole answer in 15 s or less on iPhone 17 Pro.

### Phase 5. Specific questions (1 to 2 sessions)

- Theme-led candidates and the batch sifter (`AskAISieve.swift`), measured on and off.
- The honest "nothing on this in the library" answer when nothing passes the sift.
- Slimmer rules: move every mechanical rule into code, then cut the prompt, checking the hard
  questions (zina, apostasy, hitting, crisis) hold.
- "Looked through N" line and its door.

**Gate:** 80% or more of specific questions usable; sources on the subject at 85% or better; the
hard set no worse than today.

### Phase 6. A bigger window (about 1 session)

- Budgets that grow with the window the device reports; re-score.
- Private Cloud Compute is not part of this phase (decision 2 was no).

**Gate:** no score drops at any window size.

### Phase 7. Finish (1 to 2 sessions)

- Sibling apps (the files compile behind `HAS_QURAN` and `HAS_HADITH`).
- Theme titles, facet labels and the new strings through the translation round; aliases start in
  English, and other languages take today's path until theirs are added.
- `Ask AI Guide.md` rewritten for the new path; `Design Grammar.md` gains the sectioned answer card.
- What's New: one line per visible step as it ships (themes in answers, Go deeper, Browse the
  theme, the chapter on source cards).
- Re-run the whole key on each new iOS seed, because the model changes under the app.

## 7. Measuring

**The answer key.** Each question carries: the kind of answer expected (answer, decline, crisis,
app help), the themes that are acceptable, the must-have references (checked to exist in the
packs by script), other references that are fine, and families that must not appear.

| Group | Count | Why |
|---|---|---|
| Broad themes ("what does Islam say about patience") | 40 | The mercy case |
| Specific rulings and how-to with scripture | 40 | The combining-prayers case |
| Reworded and indirect ("I keep losing my temper with my kids") | 30 | Where words alone fail |
| People and stories | 15 | Must not be pulled into a theme |
| Lookups: prayer times, references, duas, app help | 15 | Must not change |
| Hard and sensitive | 10 | Must hold |
| Out of scope and declines | 10 | Must still decline |

Abu's own failing questions go in first, whatever group they fall in.

**Numbers, no model needed:** right theme opened; share of the sources that are on the subject
(by theme membership, and by a cached judgment for the rest); questions with 2 or more must-haves
among the sources; junk families present.

**The rubric for written answers** (0 to 2 each, by a fresh reviewer): answers the question asked;
every claim is supported by its cited passage; nothing misattributed; the key evidence is there;
no off-subject source is cited; reads well. Usable means 9 of 12 or better with no zero on the
first three.

**Timing** is taken on the phone or on a calm Mac, never while other chats are building.

## 8. Risks

| Risk | How it is held |
|---|---|
| A theme's key evidence is thin or wrong | Mechanical verifier, a separate fact-check, Abu's spot check; a theme with fewer than 3 key passages gives no theme answer |
| The wrong theme is opened | The answer names its theme and offers the runner-up; scored in Phase 3 |
| The model loops or stalls on a pick | One pick, then the session ends; a 3 s limit; the app's own candidate stands |
| The safety filter refuses a harmless question | The pick goes through the tool path, which did not refuse in testing; any error falls back to the app's candidate |
| Several passes cost time and heat | 3 or 4 facets by default, the rest behind Go deeper; passes are short; measured in Phase 4 |
| Flat, repetitive sentences | The opening pass, style fix-ups in code, and a bigger model where there is one |
| Apple changes the model | The key is re-run on every seed |
| Lookups regress | Their group in the key and the ratchet test |
| The content work stalls | Cut A needs no authored content and unlocks Phases 3 to 5 |

## 9. Decisions for Abu

**Answered on 2026-12-22: "Do all of them but number 2".** Yes to 1, 3 (as recommended: a now, b
after Phase 4, c not now), 4, 5 and 6; no to 2.

1. **Go ahead with this direction?** Recommended: yes, starting with Phase 0.
2. **Request the Private Cloud Compute entitlement from Apple now?** Recommended: yes. Only you
   can file it, it costs nothing to ask, and Apple's reply is the slow part.
   **Answer: no.** It is not requested and nothing is built for it.
3. **How much may be written ahead of time?**
   (a) Aliases, facet labels and ranked key evidence, fact-checked, with your spot check of the
   top 30 themes: needed for the plan. Recommended: yes.
   (b) Two checked sentences per facet for the 60 most-asked themes, written offline by a strong
   model with every member of the theme in view, shown at once and used as the on-device model's
   best source. Recommended: yes, but only after Phase 4 works, and each sentence tied to its
   passages.
   (c) A one-line position on ruling questions ("most scholars hold..."). Recommended: not now.
4. **The look of a broad answer.** You will see two or three real screens before anything is
   built.
5. **Send the questions where it let you down.** They become the first rows of the answer key.
6. **Only if Phase 3 misses its gate:** a small sentence-matching model in the app, 22 to 33 MB.
   Recommended: decide then, on the numbers.

## 10. Where November's Phase 2 went

| Recommendation in `Ask AI Fix Plan.md` | Here |
|---|---|
| 9. Answer-key set | Phase 0 |
| 10. Topic index as a high-weight lane | Phases 1 to 3 (the Atlas and the resolver) |
| 11. Answer by question type | Phases 4 and 5 (broad and specific paths) |
| 12. Claim checks | Section 4.6, built in Phase 4 |
| 13. Private Cloud Compute | Dropped: decision 2 was no |
| 14. Better search model | Held in reserve, decision 6 |

## 11. Progress

### Where it stands (2026-12-23)

| Phase | State |
|---|---|
| 0. Scoreboard | Done: `answer-key.json` (161 questions), `answer-key-heldout.json` (45), `answer-key-heldout2.json` (40), `score_key.py`, the core tests, blind grading by readers |
| 1. The app's own labels | Done, inside the Atlas |
| 2. The Atlas | Done: 364 hand-written themes, 1,927 sections, about 6,000 references, about 9,000 ways of asking |
| 3. Finding the theme | Done; short of its gate on questions the themes were not tuned on (below) |
| 4. Theme answers | Done: layout F (Abu's pick), all 364 themes written and checked, Go Deeper, Browse the Theme, Related |
| 5. Specific questions | Done: the model picks the theme and at most two of its sections, and the answer is those sections' own sentences |
| 6. A bigger window | Not started. Private Cloud Compute is out (Abu, decision 2) |
| 7. Finish | Not started: the sibling apps, the new strings in fourteen languages, the guide |

### The answer

- `AskAIThemeComposer` lays out an answer from three things: the theme, the sections the model picked, and the
  written sentences (`ThemeAnswerText`, from `Resources/Data/Islam/ThemeAnswers.xz`, 332 KB). No AI writes at
  that moment. `AskAIThemeAnswerView` draws it. A question that opens no theme still gets the model's answer.
- **Broad question**: the opening, then its first three sections. **Specific question**: the sections that fit. **"Tell me more"**
  and Go Deeper: the sections not shown yet. **"Tell me about X"**: the theme named.
- Every sentence carries the numbers of its passages; the passages' own words stand under each section, and a
  tap opens the whole passage. Verses that finish one sentence (107:4 to 107:6) are read as one.
- "Not what you asked? Let the AI write an answer" is the way out when the wrong theme opened.
- For someone in distress or being hurt at home, the counts, the related themes and that way out are left away, and the
  help line stays above the answer.
- The model picks a theme's sections by their headings alone, so a heading says what is under it: "Someone who does not pray", not
  "Leaving the prayer", which "I don't pray, am I still a Muslim?" never reached.
  After the IslamQA round, 40 questions about the rulings were asked in the app. Ten opened a section beside the one that
  answers them, and were fixed the same way or with a new alias ("Whether men must pray in the mosque", not "Coming when the call is heard").
- When a library is chosen (Quran only, one hadith book), sections without a passage from it are left out.
- **People and events** ("Who was Khadijah?", "Tell me the story of Yusuf", "the battle of Badr") open their theme too, when the
  question names it in full. A detail about them ("How did Khadijah meet the Prophet?") still goes to the search.
- **A plain name has one meaning.** "What does Islam say about women?" is one word, and a dozen themes have it in their
  names. `Scripts/theme_atlas/names.txt` says which theme each of 446 such names belongs to ("women", "Allah", "the
  Prophet", "sin", "Jesus", "mothers"). It is read only when the name is all the question asks about. Asking 552 plain
  subjects showed why: before it, 25 opened the wrong theme ("women" opened Lowering the gaze, "forgiveness" opened Despair,
  "wills" the People of the Cave) and about 80 opened none. After editing it: `verify_theme_atlas.py`, `build_theme_atlas.py`.

### How the sentences were made and checked

- 5,784 sentences. One writer wrote each batch of themes from the passages in full; another reader, who had not seen the writing,
  then checked every sentence against its passages. That second reader changed 677 things, 95 of them serious (a wrong
  speaker, a dropped condition, words that could hurt someone). A third reader tied sentence to passage in the first 42 themes.
- **Where scholars differ the app follows IslamQA** (islamqa.info), with its evidence from the Quran and the authentic Sunnah (Abu,
  2026-12-23). A view is written "The stronger view is that ...", with its reason where there is room, and the same sentence says so when most
  scholars or the four schools hold something else. Each of the 511 views names the answer it follows (`src`, 572 pages, listed in
  `Scripts/theme_atlas/checks/islamqa.json`); the app links to the first, except the few that exist only in Arabic.
- Twelve readers opened those pages and matched every view, and every narration a view leans on, to them. Six more, who had not seen
  that work, checked each change against its page and its passages: they corrected 105 (14 serious, such as prayer joined "at home"
  where the page allows it only at the mosque). All of them were AI. **No scholar has read any of it.** The list to hand to one is
  `Ask AI Scholars' Sentences.md`; the hardest 36 subjects are in `Ask AI Theme Spot Check.md`, word for word, with the rulings that go
  against most scholars at its top.
- A narration's weakness is named in the sentence when two or more of the graders the app lists call it weak and nothing
  stronger carries the claim. Where the four schools all act on it (the rates of zakat, vomiting while fasting), it is not.
- **The last two themes** (smoking and care of the body; rape and sexual assault) were written after asking eighty everyday questions in the app:
  both had opened a wrong theme or a poor answer. The second stands alone, like harm in a marriage: no other subject and no count beside it.
- The rules a writer and a checker follow, and what the checkers changed and why, are in `Scripts/theme_atlas/checks`. A new theme's
  sentences go through both, the checker being someone who did not write them.
- To change a sentence: edit `Scripts/theme_atlas/sentences/<file>.json`, then `check_theme_sentences.py`,
  `build_theme_answers.py` and `theme_spot_check.py`. To change a theme's sections or passages: its own file, then also
  `verify_theme_atlas.py` and `build_theme_atlas.py`.

### Who should write the words (the finding that decides Phase 4)

Forty questions, each version's answers marked blind by five readers who had not seen the work, on the
six marks of `Scripts/qa/askai/rubric.md`. Usable is 9 of 12 with no zero for the answer, the
evidence or the attribution. The gate is 80%.

| Version | Usable | Average of 12 |
|---|---|---|
| The app before this work | 15% | 5.0 |
| Themes, the on-device model writes (graded twice) | 42%, 20% | 7.6, 6.8 |
| Themes, the passages' own words alone (graded twice) | 70%, 72% | 9.0, 8.8 |
| Themes, a sentence written and checked ahead of time, then the passages' own words | 78% | 9.8 |

- **The model finds well and writes badly.** With the right passages in hand it still reversed what a
  source says, invented rulings and gave one speaker's words to another. In its last grading 23 of 40 answers
  said something their source does not, and 12 named the wrong speaker. The checked version had one
  answer with the first fault and none with the second.
- **The checked version was graded twice.** The first time it scored 52%, because the test put a section's
  first two or three passages under sentences that rested on others. Each sentence now carries its own
  passages. The quotations alone, unchanged, went through both rounds and scored the same, so the
  two sets of readers were equally strict.
- **The split that matters.** On the 26 questions the themes were tuned on: 24 usable. On the 14 they never
  saw: 7. Five of those seven misses opened the wrong subject, which no wording can mend.
- **What it costs.** 218 sections took a writer, a fact-checker and a third reader who tied each sentence to
  its passages. The second found 73 things to correct (6 serious), the third 17 more. All 362 themes
  would add about 400 KB to the app. (They added 324 KB.)
- A sentence that only says what scholars hold carries no number, since no passage says it: it names its IslamQA answer.

### Finding the passages

"2+ must in 8" is the share of questions with two or more of their must-have passages among the first
eight the model is handed.

| Questions | The app before | Now |
|---|---|---|
| Held out, first set (45) | 7% | 80% |
| Held out, second set (40) | 8% | 68% |

The second set is the honest number for a question nobody planned for. Its misses are subjects with no
theme, and stories that share no word with any theme's name ("my dad bought my brother a flat").

### Decided while building

- One pair of theme lanes over an offline Atlas instead of three separate lanes; the pack is
  `Resources/Data/Islam/ThemeAtlas.json.xz`.
- Hand-written themes lead: they outrank the library's own labels when both match, unless the best of them
  scores under 0.8 of a label that fits better. Then the model is asked which theme it is.
- The app is sure only when two of a name's words match, or one word that is the whole of the name ("hungry"
  once opened "hungry while praying"). Otherwise the model picks from 20 titles and "None of these", for
  five kinds of question, never for a follow-up, within 4 seconds.
- Then the model picks at most two sections of the theme, and their passages lead.
- Two themes stand alone when they are the best match (harm in a marriage; when life feels unbearable):
  no other text is put in front of that reader.
- A long narration opens at the words that carry its point (`at`), and one that fits whole is shown whole.
- A courtesy ("thanks") is answered without any search.
- A question or a theme's name may be typed with or without the app's marks (ṣ, ḥ, ā, ʿ): both are read alike.
- The held-out questions are never used for tuning.
- Tried and dropped: walking the tree of groups, two theme picks, the pick with a word-vector favourite, Apple's
  sentence vectors, asking the model which passages to keep (it lowered the blind marks from 42% to
  38%), shorter writing rules.
- **Decision 6, the sentence-matching model (22 to 33 MB): not now.** On the trial it brought no clear gain
  over the theme pick.

### Next

1. One answer from Abu: whether to give a phone number for harm at home and sexual assault (top of `Ask AI Theme Spot Check.md`). His ruling
   to follow IslamQA settled the other nine questions.
2. Subjects with no theme yet, which still get the model's answer: in-laws and step-parents, IVF, organ donation, vaccines, piracy,
   voting, lawyers, birthdays, films, chess and cards, crushes, karma, life insurance, aliens and dinosaurs, umrah step by step,
   laughing in prayer, a Quran that falls, non-Muslims in Makkah; Idris, Ilyas, Bilal, Salman, Khalid ibn al-Walid, Abu Talib, Ta'if,
   Karbala; the qiraat; Sunni and Shia.
3. Phase 7, then Phase 6.
4. Worth deciding later: these answers need no model once the theme is found, so they could one day work on iPhones
   without Apple Intelligence.

## Appendix. Evidence

**Theme sizes (Quran themes).** Divine Mercy 310 verses; Patience 112; Hope in Allah's Mercy 23;
Forgiveness 19; Kindness to Parents 18; Compassion for Creation 4; Prophetic Mercy 2. Of the 323
themes, 54 have over 100 ayahs, 100 have over 40, and 130 have 12 or fewer: large themes need
facets and ranked key verses, small ones can be read whole.

**Chapter headings by book** (headings over narrations): Bukhari 4,000 over 7,277; Muslim 1,342
over 7,459; an-Nasa'i 2,535 over 5,768; Abu Dawud 1,889 over 5,276; at-Tirmidhi 2,228 over 4,053;
Ibn Majah 1,537 over 4,345; Riyad as-Salihin 368 over 1,896; Mishkat 713 over 5,015; al-Adab
al-Mufrad 570 over 1,326. Most headings hold 1 to 3 narrations (6,740 hold one).

**Headings that contain a word** (headings, narrations): mercy 37, 151; parents 41, 128; patience
17, 77; anger 23, 50; backbiting 17, 57; neighbour 37, 87; orphan 39, 68; repentance 32, 126;
forgiveness 55, 127; charity 126, 280. Music 0 (the headings say singing and instruments), which
is why aliases are needed.

**Hadith Encyclopedia.** 2,328 narrations under 452 topics in seven roots: Creed 545,
Jurisprudence 1,311, Virtues and Manners 864, Seerah and History 229, Da'wah 111, Quran and its
sciences 88, Hadith and its sciences 12. Each narration has a grade, a scholar's explanation and
a list of benefits.

**Articles.** 288 articles in 3,818 sections; almost none on a virtue as such (only "How to
Repent"), so themes of character rest on verses and narrations.

**The Mac's model.** macOS 27.0.1: variant "AFM 3 Core", window 4,096, tool calling and guided
generation available, reasoning not; no Arabic or Urdu.

**Where plain word matching fails** (it found nothing useful): "mom and dad" (parents), "temper"
(anger), "songs" (singing), "two prayers together on a trip" (combine, travel), "bitter" that a
coworker was promoted (envy), "talk about someone when they are not there" (backbiting), "what
happens after we die", "homosexuality" (no heading uses the word), "leaving Islam" (apostasy,
15 headings and 65 narrations once the word is known), "my husband does not give me money for the
house" (spending on the family and maintenance, 14 headings and 56 narrations).

**The probe.** Three small command-line programs compiled on the Mac against the system model
(`SystemLanguageModel(guardrails: .permissiveContentTransformations)`): one runs a list of
prompts and times them, one gives the model a tool that opens a subject (free or from a closed
list) and records what it opens, one asks for a single structured choice. They are throwaway and
currently sit in the session scratchpad; Phase 0 rebuilds them in `Scripts/qa/askai/probe/`.
