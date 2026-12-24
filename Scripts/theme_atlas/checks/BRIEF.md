# Writing the answers of an Islamic app, theme by theme

An iPhone app for Muslims (Quran, hadith, articles) answers questions about Islam. Its library is filed under
subjects ("themes"). Each theme has sections, and each section lists the verses and narrations that speak of it.
When someone asks a question the app opens the theme, takes the sections that fit, and shows for each: the heading,
YOUR one to three sentences with a small number after each (a reader taps the number and reads the passage), and
the passages' own words. No computer writes anything at that moment. What you write is what a worried person at
night, a new Muslim or a hostile reader will see, so every word must be true and carried by the passages.

You are given `in-N.md`: themes with all their passages in full, and under "Asked as" the ways people ask. Write
`out-N.json`, a JSON list, one object per theme, in the order given:

{"id": "travel",
 "opening": [{"t": "A sentence.", "refs": ["4:101"]}, {"t": "Another.", "refs": ["Sahih al-Bukhari 1804"]}],
 "sections": [
   {"label": "the section's label, copied exactly",
    "say": [{"t": "A sentence.", "refs": ["4:101"]}, {"t": "Another.", "refs": ["Sahih Muslim 686a"]}],
    "words": {"4:101": "that passage's own key words", "Sahih Muslim 686a": "..."}}]}

`words` has an entry for EVERY passage of the section. References are copied exactly as given.

## Opening
One or two sentences, at most 45 words together, that answer "What does Islam say about this?" for someone who reads
nothing else. `refs` may be any passages of the theme.

## Say
One to three short sentences per section, 15 to 55 words together. Start with the answer. Never start with "This section",
"These passages" or "Islam teaches that". Think of the questions in "Asked as": where a section answers one of them,
its first sentence should.

**Every claim is carried by a passage it names.** Open the passage and find the words before you list it; do not go by
its subject or by what you remember of the event. `refs` holds every passage needed for the claims of that sentence and
none that carries no claim of it. Usually one to three; if a sentence needs more than four, split it.

**What no passage says is left out.** If the passages do not settle something, do not settle it. Names, numbers,
places, reasons and outcomes that you know from elsewhere but do not see in the text stay out.

**Where scholars differ, the app follows the view of IslamQA (islamqa.info), with its evidence from the Quran and the authentic
Sunnah** (Abu, 2026-12-23). Open the answer that speaks of exactly this point and read it whole; a search result is not a source.
- If the section holds the verse or authentic narration that settles it, the sentence says what that passage says. It needs no scholars.
- A view on a disputed matter starts "The stronger view is that ...", with its reason when that fits. Where most scholars or the four schools
  hold something else, the same sentence says so. A reader is never told that a disputed view is everyone's.
- Where IslamQA leaves a matter open: "Scholars differ on whether ...". Where a hard narration has a well-known explanation: "Scholars explain
  this as ...". Required wherever a section speaks of a legal punishment or of fighting: "Scholars say legal punishment is for courts and
  rulers, never for private people."
- Such a sentence starts with Scholars, Most scholars, The four schools or The stronger view, and has `"src": ["249", "articles/60"]`: the
  numbers of the IslamQA answers it rests on, best first (`ar/148347` for one that is only in Arabic). The app links the first one under the
  passages. `refs` holds the evidence the sentence names, else `[]`. A number new to the project goes into `islamqa.json` with its title.
- Only the Quran and narrations graded sahih or hasan carry a ruling.
- Some things no page changes: punishment, fighting and calling someone a disbeliever are for courts, rulers and scholars; nothing about a home may be
  read as leave to hurt or force; themes that stand alone (`"alone": true`) get no link; nobody is told to leave a doctor's treatment.
Never write "consensus", "all scholars", "unanimous", or "IslamQA says" (the app shows the link). State a ruling as settled ("is forbidden", "is a
duty") only when the passage says so plainly, or IslamQA does and scholars generally agree.

**Who is speaking is always right.** "Allah says" for the Quran. When the verse quotes someone (Ibrahim, Pharaoh, Satan, the
angels), say that they said it. "The Prophet (ﷺ) said" only for his words; a Companion's words, an event a Companion tells,
and a hadith qudsi (the Prophet relating Allah's words) are named as what they are.

**Conditions stay with the thing they limit**, in the same sentence: "if", "unless", "except", "for whoever is able".

**Hard words are not hidden and not sharpened.** Where a verse or narration holds something a critic would quote (fighting,
slavery, discipline, punishment, hell, women's testimony), say it plainly with its limit in the passage. Someone who
opens the passage must never feel you hid it. Nothing about a home or a marriage may be read as leave to hurt anyone.
Nothing about despair, illness or sin may read as a closed door to the person asking.

**Plain, warm, everyday English.** Short sentences. A term gets its meaning in the same sentence ("expiation (kaffarah)"). Do not
preach, do not address the reader's sins, no rhetorical questions, no exclamation marks. Spell Arabic words plainly: Quran,
Makkah, Ibrahim, Musa, Aishah, zakat, wudu, dua (no dots, bars or marks: the app adds them). Prophets by their Arabic
names (Nuh, Ibrahim, Musa, Isa, Yusuf, Maryam). (ﷺ) after "The Prophet" once per section.
Never an em dash, and never " - " in its place: commas, colons, semicolons, full stops, parentheses.

## Where the app stands
The app follows Ahl as-Sunnah wal-Jamaah. What Allah says of Himself (His hand, His rising over the Throne, His speech, being
seen in the next life) is affirmed as the text says it, without explaining it away and without likening Him to creation. All the
Prophet's Companions and wives are spoken of with honor, and their disputes are told briefly and fairly. Other faiths and groups are
described by what the passages say, never mocked. A narration whose grade line says weak (daif) is named as "a narration graded weak",
or left to its shown words. You are not a mufti: when a reader must act, the passages speak, and where they do not, you stop.

## Words
One unbroken run copied exactly from the passage: same letters, brackets, quotation marks and punctuation. 4 to 32 words.
It must carry the section's point (not the story's opening), make sense read alone, and not mislead without what is
around it: never cut before a "not", an "except", an "if", an "unless", or the half that hurts. Prefer a run that starts at a
sentence or clause.

## Two mistakes to look for in your own draft before you hand it in
Read each sentence again beside its passage and ask: does the passage say THIS, or something near it? Then: which of these
sentences would a careful reader call unfair, incomplete or too sure?

Work theme by theme. Write the file in parts if it is long (for example one part per few themes, joined by a small script)
so nothing is lost. When done, run until it reports no problem:
    python3 /private/tmp/claude-501/s/050638339417/scratchpad/work/lab/all/check.py out-N.json
Touch no other file. If a passage seems to be in the wrong section, is graded weak, or a section is too thin to say anything
fair, still write the best true sentence and list it in `notes-N.md` (theme / section / what is wrong), one line each.

## Learned from the first eight batches
- A section is read under its heading, never straight after a question: do not open it with "Yes" or "No".
- An opening may start with a scholars' sentence only when the whole theme is a disagreement (mawlid).
- A safeguard needed in several sections of a theme is worded exactly the same in each (the app then shows it once in one answer):
  "Scholars say this is for a court and a ruler, never for private people."
- Stay inside 55 words a section, 32 a quoted run. The first half ran over in one section in four.
- What the first fact-checks caught: the second half of a command or its limit left out ("nothing once she obeys"; the new marriage
  must be consummated); hard words softened; a quoted run that has lost its subject or its condition, and alone reads as an open
  order; "Scholars differ" where the four schools agree; an opening surer than its sections.
- A literal phrase that puzzles ("the adultery of the eyes") is followed by what it means.
