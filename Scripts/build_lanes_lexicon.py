#!/usr/bin/env python3
"""Lane's full entry for the roots of the Quran: Resources/Data/Quran/LanesLexicon.lxk.

    python3 -I Scripts/build_lanes_lexicon.py <folder of the XML files>      # writes the pack
    python3 -I Scripts/build_lanes_lexicon.py <folder> --check               # says if the pack is stale
    python3 -I Scripts/build_lanes_lexicon.py <folder> --show "ر ح م"        # prints one entry as the app lays it out
    python3 -I Scripts/build_lanes_lexicon.py <folder> --dropped             # headings left out as another root's

Source: An Arabic-English Lexicon by Edward William Lane (1863 to 1893, public domain), typed by the Perseus
Digital Library (Tufts University) and corrected at github.com/laneslexicon/lexicon_xml. The typed text is under
Creative Commons Attribution-ShareAlike 3.0 (US), so THIS PACK IS TOO: it is not under the app's own license.
Perseus asks for its credit line wherever the text is used; the page and Credits both carry it. What this script
changes: the Buckwalter letters become Arabic ones, each numbered sense starts a paragraph, the arrows and the
long bars that only mattered in print are dropped, headings typed with a wrong letter are put right (MISTYPED), four
remarks that run down a whole people are left out (LEFT_OUT), and only the roots of the Quran are kept.

Layout, little-endian: b"LANE", u16 version (1), u16 blocks, u32 roots, u32 zero;
per block: u32 offset, u32 packed length, u32 raw length, u32 first root id;
per root, in the order of QuranRoots.json.xz: u16 block (0xFFFF: no entry), u16 flags (1: see ATTRIBUTES), u32 start, u32 length in the raw block.
A block is an xz stream of UTF-8. Inside an entry: U+001D starts a word, then its heading, U+001F, its form label,
U+001F; U+001E starts a paragraph, then "" or "2" (a new meaning), U+001F, the text; U+0001 and U+0002 stand around Lane's italics.
"""
import glob
import html
import json
import lzma
import os
import re
import struct
import sys
import unicodedata
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
QURAN = ROOT / "Resources" / "Data" / "Quran"
PACK = QURAN / "LanesLexicon.lxk"
BLOCK = 1024 * 1024
WORD, PARAGRAPH, FIELD, ITALIC, ROMAN = "\x1d", "\x1e", "\x1f", "\x01", "\x02"

LETTERS = dict(zip("'|>&<}AbptvjHxd*rzs$SDTZEg_fqklmnhwYyFNKaui~o`{",
                   "ءآأؤإئابةتثجحخدذرزسشصضطظعغـفقكلمنهوىيًٌٍَُِّْٰٱ"))
SEATS = [("A^", "أ"), ("A_", "إ"), ("A=", "آ"), ("A@", "ا"), ("w^", "ؤ"), ("y^", "ئ"), ("Y^", "ئ"),
         ("^", "\u0654"), ("=", "\u0653"), ("@", "")]
ROMAN_NUMBERS = ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII", "XIII", "XIV", "XV"]


def arabic(text: str) -> str:
    text = html.unescape(text)
    for old, new in SEATS:
        text = text.replace(old, new)
    return unicodedata.normalize("NFC", "".join(LETTERS.get(c, c) for c in text))


def bare(text: str) -> str:
    """A root's letters, every hamza one letter and the last weak letter as a yaa."""
    text = unicodedata.normalize("NFC", text)
    text = re.sub("[\u064b-\u065f\u0670]", "", text)
    text = re.sub("ءء+", "ء", re.sub("[أإآاؤئٱ]", "ء", text).replace("ى", "ي"))
    return re.sub("[^\u0621-\u064a]", "", text)


def spellings(root: str) -> list[str]:
    """How Lane may head a root: a doubled one by two letters, a weak one by either weak letter."""
    letters = ["ء" if c == "ا" else c for c in root.split()]
    out = ["".join(letters)]
    if len(letters) == 3 and letters[1] == letters[2]:
        out.append(letters[0] + letters[1])
    if letters[-1] in "ويء":
        out += ["".join(letters[:-1]) + c for c in "ويء"]
    if len(letters) == 3 and letters[1] in "ويء":
        out += [letters[0] + c + letters[2] for c in "ويء"]
    if len(letters) == 4 and letters[0] == letters[2] and letters[1] == letters[3]:
        out.append(letters[0] + letters[1])
    return list(dict.fromkeys(out))


def form_label(kind: str) -> str:
    kind = re.sub(r"\s+", " ", kind).strip()
    match = re.fullmatch(r"((?:[RQ]\. ?){0,2})(\d+)", kind)
    if not match:
        return ""
    number = ROMAN_NUMBERS[int(match.group(2))]
    return f"Four-letter form {number}" if match.group(1) else f"Form {number}"


TOKEN = re.compile(r"<(/?)([A-Za-z]\w*)([^>]*?)(/?)>|([^<]+)")
SENSE = re.compile(r"(?:―\s*)?-([A-Za-z])(\d+)-")


def entry(raw: str) -> str:
    """One headword of Lane's: its heading, its form, its paragraphs."""
    head, kind, out, stack, before = "", "", [], [], ""
    for closing, tag, attributes, empty, text in TOKEN.findall(raw):
        if tag:
            if closing:
                if stack:
                    last = stack.pop()
                    if last == "italic":
                        out.append(ROMAN)
            elif empty:
                if tag == "G":
                    out.append("[Greek]")
                elif tag == "H":
                    out.append("[Hebrew]")
            else:
                got = dict(re.findall(r'(\w+)="([^"]*)"', attributes))
                if tag == "hi":
                    stack.append("italic")
                    out.append(ITALIC)
                elif tag == "orth" and before == "itype" and set(got) == {"lang"}:
                    stack.append("note")  # a form made by a program, often wrong: in print Lane gives the number alone
                elif tag in ("foreign", "orth") and got.get("lang") == "ar":
                    stack.append("vowel" + got["orig"] if got.get("orig", "")[:1] == "B" else "head" if got.get("extent") == "full" else "arabic")
                elif tag == "H":
                    stack.append("hebrew")
                elif tag in ("itype", "note", "head"):
                    stack.append(tag)
                else:
                    stack.append("plain")
                    if tag in ("row", "L"):
                        out.append(" ")
                before = tag
            continue
        here = stack[-1] if stack else "plain"
        if here.startswith("vowel"):
            out.append("ـ" + LETTERS[here[-1]])  # Lane prints the vowel alone: "aor. ـُ"
        elif here in ("head", "arabic"):
            if text.strip() in ("", "*"):  # a star stands for the heading printed in the margin
                continue
            word = arabic(text).strip()
            if here == "head" and not head:
                head = word
            out.append(text[:1].isspace() * " " + word + text[-1:].isspace() * " ")
        elif here == "itype":
            kind = form_label(text)
        elif here == "hebrew":
            out.append("[Hebrew]")
        elif here not in ("note", "head"):
            out.append(html.unescape(text).replace("XXX", "[Hebrew]"))
    body = "".join(out).replace("↓", " ")
    body = re.sub(r"\s*\u2014\s*", ", ", body)
    parts, label, spot = [], "", 0
    for match in SENSE.finditer(body):
        parts.append((label, body[spot:match.start()]))
        label, spot = (match.group(2) if match.group(1).isupper() else ""), match.end()
    parts.append((label, body[spot:]))
    lines = []
    for label, text in parts:
        text = tidy(text)
        if re.sub(r"[\W_]", "", text):
            lines.append(PARAGRAPH + label + FIELD + text)
    return WORD + head + FIELD + kind + FIELD + "".join(lines) if lines else ""


def tidy(text: str) -> str:
    text = text.replace("―", " ")
    text = re.sub(r"\s+", " ", text)
    text = re.sub(ITALIC + r"(\s*)" + ROMAN, r"\1", text)
    text = re.sub(ROMAN + r"(\s*)" + ITALIC, r"\1", text)
    text = re.sub(ITALIC + r"(\s+)", r"\1" + ITALIC, text)
    text = re.sub(r"(\s+)" + ROMAN, ROMAN + r"\1", text)
    text = re.sub(r"\s+", " ", text)
    text = re.sub(r"\s+([,;:.)\]])", r"\1", text)
    text = re.sub(r"([(\[])\s+", r"\1", text)
    return text.strip()


def lexicon(folder: str) -> dict[str, list[str]]:
    """Every article of Lane's, by its root's letters."""
    articles = defaultdict(list)
    for path in sorted(glob.glob(os.path.join(folder, "*.xml"))):
        text = Path(path).read_text(encoding="utf-8")
        for piece in re.split(r"(?=<div2\b)", text)[1:]:
            title = re.match(r'<div2[^>]*?\bn="([^"]*)"', piece)
            if not title:
                continue
            names = [bare(arabic(n)) for n in re.split(r"\s+and\s+|\s+or\s+|,|&amp;c\.?|\(|\)|\s+", title.group(1)) if n.strip()]
            entries = re.findall(r"<entryFree\b[^>]*>(.*?)</entryFree>", piece, re.S)
            for name in dict.fromkeys(n for n in names if n):
                articles[name].append(entries)
    return articles


def quran_roots() -> list[str]:
    return [row[0] for row in json.loads(lzma.open(QURAN / "QuranRoots.json.xz").read())["roots"]]


def holds(word: str, letters: list[str]) -> bool:
    """Whether a heading carries the letters in their order."""
    spot = 0
    for letter in word:
        if spot < len(letters) and letter == letters[spot]:
            spot += 1
    return spot == len(letters)


def steady(root: str) -> list[str]:
    """A root's letters that no form of it changes: not a hamza or a weak letter, a doubled one once."""
    letters = [c for c in ("ء" if c == "ا" else c for c in root.split()) if c not in "ويء"]
    return letters[:-1] if len(letters) > 1 and letters[-1] == letters[-2] else letters


def heading(text: str) -> str:
    return text[1:].split(FIELD, 1)[0]


# Articles typed inside the one before them, their own title lost.
SWALLOWED = {"د ب ر": "دبخ"}
# Words of another root typed into a root's article, by their headings.
STRANGERS = {
    "د ب ر": ["دبّخ", "دُبَّاخٌ"],
    "ر د د": ["قُنْفُذٌ", "تَقَى", "اتّقى", "مَا اَتْقَاهُ لِلّٰهِ", "تُقًى", "تُقَاةٌ", "تَقِىٌّ", "تَقِيَّةٌ", "تَقْوَى", "هُوَ أَتْقَى مِنْ فُلَانٍ"],
    "س م م": ["قُنْفُذٌ", "تَقَى", "اتّقى", "مَا اَتْقَاهُ لِلّٰهِ", "تُقًى", "تُقَاةٌ", "تَقِىٌّ", "تَقِيَّةٌ", "تَقْوَى", "هُوَ أَتْقَى مِنْ فُلَانٍ"],
    "ق س س": ["تَخِمَ", "تاخم", "اتخمهُ", "اتّخم", "تَخْمٌ", "تُخْمٌ", "تُخَمَةٌ", "تَخُومٌ", "تُخُومٌ", "تَخُومَةٌ", "طَعَامٌ مَتْخَمَةٌ", "مُتَاخِمٌ"],
    "ت ي ن": ["تَاهَ", "تيّههُ", "مَا أَتْيَهَهُ", "استتاههُ", "تَيْهٌ", "تِيهٌ", "تَيْهَآءُ", "تَيَّاهٌ", "تَائِهٌ", "مَتْيَهٌ", "مِتْيَهٌ", "مَتِيهَةٌ", "تَيْهَانٌ", "تَيَّهَانٌ", "هُوَ أَتْيَهُ النَّاسِ"],
    "ج س م": ["جسو", "جَسَا", "جاساهُ", "يَدٌ جَاسِيَةٌ"],
}
# Headings typed with a wrong letter, seen against their root (mostly one dot).
MISTYPED = """
ف خ ر:افغرهُ=افخرهُ|ط ع م:تطاعيوا=تطاعموا|ن ب ت:تِنْبِيثٌ=تِنْبِيتٌ|ق ل ل:اِسْنَفَلَّ=اِسْتَقَلَّ|ط م ع:مَظْمَعٌ=مَطْمَعٌ|ق ر ي:اِفْتَرَى=اِقْتَرَى
ف ز ع:فَازِغٌ=فَازِعٌ|م ز ج:تمازخا=تمازجا|ح ذ ر:احدارّ=احذارّ|ق د ح:تقاذحا=تقادحا|ن ح ر:المُنْخُورُ=المُنْحُورُ|ك ذ ب:تكدّب=تكذّب
خ ف ف:احفّ=اخفّ|ف ت ر:مُقْتِرٌ=مُفْتِرٌ|ق و ي:فُوَّةٌ=قُوَّةٌ|خ ص ف:مِخْصَبٌ=مِخْصَفٌ|س ح ل:اشحل=اسحل|ن ف ق:تَنَفَّفَتِ=تَنَفَّقَتِ
ق ر ر:فِرِّيَّةٌ=قِرِّيَّةٌ|ن ف ث:مَنْفُوتٌ=مَنْفُوثٌ|ج ر ر:احترّ=اجترّ|ح ب ب:تجبّب=تحبّب|ع ق م:مَقْعُومَةٌ=مَعْقُومَةٌ|ن ف د:انقدهُ=انفدهُ
ص م ت:مُضْمَتٌ=مُصْمَتٌ|ح د ب:حَذَبَةٌ=حَدَبَةٌ|ر ج ف:رَجْعَةٌ=رَجْفَةٌ|ب ه ل:استبلها=استبهلها|ل ف ح:لُقَّاحٌ=لُفَّاحٌ|ق ر ع:قُوْعَةٌ=قُرْعَةٌ
ن ع م:مُنَعَّلٌ=مُنَعَّمٌ|ك ث ر:أَكْثَزِىٌّ=أَكْثَرِىٌّ|ج ل س:تجاسلوا=تجالسوا|غ د و:غُذُوٌّ=غُدُوٌّ|ب س ر:ايسر=ابسر|ق ن و:فِنْوَةٌ=قِنْوَةٌ
ق ن ي:فِنْوَةٌ=قِنْوَةٌ|خ ب ث:تحابث=تخابث|ن ض ج:نَضْخٌ=نَضْجٌ|ش ق ق:شافَّةٌ=شاقَّةٌ|ذ ن ب:دُنَابَةٌ=ذُنَابَةٌ|ف ض و:افصى=افضى
ن خ ر:مَنْجَرٌ=مَنْخَرٌ|د م غ:مَدْمُوعٌ=مَدْمُوغٌ|س ط ح:انسح=انسطح
"""


# Four remarks that run down a whole people, left out: (root, from, up to). The page says so.
LEFT_OUT = [
    ("ع ذ ر", "And in a trad. (O, TA) of the Prophet (O) it is said, اليَهُودُ", "And it is said in a prov., إِنَّهُ لَبَرِىْءُ"),
    ("س و د", "السُّودَانُ is said in the R to denote", "And the epithet أَسْوَدُ is also applied"),
    ("ف ل ك", "resembling the Zenj;", "or large in the buttocks."),
    ("ب ر ر", "and another people, [the Colobi", "[There are various"),
]
# What Allah says of Himself, and His names, that a dictionary may explain as a figure of speech: the page says the
# app does not follow that (Docs: where scholars differ on creed the app keeps to the attributes as they are).
ATTRIBUTES = set("""ر ح م|ع ج ب|ش ك ر|س و ي|ك ر س|ع ر ش|ص ب ع|ب ر ر|ق ب ض|ب س ط|س ب ح|ع ل و|ع ي ن|و ج ه|ن ز ل|غ ض ب|ح ب ب|ر ض و|ض ح ك
ن ف س|س و ق|ج ن ب|ق ر ض|ف ت ح|ر ف ع|خ ف ض|ب د و|ح ي ي|م ك ر|ك ي د|ه ز ا|س خ ر|م ن ن|ل ط ف|و د د|ق د م|ا ت ي|ج ي ا|ن س ي|ا س ف|ص ل و|ق ر ب
ر ا ف|ح ل م|غ ف ر|س خ ط|م ق ت|ك ر ه|ف ر ح|خ د ع|ي م ن|ن و ر|ك ب ر|ع ظ م|ظ ه ر|ب ط ن|ص م د|ق ه ر|ج ب ر|ح ق ق|ر ض ي|ا س ي|ل ع ن|ك ل م|س م ع|ب ص ر
ر ا ي|ن ظ ر|ق و ل|خ ل ل|ف و ق|ن د و|ح ن ن""".replace("\n", "|").split("|"))


def decent(root: str, text: str) -> str:
    for name, start, end in LEFT_OUT:
        if name == root and start in text.replace(ITALIC, "").replace(ROMAN, ""):
            marks = f"[{ITALIC}{ROMAN}]*"
            loose = lambda words: marks.join(re.escape(c) for c in words)
            text, count = re.subn(loose(start) + ".*?(?=" + loose(end) + ")", "", text, flags=re.S)
            assert count == 1, (root, start)
    return text


def mended(root: str, text: str) -> str:
    """The heading, and the same word where it opens the text, without its typing slip."""
    for row in MISTYPED.replace("\n", "|").split("|"):
        if row.startswith(root + ":"):
            wrong, right = (unicodedata.normalize("NFC", w) for w in row.split(":")[1].split("="))
            if heading(text).split(" ")[0] == wrong:
                text = text.replace(wrong, right, 2)
    return text


def laid_out(folder: str) -> tuple[list[str], list[str], list[str]]:
    articles, roots, out, missing, dropped = lexicon(folder), quran_roots(), [], [], []
    for root in roots:
        found = []
        for name in [SWALLOWED[root]] if root in SWALLOWED else spellings(root):
            found = [text for article in articles.get(name, []) for text in map(entry, article) if text]
            if found:
                break
        letters, strangers = root.split(), {unicodedata.normalize("NFC", w) for w in STRANGERS.get(root, [])}
        kept = [decent(root, mended(root, text)) for text in found if heading(text) not in strangers]
        if len(letters) == 4 and letters[:2] == letters[2:]:
            # Lane keeps damdama under damma: of that article only the words with all four letters are this root's.
            kept = [text for text in kept if holds(bare(heading(text)), steady(root))] or kept
        # A piece with no heading and no form goes on with the word before it.
        whole, pointer = [], re.compile(FIELD + r"See [^.]{0,15}Supplement\.?$")
        for text in kept:
            if text.startswith(WORD + FIELD + FIELD):
                if whole:
                    whole[-1] += text[3:]
                elif not pointer.search(text):
                    whole.append(WORD + root.replace(" ", "") + text[1:])
            else:
                whole.append(text)
        kept = whole
        # "See Supplement" points at pages Lane never finished, and a few entries hold nothing but such pointers.
        kept = [text for text in kept if not pointer.search(text)]
        if len(re.findall(r"[A-Za-z]{2,}", re.sub(WORD + "[^" + PARAGRAPH + "]*", "", "".join(kept)))) < 14:
            kept = []
        names = {heading(text) for text in kept} | {""}
        dropped += [f"{root}: {heading(text)}" for text in found if heading(mended(root, text)) not in names]
        out.append("".join(kept))
        if not kept:
            missing.append(root)
    return out, missing, dropped


def packed(entries: list[str]) -> bytes:
    blocks, rows, current = [], [], b""
    first = 1
    for number, text in enumerate(entries, 1):
        raw = text.encode("utf-8")
        if current and len(current) + len(raw) > BLOCK:
            blocks.append((first, current))
            current, first = b"", number
        rows.append((len(blocks), len(current), len(raw)) if raw else (0xFFFF, 0, 0))
        current += raw
    blocks.append((first, current))
    squeezed = [lzma.compress(raw, format=lzma.FORMAT_XZ, check=lzma.CHECK_CRC32, preset=9 | lzma.PRESET_EXTREME) for _, raw in blocks]
    offset = 16 + 16 * len(blocks) + 12 * len(rows)
    table = b""
    for (start, raw), blob in zip(blocks, squeezed):
        table += struct.pack("<IIII", offset, len(blob), len(raw), start)
        offset += len(blob)
    return (struct.pack("<4sHHII", b"LANE", 1, len(blocks), len(rows), 0) + table
            + b"".join(struct.pack("<HHII", block, root in ATTRIBUTES, start, length) for root, (block, start, length) in zip(quran_roots(), rows)) + b"".join(squeezed))


def unpacked(blob: bytes) -> list[str]:
    magic, version, blocks, count, _ = struct.unpack_from("<4sHHII", blob)
    assert magic == b"LANE" and version == 1
    raws = []
    for i in range(blocks):
        offset, size, length, _ = struct.unpack_from("<IIII", blob, 16 + 16 * i)
        raws.append(lzma.decompress(blob[offset:offset + size]))
        assert len(raws[-1]) == length
    out = []
    for i in range(count):
        block, _, start, length = struct.unpack_from("<HHII", blob, 16 + 16 * blocks + 12 * i)
        out.append("" if block == 0xFFFF else raws[block][start:start + length].decode("utf-8"))
    return out


def readable(text: str) -> str:
    return (text.replace(WORD, "\n\n## ").replace(PARAGRAPH, "\n  ¶").replace(FIELD, " | ").replace(ITALIC, "_").replace(ROMAN, "_"))


def main() -> None:
    folder, options = sys.argv[1], sys.argv[2:]
    entries, missing, dropped = laid_out(folder)
    if options[:1] == ["--dropped"]:
        print("\n".join(dropped))
        return
    if options[:1] == ["--show"]:
        print(readable(entries[quran_roots().index(options[1])]))
        return
    if options[:1] == ["--check"]:
        stale = not PACK.exists() or unpacked(PACK.read_bytes()) != entries
        print("stale: run it without --check" if stale else "up to date")
        sys.exit(stale)
    blob = packed(entries)
    assert unpacked(blob) == entries
    PACK.write_bytes(blob)
    print(f"{len(entries) - len(missing):,} of {len(entries):,} roots, {sum(map(len, entries)):,} characters, {len(blob):,} bytes")
    print("no entry:", ", ".join(missing))


if __name__ == "__main__":
    main()
