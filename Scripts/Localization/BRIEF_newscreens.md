# Translating Al-Islam's newest screens (round of 2026-12-07)

Al-Islam is an iOS app for Muslims (Quran, Hadith, prayer times, and an Islam tab of learning screens). Its
interface ships in English and 14 other languages: Arabic `ar`, Urdu `ur`, Indonesian `id`, Malay `ms`,
Turkish `tr`, French `fr`, Bangla `bn`, Russian `ru`, Hindi `hi`, German `de`, Spanish `es`, Malayalam `ml`,
Tamil `ta`, Dutch `nl`. About 610 strings from the newest screens are still English in all of them. You
translate them into ONE language, named in your task, as a professional native translator for Apple's App
Store would: natural, exact, consistent with the rest of the app, and faithful to Sunni Islamic terminology as
that language's Muslims write it.

Paths:
- Work folder: `/private/tmp/claude-501/s/512943684749/scratchpad/l10n` (below: `L10N`). Your folder is
  `L10N/<code>/`.
- Repository (READ ONLY for you): `/Users/theabubakrabu/Downloads/Islam/Al-Islam-iOS` (below: `REPO`)
- Kit with glossaries and older briefs: `REPO/Scripts/Localization`

## What the strings are

In screen order (the `files` field of each item names the Swift file; open it and search for the key's first
words whenever a short key's sense or a sentence's context is unclear):

- **Qiraat profiles** (`iPhone/Islam/Qiraat/QiraatProfiles.swift`): the ten readers (qurraa) and their
  narrators: full names, where and from whom they learned ("read on"), what each reading does, with Arabic
  examples inside the sentences. Biographical prose, like the profiles already translated (your reference).
- **Qada Prayers** (`iPhone/Adhan/Prayers/QadaViews.swift`): a tracker for making up missed prayers: a count
  per prayer, "+1" as each is made up, a pace and a finish date, a setup sheet that estimates the count, a
  history, and what the scholars say. It sits under the PRAYER TRACKER.
- **Rakah counter** (`iPhone/Islam/Dua/RakahCounterPhoneView.swift`, `Apple Watch/RakahCounterView.swift`):
  the phone lies on the prayer mat and counts each sujood as the body passes over it; the watch counts by its
  motion.
- **Charts**: Hadith in Numbers, Quran in Numbers, Prayer Year (a prayer's time through the seasons), the
  qiraat text analysis, tajweed rule frequency: chart titles, notes under charts, axis titles, VoiceOver
  descriptions (`spoken`).
- **Settings › Widgets** (`iPhone/Settings/Pages/WidgetsSettingsView.swift`): every widget the app offers,
  what it shows, its sizes. A widget's NAME must match how the app already translates that widget (lookup).
- **About pages** (`iPhone/Settings/Pages/TabAbout.swift`): one per tab, a hero card and rows that open
  Islam-tab articles. The articles themselves stay English, but the ROW TITLES are translated (the About
  Hadith page already does this: see your reference), as titles, short.
- **The Arabic letter pages** (`ArabicLetterViews.swift`): heavy and light raa and laam, examples per letter.
- **The history of the dots and vowel signs** (items with files "(data shown via .localizedDisplay)" that
  read "c. 25 AH · 645 CE", "Uthman’s copies", "Dots in a colour unlike the ink ..."): a card on the Tashkeel
  page showing one phrase of 9:3 at five stages of the writing. Dates: keep the numbers, write AH and CE the
  way your language abbreviates the Hijri and the Common (Gregorian) era; "c." about, "d." died. In Arabic
  and Urdu use "•" (never "·") between the two dates. The letters named in the prose (a, u, i for the
  vowels fatha, damma, kasra; "rasooluhu") are READINGS: Latin-script languages keep them; `ar` and `ur`
  write the vowel's Arabic name or the Arabic.
- **A Simple Mode note** "History & Insights, whose QADA PRAYERS row stays": a place where a hidden thing
  went; quote "History & Insights" and "QADA PRAYERS" exactly as the app translates them (lookup).
- Smaller sets: hadith chains and isnad trees, hadith book pages, tutorials, credits, the dua and Names
  sharing screens, the inheritance and zakah calculators, the prayer calendar.

## Input

`L10N/<code>/input_part1.json` and `input_part2.json`. Each item:
- `key`: the catalog key, which IS the English text (copy it byte for byte as the output key).
- `english` (rare): present when the key is a dotted id; translate THIS text, the output key is still `key`.
- `files`: where it shows (above).
- `plural`: the key holds exactly one integer (`%lld`); see Plurals.

## Your references (binding)

1. `L10N/<code>/reference.json`: for every screen this round touches, how its OTHER strings are already
   translated in your language. Read the whole file before you start: it fixes the words for prayer
   tracking, qada, the qurraa's names, widget names, chart wording, and the style of each screen.
2. `python3 L10N/lookup.py <code> "phrase"` prints every translated catalog key containing the phrase, with
   your language's translation (`--exact` for the key alone). USE IT for every label, screen name, feature
   name, widget name, person's name or term a sentence mentions ("Prayer Tracker", "History & Insights",
   "Hafs", "Warsh", "Show More", "Chosen Ayah", "sujood"): the app must say each the same way everywhere.
3. `L10N/<code>/labels.json` (all but `ar`, `ur`): the agreed wording of 331 fixed labels. Binding.
4. Your glossary `REPO/Scripts/Localization/GLOSSARY_<code>.md` (all but `ar`, `ur`) and its Fixed terms.
5. Your language's own rules from the round that made it (capitals, address, quotes, plurals, names): read
   the sections about YOUR language only, and ignore their paths, batch numbers and output steps:
   - `ml`, `ta`, `nl`: `REPO/Scripts/Localization/BRIEF.md`
   - `hi`, `de`, `es`: `REPO/Scripts/Localization/BRIEF_hideses.md`
   - `fr`, `bn`, `ru`: `REPO/Scripts/Localization/BRIEF_frbnru.md`
   - `id`, `ms`, `tr`: `REPO/Docs/Engineering/Localization Guide.md`, section "Indonesian, Malay and Turkish"
   - `ar`: the same guide, "Arabic style"; `ur`: "Urdu style" (Urdu letter forms ی ک ہ ھ ۃ, the full stop ۔,
     Western digits).

## Translating

- **Arabic script stays as written**: every Arabic word, letter, mark and ayah in a key goes into your value
  byte for byte. After writing, put each Arabic run of the key back with a small script (swap any run of your
  value that equals a run of the key after Unicode NFC normalisation for the key's own bytes): writing tools
  recompose ا + ٓ into آ and reorder marks. Never retype, "correct" or write Quranic text from memory.
- **Names of people, books, riwayat and places**: as the app already writes them in your language (lookup,
  reference, glossary). Latin-script languages keep the key's Latin spelling unless the app's existing
  translations do otherwise; `bn ru hi ml ta` write names in their script as the reference does; `ar` and
  `ur` write them in Arabic script as the reference does (نافع، ورش، قالون، حفص عن عاصم ...).
- **Readings and transliterations** (an Arabic word in Latin letters being sounded out: "qirTaas",
  "rasooluhu", "-hu"): Latin-script languages and `bn ru hi ml ta` keep them in Latin as written; `ar` and
  `ur` write the Arabic it spells (take it from the Arabic in the same sentence or file when it is there).
- **Surah names and Arabic letter names** keep the app's Latin spelling in every language but `ar` and `ur`
  (Al-Fatihah, Al-Kahf; Alif, Baa, Raa, Laam ...), because the surah list and letter cards show exactly those.
- **Statements about English** stay about English. **Searches** the user types (examples in quotes like
  'bukhari 5103') stay as written.
- **Content**: Sunni, as written. Add nothing, explain nothing, soften nothing. ﷺ and other honorifics only
  where the English has them; "(may Allah have mercy on him)" and similar with your language's formula.
- **Register**: buttons and titles short (the app's rows and widget columns are narrow; choose the shortest
  natural wording), sentences as sentences. Address the reader as your language's earlier rounds do.
- ALL CAPS keys (section headers) are ALL CAPS in languages with capitals.
- **Digits**: Western 0-9 in every language except Arabic. Arabic writes the numbers it spells out in
  Arabic-Indic digits (٠-٩), as the app's Arabic does (see your reference); placeholders stay `%lld`.

## Hard rules (the validator enforces most)

1. Placeholders: keep every `%@`, `%lld`, `%d`, `%.1f` with exactly the same set of conversions; when
   arguments of different types change order, number them all (`%2$@ ... %1$lld`). `%%` is a literal percent.
2. No em dash (U+2014) anywhere, in any form, and no spaced hyphen or en dash standing in for one. Use a colon,
   a comma, parentheses or two sentences. An en dash in a range (1–7) and a hyphen inside a word are fine.
3. No English left (except names, readings, and English words quoted as English).
4. Keep a key's leading or trailing space, colon, ellipsis or question mark; add no full stop the key lacks.

## Plurals

An item with `"plural": true` holds one integer. Give a plain string when no word agrees with the number,
otherwise an object of plural forms as your language's brief says (Arabic `one`, `two`, `few`, `many`,
`other`, `zero` optional; Urdu `one`, `other`; Russian `one`, `few`, `many`, `other`; Indonesian, Malay and
Bangla a plain string; most others `one`, `other`). No form writes the number as a word unless your brief
allows it.

## How to work (two parts, in order)

For N = 1, 2:
1. Read `L10N/<code>/input_partN.json` only when you start part N.
2. Translate every item. Write the result with a python3 script FILE (first line `# -*- coding: utf-8 -*-`;
   `json.dump(obj, f, ensure_ascii=False, indent=1)`) to `L10N/<code>/out_partN.json`: one object
   `{key: translation}` with every key of the part. You may write a long part in two or three script files
   merged into the one output. Restore the key's Arabic runs (above) before saving. Never `cat > file`
   without a heredoc (it waits on input forever).
3. Validate from the repository root (it writes nothing):
       cd /Users/theabubakrabu/Downloads/Islam/Al-Islam-iOS
       ./Scripts/localize_catalog.py validate --lang <code> /private/tmp/claude-501/s/512943684749/scratchpad/l10n/<code>/out_partN.json
   Fix every REJECTED line and rerun until `0 rejected`. Check with a python3 one-liner that the output has
   exactly the part's keys.

NEVER run `merge`, `sync`, `manual`, or anything that changes the repository; never edit a file in the
repository. Work only inside `L10N/<code>/`.

## When done

Final message: the two output paths, the key count of each, the validator's last line for each, the keys you
left identical on purpose, and at most 12 items you were genuinely unsure of (key, your choice, why). Nothing
else.
