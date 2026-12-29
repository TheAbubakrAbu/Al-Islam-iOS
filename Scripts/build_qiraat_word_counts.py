#!/usr/bin/env python3
"""Build Resources/Data/Quran/QiraatWordCounts.json.xz: how each riwayah's text stands beside Hafs's, word by word, and
where the letters themselves differ once the dots and marks are taken off.

Behind Riwayah Statistics, the page of the bare letters and Surah Info's Qiraah Stats. Everything is counted from the
app's own twenty texts (seven from the tajweed engine's sources, twelve bundled, Hafs), aligned surah by surah on
their letters, since the ayah numbers differ. A place where the letters differ must be explained, or the build stops:

  city    the copies ʿUthmān sent to the cities have the letter or word in some and not in others. Each place is named
          in CITY with its page in ad-Dānī's al-Muqniʿ (ed. Qamḥāwī), read there on 2026-12-28.
  joined  the same letters, cut into words, or a noon written or merged, another way (JOINED).
  long    a long vowel written as a full letter in one print and as a small sign, or not at all, in the other.

  "riwayat"  tag -> {"w": words, "s": [[...] per surah]}: how many of Hafs's words, in the order of FIELDS.
  "places"   the city and joined places, both forms, who reads the other one, the English of each.
  "order"    the riwayat in the order the bits of "alike" stand for.
  "pairs"    each imam's two narrators against each other: words said differently, words read as another form.
  "alike"    Hafs ayah -> [[word, ayah, row, Hafs's reading, the other reading, who reads it (bits, by TEXTS)]]: words
             read differently that the table of readings (QiraatVariants) lists only at another ayah, and where.
  "quoted"   Hafs ayah -> [[word, row]]: words inside a row of the same ayah whose place names only its first word.
  "own"      Hafs ayah -> [word]: words the table lists nowhere, being the same word said another way.
  "meanings" how many words read differently have their English where.

    python3 Scripts/build_qiraat_word_counts.py            # writes the pack
    python3 Scripts/build_qiraat_word_counts.py --check    # builds it again and compares, writes nothing
"""

from __future__ import annotations

import json
import lzma
import pathlib
import sys
import zlib
from collections import Counter, defaultdict
from difflib import SequenceMatcher
from functools import lru_cache
from multiprocessing import Pool

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from qiraat_words import SIGNS, compare, letters, phon, shape, without_long_vowels, words, _canon, _key  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parent.parent
DATA = ROOT / "Resources" / "Data" / "Quran"
SOURCES = ROOT.parent / "Quran-Tajweed-Engine" / "sources"
OUT = DATA / "QiraatWordCounts.json.xz"

# The app's tag, the text's file name, whether it is one of the engine's seven. Imam by imam.
TEXTS = [
    ("Qalun an Nafi", "Qaloon", True), ("Warsh an Nafi", "Warsh", True),
    ("al-Bazzi an Ibn Kathir", "Buzzi", True), ("Qunbul an Ibn Kathir", "Qunbul", True),
    ("ad-Duri an Abi Amr", "Duri", True), ("as-Susi an Abi Amr", "Susi", True),
    ("Hisham an Ibn Amir", "Hisham", False), ("Ibn Dhakwan an Ibn Amir", "IbnDhakwan", False),
    ("Shubah an Asim", "Shubah", True), ("Khalaf an Hamzah", "Khalaf", False), ("Khallad an Hamzah", "Khallad", False),
    ("Abu al-Harith an al-Kisai", "AbuHarith", False), ("ad-Duri an al-Kisai", "DuriKisai", False),
    ("Ibn Wardan an Abi Jafar", "IbnWardan", False), ("Ibn Jammaz an Abi Jafar", "IbnJammaz", False),
    ("Ruways an Yaqub", "Ruways", False), ("Rawh an Yaqub", "Rawh", False),
    ("Ishaq an Khalaf al-Ashir", "Ishaq", False), ("Idris an Khalaf al-Ashir", "Idris", False),
]
PAIRS = [(0, 1), (2, 3), (4, 5), (6, 7), (9, 10), (11, 12), (13, 14), (15, 16), (17, 18)]

# How a word is said, one count a word (the first that fits), then what its letters do (a word can be in both).
FIELDS = ["word", "lean", "hamzah", "joining", "ending", "length", "dots", "city", "joined", "long"]
SAID = [("word", {"word"}), ("lean", {"lean", "ishmam"}), ("hamzah", {"hamzah", "naql"}),
        ("joining", {"merge", "bigmerge", "joinvowel"}), ("ending", {"meem", "ha", "hum", "yaa"}), ("length", {"madd", "ana"})]

M, K, F, B, S = "Madinah", "Makkah", "Kufah", "Basrah", "Sham"
# (surah, ayah, Hafs's words counted from 0): Hafs's form, the other form, the copies that have the OTHER form, the
# page in al-Muqniʿ. A form is written as Hafs's print writes it.
CITY = {
    (2, 116, 0): ("وَقَالُواْ", "قَالُواْ", [S], 106), (2, 132, 0): ("وَوَصَّىٰ", "وَأَوۡصَىٰ", [M, S], 106),
    (3, 133, 0): ("وَسَارِعُوٓاْ", "سَارِعُوٓاْ", [M, S], 106), (3, 184, 9): ("وَٱلزُّبُرِ", "وَبِٱلزُّبُرِ", [S], 106),
    (3, 184, 10): ("وَٱلۡكِتَٰبِ", "وَبِٱلۡكِتَٰبِ", [S], 106), (4, 66, 14): ("قَلِيلٞ", "قَلِيلٗا", [S], 107),
    (5, 53, 0): ("وَيَقُولُ", "يَقُولُ", [M, K, S], 107), (5, 54, 4): ("يَرۡتَدَّ", "يَرۡتَدِدۡ", [M, S], 107),
    (6, 32, 6): ("وَلَلدَّارُ", "وَلَدَارُ", [S], 107), (6, 63, 11): ("أَنجَىٰنَا", "أَنجَيۡتَنَا", [M, K, B, S], 107),
    (6, 137, 7): ("شُرَكَآؤُهُمۡ", "شُرَكَآئِهِمۡ", [S], 107), (7, 3, 13): ("تَذَكَّرُونَ", "يَتَذَكَّرُونَ", [S], 107),
    (7, 43, 16): ("وَمَا", "مَا", [S], 107), (7, 75, 0): ("قَالَ", "وَقَالَ", [S], 107),
    (7, 141, 1): ("أَنجَيۡنَٰكُم", "أَنجَاكُم", [S], 108), (9, 100, 17): ("تَحۡتَهَا", "مِن تَحۡتِهَا", [K], 108),
    (9, 107, 0): ("وَٱلَّذِينَ", "ٱلَّذِينَ", [M, S], 108), (10, 22, 2): ("يُسَيِّرُكُمۡ", "يَنشُرُكُمۡ", [S], 108),
    (17, 93, 18): ("قُلۡ", "قَالَ", [K, S], 108), (18, 36, 10): ("مِّنۡهَا", "مِّنۡهُمَا", [M, K, S], 108),
    (18, 95, 2): ("مَكَّنِّي", "مَكَّنَنِي", [K], 108), (21, 4, 0): ("قَالَ", "قُل", [M, K, B, S], 108),
    (21, 30, 0): ("أَوَلَمۡ", "أَلَمۡ", [K], 108), (23, 87, 1): ("لِلَّهِ", "ٱللَّهُ", [B], 108), (23, 89, 1): ("لِلَّهِ", "ٱللَّهُ", [B], 108),
    (23, 112, 0): ("قَٰلَ", "قُلۡ", [F], 109), (23, 114, 0): ("قَٰلَ", "قُلۡ", [F], 109),
    (25, 25, 4): ("وَنُزِّلَ", "وَنُنزِلُ", [K], 109), (26, 217, 0): ("وَتَوَكَّلۡ", "فَتَوَكَّلۡ", [M, S], 110),
    (27, 21, 6): ("لَيَأۡتِيَنِّي", "لَيَأۡتِيَنَّنِي", [K], 110), (28, 37, 0): ("وَقَالَ", "قَالَ", [K], 110),
    (36, 35, 4): ("عَمِلَتۡهُ", "عَمِلَتۡ", [F], 110), (39, 64, 3): ("تَأۡمُرُوٓنِّيٓ", "تَأۡمُرُونَنِيٓ", [S], 110),
    (40, 21, 15): ("مِنۡهُمۡ", "مِنكُمۡ", [S], 110), (40, 26, 12): ("أَوۡ أَن", "وَأَن", [M, K, B, S], 110),
    (42, 30, 4): ("فَبِمَا", "بِمَا", [M, S], 110), (43, 68, 0): ("يَٰعِبَادِ", "يَٰعِبَادِي", [M, S], 111),
    (43, 71, 8): ("تَشۡتَهِيهِ", "تَشۡتَهِي", [K, F, B], 111), (46, 15, 3): ("إِحۡسَٰنًا", "حُسۡنًا", [M, K, B, S], 111),
    (55, 12, 1): ("ذُو", "ذَا", [S], 112), (55, 78, 3): ("ذِي", "ذُو", [S], 112), (57, 10, 29): ("وَكُلّٗا", "وَكُلّٞ", [S], 112),
    (57, 24, 9): ("هُوَ ٱلۡغَنِيُّ", "ٱلۡغَنِيُّ", [M, S], 112), (91, 15, 0): ("وَلَا", "فَلَا", [M, S], 112),
}
# The same letters another way: cut into words elsewhere (61:14, 74:33), a noon written or merged (72:16, 73:20), and the
# one tooth between ض and ظ (81:24). How many of Hafs's words the place takes, then both forms.
JOINED = {
    (61, 14, 4): (2, "أَنصَارَ ٱللَّهِ", "أَنصَارٗا لِّلَّهِ"), (72, 16, 0): (1, "وَأَلَّوِ", "وَأَن لَّوِ"),
    (73, 20, 20): (2, "أَن لَّن", "أَلَّن"), (74, 33, 1): (2, "إِذۡ أَدۡبَرَ", "إِذَا دَبَرَ"), (81, 24, 4): (1, "بِضَنِينٖ", "بِظَنِينٖ"),
}
# Places above where both readers say the same word, so both have Hafs's own English.
SAID_ALIKE = {(72, 16, 0), (73, 20, 20)}
# A long vowel or a letter's own way of being written, though more than an alef, waw or yaa parts the two spellings:
# كَلِمَتُ with an open or a tied taa, the seat of an eased hamzah.
SPELLED = {(7, 137, 12), (6, 19, 18)}


def load(entry: tuple[str, str, bool]) -> list[list[tuple[int, int, int, str]]]:
    """(surah, ayah, word, text) of every word, surah by surah."""
    _, name, engine = entry
    if engine:
        text = json.loads((SOURCES / "Qiraat" / f"Qiraah{name}.json").read_text(encoding="utf-8"))
    else:
        text = json.loads(zlib.decompress((DATA / f"Qiraah{name}.json.deflate").read_bytes(), -15))
    return [[(s, a["id"], i, w) for a in text[str(s)] for i, w in enumerate(words(a["text"]))] for s in range(1, 115)]


def load_hafs() -> tuple[list[list[tuple[int, int, int, str]]], dict[tuple[int, int, int], int]]:
    """Hafs's words, and for each its place among the ayah's tokens as the app splits it (the ۞ is one of them)."""
    quran = json.loads((SOURCES / "Quran.json").read_text(encoding="utf-8"))
    rows, tokens = [], {}
    for surah in quran:
        row = []
        for ayah in surah["ayahs"]:
            index = 0
            for token, word in enumerate(ayah["textArabic"].replace("\u00a0", " ").split()):
                if words(word):
                    row.append((surah["id"], ayah["id"], index, word))
                    tokens[(surah["id"], ayah["id"], index)] = token
                    index += 1
        rows.append(row)
    return rows, tokens


def aligned(left: list, right: list):
    """Pairs of words that stand together, as (left word or None, right word or None), and runs that do not match one
    to one as ([left], [right])."""
    matcher = SequenceMatcher(None, [letters(w[3]) for w in left], [letters(w[3]) for w in right], autojunk=False)
    for tag, i1, i2, j1, j2 in matcher.get_opcodes():
        if tag == "equal" or tag == "replace" and i2 - i1 == j2 - j1:
            for d in range(i2 - i1):
                yield left[i1 + d], right[j1 + d], left[i1 + d + 1][3] if i1 + d + 1 < len(left) else "", \
                    right[j1 + d + 1][3] if j1 + d + 1 < len(right) else ""
        else:
            yield left[i1:i2], right[j1:j2], left[i1][:3] if i1 < len(left) else None, ""


_compare = lru_cache(maxsize=None)(compare)


def against(pair: tuple[list, list]) -> list[tuple]:
    """Every word of `left` that `right` says or writes otherwise: (place, left, right, kinds)."""
    out = []
    for left, right in zip(*pair):
        for one, other, after_one, after_other in aligned(left, right):
            if isinstance(one, list):
                out.append((after_one, " ".join(w[3] for w in one), " ".join(w[3] for w in other), {"apart"}))
                continue
            if one[3] == other[3]:
                continue
            kinds = set(_compare(one[3], other[3], after_one[:5], after_other[:5]))
            if letters(one[3]) != letters(other[3]):
                kinds.add("shape" if shape(one[3]) != shape(other[3]) else "dots")
            if kinds:
                out.append((one[:3], one[3], other[3], kinds))
    return out


def ref(place: tuple[int, int, int]) -> str:
    return f"{place[0]}:{place[1]}"


def measure() -> tuple:
    """Every text against Hafs's, then each imam's two narrators against each other."""
    hafs, tokens = load_hafs()
    texts = [load(entry) for entry in TEXTS]
    with Pool(4) as pool:
        jobs = [(hafs, text) for text in texts] + [(texts[a], texts[b]) for a, b in PAIRS]
        return hafs, tokens, texts, pool.map(against, jobs, chunksize=1)


def build(measured: tuple) -> dict:
    hafs, tokens, texts, results = measured
    hafs_words = sum(len(s) for s in hafs)

    riwayat, readers, joined_readers, unexplained = {}, defaultdict(list), defaultdict(list), []
    joined_words = {(p[0], p[1], p[2] + d): p for p, (count, *_) in JOINED.items() for d in range(count)}
    different: dict[tuple[int, int, int], list[tuple[str, str, int]]] = defaultdict(list)
    for n, (tag, *_rest) in enumerate(TEXTS):
        counts = [Counter() for _ in range(114)]
        basmalah = 0
        for place, one, other, kinds in results[n]:
            row = counts[place[0] - 1]
            if kinds == {"apart"}:
                if place == (1, 1, 0):
                    basmalah = 4                       # numbered as no ayah in this print, and read all the same
                elif letters(one.replace(" ", "")) == letters(other.replace(" ", "")):
                    pass                               # بَعۡدَ مَا in one word or two
                elif place in CITY:
                    readers[place].append(n)
                    row["city"] += 1
                elif place in joined_words:
                    joined_readers[joined_words[place]].append(n)
                else:
                    unexplained.append((tag, place, one, other))
                continue
            said = next((name for name, group in SAID if kinds & group), None)
            if said:
                row[said] += 1
            if "word" in kinds:
                different[place].append((one, other, n))
            if "dots" in kinds:
                row["dots"] += 1
            if "shape" in kinds:
                if place in CITY:
                    readers[place].append(n)
                    row["city"] += 1
                elif place in joined_words:
                    if n not in joined_readers[joined_words[place]]:
                        joined_readers[joined_words[place]].append(n)
                elif without_long_vowels(one) == without_long_vowels(other) or place in SPELLED:
                    row["long"] += 1
                else:
                    unexplained.append((tag, place, one, other))
        # Hafs's print writes the reading of 23:112 and 23:114 with a small alef, so قُلۡ looks like it: told by the vowel.
        for place, one, other, kinds in results[n]:
            if place in ((23, 112, 0), (23, 114, 0)) and "word" in kinds:
                readers[place].append(n)
                counts[place[0] - 1]["city"] += 1
            elif place in ((23, 112, 0), (23, 114, 0)) and "shape" in kinds:
                readers[place].remove(n)
                counts[place[0] - 1]["city"] -= 1
                counts[place[0] - 1]["long"] += 1
        for place, found in joined_readers.items():        # by place, though two of them are two words long
            counts[place[0] - 1]["joined"] += n in found
        riwayat[tag] = {"w": sum(len(s) for s in texts[n]) + basmalah,
                        "s": [[row[field] for field in FIELDS] for row in counts]}
    if unexplained:
        raise SystemExit("ERROR: the letters differ and nothing says why:\n" + "\n".join(map(str, unexplained[:20])))
    if lost := [ref(p) for p in CITY if not readers[p]] + [ref(p) for p in JOINED if not joined_readers[p]]:
        raise SystemExit("ERROR: no text reads the other form at " + ", ".join(lost))

    table = json.loads(lzma.decompress((DATA / "QiraatVariants.json.xz").read_bytes()))
    english = English(table, tokens)
    places = []
    for place in sorted([*CITY, *JOINED]):
        city = place in CITY
        count, one, other = (1, *CITY[place][:2]) if city else JOINED[place]
        read = sorted(readers[place] if city else joined_readers[place])
        here = "".join(letters(w[3]) for w in hafs[place[0] - 1] if w[1] == place[1])
        if letters(one.replace(" ", "")) not in here:
            raise SystemExit(f"ERROR: Hafs does not read {one} at {ref(place)}")
        meanings = english.both(place, count, TEXTS[read[0]][0])
        row = {"s": place[0], "a": place[1], "h": one, "o": other, "k": "city" if city else "joined",
               "r": [TEXTS[n][0] for n in read], "he": meanings[0], "oe": meanings[1]}
        if city:
            row["c"], row["p"] = CITY[place][2], CITY[place][3]
        places.append(row)

    pairs = []
    for (a, b), found in zip(PAIRS, results[len(TEXTS):]):
        said = [kinds for *_, kinds in found if any(kinds & group for _, group in SAID)]
        pairs.append({"a": TEXTS[a][0], "b": TEXTS[b][0], "said": len(said), "word": sum("word" in k for k in said)})
    alike, quoted, own, meanings = english.elsewhere(different)
    return {"v": 1, "fields": FIELDS, "order": [tag for tag, *_ in TEXTS], "hafs": {"w": hafs_words, "s": [len(s) for s in hafs]}, "riwayat": riwayat,
            "places": places, "pairs": pairs, "alike": alike, "quoted": quoted, "own": own, "meanings": meanings}


class English:
    """Where a word read differently has its English: its own row of the table of readings, another ayah's row that
    explains the same two readings, or Hafs's own meaning, the word being only said another way."""

    def __init__(self, table: dict, tokens: dict):
        self.table, self.tokens = table, tokens
        self.own = json.loads(lzma.decompress((DATA / "WordByWord.json.xz").read_bytes()))["en"]
        self.narrator = {row["tag"]: int(key) for key, row in table["transmitters"].items()}
        self.imam = {row["tag"]: row["r"] for row in table["transmitters"].values()}
        self.rows = defaultdict(list)
        for key, junctures in table["ayahs"].items():
            for number, juncture in enumerate(junctures):
                for where, low, high in juncture["seg"]:
                    if low >= 0:
                        surah, ayah = map(int, where.split(":"))
                        for token in range(low, high + 1):
                            self.rows[(surah, ayah, token)].append((key, number))

    def row(self, place: tuple[int, int, int]):
        return self.rows.get((place[0], place[1], self.tokens.get(place, -1)))

    def reads(self, juncture: dict, tag: str) -> int:
        """Which of the row's readings the narrator follows: the one he is named on, else his imam's."""
        by_name = (i for i, r in enumerate(juncture["readings"]) if self.narrator[tag] in r["tm"])
        by_imam = (i for i, r in enumerate(juncture["readings"]) if self.imam[tag] in r["rd"])
        return next(by_name, next(by_imam, -1))

    def reading(self, juncture: dict, tag: str) -> str:
        """The reading's English, once where the row quotes two alike (23:87 and 23:89 are one row)."""
        text = juncture["readings"][self.reads(juncture, tag)]["en"]
        halves = text.strip("“”\"").split("...")
        return halves[0] if len(halves) == 2 and halves[0] == halves[1] else text

    def both(self, place: tuple[int, int, int], count: int, tag: str) -> tuple[str, str]:
        near = [place, *((place[0], place[1], place[2] + d) for d in range(1, count)), (place[0], place[1], place[2] - 1)]
        for spot in near:
            for key, number in self.row(spot) or []:
                juncture = self.table["ayahs"][key][number]
                one, other = self.reading(juncture, ""), self.reading(juncture, tag)
                if one and other:
                    return one, other
        for juncture in self.table["ayahs"].get(ref(place), []):
            if juncture["c"].endswith("M"):
                return self.reading(juncture, ""), self.reading(juncture, tag)
        own = " ".join(self.own[str(place[0])][place[1] - 1][self.tokens[(place[0], place[1], place[2] + d)]] for d in range(count))
        if place not in SAID_ALIKE or not own.strip():
            raise SystemExit(f"ERROR: no English for both readings of {ref(place)}")
        return own, own

    def elsewhere(self, different: dict) -> tuple[dict, dict, dict, dict]:
        def sounds(word: str) -> tuple:
            return tuple(_key(s) for s in _canon(phon(word.replace("رَٰءۡ", "رَأۡ"))) if s[0] != "W")

        def stem(word: str) -> tuple:
            """Without a leading and-, so- or the-, and without the ending vowel: the same word at another ayah."""
            k = list(sounds(word))
            if len(k) > 3 and (k[0][1] in "وف" and k[1][:2] == ("V", "a") or k[0][1] == "ل" and k[1][:2] == ("V", "i")):
                k = k[2:]
            if len(k) > 3 and k[0][:2] == ("C", "ل") and ("ٱ" in word[:4] or "ا" in word[:4]):
                k = k[1:] if k[1][0] == "C" else k
            if k and k[-1][0] in "VN":
                k = k[:-1]
            return tuple((a, b, "" if i == 0 else c) for i, (a, b, c) in enumerate(k))

        def in_a_row_of(where: str, word: str) -> int | None:
            """The ayah's row that quotes the word among several (its place then names only the first)."""
            return next((number for number, juncture in enumerate(self.table["ayahs"].get(where, [])) if letters(word) in
                         {letters(w) for r in juncture["readings"] for w in r["t"].replace("…", " ").replace("...", " ").split()}), None)

        exact, stems = {}, {}
        for place, found in sorted(different.items()):
            if (row := self.row(place)) and "ٱللَّه" not in found[0][0]:
                key, number = row[0]
                for one, other, n in found:
                    hafs, his = (self.reads(self.table["ayahs"][key][number], tag) for tag in ("", TEXTS[n][0]))
                    if hafs != his and min(hafs, his) >= 0:
                        exact.setdefault((sounds(one), sounds(other)), (key, number, hafs, his))
                        stems.setdefault((stem(one), stem(other)), (key, number, hafs, his))

        def explained(one: str, other: str) -> tuple | None:
            pair, bare = (sounds(one), sounds(other)), (stem(one), stem(other))
            return exact.get(pair) or (stems.get(bare) if bare[0] != bare[1] else None)

        alike, quoted, own, counts = defaultdict(list), defaultdict(list), defaultdict(list), Counter()
        for place, found in sorted(different.items()):
            here = ref(place)
            if self.row(place):
                counts["row"] += 1
                continue
            if (number := in_a_row_of(here, found[0][0])) is not None:
                counts["row"] += 1
                quoted[here].append([self.tokens[place], number])
                continue
            readers: dict[tuple, int] = defaultdict(int)
            for one, other, n in found:
                if place == (89, 26, 1):                # one row, at 89:25, for the words of both ayahs
                    row = in_a_row_of("89:25", one)
                    where = ("89:25", row, *(self.reads(self.table["ayahs"]["89:25"][row], tag) for tag in ("", TEXTS[n][0])))
                else:
                    where = explained(one, other)
                if where:
                    readers[where] |= 1 << n
            counts["elsewhere" if readers else "same"] += 1
            if readers:
                alike[here] += [[self.tokens[place], *where, bits] for where, bits in readers.items()]
            else:
                own[here].append(self.tokens[place])
        return dict(alike), dict(quoted), dict(own), {"words": len(different), **counts}


def summary(pack: dict) -> None:
    print("words read differently somewhere:", pack["meanings"], "| places:", Counter(p["k"] for p in pack["places"]))
    for tag, row in pack["riwayat"].items():
        total = Counter()
        for surah in row["s"]:
            total.update(dict(zip(FIELDS, surah)))
        print(f"{tag:28}{row['w']:7}", " ".join(f"{field} {total[field]}" for field in FIELDS))
    print([(p["a"], p["said"], p["word"]) for p in pack["pairs"]])


def main() -> None:
    pack = build(measure())
    body = json.dumps(pack, ensure_ascii=False, separators=(",", ":"), sort_keys=True).encode("utf-8")
    if "--check" in sys.argv[1:]:
        if json.loads(lzma.decompress(OUT.read_bytes())) != json.loads(body):
            raise SystemExit(f"FAILED: {OUT.name} is not what the texts give now: run this script without --check")
        print(f"OK: {OUT.name} matches the twenty texts")
        return
    OUT.write_bytes(lzma.compress(body, format=lzma.FORMAT_XZ, check=lzma.CHECK_CRC32, preset=9 | lzma.PRESET_EXTREME))
    summary(pack)
    print(f"{OUT.name}: {len(body):,} raw -> {OUT.stat().st_size:,} xz")


if __name__ == "__main__":
    main()
