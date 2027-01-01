# Quran Words: Design

Abu, 2026-11-16, after a reel claimed "77,429 words, 4,700 different ones, 1,641 roots, 376 words are
53.8% of what you recite": "do some research and do something about this in tajweed and arabic and
pillars and beliefs". Scope chosen: both an article and a study tool ("Both, layered"); the study
page's depth was left to Claude ("whatever u think is best"): tiers, mark known, and a quiz per tier.

## What the numbers really are

Checked against the Quranic Arabic Corpus (QAC, the revised morphology file at
github.com/mustafa0x/quran-morphology) and the app's own Hafs text:

| Figure | Value | Notes |
|---|---|---|
| Words | 77,430 | The app's Hafs text, 199 ۞ ornaments left out. QAC counts 77,429: it writes بَعۡدَ مَا as one word (3 places) and joins إِلۡ يَاسِينَ (37:130), but splits لَّوۡمَا and مَالِيَ (2 places). The Qiraat text analysis already uses 77,430. |
| Dictionary words (lemmas) | about 4,800 | 4,763 in the QAC file, 4,817 in QUL's lemma table. Pronoun-only words (هُمۡ, لَهُمۡ) have no lemma in either. |
| Written forms | about 15,000 to 19,000 | 14,972 without vowel marks, 18,993 with. |
| Roots | 1,642 | QUL's root table, the one Word Study uses. The revised QAC file has 1,651. |
| رَبّ / قَالَ | 975 / 1,618 | Every form counted under its dictionary word. Roots: ر ب ب 980, ق و ل 1,722. |
| Used once | about 1,950 | 1,958 QAC lemmas. |
| Coverage | top 10 24.6%, 100 58.1%, 300 74.3%, 500 81.4% | By headword (dictionary words plus the pronoun entries, each Quran word counted once). By bare written form, 376 forms give 53.6% (the reel's 53.8% mixed the two units). |

Why the QAC and not the app's QUL lemma table for counting: QUL leaves about 1,600 content words
without a lemma (كَانَ 290 times, شَيۡء 109, ءَامَنَ 104) and folds مَن into مِن, so its ranks are off.

## The data: `Resources/Data/Quran/QuranVocabulary.json.xz`

Built by `Scripts/build_quran_vocabulary.py` from the QAC file (cached under
`Quran-Tajweed-Engine/sources/QAC/`), the app's Hafs text, `WordByWord.json.xz` (glosses) and the
engine's Hafs tajweed annotations. `--check` rebuilds in memory and fails if the shipped pack differs;
`--draft` writes suggested rows for headwords `Scripts/quran_vocabulary_words.tsv` does not review yet
(the build refuses to run until all 500 are reviewed). Four corpus lemmas that spell two different
words alike (عَصا staff and disobeyed, نَعَم yes and cattle, أَوۡفَىٰ, أَحۡصَىٰ) are split by kind.

- **Headword:** each Quran word belongs to ONE headword: its first stem's lemma, or, when the stem is a
  pronoun (لَهُمۡ, هُوَ, عَلَيۡكُمۡ when the corpus has no other stem), the pronoun entry for its person
  (they, he, you all...). Disjointed letters (الٓمٓ) belong to none. So headword counts add up and the
  coverage meter is a plain sum.
- **Entry:** key (the corpus headword, what a known mark stores), rank, Arabic dictionary form in Uthmani marks, meaning (hand-reviewed for all 500),
  root (Arabic letters, or none), `count` (words it heads), `uses` (every word it appears in, the
  number shown), first occurrence (surah, ayah, display token index) for the Word Study card.
- **Top 500**, five tiers of 100. Cumulative coverage per entry.
- **Totals:** words, lemmas, roots, forms, used-once count, coverage milestones.
- **Tajweed:** count per rule category over the Hafs text, with the app's rule ids.

## Arabic Alphabet: Quran Words (iOS)

- Placement: a QURAN WORDS section after GRAMMAR, one `ArabicTopicLinkLabel` row (the Explore shelf
  stays 3+3). Searchable as an `ArabicTopic` (vocabulary, common words, frequency, lemma, root).
- Page: `ResourceHero` (headline "You do not need all 4,800 words", stats: 77,430 words, 4,800
  dictionary words, 1,642 roots), a coverage meter for the reader's known words, the five tiers as
  `StudyTierRow`s (each shows what it adds), and a door to the article.
- Tier page: rows of Arabic, meaning, root, count and a known toggle; a row opens the Word Study card
  on the word's first occurrence, on its Root tab (every ayah). A "Test this tier" button.
- Quiz: StudyKit session, Arabic to meaning, four choices, 12 questions per tier. Passing
  (`StudyLadderProgress` pass mark) marks the words answered right as known.
- Progress: `QuranWordsProgress` (a `StudyLadderProgress`) plus the known set; both are content keys
  in the iCloud backup tables, like the Reading Test's.

## All Roots and Words (2026-12-31)

**Doors (2027-01-01).** The Quran tab's **Words** button, between Topics and Planner at the foot of Your Summary (Abu: "can we
make it a thing like next to topics"), the Quran Words page, and the Root page of a double-tapped word.

Abu, 2026-12-30: "when we show a root explain what it means". 2026-12-31: "have a place where I can view all roots
and all words and which ones are most common in the Quran and allow me to see words with other than 3 letters
like 2 or 4". The code is `iPhone/Quran/Words/QuranRoots.swift`.

**The page** (`QuranLexiconView`, arabic topic `quranRoots`): under the tiers on Quran Words, LOOK THEM ALL UP has
two doors, All Roots (1,642) and All Words (4,764). One page serves both: a Roots | Words control, a row of chips
for how many letters, the list with the most common first, the order in the header's pill, search at the bottom.
A root opens its page, a word its card. A search that finds nothing on one side offers the other, and the search
of Quran Words itself ends in a door to All Words with the same query.

**The search** takes a word as people type it: كتاب finds كِتَٰب (both lanes of `foldedArabicLanes`), an alif finds a
hamza (اله finds ء ل ه), and letters typed apart are one root (ك ت ب), not three letters found anywhere.

**What a root means** is in one place, `RootMeaningStore`, and drawn by one view, `RootMeaningLines`: a line for
every root, and a second one: how the meaning runs through its words, or how the Quran uses its one word. Shown on the root's page, the word card, Word of the Day, the Quran search, the Root Garden, Share Word and
the page above. On a name of Allah the root is a door to the root's page: what the word means in the language is
not written under the name itself, whose own section says what it says of Allah.

**A word without a root** (Abu, 2026-12-31) says what it is instead, in the root's place: a foreign name (فِرۡعَوۡن), a
borrowed word (إِسۡتَبۡرَق), foreign or Arabic where the scholars differ (إِبۡلِيس), a proper name (مَكَّة), or an Arabic word this
corpus gives no root. Under it stands where the word comes from, then WHY IT ENDS THIS WAY (`RootlessEndingCard`, on
the Root and the Grammar page): the reason in a sentence, the word itself in up to three ayahs, and the door to
the lesson, Nouns Without Tanween, which gives the same reasons. The 79 names and nouns are in
`Scripts/quran_rootless_words.tsv`; the particles and pronouns keep `NoRootReason`. The build stops when an example
is not in its ayah, when its last mark is not the one the reason gives, or when a noun without a root has no row.
Scholars agree that foreign names are in the Quran and differ on other words, so no line calls one of those foreign
flatly.

**Why it ends this way**, for every word (Abu, 2026-12-31; wording approved 2027-01-01). On the Grammar page each
explanation is a card of its own (`WordEndingCards`; Abu, 2027-01-01: "make like each explanation a separate card easy
to read ... click on a popover to learn more"). A card says one thing in a line or two; a tap opens the rest of it in a
popover out of its ⓘ, with the door to its lesson at the bottom. In this order, and each only where it applies:

| Group | Card | Says | Its popover |
| --- | --- | --- | --- |
| (none) | Word Breakdown | the word's parts; a tap lights one in the word above | |
| | Analysis | root, dictionary form, pattern, tense, person, case | |
| Its Ending | Why It Ends This Way | the word of the ayah that caused the ending | the rule, or both explanations |
| | The Vowel That Joins | إِنۡ + ٱمۡرُؤٌاْ ← إِنِ ٱمۡرُؤٌاْ: two sukūns cannot meet | the four ways, the word's own lit |
| | How It Shows | an ending that is hidden, or is a letter | how that works |
| | Where to Look | the ending stands before an attached pronoun | why |
| | The Word Before It | what the small word in front means, and whether it changes the ending | what else that word can do |
| | The Ending Says Who | بَلَغۡتُ, بَلَغۡتَ, بَلَغۡتِ: a past verb and its people | all six |
| | The Name for It | Marfūʿ, Manṣūb, Majrūr, Majzūm or Mabnī | the five, the word's own lit |
| | Which Endings It Takes | a foreign name's own reason | the same word elsewhere |
| How It Is Read | The Small Alif, Wāw, Yāʾ, Nūn, Mīm or Sīn | why this word has one, how it sounds, and how it sounds when you stop | its name, each way it is used with an āyah, and where there is none |
| Keep Exploring | The Same Word, Other Endings | بَعۡدُ, بَعۡدِ, بَعۡدَ, بَعۡدِهِمۡ, each with its reason and āyah | all of them |
| | Other Reasons for a Fatḥah | what else ends a noun or a verb that way, one word of the Quran each | the full list |
| | More Like It | four more āyahs of the same rule; a tap opens one | |

**The order is by how much a card helps** (Abu, 2027-01-01: "Order it in most important and most relevant to least
relevant like I like the word breakdown and analysis"): what the word is, why it ends so, how it is read, other words. A
group has a title (`StudyGroupTitle`), a level above the cards' own, and no title without a card under it. The Word Before
It comes before The Ending Says Who when it makes the ending (`SmallWord.changes`), and after it when it changes nothing.

**The word and its pattern are always shown together** (Abu, 2027-01-01: "I meant add بلغت فعلت u just said فعلت"):
بَلَغۡتَ = فَعَلۡتَ, the root's letters in the accent in both. Large on the Root page (`WordPatternCard`), small in the chip under
the word and in the Analysis row (`WordPatternPair`). Never the pattern alone.

The Word Before It and the last three cards are in
`iPhone/Quran/Words/WordEndingMore.swift` (Abu, 2027-01-01: "if I click on بلغت and before it is قد ... it can also be a
fatha cause of these other things and here are some other examples boom"; "like من بعدُ and بعدِ and بعدِهم").

- **قَدۡ never gives a verb its fatḥah**, and the card says so: `SmallWord.changes` is true only for the words that govern.
  The ت of بَلَغۡتَ carries the fatḥah because it is “you”.
- **No Arabic of the Quran is typed in that file.** An example is a place (`EndingExample("110:1:2")`), its words are read
  off the āyah, and a test checks that the word there ends so for the reason the row gives.

- **The small letters** (`iPhone/Quran/Words/WordSmallLetters.swift`; Abu, 2027-01-01: "sagheera yaa after haa is because of
  this but sometimes its in the word so explain why"). The reason is read off the word, its segments and the next word, never
  listed. After the هُ or هِ of “him” the small wāw or yāʾ is only the long vowel between two vowels, dropped at a stop
  (2,139 words, and 23 of هَٰذِهِ); inside a word it is a letter of the word that the first copies wrote once (دَاوُۥد, يُحۡيِۦ: 71).
  25:69 فِيهِۦ is the one long هِ after a letter with no vowel. The small alif has seven reasons (left out, everyday Arabic too,
  on a ى, on a و, in يَا, in نَا, a seat for the hamzah at 2:72), the small sīn four. Tests cover every word that has one.
- **The vowel that joins** (`WordJoin`) stands on 1,997 words: 510 kasrahs, 680 ḍammahs (after كُمۡ, هُمۡ, تُمۡ and the
  wāw of “they”), 761 fatḥahs (all مِنَ) and 46 tanwīns, whose nūn is heard as “-ni” and not written. The pack marks
  1,425 of them; the rest are read off the word and the one after it. The test counts all of them.
- **Every sentence is in `iPhone/Quran/Words/WordEndings.swift`**, one for each job and one for each way the state
  shows. `WordEndings.json.xz` holds only codes (the state, the job, the sign, the words to quote), so a change of
  wording is a change in that one file. `UnitTests/WordEndingsTests.swift` holds the approved sentences.
- **Never a guess.** The job comes from two iʿrāb books (al-Jadwal by Ṣāfī, and ad-Daʿʿās) and the Extended Quranic
  Treebank. "Scholars explain it in two ways" stands on 398 words, only where the books themselves give two. One
  word (43:88) is left open, and four verbs say that the reason is given in more than one way.
- **A verb is never majrūr.** A kasrah on one only joins it to the next word, and the card says so.
- The same work found 1,204 words whose case, mood, person, voice, tense or kind of particle the corpus has wrong (67 of them a لَا or لَمَّا, 2027-01-01). They are in
  `Scripts/word_grammar_corrections.tsv`, which `build_word_grammar.py` and `count_quran_grammar.py` both read.
- The analysis is not in the repo: `~/.claude/word-endings/engine` (its README says how to run it).
  `Scripts/build_word_endings.py` writes the pack from it.

**Lane's full entry**, one tap under a root's own lines (`LaneEntryDoor`, `iPhone/Quran/Words/LanesLexicon.swift`), on
the root's page and on the word card. A row a word: closed it shows the first meaning, open all that Lane says.

- `LanesLexicon.lxk` (5 MB, 1,604 of the 1,642 roots) is built by `Scripts/build_lanes_lexicon.py` from the typed text of
  the Perseus Digital Library. Lane died before he finished, so 38 roots have no entry, and no door is drawn for them.
- **That text is under CC BY-SA 3.0 (US), and so is the pack**, apart from the app's MIT license. The credit line at the
  foot of the page is the one Perseus asks for: keep it.
- **The app does not follow Lane on creed.** Some of his sources explain what Allah says of Himself as a figure of
  speech. The page says so on the roots it touches (`ATTRIBUTES` in the script).
- Four remarks that insult a people are left out (`LEFT_OUT`), and the page says that too. They were found by searching
  for words, not by reading all 17 million letters, so another could be there.

**The data**, both packs built and gated by `Scripts/build_quran_roots.py` (`--check` fails on a stale pack):

- `QuranRoots.json.xz` from `Scripts/quran_root_meanings.tsv`: the app's own words, each line checked against Ibn
  Faris (Maqayis al-Lughah) and ar-Raghib (al-Mufradat). Neither is copied, and where ar-Raghib explains an
  attribute of Allah away he is not followed. On 2026-12-31 all of them were compared with Lane's Lexicon and
  Wiktionary: 1,555 agree, 15 lines were corrected, 67 stand where the dictionaries themselves differ, and 11 roots
  are not usefully covered there. No wording is taken from either, so neither licence applies.
- `QuranWordList.json.xz` from `Scripts/quran_vocabulary_words.tsv` (the 500) and `Scripts/quran_words_all.tsv` (the
  others, checked against the word by word meanings). It counts as the 500 are counted, and the build stops unless
  the 500 lead it, in order and count for count. The corpus lists some words twice (هَاد and هَادِي): those are counted
  as one here (`= key` in the table), which is why مُهۡتَدِي, 21 times in all, stands among the first 500.
- A root's letters are spelled as in `Morphology.json.xz`; names get their marks in the build, so the tables stay plain.

**How letters are counted** (`letter_count`): as a reader spells the word out. A doubled letter is two (رَبّ has
three), a small letter counts (كِتَٰب has four), a small alif on a yaa or waw does not (عَلَىٰ has three), and a hamza
is one letter on any seat or none. Every root of the Quran has three letters (1,602) or four (40); words run from
two (34 of them) to nine, and the last chip holds seven and more.

## Tajweed

- Tajweed Foundations: a "How often each rule comes" card, one bar per rule category with its share
  of every coloured mark in Hafs, each opening its rule page.
- Tajweed Course: a closing door, "Understand what you recite", to Quran Words.

## Pillars & Beliefs: "The Words of the Quran"

QURAN & TAFSIR group, article kit: SUMMARY, THE NUMBERS (stat grid), A FEW WORDS CARRY MOST OF IT,
WHY UNDERSTANDING MATTERS (12:2, 38:29, 47:24, 54:17; Bukhari 5027), COMMON QUESTIONS (reward for
reciting without understanding; do I need Arabic to be Muslim), HOW TO START (door to Quran Words),
KEY TERMS, SOURCES. Every ayah by reference into quran.qpk; every hadith from the packs with its
grade (Tirmidhi 2910 sahih per al-Albani, Muslim 798 with Bukhari 4937). WHAT THE SCHOLARS SAID
quotes Ibn Taymiyyah, Iqtida' 1/527 (al-Aql ed.), checked against two editions. Left out: Umar's
"تعلموا العربية فإنها من دينكم" (no sound chain found) and as-Sulami's ten-ayat report (Ahmad
23482: its hasan grading seen only second hand, and Ata ibn as-Sa'ib after his confusion). The
article lives in PillarViews.swift, already in the three script lists; the corpus and the watch's
quotes pack were rebuilt.

## Testing

`UnitTests/QuranVocabularyTests.swift`: the pack loads, 500 entries in five tiers, coverage rises,
known anchors (رَبّ 975, قَالَ 1,618), every first occurrence resolves to a real token, tier shares
add up, quiz questions have four distinct choices with verbs against verbs.

`UnitTests/QuranLexiconTests.swift`: every root has its line and sits on its own id, the word list begins with the
500, letter counts, every word's place resolves, the filters, orders and search.

DEBUG launch arguments (with `-launchTabIslam -islamDestination arabicAlphabet -arabicTopic quranWords`):
`-quranWordsKnown <n>`, `-quranWordsSeed <n>`, `-quranWordsTier <n>`, `-quranWordsTest <n>`.
Headless screenshots on the iPhone 17 Pro: the page, a tier, the quiz, the tajweed card, the article.
`-launchTabIslam -islamDestination arabicAlphabet -arabicTopic quranRoots` opens All Roots and Words, with `-lexiconSide words`,
`-lexiconLetters 4`, `-lexiconOrder alphabetical` (or `fewest`) and `-lexiconSearch mercy`.
