#!/usr/bin/env python3
"""Build Resources/Data/Quran/SaheehNotes.bin: Saheeh International's own footnotes (2026-12-25).

The translators' notes, as QuranEnc.com publishes them for Noor International Center. QuranEnc lets a text be
published again on these terms: nothing in it changed, the publisher and QuranEnc.com named, the version given,
and the latest version kept to. So every note's words are carried exactly as published, less the "[n] " in front
of it: the source numbers its notes across the whole Quran (1 to 1,908), the app counts 1, 2, 3 afresh in each
ayah. The credits page says both. Scripts/qa/quran_translations_check.py fails when a newer version is out.

The app's own Saheeh text is an older edition: 1,121 ayahs have other words here and there ("sanctify You" where
the new one has "declare Your perfection"), and that text is not changed. So a mark cannot be copied by its
place in the line. Each is put after the same WORD, by matching the two texts word by word; the few whose word
the older edition does not have are ruled on by hand in PLACED, and those whose note no longer fits the app's
wording are named in LEFT_OUT and not shipped.

    python3 Scripts/build_translation_notes.py saheeh.csv       build from QuranEnc's file and write
    python3 Scripts/build_translation_notes.py --fetch          download the latest version first
    python3 Scripts/build_translation_notes.py saheeh.csv --check    compare with what ships, write nothing

The file, little endian: "XSN1", the version (8 bytes, padded), the ayah count and the mark count (u32 each);
per noted ayah its ordinal, its first mark and its text's length in UTF-16 units (u16 each); per mark its place
in that text in UTF-16 units (u16); per mark, and once more at the end, where its note starts in the texts
(u32); then the texts, UTF-8. The app draws no mark in a text whose length is not the one written here, so a
translation edited later can lose its marks but never carry one in the middle of a word.
"""
import csv
import difflib
import io
import json
import re
import struct
import sys
import unicodedata
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "Scripts"))
import compress_shipped as SHIP          # noqa: E402
import reblock_packs as PACKS            # noqa: E402

OUT = ROOT / "Resources/Data/Quran/SaheehNotes.bin"
MARK = re.compile(r"\[(\d+)\]")

# "surah:ayah" -> {which note of the ayah (from 1): the app's words it goes after}. "" is the end of the ayah.
PLACED = {
    "2:30": {2: 'sanctify You?"'}, "2:104": {1: '"Unthurna"'}, "2:136": {1: "the Descendants"},
    "2:255": {2: "[all] existence."}, "3:2": {1: ""}, "4:34": {4: "strike them."}, "6:18": {2: "[with all]."},
    "6:103": {3: ""}, "6:116": {1: ""}, "6:125": {1: "misguide"}, "9:60": {1: "collect [zakah]"}, "11:1": {2: ""},
    "12:66": {1: ""}, "18:47": {1: "prominent,"}, "18:86": {1: "mud,"}, "19:61": {1: ""}, "20:111": {1: "existence."},
    "22:63": {2: ""}, "31:17": {1: ""}, "33:55": {1: "possess."}, "41:41": {1: "message"}, "41:45": {2: "word"},
    "42:39": {1: ""}, "42:43": {1: ""}, "51:10": {1: ""}, "58:2": {1: "thihar"}, "59:23": {4: "Bestower of Faith,"},
    "59:24": {2: "Inventor,"}, "67:16": {1: "heaven"}, "72:4": {1: "one"}, "73:17": {1: ""}, "79:22": {1: ""},
    "86:11": {1: ""}, "86:12": {1: ""}, "100:11": {1: ""},
}
# Notes on words the app's edition does not have: each explains a wording the reader would not see.
LEFT_OUT = {"15:80": {1}, "27:88": {1}, "46:34": {1}}


def fetch():
    head = {"User-Agent": "Mozilla/5.0"}
    listing = urllib.request.Request("https://quranenc.com/api/v1/translations/list/en", headers=head)
    entry = next(t for t in json.load(urllib.request.urlopen(listing, timeout=60))["translations"]
                 if t["key"] == "english_saheeh")
    version = re.sub(r"^v?", "", str(entry["version"]))
    link = f"https://quranenc.com/downloads/csv/english_saheeh_v{version}-csv.1.csv"
    return urllib.request.urlopen(urllib.request.Request(link, headers=head), timeout=120).read().decode("utf-8-sig")


def source(text):
    version = re.search(r"\(v([\d.]+)-csv", text).group(1)
    rows = list(csv.DictReader(io.StringIO(text[text.index("id,sura,aya"):])))
    if len(rows) != 6236:
        sys.exit(f"{len(rows)} ayahs in the source, not 6236")
    return version, rows


def app_text(line=2):
    """The app's own text: 2 is Saheeh International, 3 the Clear Quran (Scripts/build_clear_quran.py)."""
    quran = PACKS.Qpk((ROOT / "Resources/Data/Quran/quran.qpk").read_bytes(), "quran")
    return [bytes(record[line]).decode() for record in quran.records()]


def key(word):
    word = "".join(c for c in unicodedata.normalize("NFD", word) if not unicodedata.combining(c)).lower()
    return re.sub(r"[^a-z0-9]", "", word)


def words(text):
    return [(m.start(), m.end(), key(m.group())) for m in re.finditer(r"\S+", text)]


def utf16(text):
    return len(text.encode("utf-16-le")) // 2


def split(row):
    """(the source's text without its marks, [where each mark stood], [each note's words])."""
    where = f"{row['sura']}:{row['aya']}"
    clean, marks, at = "", [], 0
    for m in MARK.finditer(row["translation"]):
        clean += row["translation"][at:m.start()]
        marks.append(len(clean))
        at = m.end()
    clean += row["translation"][at:]
    pieces = re.split(r"(?m)^\s*\[(\d+)\][ \t]*", row["footnotes"])
    if pieces[0].strip():
        sys.exit(f"{where}: words before the first note: {pieces[0]!r}")
    if pieces[1::2] != MARK.findall(row["translation"]):
        sys.exit(f"{where}: marks {MARK.findall(row['translation'])}, notes {pieces[1::2]}")
    notes = [note.strip() for note in pieces[2::2]]
    if not all(notes):
        sys.exit(f"{where}: an empty note")
    return clean, marks, notes


def place(where, app, clean, marks):
    """The mark's place in the app's text (after a whole word and its punctuation), or None if left out."""
    ours, theirs = words(app), words(clean)
    same = {}
    matcher = difflib.SequenceMatcher(None, [w[2] for w in ours], [w[2] for w in theirs], autojunk=False)
    for a, b, length in matcher.get_matching_blocks():
        for i in range(length):
            same[b + i] = a + i
    out = []
    for number, at in enumerate(marks, 1):
        ruled = PLACED.get(where, {}).get(number)
        if number in LEFT_OUT.get(where, ()):
            out.append(None)
        elif ruled is not None:
            if ruled and app.count(ruled) != 1:
                sys.exit(f"{where}: {ruled!r} stands {app.count(ruled)} times in the app's text")
            out.append(app.index(ruled) + len(ruled) if ruled else len(app))
        else:
            word = max(i for i, w in enumerate(theirs) if w[0] < at)
            if not theirs[word][2] and word:       # a dash of its own: the word before it
                word -= 1
            if word not in same or not theirs[word][2]:
                sys.exit(f"{where}, note {number}: no such word in the app's text; rule on it in PLACED\n"
                         f"  source {clean[max(0, at - 60):at]}<>{clean[at:at + 30]}\n  app    {app}")
            out.append(ours[same[word]][1])
    return out


NO_MARK = 0xFFFF


def pack(version, noted):
    """The file's bytes. `noted`: per ayah with notes, (its ordinal, the app's text, [(place, note), ...]). A place of
    None is a note no mark in the text leads to: they come first, and NO_MARK is written for them."""
    ayahs, marks, starts, blob = [], [], [0], b""
    for ordinal, app, kept in noted:
        places = [p for p, _ in kept if p is not None]
        if any(p is None for p, _ in kept[len(kept) - len(places):]):
            sys.exit(f"ayah {ordinal + 1}: a note without a mark after one with a mark")
        if places != sorted(places):
            sys.exit(f"ayah {ordinal + 1}: the marks are out of order: {places}")
        for p in places:
            if app[p - 1].isspace() or (app[p - 1].isalnum() and p < len(app) and app[p].isalnum()):
                sys.exit(f"ayah {ordinal + 1}: a mark inside a word at {p}: {app[max(0, p - 20):p + 10]!r}")
        ayahs.append((ordinal, len(marks), utf16(app)))
        for p, note in kept:
            marks.append(NO_MARK if p is None else utf16(app[:p]))
            blob += note.encode()
            starts.append(len(blob))
    out = b"XSN1" + version.encode().ljust(8, b"\0") + struct.pack("<II", len(ayahs), len(marks))
    out += b"".join(struct.pack("<HHH", *a) for a in ayahs)
    out += struct.pack(f"<{len(marks)}H", *marks) + struct.pack(f"<{len(starts)}I", *starts) + blob
    print(f"{len(marks)} notes in {len(ayahs)} ayahs, {len(blob)} bytes of text")
    return out


def build(text):
    version, rows = source(text)
    noted, dropped = [], []
    for ordinal, (app, row) in enumerate(zip(app_text(), rows)):
        if not row["footnotes"].strip() and not MARK.search(row["translation"]):
            continue
        where = f"{row['sura']}:{row['aya']}"
        clean, at, notes = split(row)
        kept = [(p, n) for p, n in zip(place(where, app, clean, at), notes) if p is not None]
        dropped += [where] * (len(notes) - len(kept))
        for p, _ in kept:
            if p < len(app) and not app[p].isspace():
                sys.exit(f"{where}: a mark inside a word at {p}: {app[max(0, p - 20):p + 10]!r}")
        if kept:
            noted.append((ordinal, app, kept))
    print(f"version {version}; left out: {', '.join(dropped)}")
    return pack(version, noted)


def shipped_version():
    """What the file in the app was made from: asked for by Scripts/qa/quran_translations_check.py."""
    return bytes(SHIP.read_shipped(OUT)[4:12]).rstrip(b"\0").decode()


def main(argv):
    names = [a for a in argv if not a.startswith("--")]
    if "--fetch" not in argv and len(names) != 1:
        sys.exit(__doc__)
    data = build(fetch() if "--fetch" in argv else Path(names[0]).read_text(encoding="utf-8-sig"))
    if "--check" in argv:
        same = SHIP.read_shipped(OUT) == data
        print("the shipped file is this one" if same else "the shipped file DIFFERS")
        sys.exit(0 if same else 1)
    SHIP.write_shipped(OUT, data)


if __name__ == "__main__":
    main(sys.argv[1:])
