#!/usr/bin/env python3
"""Find a capital, or a digit, inside a word in any text the app ships.

Abu, 2026-12-25: "check all random capitals in the middle of the word throughout the whole app". They came from three places:
the app's own old way of writing Arabic letters ("Hamzatul-WaSl"), typing slips in the hadith books ("GlorioUS", "bu8t"), and
scanning slips in the tafsirs ("nAllah's", "a1-Qur'an"). Each has its fixer, and this looks at the result, whichever file it is in:

    translation_marks.py          the app's own words, in 15 languages (Localizable.xcstrings)
    hadith_english_names.py       the hadith books and their chapter titles (run by transliteration_packs.py)
    tafsir_english_slips.py       the English tafsirs, and the English introductions to the surahs
    transliteration_packs.py      the duas' collections and chapters (HISN_CAPTIONS, HISN_LABELS)

It opens every pack, table and dictionary in Resources/Data, the catalogs and the Siri phrases, and prints each word it doubts with
the words around it. It exits 1 if there is one. Names that do have a capital inside ("iPhone", "HadeethEnc") are OWN_NAMES in
translation_marks.py; what the books really say is KEPT below.

    python3 Scripts/qa/inner_capitals.py [part of a file name …]
"""
import collections
import json
import lzma
import re
import subprocess
import sys
import zlib
from multiprocessing import Pool
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "Scripts"))
sys.dont_write_bytecode = True
import reblock_packs as packs  # noqa: E402
import translation_marks as marks  # noqa: E402

DATA = ROOT / "Resources/Data"
# No words to read: sounds and strokes, numbers, search tables of folded letters, and the maps.
SKIP = re.compile(r"\.svec|\.jpg|\.usdz|\.png|WordTimings|SearchWords|Vocabulary|TafsirKeywords|CrossLanguageLexicon|HadithLexicon|SimilarHadiths|IsnadTrees|"
                  r"quran-search|WordAlignment|SimilarAyah|SearchParts|WorldLand|ArabicGrades|HadithPictures|LetterStrokes|\.solidpack|/Lines|/Tajweed[A-Z]\w+\.json\.deflate|"
                  r"/Qiraah|manifest\.json|surah-stats|QuranMetadata|Airport|qiraat\.qpk")
# HadeethEnc.com lets an app use its text on one condition, that nothing in it is changed. The first four are its own slips.
# Then a grader in Musnad Aḥmad, which HadithNarrators draws as al-Bukhārī, and the names of papers, sites and their writers in
# the sources of the Miracles pages and the credits; "htmlThis" is where one footnote of the Clear Quran ends and the next begins.
KEPT = re.compile(r"^(?:ShakI|aI-Gharqad|alHijjah|Allah'sAllah's|alBukhari|PubMed|LiveScience|LifeSpa|WebMD|McCraty|LaCasse|Attribution-ShareAlike|OnePath|MacIntyre|McLeod|spa5k|wordOfDay|htmlThis|POWs|[XVI]+e)$")
# The colour of a word in a grammar example, never shown: "{timePlaceObject|at night}".
TAG = re.compile(r"\{[A-Za-z]+\|")
# Behind the sign of an ayn or a hamza, "AwzāʿĪ", "thisʿAbdullāh", and two that open a word, "DĀwūd" (2026-12-26: the marks had
# hidden some 90 of them in the hadith books). A heading all in capitals has no small letter: RAKʿAHS.
SMALL, BIG = "a-zāīūḥṣḍṭẓ", "A-ZĀĪŪḤṢḌṬẒ"
SIGNED = re.compile(rf"(?<![{SMALL}{BIG}ʿʾ])(?=[{SMALL}{BIG}ʿʾ]*[{SMALL}])[{SMALL}{BIG}ʿʾ]*[{SMALL}{BIG}][ʿʾ][{BIG}][{SMALL}{BIG}ʿʾ]*"
                    rf"|(?<![\w{SMALL}{BIG}ʿʾ'’/=.-])[ʿʾ]?[{BIG}]{{2}}[ʿʾ]?[{SMALL}][{SMALL}ʿʾ]*(?![\w{BIG}])|(?<=[lrnszdtṣḍṭẓh]-)[{BIG}]{{2}}[{SMALL}][{SMALL}ʿʾ]*(?![\w{BIG}])")
DIGIT = re.compile(r"(?<![A-Za-z0-9À-ɏḀ-ỿ/#:._\-%&=])[A-Za-zÀ-ɏḀ-ỿ]+[0-9][A-Za-zÀ-ɏḀ-ỿ]+(?![A-Za-z0-9])")


class AnyQpk(packs.Qpk):
    """A .qpk of a kind reblock_packs does not take apart: its bytes are enough here."""

    def _parse_eager(self):
        pass


def lzfse(data):
    done = subprocess.run(["compression_tool", "-decode", "-a", "lzfse"], input=data, capture_output=True)
    return done.stdout


def blobs(path):
    """The file as plain bytes, however it was packed."""
    data, name = path.read_bytes(), path.name
    if name.endswith(".hpk"):
        for texts in packs.Hpk(data).text_rows():
            yield from (bytes(text) for text in texts[1:])      # the first is the Arabic
    elif name.endswith(".tpk"):
        yield from (block["raw"] for block in packs.Tpk(data).blocks)
    elif name.endswith(".qpk"):
        pack = AnyQpk(data, "any")
        yield from [bytes(pack.eager)] + [block["raw"] for block in pack.blocks]
    elif name.endswith(".xz"):
        yield lzma.decompress(data)
    elif name.endswith(".lzfse"):
        yield lzfse(data)
    elif name.endswith(".deflate"):
        yield zlib.decompress(data, -15)
    elif name.endswith(".henc"):
        at = data.find(b"\xfd7zXZ")
        while at >= 0:
            yield lzma.LZMADecompressor().decompress(data[at:])
            at = data.find(b"\xfd7zXZ", at + 6)
    else:
        yield data


def look(path):
    found, seen = [], 0
    if path.suffix == ".xcstrings":
        catalog = json.loads(path.read_text(encoding="utf-8"))["strings"]
        texts = [leaf for entry in catalog.values() for loc in entry.get("localizations", {}).values() for leaf in values(loc)]
    elif path.suffix == ".strings":
        texts = [re.sub(r"\$\{\w+\}", "", value) for value in re.findall(r'(?m)^"[^"]*" = "([^"]*)";', path.read_text(encoding="utf-8"))]
    elif ".json" in path.name:
        # Text has a space in it, or marks; what has neither is an id the code reads ("ayatAlKursi").
        texts = [text for blob in blobs(path) for text in leaves(json.loads(blob)) if " " in text or not text.isascii()]
    else:
        # In a pack the byte before or after a text can be the length of one, and look like a letter: "Good hadithA".
        packed = path.suffix in (".henc", ".qpk", ".tpk", ".bin") or ".bin." in path.name
        ends = re.compile(r"^.(?=[A-Z])|[A-Z]$" if packed else r"(?!)")
        texts = (ends.sub("", piece.decode("utf-8", "ignore")) for blob in blobs(path) for piece in re.split(rb"[\x00-\x1f]", blob) if len(piece) > 2)
    for text in texts:
        seen += 1
        text = TAG.sub("{", text)
        for match in marks.WORD.finditer(text):
            word = match[0].strip("-'’‘")
            if len(word) > 2 and marks.has_capital_inside(word) and not KEPT.search(word):
                found.append((word, text[max(0, match.start() - 40):match.end() + 30]))
        found += [(m[0], text[max(0, m.start() - 40):m.end() + 30]) for m in SIGNED.finditer(text) if not KEPT.search(m[0])]
        found += [(m[0], text[max(0, m.start() - 40):m.end() + 30]) for m in DIGIT.finditer(text) if not KEPT.search(m[0])]
    return str(path.relative_to(ROOT)), seen, found


def leaves(node):
    """The texts of a pack, without the plain keys an article keeps beside its words to find them in another language."""
    if isinstance(node, str):
        yield node
    elif isinstance(node, dict):
        for name, child in node.items():
            if name not in ("titleKey", "headingKey", "textKey"):
                yield from leaves(child)
    elif isinstance(node, list):
        for child in node:
            yield from leaves(child)


def values(node):
    if isinstance(node, dict):
        if isinstance(node.get("value"), str):
            yield node["value"]
        for child in node.values():
            yield from values(child)


def main():
    asked = [arg for arg in sys.argv[1:] if not arg.startswith("-")]
    paths = sorted(p for p in DATA.rglob("*") if p.is_file() and not p.name.startswith(".")) + sorted((ROOT / "Resources").glob("*.xcstrings")) \
        + sorted((ROOT / "Resources").rglob("AppShortcuts.strings"))
    paths = [p for p in paths if (any(a in str(p) for a in asked) if asked else not SKIP.search(str(p)))]
    total = 0
    with Pool(4) as pool:
        for name, seen, found in pool.imap(look, paths):
            total += len(found)
            print(f"{name}: {seen} texts" + (f", {len(found)} to look at" if found else ""), flush=True)
            for word, count in collections.Counter(word for word, _ in found).most_common(400):
                print(f"    {word}{f' x{count}' if count > 1 else ''} | {next(around for w, around in found if w == word)}")
    print("no capital inside a word" if not total else f"{total} to look at")
    sys.exit(1 if total else 0)


if __name__ == "__main__":
    main()
