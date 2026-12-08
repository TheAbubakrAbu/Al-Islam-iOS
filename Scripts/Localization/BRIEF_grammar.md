# Translating Al-Islam's Arabic Grammar pages

Al-Islam is an iOS app for Muslims (Quran, Hadith, prayer times, and an Islam tab of learning screens). Its
interface already ships in English and 14 other languages: Arabic `ar`, Urdu `ur`, Indonesian `id`, Malay
`ms`, Turkish `tr`, French `fr`, Bangla `bn`, Russian `ru`, Hindi `hi`, German `de`, Spanish `es`, Malayalam
`ml`, Tamil `ta`, Dutch `nl`. Its Arabic Grammar section has just grown from 6 pages to a 31-page reference
that teaches Arabic grammar to people who read the Quran, every rule shown on ayahs. Those new strings are
English only. You translate them into ONE language, named in your task, as a professional native translator
and a teacher of Arabic grammar writing in that language would: natural, exact, consistent, and faithful to
Sunni Islamic terminology as that language's Muslims write it.

Paths:
- Work folder (inputs, references, your outputs): `/private/tmp/claude-501/s/176563908235/scratchpad/l10n`
  (below: `L10N`)
- Repository (read only for you): `/Users/theabubakrabu/Downloads/Islam/Al-Islam-iOS` (below: `REPO`)
- Kit with glossaries and older briefs: `REPO/Scripts/Localization`

## Input

`L10N/input_part1.json` ... `input_part4.json`: 964 items in all, in the order they appear on the pages.
Each item:
- `key`: the catalog key, which IS the English text (keep it byte for byte as the output key).
- `english` (rare): present when the key is a dotted id; translate THIS text, the output key is still `key`.
- `page`: the Swift file that shows it, under `REPO/iPhone/Islam/Arabic/`: "Grammar Foundations" =
  ArabicGrammarFoundations.swift (the index: page titles, captions, groups), "Grammar WordPages" =
  ArabicGrammarWordPages.swift, likewise NounPages, VerbPages, SentencePages, MorePages, and "Diagrams" =
  ArabicDiagrams.swift (decision trees for heavy and light letters, letter maps, the five ranks of heaviness,
  a root family). To see a key in context (which ayah a note sits under, whether a short key is a header or a
  button), open the file and search for the key's first words. Do this whenever the sense is unclear.
- `plural`: the key holds exactly one integer (`%lld`); see Plurals.

## Your references (binding)

1. `L10N/reference_<code>.json`: how the app's EARLIER grammar pages (Pronouns, Nouns, Verbs, Harf, Basic
   Grammar) and the pages these pages link to are already translated into your language. It fixes the
   grammar terms (noun/ism, verb/fi'l, Harf, i'raab, raf', naSb, jarr, jazm, mabnee, tanween, fatha, kasra,
   damma, sukoon, shaddah, hamzatul waSl, the dual, the plural ...), the page names, and the STYLE of a note
   ("meaning: grammar point", how a reading such as -hu is kept). Read it all before you start and follow it.
   Urdu's reference carries each value's Arabic too.
2. Your glossary `REPO/Scripts/Localization/GLOSSARY_<code>.md` (all languages but `ar` and `ur`), and its
   Fixed terms.
3. Your language's own rules from the round that made it (capitals, address, quotes, plurals, names): read the
   sections about YOUR language only, and ignore their paths, batch numbers and output steps:
   - `ml`, `ta`, `nl`: `REPO/Scripts/Localization/BRIEF.md`
   - `hi`, `de`, `es`: `REPO/Scripts/Localization/BRIEF_hideses.md`
   - `fr`, `bn`, `ru`: `REPO/Scripts/Localization/BRIEF_frbnru.md`
   - `id`, `ms`, `tr`: `REPO/Docs/Engineering/Localization Guide.md`, section "Indonesian, Malay and Turkish"
   - `ar`: the same guide, "Arabic style"; `ur`: "Urdu style" (Urdu letter forms ی ک ہ ھ ۃ, the full stop ۔,
     Western digits).
4. Your term list (you write it): `L10N/<code>/terms.md`. Start it from the reference and the glossary: every
   grammar term you will meet, with your wording. Then, the FIRST time you translate a term the reference
   does not have, add it, and use exactly that wording every time after, in all four parts. Terms you will
   meet: mubtada' and khabar, the nominal and verbal sentence (jumlah ismiyyah / fi'liyyah), faa'il (doer),
   naa'ib al-faa'il, maf'ool bihi / mutlaq / lahu / feehi / ma'ahu (the five objects), haal, tamyeez,
   mustathnaa and illaa (exception), IDaafah, muDaaf and muDaaf ilayh, na't / Sifah (adjective), badal,
   kaana and its sisters, inna and its sisters, the five nouns, diptotes (mamnoo' min aS-Sarf), definite and
   indefinite (ma'rifah / nakirah), pointing nouns and relative nouns, the derived nouns (ism faa'il, ism
   maf'ool, maSdar, place and time nouns, the comparative), the root and its patterns (wazn), the ten verb
   forms, weak verbs (mithaal, ajwaf, naaqiS, lafeef, mahmooz, muDa''af), the present's three moods (marfoo',
   manSoob, majzoom), negation (laa, maa, lam, lan, laysa), the conditional (shart, jawaab), mu'rab / mabnee.

## Translating grammar

- **Arabic script stays as written**: every Arabic word, letter, mark and ayah in a key is copied into your
  value byte for byte (a writing tool may recompose ا + ٓ into آ or reorder marks: after writing, put each
  Arabic run of the key back with a small script that swaps any run that matches the key's run after NFC
  normalisation for the key's own bytes). Never retype or "correct" Arabic, and never write Quranic text
  from memory.
- **Transliterated Arabic** (the English writes Arabic in Latin letters; a capital marks an emphatic or
  throat letter: naSb, IDaafah, Haal, Harf, qirTaas):
  - Latin-script languages (`id`, `ms`, `tr`, `fr`, `de`, `es`, `nl`): a TERM follows your reference (most
    keep the key's spelling; Turkish writes its established forms, "nasb", "i'râb", where the reference
    does); a READING (an example word or phrase being sounded out: "kitaab", "yaf'alu", "-hu", "innaa
    anzalnaahu", "al-") stays exactly as the key writes it.
  - `bn`, `ru`, `hi`, `ml`, `ta`: a grammar TERM is written in your script as the reference does (насб,
    नस्ब, നസ്വ്ബ്, நஸ்ப்); a READING stays in Latin exactly as written, as the reference keeps "-a", "-hoo",
    "an".
  - `ar` and `ur`: no Latin at all (the validator rejects Latin words). A term is the grammar books' own word
    (Arabic: المبتدأ، الخبر، الإضافة، المفعول به، الحال، التمييز، الممنوع من الصرف، جمع المذكر السالم ...; Urdu:
    the same terms in Urdu spelling, مبتدا، خبر، اضافت، مفعول بہ، حال، تمییز ...). A reading becomes the Arabic
    it spells, vowelled, in «» (the reference writes «ـهُو», «أَنۡ»): take it from the Arabic on the page
    (the example rows in the Swift file) whenever it is there. An English gloss of an Arabic word ("kitaab, a
    book") becomes the Arabic word itself, or its Urdu meaning.
- **English grammar words** (subject, object, adjective, past tense, the present, the command, singular,
  dual, plural, masculine, feminine) take your language's school-grammar word, the same one every time.
- **Meanings of ayahs**: many notes are "the ayah's meaning: the grammar point". Translate the meaning
  faithfully, in the register your language's Quran translations use (as the reference does: "Sprich: Er ist
  Allah, der Eine"), adding and softening nothing. Arabic: the reader sees the ayah itself beside the note, so
  write its meaning in plain Arabic words (no harakat, no ﴿ ﴾), as the reference does, staying close to the
  ayah's own words, which you can read in the example row; never invent Quranic wording.
- **Statements about English** ("like the English the", "English has no dual", "an English word") stay about
  English; never turn them into a claim about your language.
- **Readings of the Quran**: names of qurraa' and riwayat (Hafs, Ibn 'Aamir, Hamzah, al-Kisaa'i) as your
  glossary or reference writes them. "Hafs" etc. in `bn ru hi ml ta` in your script (glossary).
- **The page names** a sentence mentions ("see Quran Words", "SEE ALSO") take exactly the reference's
  wording. The 24 new page TITLES (the first keys of part 1: "Noun, Verb or Harf", "Roots and Patterns", ...)
  are short titles: keep them short; once chosen, the same title wherever a sentence names that page.
- Keep the content exactly (Sunni, as written): add nothing, explain nothing the English does not explain.
  ﷺ only where the English has it.

## Hard rules (the validator enforces most)

1. Placeholders: keep every `%@`, `%lld`, `%d` with exactly the same set of conversions; when arguments of
   different types change order, number them all (`%2$@ ... %1$lld`). `%%` is a literal percent.
2. No em dash (U+2014) anywhere, in any form, and no spaced hyphen or en dash standing in for one. Use a colon,
   a comma, parentheses or two sentences. An en dash in a range (1–7) and a hyphen inside a word are fine.
3. No English left (except the readings above, names, and statements about English words quoted as such).
4. Digits: Western 0-9 only, unless the key has others.
5. Surah names and Arabic letter names keep the app's Latin spelling in the Latin-script languages and in
   `bn ru hi ml ta` where your brief says so (Al-Fatihah, Alif, Baa ...); Arabic and Urdu write them in Arabic
   script as the reference does.
6. ALL CAPS keys (section headers) are ALL CAPS in languages with capitals. Capitals otherwise follow your
   language (German nouns, Dutch sentence case, ...).

## Plurals

An item with `"plural": true` holds one integer. Give a plain string when no word agrees with the number,
otherwise an object of plural forms as your language's brief says (Arabic `one`, `two`, `few`, `many`,
`other`, with `zero` optional; Urdu `one`, `other`; Russian `one`, `few`, `many`, `other`; most others
`one`, `other`). No form writes the number as a word unless the brief allows it.

## How to work (four parts, in order)

For N = 1, 2, 3, 4:
1. Read `L10N/input_partN.json` only when you start part N (keep your context small).
2. Translate every item. Write the result with a python3 script FILE (first line `# -*- coding: utf-8 -*-`;
   `json.dump(obj, f, ensure_ascii=False, indent=1)`) to `L10N/<code>/out_partN.json`, one object
   `{key: translation}` with every key of the part. Write long parts in two or three script files if you
   like, merged into the one output. Restore the key's Arabic runs (above) before saving. Never `cat > file`
   without a heredoc.
3. Validate from the repository root:
       cd /Users/theabubakrabu/Downloads/Islam/Al-Islam-iOS
       ./Scripts/localize_catalog.py validate --lang <code> /private/tmp/claude-501/s/176563908235/scratchpad/l10n/<code>/out_partN.json
   It writes nothing. Fix every REJECTED line and rerun until `0 rejected`. Check that the output has
   exactly the part's keys (a python3 one-liner).
4. Update `terms.md`, then go on to the next part.

NEVER run `merge`, `sync`, `check` with a write, or anything that changes the repository; never edit a file
in the repository. Work only inside `L10N/<code>/`.

## When done

Final message: the four output paths, the key count of each, the validator's last line for each, the keys
you left identical on purpose, and at most 15 items you were genuinely unsure of (key, your choice, why).
Nothing else.
