#!/usr/bin/env python3
"""Build Resources/Data/Islam/HisnDuas.json.xz from Tilawa's generated Hisn al-Muslim tables.

Reads src/data/generated/duaDatabase.ts (268 entries, 132 categories, 14 collections; the islamic.app
Dhikr API import) and src/data/generated/duaAudio.ts (hisnmuslim.com recitation URLs) from a Tilawa
checkout and writes one xz JSON pack:

  {"version": 1, "source": {...},
   "categories": [{id, number, label, arabic, count}],
   "collections": [{id, label, arabic, subtitle, icon, tint, entryIds, categoryNumbers}],
   "entries": [{id, number, category, title, arabic, transliteration, translation, notes, benefits,
                repeat, reference, audio}]}

`transliteration_marks.py --packs` then adds the marks, vowels the Arabic, and spells the ayahs it quotes as the
mushaf does (hisn_quran_words.py, which leaves the ordinary spelling in `typed`).

Usage: python3 Scripts/build_hisn_duas.py [/path/to/Tilawa]
"""
import json, lzma, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from transliteration import restyle_hisn  # noqa: E402
import transliteration_packs as MARKS  # noqa: E402

TILAWA = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/Downloads/Islam/Tilawa")
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(HERE, "Resources", "Data", "Islam", "HisnDuas.json.xz")


def block(src, name, kind="["):
    """The JSON array/object assigned to `export const NAME`, trailing commas removed."""
    close = "]" if kind == "[" else "}"
    head = re.search(r"export const " + re.escape(name) + r"\b", src).start()
    open_at = src.index(kind, src.index("=", head))
    # The generator closes every top-level table with the bracket at the start of a line.
    close_at = src.index("\n" + close + ";", open_at) + 1
    text = src[open_at:close_at + 1]
    text = re.sub(r",(\s*[\]}])", r"\1", text)
    return json.loads(text)


def strip(s):
    return re.sub(r"\s+", " ", (s or "")).strip()


def clean_arabic(s):
    """The book's Arabic as the app's face can draw it. The import stretches letters with tatweel
    (قِنـي, عَذابَـكَ, the 1,784 of them all inside words), and the KFGQPC face draws a final ya after one
    broken, its dots in the wrong place (Abu, 2026-12-20: "the yaa in the second word ... look at the
    dots"). It also sets a space before its punctuation (عِبادَك ., اللهِ ، تَوَ), which leaves the mark
    alone at the edge of a line. Both go; the words are unchanged."""
    s = strip(s).replace("\u0640", "")
    return re.sub(r"(?<=[\u0600-\u06FF]) +(?=[.،؛:!؟])", "", s)


def drop_footnotes(text):
    """The book's footnote markers, which the import kept as bare numbers inside the English ("We have
    entered a new day 1 upon the natural religion"): a lone 1 to 4 after a word or a mark, before a space
    or the end. Counts are never bare in this data ("Recite 3x", "three times", "Surah 32")."""
    return re.sub(r"(?<=[A-Za-z,.!?)\]]) ?\b[1-4]\b(?=\s|$)", "", text)


def main():
    src = open(os.path.join(TILAWA, "src/data/generated/duaDatabase.ts"), encoding="utf-8").read()
    cats = block(src, "DUA_DATABASE_CATEGORIES")
    cols = block(src, "DUA_DATABASE_COLLECTIONS")
    ents = block(src, "DUA_DATABASE")
    audio_src = open(os.path.join(TILAWA, "src/data/generated/duaAudio.ts"), encoding="utf-8").read()
    audio = block(audio_src, "DUA_AUDIO_URLS", "{")

    root = {
        "version": 1,
        "source": {
            "name": "Hisn al-Muslim (Fortress of the Muslim) by Sa'id ibn Ali ibn Wahf al-Qahtani, via the "
                    "islamic.app Dhikr API; recitations by hisnmuslim.com; ported from the Tilawa app "
                    "(Jamil Hammoudeh) with permission",
            "url": "https://docs.islamic.app/docs/dhikr-api",
        },
        "categories": [{"id": c["id"], "number": c["number"], "label": c["label"], "arabic": clean_arabic(c["arabicLabel"]),
                        "count": c["count"]} for c in cats],
        "collections": [{"id": c["id"], "label": c["label"], "arabic": clean_arabic(c["arabicLabel"]), "subtitle": c["subtitle"],
                         "icon": c["iconKey"], "tint": c["tint"], "entryIds": c["entryIds"],
                         "categoryNumbers": c["categoryNumbers"]} for c in cols],
        "entries": [{"id": e["id"], "number": e["entryNumber"], "category": e["categoryId"], "title": e["title"],
                     "arabic": clean_arabic(e["arabic"]), "transliteration": strip(e["transliteration"].replace("\n", " ")),
                     "translation": drop_footnotes(strip(e["translation"])), "notes": strip(e["notes"]),
                     "benefits": strip(e["benefits"]), "repeat": e["repeat"], "reference": strip(e["reference"]),
                     "audio": audio.get(e["id"], "")} for e in ents],
    }
    # the app's one transliteration style (Scripts/transliteration_marks.py)
    root = restyle_hisn(root)
    MARKS.hisn(root, MARKS.plainly)
    # The source writes the honorific twice in two chapter titles and their entries ("Prayers upon the
    # Prophet (ﷺ) ﷺ after the tashahhud", "How the Prophet (ﷺ) ﷺ made tasbeeH"): once is the book's.
    # U+0092 is a Windows apostrophe that came through as a control character.
    text = json.dumps(root, ensure_ascii=False, separators=(",", ":")).replace("(ﷺ) ﷺ", "(ﷺ)").replace("\x92", "’")
    raw = text.encode("utf-8")
    with open(OUT, "wb") as f:
        f.write(lzma.compress(raw, preset=9))
    print(f"{len(cats)} categories, {len(cols)} collections, {len(ents)} entries -> {OUT} ({os.path.getsize(OUT)} bytes)")
    # The words said, where the book gives a dua inside its narration (Scripts/hisn_dua_words.py).
    import subprocess
    subprocess.run([sys.executable, os.path.join(os.path.dirname(os.path.abspath(__file__)), "hisn_dua_words.py")],
                   check=True)
    # Where each stands on the app's own hadith shelf, its grades, and its source note put right.
    subprocess.run([sys.executable, os.path.join(os.path.dirname(os.path.abspath(__file__)), "hisn_grades.py")],
                   check=True)


if __name__ == "__main__":
    main()
