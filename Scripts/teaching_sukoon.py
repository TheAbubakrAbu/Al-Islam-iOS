#!/usr/bin/env python3
"""The Quran's sukoon in everything that teaches the Quran, and the mushaf's own words inside ﴿ ﴾.

This app's mushaf has two marks that both look like a sukoon, and its own tajweed pages teach the difference:

    ۡ  U+06E1  a letter with no vowel (مِنۡ, قَدۡ)
    ْ  U+0652  a letter that is written and never read (قَالُواْ, أُوْلَٰٓئِكَ)

So a lesson that writes مِنْ in the mushaf's face says "skip the noon". This script sets ۡ on every read letter in:

  * the tajweed course (TajweedLessons.json.xz), called from transliteration_packs.py so a rebuilt pack gets it too;
  * the values of the string catalog, in every language. The keys stay as they are, as with the marks of the
    transliteration: a key with no English value of its own gains one.

and gives every ayah a translation quotes inside ﴿ ﴾ the mushaf's own words (﴿ادْعُونِي أَسْتَجِبْ لَكُمْ﴾ is
﴿ٱدۡعُونِيٓ أَسۡتَجِبۡ لَكُمۡ﴾), with no stop signs, and with the ordinary tanween: those lines are drawn in the
system's face, where the mushaf's separate tanween signs are other marks.

What keeps ْ, on purpose: silent letters; a hadith, a dua and everyday Arabic (KEEP, PROSE); and the lines
that show the round mark itself (ROUND).

    python3 Scripts/teaching_sukoon.py            # write
    python3 Scripts/teaching_sukoon.py --check    # fails when a text needs it
"""
from __future__ import annotations

import functools
import json
import pathlib
import re
import sys

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
ROOT = HERE.parent
QURAN = ROOT.parent / "Quran-Tajweed-Engine/sources/Quran.json"

ROUND_MARK, SUKOON = "\u0652", "\u06E1"
WORD = re.compile("[\u0621-\u0657\u0670-\u06D3\u06D5-\u06ED\u08F0-\u08F3\u0640]+")
# The silent letters: an alif or an alif maqsurah, the waaw of أُوْلَٰٓئِكَ and أُوْلِي, the second yaa of بِأَيۡيْدٖ and
# the yaa of نَّبَإِيْ.
SILENT = re.compile("(?:[\u0627\u0649]|(?<=\u0623\u064F)\u0648(?=\u0652\u0644)|(?<=\u064A\u06E1)\u064A|(?<=\u0625\u0650)\u064A)\u0652")

# Texts whose Arabic is not the Quran's: a hadith beside an ayah, everyday spelling, a dua, a borrowed word.
KEEP = (
    "The same words, written both ways.", "The alif of امْرِئٍ is plain", "Outside the Quran it is generally written",
    "A fifth, straight away: ", "أَصْبَحْنَا وَأَصْبَحَ", 'the "p" sound',
)
# Texts that show the round mark: it stays where it stands alone or on a letter standing for any letter.
ROUND = (
    "Its mark is a small round circle", "A letter written with ", "The second is a small round zero", "This mark is also called",
    "This mushaf writes it as", "Writes the practice syllables", "A haraka tells you to move",
)
SHOWN = {"\u0652", "\u0640\u0652", "\u0628\u0652"}
# The course's table of the four marks: the cell of the round one, the yaa of بِأَيۡيْدٖ.
SILENT_CELLS = {"\u064A\u0652"}
# Everyday words in the Arabic translation's own sentences, some with only the one mark that helps the reader.
PROSE = set("""العلييْن العُرْي القَصْر الكِبْر ودَعْ جِرْمه جِرْمها وترْكهما ووِرْدٌ مُمْتَنِعًا صِلْ
    اكتبْ افعلْ كتبتْ إنْ الجنّهْ الجنّيهْ كتابُنْ كتابَنْ كتابِنْ""".split())
URDU = re.compile("[\u06CC\u06A9\u06C1\u06BE\u06D2\u06BA]")
# An alif that opens a word and is not said when reading on: ٱسۡتَغۡفَرَ, ٱلۡكِتَابُ, ٱلشَّمۡس, as the grammar course writes it.
OPENING = re.compile("^\u0627(?=[\u0621-\u064A]\u06E1|\u0644[\u0621-\u064A]\u0651|\u0644\u0644)")

# Words of the Quran, and the verb forms the word card names, that a text spells in the everyday way:
# (how the text's key starts, or "" for any text, what it has, what the mushaf or the grammar course has).
SPELLED = (
    ("A hamzah followed by a long vowel (like", "آمَنُوا", "ءَامَنُواْ"),
    ("Double-tap a word and open Root", "آخِرَة", "ءَاخِرَة"),
    ("A tenth of what rain", "وَءَاتُوا حَقَّهُۥ يَومَ حَصَادِهِۦ", "وَءَاتُواْ حَقَّهُۥ يَوۡمَ حَصَادِهِۦ"),
    ("The shares are fixed by Allah", "يُوصِيكُمُ ٱللَّهُ فِىٓ أَولَـٰدِكُم", "يُوصِيكُمُ ٱللَّهُ فِيٓ أَوۡلَٰدِكُمۡ"),
    ("", "تِلكَ حُدُودُ ٱللَّهِ", "تِلۡكَ حُدُودُ ٱللَّهِ"),
    ("", "وَأَقِيمُوا ٱلصَّلَوٰةَ وَءَاتُوا ٱلزَّكَوٰةَ", "وَأَقِيمُواْ ٱلصَّلَوٰةَ وَءَاتُواْ ٱلزَّكَوٰةَ"),
    ("", "ذَلِكَ الْكِتَابُ", "ذَٰلِكَ ٱلۡكِتَٰبُ"),
    ("Form ", "إِنْفَعَلَ", "ٱنفَعَلَ"), ("Form ", "إِفْتَعَلَ", "ٱفۡتَعَلَ"), ("Form ", "إِفْعَلَّ", "ٱفۡعَلَّ"),
    ("Form ", "إِسْتَفْعَلَ", "ٱسۡتَفۡعَلَ"), ("Form ", "إِفْعَالَّ", "ٱفۡعَالَّ"), ("Form ", "إِفْعَوْعَلَ", "ٱفۡعَوۡعَلَ"),
    # A hadith, half in the mushaf's letters.
    ("A fifth, straight away: ", "وَفِى ٱلرِّكَازِ ٱلخُمُسُ", "وَفِي الرِّكَازِ الْخُمُسُ"),
)


def teach(text: str, key: str = "", shows_round: bool = False) -> str:
    """The text with ۡ on every read letter that carries ْ."""
    if ROUND_MARK not in text or text in SILENT_CELLS or key.startswith(KEEP):
        return text
    shows_round = shows_round or key.startswith(ROUND)

    def word(match: re.Match) -> str:
        found = match.group(0)
        if ROUND_MARK not in found or found in PROSE or URDU.search(found) or shows_round and found in SHOWN:
            return found
        silent = {m.end() - 1 for m in SILENT.finditer(found)}
        taught = "".join(SUKOON if c == ROUND_MARK and i not in silent else c for i, c in enumerate(found))
        return OPENING.sub("\u0671", taught) if taught != found else found

    return WORD.sub(word, text)


# Two words of the Quran the course typed without the circle on their silent alif.
SILENT_ALIF = re.compile("(?:رُزِقُوا|ٱسۡجُدُوا)(?![\u0621-\u06ED])")


def lesson(text: str) -> str:
    """A text of the tajweed course; one that compares the two marks says so in its own words."""
    text = teach(text, text, shows_round=bool(re.search("small circle|round zero|rounded zero", text)))
    return SILENT_ALIF.sub("\\g<0>\u0652", text)


# ------------------------------------------------------------------------------------------ ayahs inside ﴿ ﴾

STOPS = re.compile("[\u06D6-\u06DC\u06DE\u06E9]")
TANWEEN = str.maketrans({"\u0657": "\u064B", "\u065E": "\u064C", "\u0656": "\u064D"})
QUOTE = re.compile("﴿([^﴾]*)﴾")
# The consonants alone: how everyday spelling and the mushaf's agree on any word. الليل has one laam there.
CONSONANT = re.compile("[\u0628-\u063A\u0641-\u0647]")


def consonants(word: str) -> str:
    return "".join(CONSONANT.findall(word)).replace("للل", "لل")


def opens(text: str) -> str:
    letter = re.search("[\u0621-\u064A\u0671]", text).group(0)
    return "\u0627" if letter in "\u0621\u0622\u0623\u0625\u0671" else letter


@functools.cache
def mushaf_words() -> list[tuple[str, str]]:
    out = []
    for surah in json.loads(QURAN.read_text(encoding="utf-8")):
        for ayah in surah["ayahs"]:
            for word in STOPS.sub("", ayah["textArabic"]).split():
                if CONSONANT.search(word) or re.search("[\u0621-\u064A]", word):
                    out.append((word.translate(TANWEEN), consonants(word)))
    return out


def ayah_quote(match: re.Match) -> str:
    """The same words as the mushaf writes them, or the quotation as it was when no place in the Quran has them."""
    wanted = consonants(match.group(1))
    found = set()
    words = mushaf_words()
    if len(wanted) < 4:
        return match.group(0)
    for start in range(len(words)):
        if not words[start][1] or not wanted.startswith(words[start][1]):
            continue
        rest, at = wanted, start
        while rest and at < len(words) and rest.startswith(words[at][1]):
            rest = rest[len(words[at][1]):]
            at += 1
        # و is no consonant here, so وَتِلۡكَ answers to تلك: the first letter tells them apart.
        if not rest and opens(words[start][0]) == opens(match.group(1)):
            found.add(" ".join(word for word, _ in words[start:at]))
    return f"﴿{found.pop()}﴾" if len(found) == 1 else match.group(0)


# ------------------------------------------------------------------------------------------ the string catalog

def units(node: dict):
    """Every string unit of a localization: the plain value, its plural forms, its substitutions."""
    if "stringUnit" in node:
        yield node["stringUnit"]
    for group in node.get("variations", {}).values():
        for form in group.values():
            yield from units(form)
    for part in node.get("substitutions", {}).values():
        yield from units(part)


def shown(text: str, key: str) -> str:
    """What the app shows for one value of the catalog."""
    for start, everyday, quran in SPELLED:
        if key.startswith(start):
            text = re.sub(f"(?<![\u0621-\u06ED]){re.escape(everyday)}(?![\u0621-\u06ED])", quran, text)
    return teach(QUOTE.sub(ayah_quote, text), key)


def catalog(strings: dict) -> list[tuple[str, str, str, str]]:
    """Sets the values, and returns (key, language, old, new) for each one changed."""
    changed = []
    for key, entry in strings.items():
        languages = entry.get("localizations", {})
        for language, node in languages.items():
            for unit in units(node):
                old = unit.get("value", "")
                new = shown(old, key)
                if new != old:
                    unit["value"] = new
                    changed.append((key, language, old, new))
        if "en" not in languages and (new := shown(key, key)) != key:
            rest = list(languages.items())
            at = next((i for i, (code, _) in enumerate(rest) if code > "en"), len(rest))
            entry["localizations"] = dict(rest[:at] + [("en", {"stringUnit": {"state": "translated", "value": new}})] + rest[at:])
            changed.append((key, "en", key, new))
    return changed


def main() -> None:
    import localize_catalog as catalogs
    check = "--check" in sys.argv
    if not check:
        catalogs.lock_catalog()
    table = catalogs.load_catalog()
    changed = catalog(table["strings"])
    if check:
        for key, language, old, new in changed[:20]:
            print(f"{language}: {old[:90]!r}")
        sys.exit(f"{len(changed)} catalog values need it: run Scripts/teaching_sukoon.py" if changed else 0)
    if changed:
        catalogs.save_catalog(table)
    print(f"{len(changed)} catalog values")


if __name__ == "__main__":
    main()
