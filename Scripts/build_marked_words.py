#!/usr/bin/env python3
"""The Arabic words this app writes with marks, for the searches: iPhone/Helpers/System/MarkedWords.swift.

    python3 Scripts/build_marked_words.py            # writes the file
    python3 Scripts/build_marked_words.py --check    # says what would change

A search reads "saheeh" as "sahih" only because the app really writes a ṣaḥīḥ; this is the list it looks in
(`LatinSpelling`). Every word is taken from what the app shows: the catalog's English, the text of the Swift
files, and the data packs the marks were written in. Run it after Scripts/transliteration_marks.py.

Words with no other spelling are left out (a ḥ or ʿ alone is simply dropped by the search fold). So that an
English word is never taken for an Arabic one, the English words that spell the start of an Arabic word
("moon", "food") are listed apart and never respelled.
"""
import bisect
import collections
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import transliteration as T  # noqa: E402
import transliteration_packs as PACKS  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "iPhone/Helpers/System/MarkedWords.swift"
WORD = re.compile(r"[A-Za-zāīūḥṣḍṭẓĀĪŪḤṢḌṬẒʿʾ]+")
OTHER_SPELLING = re.compile(r"[āīūḍẓ]|dh")
MARK = re.compile(r"[āīūḥṣḍṭẓʿʾ]")
PLAIN = str.maketrans({**dict(zip("āīūḥṣḍṭẓ", "aiuhsdtz")), "ʿ": "", "ʾ": ""})
LITERAL = re.compile(r'"((?:[^"\\\n]|\\.)*)"')
# Not words of the interface: the reading exercises, and lines that are read out a letter at a time.
SKIP = {"MarkedWords.swift", "ArabicReadingBank.swift", "LatinSpelling.swift", "ArticleLengths.swift", "ArticleVisuals.swift"}
RECITED = {"quran.qpk", "WordByWord.json.xz", "WordOfDay.json.xz"}
# English words people do type for the Arabic one, so they are respelled all the same.
ARABIC_TOO = set("deen seerah noon meem seen sheen jeem duha dhul zakat eid moulana mawlana fiqh salaam salaams moosa hakeem "
                 "wakeel fardh naas taboot alee aal ameen razee".split())


def texts():
    """Every piece of English the app shows, with its marks."""
    def values(node):
        if isinstance(node, dict):
            if isinstance(node.get("value"), str):
                yield node["value"]
            for child in node.values():
                yield from values(child)
    catalog = json.loads((ROOT / "Resources/Localizable.xcstrings").read_text(encoding="utf-8"))["strings"]
    for entry in catalog.values():
        yield from values(entry.get("localizations", {}).get("en", {}))
    for path in sorted((ROOT / "iPhone").rglob("*.swift")):
        if path.name not in SKIP:
            for text in LITERAL.findall(path.read_text(encoding="utf-8")):
                yield re.sub(r"\\u\{([0-9A-Fa-f]+)\}", lambda m: chr(int(m[1], 16)), text)
    seen, note = [], PACKS.Step.note

    def collect(step, old, new):
        # the ayahs' own lines are found through `LatinSpelling.recited`, not word by word
        if step.path.name not in RECITED:
            seen.append(new)
        return note(step, old, new)
    PACKS.Step.note = collect
    try:
        PACKS.all_steps(False)
    finally:
        PACKS.Step.note = note
    yield from seen
    yield from PACKS.SURAHS


def words():
    found = collections.Counter()
    for text in texts():
        if isinstance(text, str):
            for word in WORD.findall(text):
                word = word.lower()
                if len(word) > 2 and MARK.search(word) and OTHER_SPELLING.search(word) and not re.search(r"([āīū])\1", word):
                    found[word] += 1
    return found


class Speller:
    """`LatinSpelling.respelling(ofFolded:)`, in Python."""

    def __init__(self, marked):
        self.entries = sorted((w.translate(PLAIN), re.sub("[ʿʾ]", "", w)) for w in marked)
        self.plain = [p for p, _ in self.entries]

    @staticmethod
    def may_differ(typed):
        return bool(re.search(r"z|([aeiou])\1|ou|dh", typed))

    @staticmethod
    def keys(typed):
        keys, at = [""], 0
        table = {"aa": ["a"], "ee": ["i"], "ii": ["i"], "oo": ["u"], "uu": ["u"], "ou": ["u"], "dh": ["dh", "z", "d"], "zh": ["zh", "z"]}
        while at < len(typed):
            two = typed[at:at + 2]
            options = table.get(two) or (["z", "dh"] if typed[at] == "z" else [typed[at]])
            at += 2 if two in table else 1
            keys = [k + o for k in keys for o in options][:16]
        return keys

    @staticmethod
    def reach(typed, plain, marked):
        def walk(t, e):
            if t == len(typed):
                return e
            if e >= len(plain):
                return None
            letter, mark, byte, two = plain[e], marked[e], typed[t], typed[t:t + 2]
            if mark in "āīū" and two in {"a": ("aa",), "i": ("ee", "ii"), "u": ("oo", "uu", "ou")}[letter]:
                end = walk(t + 2, e + 1)
                if end is not None:
                    return end
            if mark in "ḍẓ" and two == "dh" or mark == "ẓ" and two == "zh":
                end = walk(t + 2, e + 1)
                if end is not None:
                    return end
            if plain[e:e + 2] == "dh" and byte == "z":
                end = walk(t + 1, e + 2)
                if end is not None:
                    return end
            return walk(t + 1, e + 1) if byte == letter else None
        return walk(0, 0)

    def respelling(self, typed):
        if len(typed) < 3 or not typed.isascii() or not typed.isalpha() or not self.may_differ(typed):
            return None
        for key in self.keys(typed):
            at, best = bisect.bisect_left(self.plain, key), None
            while at < len(self.plain) and self.plain[at].startswith(key):
                end = self.reach(typed, *self.entries[at])
                if end is not None:
                    if end == len(self.plain[at]):
                        best = self.plain[at]
                        break
                    best = best or self.plain[at][:end]
                at += 1
            if best and best != typed:
                return best
        return None


def english(marked):
    """The everyday English words the marked list would respell."""
    speller = Speller(marked)
    everyday = {w.strip().lower() for w in Path("/usr/share/dict/words").read_text().split("\n") if w.strip().isalpha() and w[0].islower()}
    return sorted(w for w in everyday | {w + "s" for w in everyday}
                  if w not in ARABIC_TOO and len(w) <= 12 and T.english(w) and speller.respelling(w))


def swift(marked, plain):
    def block(rows):
        lines, line = [], ""
        for word in rows:
            if len(line) + len(word) > 100:
                lines.append(line)
                line = ""
            line += (" " if line else "") + word
        return "\n".join("    " + l for l in lines + [line] if l)
    return f'''// GENERATED by Scripts/build_marked_words.py. Do not edit by hand.

/// The Arabic words this app writes with marks, and the English words that must not be taken for one of
/// them: what `LatinSpelling` looks a typed word up in.
enum MarkedWords {{
    static let text = """
{block(marked)}
    """

    static let english = """
{block(plain)}
    """
}}
'''


def main():
    marked = sorted(words())
    plain = english(marked)
    text = swift(marked, plain)
    changed = not OUT.exists() or OUT.read_text(encoding="utf-8") != text
    print(f"{len(marked)} marked words, {len(plain)} English words apart, {'changed' if changed else 'no change'}")
    if "--check" in sys.argv:
        return int(changed)
    if changed:
        OUT.write_text(text, encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
