#!/usr/bin/env python3
"""Build UthmaniApart.ttf and UthmaniProseApart.ttf: the Uthmani face with every letter on the line.

WHY: the Madinah mushaf stands a letter on top of a following ج ح خ (ٱلۡجِنِّ, بِحَمۡدِ, يُحِبُّ) and tucks a meem under one
(رَحۡمَةٗ), and Uthmani.ttf draws it so in 2,592 words of Hafs. A reader who learnt the letters side by side can stumble
there. Abu, 2026-12-30: "Look at like al jinn or the ba haa shape. Should we turn those off? Or have them like settings
like dots under yaa", and to a switch that is off by default: "Yes go ahead make sure all fonts are right". The switch is
Letters Side by Side, beside Dots Under the Last Yaa; each of the two can be on without the other, so there are two files.

HOW: six rules of 'calt' do all the stacking, and nothing else does. They are found by what they put in place (the
glyphs TJ014 to TJ031, which no other rule writes) and left out; the face then joins the letters with the shapes it has
for every other word. No glyph is drawn or changed, and laam with alif stays one shape, as Arabic is always written.
The signs over the letters are then cleared as in the other faces, for the words the rules had been setting.

`--check` shapes every word of the twenty texts and of the hadiths in the new faces and the old, and fails unless a word
differs exactly where the old face stacked it.

Run it last, after anything that writes Uthmani.ttf or UthmaniProse.ttf:
    python3 Scripts/build_uthmani_apart_fonts.py [--fonts folder] [--check]
"""
import re
import sys
from pathlib import Path

from fontTools.ttLib import TTFont

import build_uthmani_prose_font as prose
import patch_crowded_marks as crowded

STACKED = {f"TJ{number:03}" for number in range(14, 32)}
# file: (made with the dots of the last yaa, family, PostScript name)
FACES = {
    "UthmaniApart": (False, "KFGQPC HAFS Uthmanic Script Apart", "KFGQPCHAFSUthmanicScript-Apart"),
    "UthmaniProseApart": (True, "KFGQPC HAFS Uthmanic Prose Apart", "KFGQPCHAFSUthmanicProse-Apart"),
}
MARKS = "[\u064B-\u065F\u0670\u06D6-\u06ED\u0640]*"
HAA, OVER = "[جحخ]", "[لمبتثنيئىٮں]"
STACKS = re.compile(f"{OVER}{MARKS}{HAA}|{HAA}{MARKS}م")


def written_by(lookups, index):
    """The glyphs one rule puts in place."""
    made = set()
    for sub in lookups[index].SubTable:
        sub = getattr(sub, "ExtSubTable", sub)
        for put in (getattr(sub, "mapping", None) or {}).values():
            made.update(put if isinstance(put, list) else [put])
        for joined in (getattr(sub, "ligatures", None) or {}).values():
            made.update(one.LigGlyph for one in joined)
        for record in getattr(sub, "SubstLookupRecord", None) or []:
            made |= written_by(lookups, record.LookupListIndex)
    return made


def set_apart(src: Path, out: Path) -> None:
    font = TTFont(src)
    gsub = font["GSUB"].table
    lookups = gsub.LookupList.Lookup
    calt = next(record.Feature for record in gsub.FeatureList.FeatureRecord if record.FeatureTag == "calt")
    stacks = [index for index in calt.LookupListIndex
              if lookups[index].LookupType == 6 and (made := written_by(lookups, index)) and made <= STACKED]
    assert len(stacks) == 6, stacks
    calt.LookupListIndex = [index for index in calt.LookupListIndex if index not in stacks]
    calt.LookupCount = len(calt.LookupListIndex)
    font.save(out)
    print(f"{out.name}: rules left out {stacks}")


def rename(path: Path, family: str, postscript: str) -> None:
    font = TTFont(path)
    for record in font["name"].names:
        if record.nameID in (1, 3, 4, 16, 18):
            record.string = family
        elif record.nameID == 6:
            record.string = postscript
    font.save(path)


def glyphs(path: Path, words, tool):
    return {word: [glyph.name for glyph in row] for word, row in crowded.shaped(path, words, tool, TTFont(path, lazy=False))}


def check(folder: Path, words, tool) -> bool:
    fine = True
    for name, (dotted, *_) in FACES.items():
        old = glyphs(folder / ("UthmaniProse.ttf" if dotted else "Uthmani.ttf"), words, tool)
        new = glyphs(folder / f"{name}.ttf", words, tool)
        stacked = {word for word, row in old.items() if STACKED & set(row)}
        changed = {word for word, row in old.items() if new[word] != row}
        left = {word for word, row in new.items() if STACKED & set(row)}
        print(f"{name}: {len(old)} words, {len(stacked)} stacked before, {len(changed)} drawn anew, {len(left)} still stacked")
        for wrong in (stacked ^ changed, left):
            if wrong:
                fine = False
                print("   ", *sorted(wrong)[:12])
    return fine


if __name__ == "__main__":
    folder = Path(sys.argv[sys.argv.index("--fonts") + 1]) if "--fonts" in sys.argv else crowded.FONTS
    words, tool = crowded.every_word(), crowded.shaper()
    if "--check" not in sys.argv:
        affected = [word for word in words if STACKS.search(word)]
        print(f"{len(affected)} words of {len(words)} could stack")
        plain = folder / "UthmaniApart.ttf"
        set_apart(folder / "Uthmani.ttf", plain)
        crowded.patch(plain, affected, tool)
        prose.make(plain, folder / "UthmaniProseApart.ttf", words, tool)
        for name, (_, family, postscript) in FACES.items():
            rename(folder / f"{name}.ttf", family, postscript)
    sys.exit(0 if check(folder, words, tool) else 1)
