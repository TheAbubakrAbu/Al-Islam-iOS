#!/usr/bin/env python3
"""Respell the Arabic words inside the app's translations: "aS-SiraaT" in German becomes "aṣ-ṣirāṭ", as in English.

The catalog's keys keep the old lesson spelling (a capital for a heavy letter, a doubled letter for a long vowel)
and the English value carries the marks. The translators copied the words from the key, so twelve languages went
on showing "naSb" and "maqSoorah" long after English had stopped (found 2026-12-25).

    python3 Scripts/translation_marks.py            # what would change, and every capital inside a word still shown
    python3 Scripts/translation_marks.py --words    # the same, with each change once and how often
    python3 Scripts/translation_marks.py --check    # exit 1 when a language shows a capital inside a word
    python3 Scripts/translation_marks.py --write    # change the catalog

Run it after translating anything, and after `transliteration_marks.py --catalog`: each word takes the spelling
that the SAME text has in English, so the English must have its marks first. A second run changes nothing.

What is left as a language writes it: its own everyday words and names (mushaf, sakin, Ramadan, Kaaba, Ibn Mas'ud,
Yusuf). They only follow the English where a sentence is already in the lesson spelling, or where even Bangla,
Hindi, Russian, Tamil and Malayalam print the word in Latin letters, which means it is quoted and not translated.
"""
import collections
import difflib
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CATALOG = os.path.join(ROOT, "Resources", "Localizable.xcstrings")

LATIN = ["id", "ms", "tr", "fr", "es", "de", "nl"]
OTHER = ["bn", "ru", "hi", "ta", "ml"]

WORD = re.compile(r"[A-Za-zÀ-ɏḀ-ỿʿʾ‘’'\-]+")
MARKUP = re.compile(r"\{([A-Za-z]+)\|")                     # {muDaaf|the first noun}: a role in a grammar lesson, never shown
INSIDE = re.compile(r"[a-zß-öø-ÿāīūēōṣḍṭẓḥ][A-ZÀ-ÖØ-ÞĀĪŪṢḌṬẒḤ]|(?:^|-)[SDTZH]-[SDTZHṢḌṬẒḤ][a-z]|^[A-Z]{2,}[a-z]{2,}")
OLD = re.compile(r"aa|ee|oo|uu|ii|AA|EE|OO|[A-Za-z][‘’'][A-Za-z]|^‘|’$|(?:^|-)[SDTZH]-[SDTZH]")
DOTTED = set("ḥṣḍṭẓḤṢḌṬẒ")

# Names of products, people and sites that have a capital inside.
OWN_NAMES = re.compile(
    r"iCloud|iPhone|iPad|iOS|iTunes|iMessage|macOS|watchOS|AirDrop|AirPods|AirPlay|CarPlay|YouTube|GitHub|WhatsApp|VoiceOver|"
    r"QuranEnc|HadeethEnc|QiraatHub|EveryAyah|IndoPak|ODbL|IslamQA|MyIslam|SunCalc|GabFitzgerald|OpenITI|UsefulCharts|"
    r"CheeseWithSauce|HadithsJSONFormat|OpenStreetMap|PDFs|URLs|IDs|McDonald|SwiftUI|AboutIslam|QuranWBW|GPLv")

# A word the Latin-script languages write their own way, whatever English does with it.
THEIR_OWN = {w.lower() for w in (
    "Kaaba itu ya wa adhan juz surah tafsir ali ibrahim kursi ayatul ayat islam rahmat fa an ad-Du’ali al-Bukhari's al-Jami’ al-Lu'lu'i "
    "al-Ma’idah al-Mu‘jam al-Qa'qa' an-Nasa'i an-Nasa’i as-Sa'di as-Sa'ib ash-Shafi‘i ash-Shafi’i ash-Shafi'i A’ishah A'ishah "
    "‘Aishah al-Ash'ari Da'if Da'wah Isma'il Isma‘il Isma’il Isra’il isti'adhah I'tikaf Ja'far Ja‘far Ka'b Ka‘b Mas'ud Mas‘ud "
    "Ma‘rifat Mu'amalat Muqatta'at qira'ah rak'ah rak'at rak‘ah Sha'ban Shama'il Shu'ayb Shu‘ayb Shu'ba Shu'bah Shu‘bah Tabi'in "
    "Tabi'un Tasu'a wa’s-Saffat Ya‘mur Ya‘qub Ya'qub Zawa’id ‘Abbas ‘Abd ‘Abdullah ‘Ali ‘Amr ‘Arafah ‘Umar ‘Uthaymin ‘Uthman "
    "Qur'an Qur’an Sa'id Sa‘id Sa'd Ta'if Mi'raj Du'a Jum'ah Mu'min Abu").split()}

# Words English rewrote, so no pair of words shows what became of them.
BY_HAND = {
    "yabsuTu": "yabsuṭu", "khayra-nil-waSiyyatu": "khayrani l-waṣiyyatu", "khayranil-waSiyyah": "khayrani l-waṣiyyah",
    "lahwa-nin-faDDoo": "lahwani nfaḍḍū", "ishtarawuD": "ishtarawu ḍ-", "mu'allimatul-faSl": "muʿallimatu l-faṣl",
    "fil-arDi": "fi l-arḍi", "qaryati-nis-taT’amaa": "qaryatini staṭʿamā", "nooHu-ni-bnahu": "nūḥuni bnahū",
    "ar-raHeem": "ar-raḥīm", "fataHa": "fataḥa",
    # Said every day in these languages: only the capital was wrong.
    "SubhanAllah": "Subhanallah", "SubhanAllahi": "Subhanallahi", "SubhanAllahil": "Subhanallahil",
}

# Texts where the capital is all that tells ح from ه, or ط from ت.
TWO_LETTERS = ("A line of Abu Tammaam", "Like the h in “hat”, a soft", "Same place, at the roots of the upper front",
               "Both are breathy throat")

# German writes a noun with a capital, so its grammar words and letter names keep theirs; a quoted Arabic word has none.
GERMAN_NOUNS = {"ḥāl", "ḥāls", "ṣifah", "ṣifāt", "ṣarf", "ḥarf", "ḥarfs", "ẓarf", "ẓarfs", "ṣād", "ḍād", "ḥāʾ", "ṭāʾ", "ẓāʾ", "ḍammah",
                "ḍammatayn", "ḍammatān", "ḥarakah", "ḥarakāt", "ṣilah", "ṭabīʿī", "ṣafīr", "ḍamīr", "ḍammah-tanwīn", "ṭarīq", "ḥizb"}


# Joined words, where English also moved the space: "mal-qaari'ah" is "ma l-qāriʿah". Each new one goes here by hand.
PHRASES = [(re.compile(old), new) for old, new in (
    (r"mal-qaari'ah", "ma l-qāriʿah"), (r"sirtu wa n-neela", "sirtu wa-n-nīla"), (r"jamee’a-nil-ladhee", "jamīʿani lladhī"),
    (r"qulil-laahumma", "quli llāhumma"), (r"miimal-laahu", "mīma llāhu"), (r"[Ll]ooti-nil-mursaleen", "lūṭini l-mursalīn"),
    (r"awid-’oo", "awi dʿū"), (r"rajulu-nif-taraa", "rajuluni ftarā"), (r"karamaadi-nish-taddat", "ka-ramādini shtaddat"),
    (r"khabeethati-?nij-tuththat", "khabīthatini jtuththat"), (r"rahbaaniyyata-nib-tada’oohaa", "rahbāniyyatani btadaʿūhā"),
    (r"bighulaami-ni-smuhu", "bi-ghulāmini smuhū"), (r"qaalatil", "qālati l-"), (r"taral-mujrimeena", "tara l-mujrimīna"),
    (r"[Mm]usal-kitaaba", "mūsa l-kitāba"), (r"\b([Ww])a qinaa", r"\1a-qinā"), (r"wa innaa", "wa-innā"), (r"'Eesabna", "ʿĪsabna"),
    (r"Aal-i-Imraan", "Āli ʿImrān"), (r"abī-naa", "abī-nā"), (r"al-[Hh]amdu li(?:llaah|-llāh)", "al-ḥamdu li-llāh"),
    (r"na[‘']budu", "naʿbudu"), (r"Naṣr ibn Aasim", "Naṣr ibn ʿĀṣim"), (r"Hafs an Aasim", "Hafs an Asim"),
    (r"[Aa]a?rid li-?s-[Ss]uk(?:oon|ūn)", "ʿāriḍ li-s-sukūn"), (r"MADD TAB[Iİ][Iİ] \(", "MADD ṬABĪʿĪ ("),
    (r"Subhanallahi wa bihamdihi, Subhanallahil Adheem", "Subḥāna llāhi wa-bi-ḥamdih, Subḥāna llāhi l-ʿaẓīm"),
    (r"([Qq])irāʾāt-qiraat", r"\1iraat-qiraat"), (r"(istiʿlāʾ)['’](?!\w)", r"\1"),
    # A sound in quotation marks, spelled the way the lessons spell a long vowel. The English "oo" and "ee" stay.
    (r"(?<=['“„«])([ \u00a0\u202f]?)([bnm]?)(?:aa|uu)(?=[ \u00a0\u202f]?['”“»])", lambda m: m.group().replace("aa", "ā").replace("uu", "ū")),
    (r"(?<=, “)ii(?=”\.)", "ī"),
)]

# Lesson words the translators wrote on their own, where that text's English has no pair to follow: "noonnya", "laamı".
LEFT = dict(pair.split(":") for pair in (
    "noon:nūn nuun:nūn meem:mīm laam:lām raa:rāʾ yaa:yāʾ waaw:wāw kaaf:kāf qaaf:qāf faa:fāʾ haa:hāʾ taa:tāʾ saad:ṣād dhaa:ẓāʾ "
    "kaana:kāna illaa:illā idhaa:idhā innamaa:innamā iyyaa:iyyā iyyaaka:iyyāka maa:mā laa:lā lawlaa:lawlā siwaa:siwā dhoo:dhū "
    "idaafah:iḍāfah i‘raab:iʿrāb i’raab:iʿrāb tanween:tanwīn sukoon:sukūn tafkheem:tafkhīm tarqeeq:tarqīq tawheed:tawḥīd "
    "mutawaatir:mutawātir maf’ool:mafʿūl kitaab:kitāb rahmataa:raḥmatā tas-heel:tas-hīl tasheel:tas-hīl idhaar:iẓhār ikhfaa:ikhfāʾ "
    "bismillaah:bismi_llāh lillaah:li-llāh llaah:llāh ilaaha:ilāha maaliki:māliki d-deen:d-dīn lladheena:lladhīna siraata:ṣirāṭa s-siraat:ṣ-ṣirāṭ aadama:Ādama "
    "al-haaqqah:al-Ḥāqqah al-faatiha:al-Fātiḥah qaloon:Qālūn moosaa:Mūsā ibraaheem:Ibrāhīm rabbanaa:Rabbanā "
    "‘imraan:ʿImrān ‘adhaabun:ʿadhābun ‘aynaani:ʿaynāni nastaleeq:Nastaliq").split())
ONLY = {"haal": ("ḥāl", ("id", "ms")), "leen": ("līn", ("id", "ms", "tr", "nl"))}      # "haal" is Dutch for "take", "leen" for "lend"
GLUED = {"id": "nya", "ms": "nya", "de": "s|artigen", "nl": "klank",
         "tr": "[ıi]|[ıi]n|[ae]|[dt][ae]|[dt][ae]n|l[ae]|l[ıi]|[dt][ae]ki|[ıi]nd[ae]"}
LETTER = "A-Za-zÀ-ɏḀ-ỿʿʾ"


def leftover_pattern(lang):
    stems = list(LEFT) + [w for w, (_, langs) in ONLY.items() if lang in langs]
    stems = "|".join(sorted(map(re.escape, stems), key=len, reverse=True))
    end = f"(?=(?:{GLUED[lang]})?(?![{LETTER}]))" if lang in GLUED else f"(?![{LETTER}])"
    return re.compile(f"(?<![{LETTER}])({stems}){end}", re.IGNORECASE)


def values(entry):
    """Every text of one language: plain, plural forms, and the pieces of a text with several numbers."""
    unit = entry.get("stringUnit")
    if unit and unit.get("value"):
        yield unit
    for forms in entry.get("variations", {}).values():
        for form in forms.values():
            yield from values(form)
    for piece in entry.get("substitutions", {}).values():
        yield from values(piece)


def words(text):
    return [w for w in (m.group().strip("-") for m in WORD.finditer(MARKUP.sub("{|", text))) if w]


def has_capital_inside(word):
    return bool(INSIDE.search(word)) and not OWN_NAMES.search(word)


def folded(word):
    word = word.translate(str.maketrans("ḥṣḍṭẓāīūḤṢḌṬẒĀĪŪ", "hsdtzaiuHSDTZAIU", "ʿʾ‘’'-")).lower()
    return word.replace("aa", "a").replace("ee", "i").replace("oo", "u").replace("ii", "i").replace("uu", "u")


def pairs(key, english):
    """The words of a key beside what the English value made of them."""
    a, b = words(key), words(english)
    if len(a) == len(b):
        return [(x, y) for x, y in zip(a, b) if x != y and close(x, y)]
    match = difflib.SequenceMatcher(None, [folded(x) for x in a], [folded(x) for x in b], autojunk=False)
    found = []
    for tag, i, j, p, q in match.get_opcodes():
        if tag == "equal" or (tag == "replace" and j - i == q - p):
            found += [(x, y) for x, y in zip(a[i:j], b[p:q]) if x != y and close(x, y)]
    return found


def close(x, y):
    """Whether y can be x with its marks: a rewritten sentence can put any two words side by side."""
    a, b = folded(x), folded(y)
    return a[:2] == b[:2] or a[-3:] == b[-3:] or difflib.SequenceMatcher(None, a, b).ratio() > 0.6


def letters(word):
    return [c for c in word if c.isalpha() and c not in "ʿʾ"]


def all_capitals(word):
    found = letters(word)
    return len(found) > 1 and all(c.isupper() for c in found)


def with_first(word, change):
    for i, c in enumerate(word):
        if c.isalpha() and c not in "ʿʾ":
            return word[:i] + change(c) + word[i + 1:]
    return word


def starts_sentence(text, at):
    before = re.sub(r"\{[A-Za-z]+\|$", "", text[:at]).rstrip("*_“”\"«»„‚‘([ \u00a0-•{|¿¡")
    return not before or before[-1] in ".!?\n।" or bool(re.search(r"(^|\n)\s*\d+[.)]$", before))


def any_case(table):
    """The commonest spelling of each word, found by the word as written, its first letter's other case, or in capitals."""
    found = {x: max(ys, key=ys.get) for x, ys in table.items()}
    for change in (lambda x: x[:1].swapcase() + x[1:], str.upper):
        for x, y in list(found.items()):
            found.setdefault(change(x), y)
    return found


class Respeller:
    def __init__(self, strings):
        self.strings = strings
        self.changes = collections.defaultdict(collections.Counter)
        self.unknown = collections.defaultdict(collections.Counter)
        self.pairs, everywhere = {}, collections.defaultdict(collections.Counter)
        self.capital = collections.defaultdict(collections.Counter)
        for key, entry in strings.items():
            table = collections.defaultdict(collections.Counter)
            english = next((u["value"] for u in values(entry.get("localizations", {}).get("en", {}))), None)
            if english:
                for x, y in pairs(key, english):
                    table[x][y] += 1
                    everywhere[x][y] += 1
                for m in WORD.finditer(english):
                    w = m.group().strip("-'’‘")
                    if letters(w) and letters(w)[0] in DOTTED and not all_capitals(w) and not starts_sentence(english, m.start()):
                        self.capital[w.lower()][letters(w)[0].isupper()] += 1
            self.pairs[key] = any_case(table)
        self.everywhere = any_case(everywhere)
        self.seen = collections.Counter()
        for entry in strings.values():
            for lang in LATIN:
                for unit in values(entry.get("localizations", {}).get(lang, {})):
                    self.seen.update(words(unit["value"]))
        self.quoted = self._quoted_words()

    def _quoted_words(self):
        """Per text, the words three of the five other scripts leave in Latin letters."""
        found = {}
        for key, table in self.pairs.items():
            count = collections.Counter()
            for lang in OTHER:
                entry = self.strings[key].get("localizations", {}).get(lang)
                if entry:
                    count.update({w for u in values(entry) for w in words(u["value"]) if w in table})
            found[key] = {w for w, n in count.items() if n >= 3}
        self.share = collections.Counter()
        for key, quoted in found.items():
            for lang in LATIN:
                for unit in values(self.strings[key].get("localizations", {}).get(lang, {})):
                    self.share.update(w for w in words(unit["value"]) if w in quoted)
        return found

    def find(self, key, word):
        """The marked spelling of a word, and the ending the language put on it ("aS-SiraaT'ın", "naSb-nya")."""
        tables = [BY_HAND, self.pairs.get(key, {})]
        if has_capital_inside(word):
            tables.append(self.everywhere)
        ends = [len(word)] + [i for i in range(len(word) - 1, 0, -1) if word[i] in "'’-"]
        for table in tables:
            for end in ends:
                if word[:end] in table:
                    return table[word[:end]], word[end:]
        return None, ""

    def cased(self, old, new, text, at, lang, capitals_here):
        if old in BY_HAND:
            return new
        if all_capitals(old):
            return new.upper()
        first, marked = letters(old)[0], letters(new)[0]
        if new.lower().startswith(("al-", "aḍ-", "aṣ-", "aṭ-", "aẓ-")) and "-" not in old:
            return new                                       # Ayatul Kursi: Āyat al-Kursī
        if first.islower():
            return with_first(new, str.lower)
        if first not in "SDTZH" or marked not in DOTTED or starts_sentence(text, at):
            return with_first(new, str.upper)                # a real capital
        if old[1:2] == "-":
            return new                                       # S-SaaliHu: the article's own letter
        if lang == "de" and new.lower() in GERMAN_NOUNS:
            return with_first(new, str.upper)
        if lang != "de" and capitals_here and new.lower() in GERMAN_NOUNS:
            return with_first(new, str.upper)                # the text writes "Noon" and "Seen", so "Ṣād" too
        rule = self.capital.get(new.lower())
        if rule:
            return with_first(new, str.upper if rule[True] > rule[False] else str.lower)
        return new

    def respell(self, key, lang, text):
        if lang in ("id", "ms", "tr"):                       # "Hamzatul waSl", the key's own words
            text = re.sub(r"\b([Hh])amzatul[ -]([Ww])a[Ss]l\b", r"\1amzat al-\2aṣl", text)
            text = re.sub(r"\b([Hh])amzatul[ -]([Qq])a[Tt]’", r"\1amzat al-\2aṭʿ", text)
        text = text.replace("wa innamā likulli", "wa-innamā li-kulli")
        roles = [m.span(1) for m in MARKUP.finditer(text)]
        two = key.startswith(TWO_LETTERS)
        table, spots = self.pairs.get(key, {}), []
        for m in WORD.finditer(text):
            if any(a <= m.start() < b for a, b in roles):
                continue
            word = m.group().strip("-")
            at = m.start() + len(m.group()) - len(m.group().lstrip("-"))
            if not word or word in ("ee", "oo", "ii", "uu"):   # "also written ee": the spelling itself is the subject
                continue
            if two and word in ("Haa", "haa", "Taa", "taa"):
                plain = word[0].islower() or text[at + len(word):].startswith(" (ه)")
                new = {"h": ("hāʾ", "ḥāʾ"), "t": ("tāʾ", "ṭāʾ")}[word[0].lower()][0 if plain else 1]
                spots.append((at, word, with_first(new, str.upper) if word[0].isupper() else new, True))
                continue
            if word in ("bee", "lee", "naa") and text[at - 1:at] not in ("“", "„", "\"", "'", "«", "\u00a0", "\u202f"):
                continue                                     # "lee" is Spanish for "reads"; the sound is in quotation marks
            new, tail = self.find(key, word)
            if not new and word[0] in "‘'’" and len(word) > 2:
                new, tail = self.find(key, word[1:])
                if new:
                    at, word = at + 1, word[1:]
            if not new and word[-1] in "’'" and len(word) > 2:
                new, tail = self.find(key, word[:-1])
                tail = tail + word[-1] if new else tail
            if not new:
                if has_capital_inside(word):
                    self.unknown[word][lang] += 1
                continue
            if tail in ("'", "’") and new[-1] in "ʿʾ" and text[at - 1:at] not in ("'", "‘", "“"):
                tail = ""                                    # "isti'la'": the last sign is the hamzah, not a quotation mark
            core = word[:len(word) - len(tail)] if tail else word
            lesson = has_capital_inside(core) or bool(OLD.search(core))
            if lang in LATIN and not has_capital_inside(core) and core.lower() in THEIR_OWN:
                continue
            spots.append((at, core, new, lesson))
        # A word with no old spelling of its own follows only where it is quoted.
        sure = [s for s in spots if s[3]]
        quoted = self.quoted.get(key, ())
        capitals_here = sum(1 for at, core, new, _ in sure
                            if letters(core)[0].isupper() and letters(core)[0] not in "SDTZH" and letters(new)[0].islower()
                            and not starts_sentence(text, at)) > 0
        for at, core, new, lesson in reversed(spots):
            if not lesson:
                if core not in quoted and core[:1].swapcase() + core[1:] not in quoted:
                    continue
                if lang in LATIN and not sure and self.share[core] < 0.85 * self.seen[core]:
                    continue
            new = new if two and core in ("Haa", "haa", "Taa", "taa") else self.cased(core, new, text, at, lang, capitals_here)
            if new != core:
                self.changes[(core, new)][lang] += 1
                text = text[:at] + new + text[at + len(core):]
        return self.leftovers(key, lang, text)

    def leftovers(self, key, lang, text):
        """The joined words and the lesson words that had no pair in this text's English."""
        if key == "WHEN THE ALIF IS NOT READ AS AA":
            text = re.sub(r"\bAA\b|\baa\b", "Ā", text)
        for old, new in PHRASES:
            changed = old.sub(new, text)
            if changed != text:
                self.changes[(old.pattern, "(phrase)")][lang] += 1
                text = changed
        if lang == "nl":
            text = re.sub("ajweed", "ajwīd", text.replace("TAJWEED", "TAJWĪD"))
        own = {x.lower(): y for x, y in self.pairs.get(key, {}).items()}

        def marked(match):
            old = match.group()
            stem = old.replace("İ", "i").lower()
            if stem == "noon" and lang in OTHER:             # the English word: "like the n in noon"
                return old
            if stem == "leen" and not re.search("leen|l[iī]n", key, re.I):
                return old
            new = own.get(stem) or LEFT.get(stem) or ONLY[stem][0]
            new = (new.lower() if all_capitals(new) else new).replace("_", " ")
            if all_capitals(old):
                new = (new.replace("i", "İ") if lang == "tr" else new).upper()
            elif letters(old)[0].isupper():
                new = with_first(new, lambda c: "İ" if old[0] == "İ" else c.upper())
            elif stem in own:
                new = with_first(new, str.lower)
            self.changes[(old, new)][lang] += 1
            return new

        self.patterns = getattr(self, "patterns", None) or {l: leftover_pattern(l) for l in LATIN + OTHER}
        roles = [m.span(1) for m in MARKUP.finditer(text)]
        return self.patterns[lang].sub(lambda m: m.group() if any(a <= m.start() < b for a, b in roles) else marked(m), text)


def capitals_shown(strings):
    """Every word any language shows with a capital inside it."""
    found = collections.defaultdict(collections.Counter)
    for key, entry in strings.items():
        table = entry.get("localizations", {})
        for lang, value in table.items():
            for unit in values(value):
                for w in words(unit["value"]):
                    if has_capital_inside(w):
                        found[w][lang] += 1
        if "en" not in table and " " in key:                 # no English value, so English shows the key
            for w in words(key):
                if has_capital_inside(w):
                    found[w]["en (the key)"] += 1
    return found


def dumped(catalog):
    return json.dumps(catalog, ensure_ascii=False, indent=2, separators=(",", " : ")) + "\n"


def main(arguments):
    known = {"--check", "--words", "--write"}
    if set(arguments) - known:
        sys.exit(__doc__)
    with open(CATALOG, encoding="utf-8") as file:
        raw = file.read()
    catalog = json.loads(raw)
    strings = catalog["strings"]
    if "--check" in arguments:
        found = capitals_shown(strings)
        for w, langs in sorted(found.items()):
            print(f"{w}: {', '.join(f'{l} {n}' for l, n in langs.items())}")
        print(f"{len(found)} words with a capital inside are shown" if found else "No language shows a capital inside a word")
        sys.exit(1 if found else 0)
    if dumped(catalog) != raw:
        sys.exit("The catalog is not in Xcode's format: another save is under way, or it was edited by hand. Nothing changed.")
    speller, touched = Respeller(strings), collections.Counter()
    for key, entry in strings.items():
        for lang in LATIN + OTHER:
            for unit in values(entry.get("localizations", {}).get(lang, {})):
                new = speller.respell(key, lang, unit["value"])
                if new != unit["value"]:
                    unit["value"] = new
                    touched[lang] += 1
    if "--words" in arguments:
        for (old, new), langs in sorted(speller.changes.items(), key=lambda c: c[0][0].lower()):
            print(f"{old}\t{new}\t{sum(langs.values())}\t{' '.join(langs)}")
    print("texts changed:", dict(touched) or "none")
    print("no spelling known:", {w: dict(n) for w, n in speller.unknown.items()} or "none")
    print("capitals left:", {w: dict(n) for w, n in capitals_shown(strings).items()} or "none")
    if "--write" in arguments and touched:
        with open(CATALOG, encoding="utf-8") as file:
            if file.read() != raw:
                sys.exit("The catalog changed while this ran. Nothing written: run it again.")
        temporary = CATALOG + ".tmp-marks"
        with open(temporary, "w", encoding="utf-8") as file:
            file.write(dumped(catalog))
        os.chmod(temporary, 0o644)
        os.replace(temporary, CATALOG)
        print("written")


if __name__ == "__main__":
    main(sys.argv[1:])
