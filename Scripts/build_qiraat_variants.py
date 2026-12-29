#!/usr/bin/env python3
"""Build Resources/Data/Quran/QiraatVariants.json.xz: the annotated variant readings of the
1,411 ayahs that carry them, from the Quran.com qiraat matrix (Quran Foundation), kept as one
compacted source at Quran-Tajweed-Engine/sources/Qiraat/quran-com-qiraat.json.xz.

Each ayah lists its JUNCTURES (the word or words read differently), and each juncture the
READINGS: the reading's text, a transliteration, an English rendering, an explanation where
the source gives one, and WHO reads it - the imams (readers) and, where the two transmitters
of one imam differ, the transmitters. Transmitter ids are mapped onto this app's riwayah tags
so the reader's current riwayah can be picked out.

Junctures are located inside THIS APP's Hafs tokens at build time (the source's `position` is
not a word index): the juncture's words are matched by rasm skeleton against the ayah's
tokens, exactly the way the audit that vetted the source did, and stored as 0-based inclusive
token ranges (-1 when a segment could not be placed, which the UI tolerates).

The reading and juncture texts are stored with their sukoon marks normalized to the app's own
convention (`sukoon.py`): the source writes a real sukoon as U+0652 in some rows and U+06E1 in
others, and types a sukoon onto long vowels, so set beside the app's ayah text in one sheet the
rows looked wrong. Silent letters keep their U+0652. Then `respell` gives each text the Quran's own spelling
(`qiraat_variant_spellings.json`): the source types them in the modern one.

The source is a scrape of Quran.com's own page data, not a published API: the factual layer
(which imam reads what) is classical scholarship, but the English renderings and explanations
are Quran.com's editorial text - clear their use with the Quran Foundation before a release.

    python3 Scripts/build_qiraat_variants.py             # from the source
    python3 Scripts/build_qiraat_variants.py --readers   # only the reader errata, the spelling and our own places, on the table as it stands
"""

from __future__ import annotations

import difflib
import json
import lzma
import pathlib
import re
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from sukoon import normalize_sukoon  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCES = ROOT.parent / "Quran-Tajweed-Engine" / "sources"
SRC = SOURCES / "Qiraat" / "quran-com-qiraat.json.xz"
OUT = ROOT / "Resources" / "Data" / "Quran" / "QiraatVariants.json.xz"
QURAN_JSON = SOURCES / "Quran.json"

# Quran.com transmitter id -> this app's riwayah tag (Settings.Riwayah). Hafs is the empty tag.
TRANSMITTER_TAGS = {
    1: "", 2: "Shubah an Asim",
    3: "Qalun an Nafi", 4: "Warsh an Nafi",
    5: "al-Bazzi an Ibn Kathir", 6: "Qunbul an Ibn Kathir",
    7: "ad-Duri an Abi Amr", 8: "as-Susi an Abi Amr",
    9: "Hisham an Ibn Amir", 10: "Ibn Dhakwan an Ibn Amir",
    11: "Khalaf an Hamzah", 12: "Khallad an Hamzah",
    13: "ad-Duri an al-Kisai", 14: "Abu al-Harith an al-Kisai",
    15: "Ibn Wardan an Abi Jafar", 16: "Ibn Jammaz an Abi Jafar",
    17: "Ruways an Yaqub", 18: "Rawh an Yaqub",
    19: "Ishaq an Khalaf al-Ashir", 20: "Idris an Khalaf al-Ashir",
}

_MARKS = re.compile(r"[ً-ٰۖ-ۭؐ-ؚ࣓-ࣿ]")


def xz_compress(body: bytes) -> bytes:
    dict_size = 1 << 16
    while dict_size < len(body) and dict_size < (1 << 26):
        dict_size <<= 1
    filters = [{"id": lzma.FILTER_LZMA2, "preset": 9 | lzma.PRESET_EXTREME, "dict_size": dict_size}]
    return lzma.compress(body, format=lzma.FORMAT_XZ, check=lzma.CHECK_CRC32, filters=filters)


def skeleton(word: str) -> str:
    """The rasm skeleton the audit compared on: marks off, hamza seats folded, the plural waw's
    silent alef dropped, tatweel gone."""
    w = word.replace("ٰ", "ا").replace("ـ", "")
    w = _MARKS.sub("", w)
    w = re.sub(r"وا$", "و", w)
    w = re.sub("[ٱأإآٲٳ]", "ا", w).replace("ة", "ه").replace("ى", "ي").replace("ئ", "ي").replace("ؤ", "و").replace("ء", "")
    w = w.replace("ک", "ك").replace("ی", "ي").replace("ھ", "ه").replace("ں", "ن")
    return re.sub(r"[^ء-ي]", "", w)


# Errata against the Quran.com matrix: who reads what. Keyed by ayah, then by the reading as it is stored
# (`normalize_sukoon`); the value is the reading's whole attribution, ([imams], [narrators]). An imam is named
# where both his narrators read it so, a narrator where he parts from the other one.
#
# Each was settled by the printed mushafs of the riwayat concerned, which the twenty texts of this app are taken
# from, read beside the table on 2026-12-23 (`Docs/Quran/Qiraat Sources Audit.md`, "2026-12-23"): the source had
# two lists the wrong way round (12:109, 18:86, 24:6, 47:26, 73:9), one imam in another's place (21:35, 19:97,
# 59:2, 43:11), a narrator's reading given to his imam (40:35, 48:29, 81:12), or nobody at all for a reader it
# knows (Hafs at 25:38, 25:75, 27:93 and 104:9; Qalun at 2:189 and 29:41; Hamzah and Khalaf at 5:107; Ibn
# Kathir at 7:44; and 16:43, where the form Hafs recites had an empty list).
VARIANT_READER_ERRATA = {
    "2:164": {"وَتَصۡرِيفِ الرِّيَاحِ": ([1, 5, 6, 7, 8, 9, 10], []), "وَتَصۡرِيفِ الرِّيحِ": ([2, 3, 4], [])},
    "2:189": {"البُيُوتَ": ([6, 9, 10], [1, 4]), "البِيُوتَ": ([1, 2, 3, 4, 8], [2, 3])},
    "2:191": {
        "تُقَاتِلُوهُمۡ - يُقَاتِلُوكُمۡ - قَاتَلُوكُمۡ": ([1, 5, 6, 7, 8, 9, 10], []),
        "تَقۡتُلُوهُمۡ - يَقۡتُلُوكُمۡ - قَتَلُوكُمۡ": ([2, 3, 4], []),
    },
    "2:281": {"تُرۡجَعُونَ": ([1, 2, 3, 4, 5, 6, 7, 8], []), "تَرۡجِعُونَ": ([9, 10], [])},
    "4:162": {"سَنُؤۡتِيهِمۡ": ([1, 4, 5, 6, 7, 8, 9, 10], []), "سَيُؤۡتِيهِمۡ": ([2, 3], [])},
    "5:107": {
        "اِسۡتَحَقَّ عَلَيۡهِمۡ الأَوۡلَيَانِ": ([], [1]),
        "اُسۡتُحِقَّ عَلَيۡهِمۡ الأَوۡلَيَانِ": ([1, 4, 6, 7, 8, 9], []),
        "اُسۡتُحِقَّ عَلَيۡهِمۡ الأَوَّلِينَ": ([2, 3, 10], [2]),
    },
    "6:54": {"أَنَّهُ…فَإِنَّهُ": ([6, 7], []), "إِنَّهُ…فَإِنَّهُ": ([2, 3, 4, 8, 9], [])},
    "6:83": {"دَرَجَاتٍ مَّنۡ": ([2, 3, 4, 5, 10], []), "دَرَجَاتِ مَنۡ": ([1, 6, 7, 8, 9], [])},
    "7:25": {"تُخۡرَجُونَ": ([5, 6, 7, 8, 9], [9]), "تَخۡرُجُونَ": ([2, 3, 4, 10], [10])},
    "7:44": {"أَنۡ لَّعۡنَةُ اللَّهِ": ([5, 7, 9, 10], [6]), "أَنَّ لَعۡنَةَ اللَّهِ": ([1, 2, 3, 4, 6], [5])},
    "10:89": {"تَتَّبِعانِّ": ([2, 3, 4, 5, 6, 7, 8, 9, 10], [9]), "تَتَّبِعَانِ": ([], [10])},
    "11:116": {"بَقِيَّةٍ": ([1, 2, 3, 4, 5, 7, 8, 9, 10], [15]), "بِقۡيَةٍ": ([], [16])},
    "12:109": {"تَعۡقِلُونَ": ([1, 5, 6, 7, 10], []), "يَعۡقِلُونَ": ([2, 3, 4, 8, 9], [])},
    # Yaqub joins the two ayahs with a kasrah; Ruways lifts the word only when he starts from it.
    "14:2": {"اللّٰهِ الَّذِي": ([2, 3, 4, 5, 8, 9, 10], []), "اللّٰهُ الَّذِي": ([1, 6, 7], [])},
    "16:43": {"نُوحِي": ([], [1]), "يُوحَى": ([1, 2, 3, 4, 6, 7, 8, 9, 10], [2])},
    "16:68": {"بُيُوتًا": ([6, 9, 10], [1, 4]), "بِيُوتًا": ([1, 2, 3, 4, 8], [2, 3])},
    "16:80": {"بُيُوتِكُم...بُيُوتًا": ([6, 9, 10], [1, 4]), "بِيُوتِكُم...بِيُوتًا": ([1, 2, 3, 4, 8], [2, 3])},
    "18:86": {"حَمِئَةٍ": ([7, 8, 9, 10], [1]), "حَامِيَةٍ": ([1, 2, 3, 4, 6], [2])},
    "19:74": {"وَرِءۡيًا": ([2, 3, 4, 5, 8, 9, 10], [4, 9]), "وَرِيًّا": ([6], [3, 10])},
    "19:97": {"لِتُبَشِّرَ": ([1, 3, 4, 5, 6, 7, 8, 9, 10], []), "لِتَبۡشُرَ": ([2], [])},
    "21:35": {"تُرۡجَعُونَ": ([1, 2, 3, 4, 5, 6, 7, 8, 9], []), "تَرجِعُونَ": ([10], [])},
    "22:15": {"ثُمَّ لۡيَقۡطَعۡ": ([2, 3, 4, 5, 6, 8], [3, 18]), "ثُمَّ لِيَقۡطَعۡ": ([1, 9], [4, 17])},
    "24:6": {"أَرۡبَعُ": ([2, 3, 4], [1]), "أَرۡبَعَ": ([1, 6, 7, 8, 9, 10], [2])},
    "24:36": {"يُسَبِّحُ": ([2, 3, 4, 6, 7, 8, 9, 10], [1]), "يُسَبَّحُ": ([1], [2])},
    "25:38": {"وَثَمُودَ": ([2, 10], [1]), "وَثَمُودًا": ([1, 3, 4, 6, 7, 8, 9], [2])},
    "25:49": {"مَيۡتًا": ([1, 2, 3, 4, 5, 7, 8, 9, 10], []), "مَيِّتًا": ([6], [])},
    "25:62": {"أَنۡ يَذَّكَّرَ": ([1, 4, 5, 6, 7, 8, 9, 10], []), "أَنۡ يَذۡكُرَ": ([2, 3], [])},
    "25:75": {"وَيُلَقَّوۡنَ": ([1, 6, 7, 8, 9, 10], [1]), "وَيَلۡقَوۡنَ": ([2, 3, 4], [2])},
    "27:93": {"تَعۡمَلُونَ": ([1, 6, 7, 10], [1]), "يَعۡمَلُونَ": ([2, 3, 4, 8, 9], [2])},
    "29:41": {"البُيُوتِ": ([6, 9, 10], [1, 4]), "البِيُوتِ": ([1, 2, 3, 4, 8], [2, 3])},
    "30:19": {"تُخۡرَجُونَ": ([5, 6, 7, 8, 9, 10], [9]), "تَخۡرُجُونَ": ([2, 3, 4], [10])},
    "30:39": {"لِيَرۡبُوَ": ([1, 2, 3, 4, 5, 8, 9], []), "لِتُرۡبُوا": ([6, 7, 10], [])},
    "31:30": {"يَدۡعُونَ": ([2, 3, 4, 9, 10], [1]), "تَدۡعُونَ": ([1, 6, 7, 8], [2])},
    "34:14": {"مِنۡسَأَتَهُ": ([2, 3, 4, 5, 8, 10], [9]), "مِنۡسَأۡتَهُ": ([], [10])},
    "34:52": {"التَّنَاوُشُ": ([1, 6, 7, 8, 10], [1]), "التَّنَاؤُشُ": ([2, 3, 4, 9], [2])},
    "35:9": {"مَيِّتٍ": ([2, 3, 4, 6, 7], [1]), "مَيۡتٍ": ([1, 8, 9, 10], [2])},
    "36:49": {"يَخِصِّمُونَ": ([3, 4, 5, 10], [10]), "يَخَصِّمُونَ": ([7, 8, 9], [9])},
    "36:55": {"شُغُلٍ": ([1, 2, 3, 4, 5, 6, 10], []), "شُغۡلٍ": ([7, 8, 9], [])},
    "36:70": {"لِيُنۡذِرَ": ([2, 3, 4, 5, 8, 9], []), "لِتُنۡذِرَ": ([1, 6, 7, 10], [])},
    "37:123": {"وَإِنَّ إِلۡيَاسَ": ([2, 3, 4, 5, 6, 7, 8, 9, 10], [9]), "وَإِنَّ الۡيَاسَ": ([], [10])},
    "40:35": {"قَلۡبِ": ([2, 3, 4, 5, 6, 7, 8, 10], [9]), "قَلۡبٍ": ([9], [10])},
    "43:11": {"مَيۡتٗا": ([1, 2, 3, 4, 5, 7, 8, 9, 10], []), "مَيِّتٗا": ([6], [])},
    "46:12": {"لِيُنذِرَ": ([2, 3, 4, 5, 9], [6]), "لِتُنذِرَ": ([1, 6, 7, 10], [5])},
    "47:26": {"إِسۡرَارَهُمۡ": ([2, 3, 4], [1]), "أَسۡرَارَهُمۡ": ([1, 6, 7, 8, 9, 10], [2])},
    "48:29": {"فَـآزَرَهُ": ([2, 3, 4, 5, 6, 7, 8, 9, 10], [9]), "فَـأَزَرَهُ": ([], [10])},
    "55:35": {
        "شُوَاظٌ مِنۡ نَارٍ وَنُحَاسٌ": ([1, 2, 3, 4, 5, 6, 7], [17]),
        "شُوَاظٌ مِنۡ نَارٍ وَنُحَاسٍ": ([9], [18]),
        "شِوَاظٌ مِنۡ نَارٍ وَنُحَاسٍ": ([8], []),
    },
    "57:15": {"لَا يُؤۡخَذُ": ([2, 3, 4, 5, 7, 8, 9], []), "لَا تُؤۡخَذُ": ([1, 6, 10], [])},
    "59:2": {"يُخۡرِبُونَ": ([1, 2, 3, 4, 5, 6, 7, 8, 10], []), "يُخَرِّبُونَ": ([9], [])},
    "63:5": {"لَوَّوۡا": ([1, 2, 3, 4, 5, 6, 8, 9], [17]), "لَوَوۡا": ([7], [18])},
    "67:11": {"فَسُحۡقًا": ([1, 2, 3, 5, 7, 8, 9, 10], []), "فَسُحُقًا": ([4, 6], [])},
    "72:5": {"وَأَنَّا": ([1, 2, 3, 4], [1]), "وَإِنَّا": ([6, 7, 8, 9, 10], [2])},
    "72:7": {"وَأَنَّهُمۡ": ([1, 2, 3, 4], [1]), "وَإِنَّهُمۡ": ([6, 7, 8, 9, 10], [2])},
    "72:8": {"وَأَنَّا": ([1, 2, 3, 4], [1]), "وَإِنَّا": ([6, 7, 8, 9, 10], [2])},
    "72:9": {"وَأَنَّا": ([1, 2, 3, 4], [1]), "وَإِنَّا": ([6, 7, 8, 9, 10], [2])},
    "72:10": {"وَأَنَّا": ([1, 2, 3, 4], [1]), "وَإِنَّا": ([6, 7, 8, 9, 10], [2])},
    "72:11": {"وَأَنَّا": ([1, 2, 3, 4], [1]), "وَإِنَّا": ([6, 7, 8, 9, 10], [2])},
    "72:12": {"وَأَنَّا": ([1, 2, 3, 4], [1]), "وَإِنَّا": ([6, 7, 8, 9, 10], [2])},
    "72:13": {"وَأَنَّا": ([1, 2, 3, 4], [1]), "وَإِنَّا": ([6, 7, 8, 9, 10], [2])},
    "73:9": {"رَبُّ": ([6, 7, 8, 9], [1]), "رَبِّ": ([1, 2, 3, 4, 10], [2])},
    "75:37": {"يُمۡنَى": ([10], [1]), "تُمۡنَى": ([1, 2, 3, 4, 6, 7, 8, 9], [2])},
    "81:12": {"سُعِّرَتۡ": ([6, 7], [1, 10, 17]), "سُعِرَتۡ": ([2, 3, 4, 8, 9], [2, 9, 18])},
    "104:9": {"عَمَدٍ": ([1, 6, 7, 8, 9, 10], [1]), "عُمُدٍ": ([2, 3, 4], [2])},
}


# How the Quran writes each reading, by ayah: the source's text (`normalize_sukoon`) and the spelling the app shows.
# The source types the readings in the modern spelling (آيَةٍ, الصِّرَاطَ, نَنۡسَخۡ, إِبۡرَاهِيمَ), the app draws them in the mushaf's
# face beside the ayah itself, so 2,800 of them were respelled on 2026-12-24 from the app's own twenty texts: the
# words the reading's own narrators have at that ayah (ءَايَةٍ, ٱلصِّرَٰطَ, نَنسَخۡ, إِبۡرَٰهِـۧمَ), matched by sound, with no lean or
# softening signs and no stop signs. About 100 words no text of ours has were spelled by hand. No reading was
# changed: every respelled word sounds as the source's does.
SPELLINGS = json.loads((pathlib.Path(__file__).resolve().parent / "qiraat_variant_spellings.json").read_text(encoding="utf-8"))


# The two places where the source types the same word for both readings, though its own note tells them apart:
# (ayah, place, reading), the source's text and the reading it stands for.
SOURCE_SLIPS = {
    ("33:26", 0, 1): ("ٱلرُّعۡبَ", "ٱلرُّعُبَ"),
    ("9:30", 1, 1): ("يُضَـٰهِـُٔونَ", "يُضَٰهُونَ"),
}


def respell(ayahs: dict) -> int:
    """Set the spellings on a table. A text that already has its spelling is left alone; a source text the list
    does not know, still in the modern spelling, stops the run."""
    changed, unknown = 0, []
    for key, places in ayahs.items():
        spelled = SPELLINGS.get(key, {})
        for place in places:
            for row in [place, *place["readings"]]:
                if row["t"] in spelled:
                    row["t"] = spelled[row["t"]]
                    changed += 1
                elif "\u0622" in row["t"] or re.search(r"(?:^| )ال", row["t"]):
                    unknown.append(f"{key} {row['t']}")
    if unknown:
        raise SystemExit("ERROR: no Quran spelling for: " + "; ".join(unknown))
    return changed


def correct_readers(ayahs: dict, transmitters: dict) -> int:
    """Set the errata on a built table and hold the whole table to its rule: every place names each of the
    twenty narrators once, by himself or through his imam. An erratum that finds no reading stops the build,
    so a mark re-normalized upstream can never quietly bring the source's own list back."""
    narrators: dict[int, list[int]] = {}
    for tid, transmitter in transmitters.items():
        narrators.setdefault(transmitter["r"], []).append(int(tid))
    corrected = 0
    for key, fixes in VARIANT_READER_ERRATA.items():
        spelled = SPELLINGS.get(key, {})
        fixes = {spelled.get(text, text): cells for text, cells in fixes.items()}
        places = [j for j in ayahs.get(key, []) if set(fixes) <= {r["t"] for r in j["readings"]}]
        if len(places) != 1:
            raise SystemExit(f"ERROR: the reader errata of {key} match {len(places)} places, not one (did the source's text change?)")
        for reading in places[0]["readings"]:
            if reading["t"] in fixes:
                reading["rd"], reading["tm"] = (sorted(cells) for cells in fixes[reading["t"]])
        corrected += 1
    for key, places in ayahs.items():
        for place in places:
            by_name = [t for r in place["readings"] for t in r["tm"]]
            named = by_name + [t for r in place["readings"] for imam in r["rd"] for t in narrators[imam] if t not in by_name]
            if sorted(named) != sorted(TRANSMITTER_TAGS):
                raise SystemExit(f"ERROR: {key} {place['t']} does not name each of the twenty narrators once")
    return corrected


def locate(words: list[str], tokens: list[str]) -> tuple[int, int] | None:
    """The token range carrying `words` (skeletons), or None."""
    target = [skeleton(w) for w in words if skeleton(w)]
    if not target:
        return None
    haystack = [skeleton(t) for t in tokens]
    n = len(target)
    for i in range(len(haystack) - n + 1):
        if haystack[i:i + n] == target:
            return (i, i + n - 1)
    if n == 1:
        for i, tok in enumerate(haystack):
            if tok and (tok.startswith(target[0]) or tok.endswith(target[0]) or target[0] in tok):
                return (i, i)
    joined = " ".join(target)
    best = (0.0, None)
    for i in range(len(haystack)):
        for length in range(1, min(n + 1, len(haystack) - i) + 1):
            ratio = difflib.SequenceMatcher(a=joined, b=" ".join(haystack[i:i + length])).ratio()
            if ratio > best[0]:
                best = (ratio, (i, i + length - 1))
    return best[1] if best[0] >= 0.72 else None


# Where the word Hafs reads stands twice in its ayah and the source means the later one, by ayah, then by
# that word's `skeleton`. Each was read off the printed texts of the riwayat that differ
# (2026-12-15): at 3:49 it is أَنِّيٓ أَخۡلُقُ that Nafi and Abu Jafar open with a kasrah, not أَنِّي قَدۡ جِئۡتُكُم.
PLACE_ERRATA = {"3:49": {"اني": 10}}

# Hafs, and Asim his imam, in the source's numbering.
HAFS, ASIM = 1, 5


def stands_at(rows: list[dict], tokens: list[str], found: tuple[int, int] | None, key: str) -> tuple[int, int] | None:
    """Where a juncture of one stretch of words stands, by the words Hafs reads in it. The source names a
    juncture by whatever piece of the ayah it pleases (48:6's السَّوۡءِ stands there twice, and 2:259's نُنۡشِزُهَا was
    found inside عُرُوشِهَا), while Hafs's own reading of it is written out in full: 70 junctures stood on a
    word beside their own, or on none at all, until this was asked (2026-12-15)."""
    hafs = next((r for r in rows if HAFS in r["tm"]), None) or next((r for r in rows if ASIM in r["rd"]), None)
    words = [skeleton(w) for w in hafs["t"].split() if skeleton(w)] if hafs else []
    if not words:
        return found
    haystack = [skeleton(t) for t in tokens]
    runs = [i for i in range(len(haystack) - len(words) + 1) if haystack[i:i + len(words)] == words]
    if (fixed := PLACE_ERRATA.get(key, {}).get(" ".join(words))) is not None:
        if fixed not in runs:
            raise SystemExit(f"ERROR: the place erratum for {key} no longer matches its ayah")
        return (fixed, fixed + len(words) - 1)
    if not runs or (found and any(i <= found[1] and i + len(words) - 1 >= found[0] for i in runs)):
        return found
    start = min(runs, key=lambda i: abs(i - found[0])) if found else runs[0]
    return (start, start + len(words) - 1)


def main() -> None:
    source = json.loads(lzma.decompress(SRC.read_bytes()).decode("utf-8"))
    quran = json.loads(QURAN_JSON.read_text(encoding="utf-8"))
    tokens_by_key = {f"{s['id']}:{a['id']}": a["textArabic"].split() for s in quran for a in s["ayahs"]}

    readers = {}
    for rid, reader in source["readers"].items():
        readers[rid] = {"n": reader["name"], "a": reader["abbreviation"], "c": reader["city"], "p": reader["position"]}
    transmitters = {}
    for tid, transmitter in source["transmitters"].items():
        if int(tid) not in TRANSMITTER_TAGS:
            raise SystemExit(f"transmitter {tid} has no riwayah tag")
        transmitters[tid] = {"n": transmitter["name"], "r": transmitter["readerId"], "tag": TRANSMITTER_TAGS[int(tid)]}

    ayahs = {}
    junctures = readings = placed = unplaced = moved = 0
    placed_by_errata: set[str] = set()
    for key, record in source["ayahs"].items():
        if key not in tokens_by_key:
            raise SystemExit(f"{key} is not an ayah of this app")
        packed = []
        for juncture in record["junctures"]:
            segments = []
            for segment in juncture.get("segments") or []:
                seg_key = segment.get("verseKey") or key
                seg_tokens = tokens_by_key.get(seg_key, [])
                span = locate((segment.get("text") or "").split(), seg_tokens)
                if span is None:
                    unplaced += 1
                    segments.append([seg_key, -1, -1])
                else:
                    placed += 1
                    segments.append([seg_key, span[0], span[1]])
            if not segments:
                span = locate((juncture.get("text") or "").split(), tokens_by_key[key])
                segments.append([key, span[0], span[1]] if span else [key, -1, -1])
                placed += 1 if span else 0
                unplaced += 0 if span else 1
            rows = []
            for reading in juncture["readings"]:
                cells = reading.get("matrix") or {}
                text = reading.get("textUthmani") or reading.get("text") or ""
                row = {
                    "t": normalize_sukoon(text),
                    "tr": reading.get("transliteration") or "",
                    "en": reading.get("translation") or "",
                    "ex": ((reading.get("explanation") or {}).get("text") or "").strip(),
                    "rd": sorted(int(r) for r in (cells.get("readers") or [])),
                    "tm": sorted(int(t) for t in (cells.get("transmitters") or [])),
                }
                if reading.get("grammaticalForm"):
                    row["gf"] = reading["grammaticalForm"]
                if reading.get("rootLetters"):
                    row["rt"] = reading["rootLetters"]
                rows.append(row)
                readings += 1
            if len(segments) == 1:
                seg_key, low, high = segments[0]
                span = stands_at(rows, tokens_by_key.get(seg_key, []), (low, high) if low >= 0 else None, key)
                if span and span != (low, high):
                    moved += 1
                    if key in PLACE_ERRATA:
                        placed_by_errata.add(key)
                    segments = [[seg_key, span[0], span[1]]]
                    if low < 0:
                        placed, unplaced = placed + 1, unplaced - 1
            packed.append({
                "t": normalize_sukoon(juncture.get("text") or ""),
                "c": juncture.get("category") or "",
                "seg": segments,
                "readings": rows,
                "note": (juncture.get("commentary") or "").strip(),
            })
            junctures += 1
        if packed:
            ayahs[key] = packed

    if missed := set(PLACE_ERRATA) - placed_by_errata:
        raise SystemExit("ERROR: place errata never moved a juncture: " + ", ".join(sorted(missed)))

    for (key, place, reading), (typed, meant) in SOURCE_SLIPS.items():
        row = ayahs[key][place]["readings"][reading]
        if row["t"] != typed:
            raise SystemExit(f"ERROR: the source no longer types {typed} at {key}")
        row["t"] = meant

    respell(ayahs)
    complete(ayahs)
    corrected = correct_readers(ayahs, transmitters)
    write({"v": 1, "readers": readers, "transmitters": transmitters, "ayahs": ayahs})
    print(f"{len(ayahs)} ayahs, {junctures} junctures ({placed} segments placed, {unplaced} unplaced, {moved} set on Hafs's own word), {readings} readings, {corrected} places corrected")


# Places the source leaves out though the sense changes, found by setting the app's twenty texts against its table
# (Scripts/build_qiraat_letters.py, 2026-12-29). Who reads what is the printed mushafs' and an-Nashr's; the English of
# khalq is Ibn Kathir's (abridged: "nothing but the tales of the ancients"), the rest is Saheeh International's.
OWN_PLACES = {
    "26:137": {
        "t": "خُلُقُ", "c": "A", "seg": [["26:137", 3, 3]],
        "note": "Khuluq is a custom or a way of life; khalq here is something made up. (an-Nashr 2/335; Ibn Kathīr on 26:137.)",
        "readings": [
            {"t": "خُلُقُ", "tr": "khuluqu", "en": "“This is only the custom of the former peoples”", "ex": "", "rd": [1, 2, 3, 5, 7], "tm": []},
            {"t": "خَلۡقُ", "tr": "khalqu", "en": "“This is only the tales of the former peoples”", "ex": "", "rd": [4, 6, 8, 9, 10], "tm": []},
        ],
    },
    "41:44": {
        "t": "ءَأَعۡجَمِيّٞ", "c": "A", "seg": [["41:44", 8, 8]],
        "note": "Two hamzahs ask a question; one hamzah makes it a statement. (an-Nashr 1/366.)",
        "readings": [
            {"t": "ءَأَعۡجَمِيّٞ وَعَرَبِيّٞ", "tr": "ʾa-ʾaʿjamiyyun wa-ʿarabiyyun", "en": "“Is it foreign, and he an Arab?”", "ex": "",
             "rd": [2, 3, 4, 5, 6, 7, 8, 9, 10], "tm": [10]},
            {"t": "أَعۡجَمِيّٞ وَعَرَبِيّٞ", "tr": "ʾaʿjamiyyun wa-ʿarabiyyun", "en": "“It is foreign, and he is an Arab”", "ex": "", "rd": [], "tm": [9]},
        ],
    },
}

# The English of the one place the source gives without any: 19:35, both readings (Saheeh International).
OWN_ENGLISH = {("19:35", "كُن فَيَكُونُ"): "“‘Be,’ and it is”", ("19:35", "كُن فَيَكُونَ"): "“‘Be,’ and it is”"}


def complete(ayahs: dict) -> int:
    """Set the app's own places and English on a table. A reading still without English stops the run."""
    added = 0
    for key, place in OWN_PLACES.items():
        if key in ayahs and all(p["t"] != place["t"] for p in ayahs[key]):
            raise SystemExit(f"ERROR: the source has {key} now: drop it from OWN_PLACES")
        added += key not in ayahs
        ayahs[key] = [json.loads(json.dumps(place, ensure_ascii=False))]
    for key, places in ayahs.items():
        for place in places:
            for reading in place["readings"]:
                reading["en"] = OWN_ENGLISH.get((key, reading["t"]), reading["en"])
                if not reading["en"]:
                    raise SystemExit(f"ERROR: {key} {reading['t']} has no English")
    return added


def write(table: dict) -> None:
    body = json.dumps(table, ensure_ascii=False, separators=(",", ":"), sort_keys=True).encode("utf-8")
    blob = xz_compress(body)
    OUT.write_bytes(blob)
    print(f"{OUT.name}: {len(body):,} raw -> {len(blob):,} xz")


def patch() -> None:
    """Only the reader errata and the Quran's spelling, set on the table as it stands: its English notes carry
    corrections of their own (the transliteration pass) that a build from the source would undo."""
    table = json.loads(lzma.decompress(OUT.read_bytes()).decode("utf-8"))
    print(f"{respell(table['ayahs'])} texts respelled")
    print(f"{complete(table['ayahs'])} places of our own added")
    print(f"{correct_readers(table['ayahs'], table['transmitters'])} places corrected")
    write(table)


if __name__ == "__main__":
    patch() if "--readers" in sys.argv[1:] else main()
