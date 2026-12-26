#!/usr/bin/env python3
"""The Arabic words this app writes with marks, for the searches: iPhone/Helpers/System/MarkedWords.swift.

    python3 Scripts/build_marked_words.py            # writes the file
    python3 Scripts/build_marked_words.py --check    # says what would change

A search reads "saheeh" as "sahih" only because the app really writes a ṣaḥīḥ; this is the list it looks in
(`LatinSpelling`). Every word is taken from what the app shows: the catalog's English, the text of the Swift
files, and the data packs the marks were written in. Run it after Scripts/transliteration_marks.py.

The names of the hadiths are here without a mark too ("Hurayrah", typed "Huraira"). Words with no other spelling
are left out (a ḥ or ʿ alone is simply dropped by the search fold). `Speller` is the twin of `LatinSpelling`: a rule
changed there is changed here (UnitTests/TransliterationMarksTests holds the two to the same answers). So that an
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
OTHER_SPELLING = re.compile(r"[āīūḍẓ]|dh|a[yw]|ah$")
MARK = re.compile(r"[āīūḥṣḍṭẓʿʾ]")
PLAIN = str.maketrans({**dict(zip("āīūḥṣḍṭẓ", "aiuhsdtz")), "ʿ": "", "ʾ": ""})
LITERAL = re.compile(r'"((?:[^"\\\n]|\\.)*)"')
# Not words of the interface: the reading exercises, and lines that are read out a letter at a time.
SKIP = {"MarkedWords.swift", "ArabicReadingBank.swift", "LatinSpelling.swift", "ArticleLengths.swift", "ArticleVisuals.swift"}
RECITED = {"quran.qpk", "WordByWord.json.xz", "WordOfDay.json.xz"}
# English words people do type for the Arabic one, so they are respelled all the same.
ARABIC_TOO = set("deen seerah noon meem seen sheen jeem duha dhul zakat eid moulana mawlana fiqh salaam salaams moosa hakeem "
                 "wakeel fardh naas taboot alee aal ameen razee alaihi fatiha fatihas hamza hamzas khair khalifa khalifas qasida rais "
                 "risala shaitan shaitans sura suras saum shuba muta zain haya hanifiya sakeen hakeems moosas".split())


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


def arabic_names():
    """The names the hadiths' English is spelled by (Scripts/hadith_english_names.py), those without a mark too: Hurayrah."""
    table = json.loads((ROOT / "Scripts/hadith_english_names.json").read_text(encoding="utf-8"))
    return {word.translate(PLAIN) for name in [*table["names"], *table["spelled"].values()] for word in re.split(r"[ -]", name.lower())}


def spellings():
    """`LatinSpelling.others`, read from the Swift file."""
    text = (ROOT / "iPhone/Helpers/System/LatinSpelling.swift").read_text(encoding="utf-8")
    table = text[text.index("private static let others"):]
    return dict(re.findall(r'"([a-z]+)": "([a-z]+)"', table[:table.index("\n    ]")]))


def words():
    found, names = collections.Counter(), arabic_names()
    for text in texts():
        if isinstance(text, str):
            for word in WORD.findall(text):
                word = word.lower()
                if len(word) > 2 and (MARK.search(word) or word in names) and OTHER_SPELLING.search(word) and not re.search(r"([āīū])\1", word):
                    found[word] += 1
    # Shaybah beside a stray "Shayba", Laylā beside a stray "Laylah": the word as it is nearly always written
    count = collections.Counter()
    for word, n in found.items():
        count[word.translate(PLAIN)] += n
    return {word: n for word, n in found.items() if (plain := word.translate(PLAIN)) and not (
        plain[-1] == "a" and count[plain] * 5 <= count[plain + "h"] or plain[-2:] == "ah" and count[plain] * 5 <= count[plain[:-1]])}


SUN = re.compile(r"sh|th|dh|[tdrzsln]")
ARTICLES = {"al", "el", "ar", "as", "ash", "at", "ath", "ad", "adh", "an", "az"}
# What is written onto the article of the name after it ("Baitul-Maqdis", "Ummul Muminin").
BEFORE_ARTICLE = {"abul": "abu", "abil": "abi", "ummul": "umm", "baitul": "bayt", "baytul": "bayt", "masjidul": "masjid", "ahlul": "ahl",
                  "darul": "dar", "kitabul": "kitab", "babul": "bab", "fathul": "fath", "yaumul": "yawm", "yawmul": "yawm"}
ABD = re.compile(r"^abd[aeiu](?:l|r|s|sh|n|z|d|dh|t|th)$")
ABU = re.compile(r"^abu(?:sh|th|dh|[tdrzsn])$")      # "abud" Darda
FEMININE = re.compile(r"^(.{2,}at)u(l|r|s|sh|n|z|d|dh|t|th)$")          # "lailatul" Qadr
FEMININE_JOINED = re.compile(r"^(.{2,}?at)[aiu](?:l(?=[^l])|(sh|th|dh|[tdrzsn])(?=\2))(.{3,})$")     # "lailatulqadr"
VOWELS = "aeiou"


def with_article(name):
    """The article as this app writes it before a name, joined to it: "alaziz", "arrahman"."""
    sun = SUN.match(name)
    return ("a" + sun[0] if sun else "al") + name


class Speller:
    """`LatinSpelling.respelling(ofFolded:)` and `LatinSpelling.names(in:)`, in Python."""

    def __init__(self, marked, spellings=None, apart=()):
        self.entries = sorted((w.translate(PLAIN), re.sub("[ʿʾ]", "", w)) for w in marked)
        self.plain = [p for p, _ in self.entries]
        self.spellings = spellings or {}
        self.apart = set(apart)

    @staticmethod
    def may_differ(typed):
        return bool(re.search(r"z|([aeiou])\1|ou|dh|[ae]i|ey|au|yy|a$", typed))

    @staticmethod
    def keys(typed):
        keys, at = [""], 0
        table = {"aa": ["a"], "ee": ["i"], "ii": ["i"], "oo": ["u"], "uu": ["u"], "ou": ["u"], "dh": ["dh", "z", "d"], "zh": ["zh", "z"],
                 "ai": ["ai", "ay"], "ei": ["ay"], "ey": ["ay"], "au": ["au", "aw"], "iy": ["iy", "iyy"]}
        while at < len(typed):
            two = typed[at:at + 2]
            if typed[at:at + 3] == "iyy":
                keys, at = [k + o for k in keys for o in ("iyy", "iy")][:16], at + 3
                continue
            options = table.get(two) or (["z", "dh"] if typed[at] == "z" else [typed[at]])
            at += 2 if two in table else 1
            keys = [k + o for k in keys for o in options][:16]
        return keys

    @staticmethod
    def reach(typed, plain, marked):
        def walk(t, e):
            if t == len(typed):
                # "aisha" is the whole of Aishah: the h nobody hears
                return e + 1 if typed[-1] == "a" and e == len(plain) - 1 and plain[e] == "h" else e
            if e >= len(plain):
                return None
            letter, mark, byte, two = plain[e], marked[e], typed[t], typed[t:t + 2]
            def pair(typed_letters, plain_letters):
                return walk(t + typed_letters, e + plain_letters)
            if mark in "āīū" and two in {"a": ("aa",), "i": ("ee", "ii"), "u": ("oo", "uu", "ou")}[letter]:
                end = pair(2, 1)
                if end is not None:
                    return end
            if mark in "ḍẓ" and two == "dh" or mark == "ẓ" and two == "zh":
                end = pair(2, 1)
                if end is not None:
                    return end
            if plain[e:e + 2] == "dh" and byte == "z":
                end = pair(1, 2)
                if end is not None:
                    return end
            if plain[e:e + 2] == "ay" and two in ("ai", "ei", "ey") or plain[e:e + 2] == "aw" and two == "au":
                end = pair(2, 2)
                if end is not None:
                    return end
            if letter == "y" and byte == "y" and e and plain[e - 1] == "i":
                # one y or two: "safiya", "hudaibiyya"
                doubled, twice = two == "yy", plain[e:e + 2] == "yy"
                if doubled != twice:
                    end = pair(2 if doubled else 1, 2 if twice else 1)
                    if end is not None:
                        return end
            return walk(t + 1, e + 1) if byte == letter else None
        return walk(0, 0)

    def whole(self, word):
        at = bisect.bisect_left(self.plain, word)
        return at < len(self.plain) and self.plain[at] == word

    def known(self, word):
        """Whether the word is the start of one this app writes as an Arabic word."""
        at = bisect.bisect_left(self.plain, word)
        return at < len(self.plain) and self.plain[at].startswith(word)

    def respelling(self, typed):
        """The app's plain spelling of one typed word, or None."""
        if typed in self.spellings:
            return self.spellings[typed]
        if typed[-1:] == "s" and typed[:-1] in self.spellings:
            return self.spellings[typed[:-1]] + "s"
        found = self.found(typed)
        if found or len(typed) < 5 or typed[-1] != "s" or typed in self.apart or self.known(typed):
            return found
        # "Huraira's": the word, and its s
        one = self.found(typed[:-1])
        return one + "s" if one else None

    def found(self, typed):
        if len(typed) < 3 or not typed.isascii() or not typed.isalpha() or typed in self.apart or not self.may_differ(typed):
            return None
        if typed[-1] == "a" and self.whole(typed + "h"):
            return typed + "h"
        if self.whole(typed) or len(typed) == 3 and typed[-1] != "a" and re.search("[ae]i|ey|au", typed):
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

    # -- names of several parts, in a fold that drops the hyphen ("abd arrahman")

    def name(self, word):
        """A name without its article, in this app's spelling, or None when it is not one."""
        if len(word) < 3 or word in self.apart:
            return None
        if word in self.spellings:
            return self.spellings[word]
        return word if self.known(word) else self.respelling(word)

    def article(self, word):
        """"alzuhri", "azzubair", "almughira": the article and the name it is written onto."""
        if word in self.apart or word in self.spellings:
            return None
        for sun in ("al", "el"):
            if word.startswith(sun):
                name = self.name(word[2:])
                return with_article(name) if name else None
        if word.startswith("a"):
            sun = SUN.match(word, 1)
            if sun and word.startswith(sun[0], sun.end()):
                name = self.name(word[sun.end():])
                return with_article(name) if name else None
        return None

    def one(self, word):
        """One typed word as this app writes it, joined forms taken apart, or the word itself."""
        if word in self.apart:
            return word
        if word in self.spellings:
            return self.spellings[word]
        found = self.article(word)
        if found:
            return found
        if word.startswith("abd") and not word.startswith("abdull") and len(word) > 7:
            at = SUN.match(word, 4) if word[3] in VOWELS else None
            if at and word[4] == "l" and not word.startswith("l", 5):
                rest = word[5:]
            elif at and word.startswith(at[0], at.end()):
                rest = word[at.end():]
            else:
                rest = ""
            name = self.name(rest) or (rest if len(rest) > 3 else None)
            if name:
                return "abd " + with_article(name)
        for opening, first in BEFORE_ARTICLE.items():
            if word.startswith(opening) and self.name(word[len(opening):]):
                return first + " " + with_article(self.name(word[len(opening):]))
        joined = FEMININE_JOINED.match(word)
        if joined and (self.name(joined[1]) or self.name(joined[3])):
            return (self.name(joined[1]) or joined[1]) + " " + with_article(self.name(joined[3]) or joined[3])
        if word.startswith("abu") and len(word) > 7 and SUN.match(word, 3) and word[3] == word[4] and self.name(word[4:]):
            return "abu " + with_article(self.name(word[4:]))
        for opening in ("abu", "umm", "ibn"):
            if word.startswith(opening) and len(word) > 6:
                rest = self.name(word[3:]) or self.one(word[3:])
                if rest != word[3:] or self.known(rest):
                    return opening + " " + rest
        for opening in ("dhul", "zul"):
            if word.startswith(opening) and self.name(word[len(opening):]):
                return "dhul" + self.name(word[len(opening):])
        return self.respelling(word) or word

    def names(self, query):
        """The query with every name in it as this app writes it: one way, or two when it opens with Abū (Abī after
        "ibn", which the reader left out)."""
        typed, out, at = query.split(" "), [], 0
        while at < len(typed):
            word, after = typed[at], typed[at + 1] if at + 1 < len(typed) else ""
            before = out[-1].rsplit(" ", 1)[-1] if out else ""
            of = before in ("ibn", "bint")
            at += 1
            feminine = FEMININE.match(word)
            if feminine and feminine[2] != "l" and not (after.startswith(feminine[2]) and self.name(feminine[1])):
                feminine = None         # "status" is no name
            if word == "bin" and (after or before) or word == "b" and before and after:
                out.append("ibn")
            elif word in ("binte", "binti") and after:
                out.append("bint")
            elif word == "um" and after:
                out.append("umm")
            elif word == "abu" and of:
                out.append("abi")
            elif word == "abi" and after and not of and before not in ("umm", "sunan", "bani", "banu"):
                out.append("abu")
            elif word in ("banu", "bani") and after:
                if after.startswith("isra"):
                    out += ["bani", "israil" if after in ("israel", "israeel") else after]
                    at += 1
                else:
                    out.append("banu")
            elif word == "sai" and (after or before):
                out.append("say")           # Saʿy: alone it would find every "say"
            elif after and ABU.match(word) and after.startswith(word[3:]):
                out += ["abi" if of else "abu", with_article(self.name(after) or after)]
                at += 1
            elif word in ("abd", "ubaid", "ubayd") and after in ("allah", "allaah"):
                out.append("abdullah" if word == "abd" else "ubaydullah")
                at += 1
            elif ABD.match(word) or word in BEFORE_ARTICLE or feminine:
                first = "abd" if ABD.match(word) else BEFORE_ARTICLE.get(word) or self.name(feminine[1]) or feminine[1]
                out.append("abi" if of and first == "abu" else first)
                if after:
                    out.append(with_article(self.name(after) or after))
                    at += 1
            elif after and word in ("dhul", "zul", "dhil", "zil") and self.name(after):
                out.append("dhul" + self.name(after))
                at += 1
            elif word in ("dhu", "dhi", "zu") and after.startswith("al"):
                # "dhu al hijjah", "dhu alhijjah"
                at += 1
                name = after[2:]
                if not name and at < len(typed):
                    name = typed[at]
                    at += 1
                out.append("dhul" + (self.name(name) or name))
            elif after and word in ("al", "el"):
                if after in ("madina", "madinah", "medina"):
                    out.append("madinah")
                else:
                    out.append(with_article(self.name(after) or after))
                at += 1
            elif after and word in ARTICLES and after.startswith(word[1:]) and self.name(after):
                out.append(with_article(self.name(after)))
                at += 1
            else:
                one = self.one(word)
                out.append("abi" + one[3:] if of and one.startswith("abu ") else one)
        said = " ".join(out)
        other = {"abu ": "abi ", "abi ": "abu "}.get(said[:4])
        return [said, other + said[4:]] if other else [said]


def english(marked):
    """The everyday English words the marked list would respell."""
    speller = Speller(marked, spellings())
    everyday = {w.strip().lower() for w in Path("/usr/share/dict/words").read_text().split("\n") if w.strip().isalpha() and w[0].islower()}
    return sorted(w for w in everyday | {w + "s" for w in everyday}
                  if w not in ARABIC_TOO and w not in speller.spellings and len(w) <= 12 and T.english(w)
                  and (speller.respelling(w) or speller.one(w) != w))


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
