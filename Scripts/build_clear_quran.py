#!/usr/bin/env python3
"""The Clear Quran by Dr. Mustafa Khattab: its text in quran.qpk, and Resources/Data/Quran/ClearQuranNotes.bin,
its footnotes (2026-12-25). Abu has permission for both, in the app and in this public repository.

The source is the publisher's ebook ("Allah" edition), as the quran-ebook project took it out ayah by ayah
(https://github.com/zeeyado/quran-ebook, data/clearquran), at the commit named in COMMIT. It was checked against
two printed copies: the words of all 1,270 notes are the book's.

The text the app had came from an older online copy, and 49 ayahs had other words ("causalities" for
"casualties" in 3:165). They read as the book does now. In the other 6,187 not a letter differed, and this
script stops if that ever stops being true, so a mark's place needs no guessing: it is counted in letters.

Two things are not the book's own. The words are never changed, but the ebook leaves a space beside every word
in italics ("muttaqûn )", "the 9 th month"), and `tidy` takes those out; run over the text it gives the app's
own spacing in every ayah but the seven in SPACED, which is how its rules were checked. And the app counts the
notes 1, 2, 3 afresh in each ayah, where the book counts to 1,335.

The other 65 stand on the book's headings, which neither the app nor the ebook's copy has. 64 of them explain the
passage under the heading (what happened at Uhud, whom 24:11 defends), so each is listed first under that passage's
first ayah, with no number, and named by the heading: On the passage "Law of Retaliation": ... Their words are from
a printed copy, put into the ebook's edition ("Allah" for "God", "surah" for "chapter": the rule gives the ebook's
own letters in 1,242 of the 1,269 notes both have, and all but two of the rest are a different count around 24:11),
and read against a second copy. They are in clear_quran_passages.json with what else is added here: the
numbers of two lists the ebook lost (4:11, 5:33), and, in square brackets, what a note says to see in pages the app
does not have. Two slips of the print are put right there: 62:6-8 stood as "62:-6-8", and the note on 74:11 sent
the reader to 64:10-16 for 68:10-16. The 65th is the copyright line of a Bible verse in a surah's introduction.

    python3 Scripts/build_clear_quran.py                 download, bring the text up to date, write the notes
    python3 Scripts/build_clear_quran.py --from FOLDER   the same from 1.json ... 114.json already on disk
    ... --check                                          compare with what ships, write nothing

After the text changes, everything stamped with quran.qpk's fingerprint has to be made again:
Scripts/build_word_alignment.py, then Scripts/export_precomputed_packs.sh.
"""
import json
import re
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import build_hadith_chains as CHAINS
import build_translation_notes as NOTES
import compress_shipped as SHIP
import reblock_packs as PACKS

COMMIT = "bdde65b4d19131983e62d854ce40e8b81424ad7f"
RAW = f"https://raw.githubusercontent.com/zeeyado/quran-ebook/{COMMIT}/data/clearquran/"
QURAN = NOTES.ROOT / "Resources/Data/Quran/quran.qpk"
OUT = NOTES.ROOT / "Resources/Data/Quran/ClearQuranNotes.bin"
ADDED = NOTES.ROOT / "Scripts/clear_quran_passages.json"
SUP = re.compile(r"<sup foot_note=(\d+)>\1</sup>")
MARK = "\x01"
# The ayahs whose italics `tidy` cannot space by rule; the app's own spacing stands.
SPACED = {"2:198", "5:103", "11:13", "11:14", "28:45", "34:20", "53:19"}


def fetch():
    def one(surah):
        return json.loads(urllib.request.urlopen(f"{RAW}{surah}.json", timeout=60).read())
    with ThreadPoolExecutor(8) as pool:
        return list(pool.map(one, range(1, 115)))


def tidy(text):
    """The spaces the ebook leaves beside a word in italics, taken out. No letter or sign is touched."""
    text = re.sub(r"\s+", " ", text)
    text = re.sub(r"([(\[“‘]) ", r"\1", text)
    text = re.sub(r" ([)\]”.,;:!?])", r"\1", text)
    return re.sub(" ?\u2014 ?", "\u2014", text).strip()


def tidy_note(text):
    text = tidy(text)
    text = re.sub(r"(\d) (st|nd|rd|th)\b", r"\1\2", text)               # "the 9 th month"
    text = re.sub(r"(\dth) -(\d)", r"\1-\2", text).replace("Jizya -tax", "Jizya-tax")
    text = re.sub(r"(\w) ' (?=min\b)", r"\1'", text)                    # "Mu ' min"
    text = re.sub(r"(?<=[âîû]) '", "'", text)                           # "Al-Isrâ ' refers"
    text = re.sub(r'" ([^"]+?),? "', lambda m: m.group().replace('" ', '"', 1).replace(' "', '"'), text)
    text = re.sub(r"- ’ ?", "-’", text)                                 # "Al- ’ Uzza"
    text = re.sub("(^|[\\s(“‘\u2014])’ (?=\\w)", r"\1’", text)                # "’ Umrah"
    text = re.sub(r"(‘[^’‘]*\w) ’ ?(?=means|can|\()", r"\1’ ", text)    # "‘ Baiḍun maknûn ’ can"
    return re.sub(r"(\w) ’(?=[\s.,;:)]|$)", r"\1’", text)


def letters(text):
    return re.sub(r"\s", "", text)


def read(surahs):
    """[(where, the text, [where each mark stands in letters], [each note])], in the mushaf's order."""
    out = []
    for number, surah in enumerate(surahs, 1):
        for ayah, row in enumerate(surah, 1):
            where = f"{number}:{ayah}"
            raw = re.sub(r"\s*\*\*\*$", "", row["text"])                 # the ornament after the last surah
            ids = SUP.findall(raw)
            if ids != list(row["foot_notes"]):
                sys.exit(f"{where}: marks {ids}, notes {list(row['foot_notes'])}")
            pieces = SUP.sub(MARK, raw).split(MARK)
            places = [len(letters("".join(pieces[:n]))) for n in range(1, len(pieces))]
            text = tidy(re.sub(rf" ?{MARK} ?", " ", MARK.join(pieces)))
            notes = [tidy_note(note) for note in row["foot_notes"].values()]
            if not all(notes) or any(letters(a) != letters(b) for a, b in zip(notes, row["foot_notes"].values())):
                sys.exit(f"{where}: a note is empty or lost a letter")
            out.append((where, text, places, notes))
    if len(out) != 6236:
        sys.exit(f"{len(out)} ayahs in the source, not 6236")
    return out


def bring_up_to_date(source, write):
    """Give quran.qpk the book's words where the two differ. Returns the app's text as it now is."""
    pack = PACKS.Qpk(QURAN.read_bytes(), "quran")
    rows = [tuple(map(bytes, record)) for record in pack.records()]
    ours, changed = [], []
    for row, (where, text, _, _) in enumerate(source):
        have = rows[row][3].decode()
        if letters(have) != letters(text):
            changed.append((where, have, text))
            rows[row] = (*rows[row][:3], text.encode())
            have = text
        elif where not in SPACED and re.sub(r"\s", " ", have) != text:
            sys.exit(f"{where}: `tidy` spaces it otherwise than the app\n  {have}\n  {text}")
        ours.append(have)
    for where, old, new in changed:
        print(f"{where}\n  - {old}\n  + {new}")
    print(f"{len(changed)} ayahs differ from the book" if changed else "the text is the book's")
    if changed and write:
        first = {}
        for row, block in enumerate(pack.entries):
            first.setdefault(block, []).append(row)
        for index, block in enumerate(pack.blocks):
            block["raw"] = b"".join(PACKS.string_field(field) for row in first[index] for field in rows[row])
        pack.fingerprint = CHAINS.fnv1a64(b"".join(b["raw"] for b in pack.blocks))
        data = pack.serialize()
        again = PACKS.Qpk(data, "quran")
        if [tuple(map(bytes, r)) for r in again.records()] != rows or again.eager != pack.eager:
            sys.exit("the pack does not read back as it was written; nothing changed")
        QURAN.write_bytes(data)
        target = json.loads((QURAN.parent / "manifest.json").read_text())["blockTargetBytes"]
        PACKS.update_manifest(QURAN, data, len(pack.blocks), target)
    return ours, len(changed)


def place(text, count):
    """The place in `text` right after its first `count` letters."""
    for index, char in enumerate(text):
        if not count:
            return index
        count -= not char.isspace()
    return len(text)


def add_passages(source):
    """The notes per ayah as the app lists them: [(count of letters before the mark, or None, note)]."""
    added = json.loads(ADDED.read_text())
    passages = {}
    for row in added["passages"]:
        passages.setdefault(row["ayah"], []).append((None, f"On the passage “{row['passage']}”: {row['note']}"))
    out = []
    for where, _, places, notes in source:
        kept = passages.pop(where, []) + list(zip(places, notes))
        for item in added["lists"].get(where, []):
            number = added["lists"][where].index(item) + 1
            holds = [n for n, (_, note) in enumerate(kept) if note.count(" " + item) == 1]
            if len(holds) != 1:
                sys.exit(f"{where}: the list's {item!r} is in {len(holds)} notes")
            kept[holds[0]] = (kept[holds[0]][0], kept[holds[0]][1].replace(" " + item, f" {number}. {item}"))
        if where in added["pages"]:
            holds = [n for n, (_, note) in enumerate(kept)
                     if re.search(r"Stylistic Features|Notes on Translation|the [Ii]ntroduction", note)]
            if len(holds) != 1:
                sys.exit(f"{where}: {len(holds)} notes point to the book's other pages")
            kept[holds[0]] = (kept[holds[0]][0], kept[holds[0]][1] + " " + added["pages"][where])
        out.append(kept)
    if passages or not set(added["pages"]) | set(added["lists"]) <= {row[0] for row in source}:
        sys.exit(f"no such ayah: {list(passages)}")
    return out


def main(argv):
    if "--from" in argv:
        folder = Path(argv[argv.index("--from") + 1])
        surahs = [json.loads((folder / f"{n}.json").read_text()) for n in range(1, 115)]
    else:
        surahs = fetch()
    check = "--check" in argv
    source = read(surahs)
    ours, changed = bring_up_to_date(source, not check)
    noted = [(row, ours[row], [(p if p is None else place(ours[row], p), note) for p, note in kept])
             for row, kept in enumerate(add_passages(source)) if kept]
    data = NOTES.pack("", noted)
    if check:
        same = SHIP.read_shipped(OUT) == data
        print("the shipped notes are these" if same else "the shipped notes DIFFER")
        sys.exit(0 if same and not changed else 1)
    SHIP.write_shipped(OUT, data)


if __name__ == "__main__":
    main(sys.argv[1:])
