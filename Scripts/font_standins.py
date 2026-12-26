#!/usr/bin/env python3
"""Take the characters a face cannot draw out of its table, so that the system draws them.

The KFGQPC Uthmani face claims 161 Arabic characters the mushaf has no use for (the Urdu ک ی ہ ۃ, the Persian numerals, the
companions' sign ؓ), and has one shape for all of them: a white disc in a dotted ring. A character missing from a face is
taken from the system's by itself; one that is claimed is not, so "Ibn Masud ؓ" and "ما تشتکی" in Maarif-ul-Quran were drawn
with discs (found 2026-12-26, 27,159 of them). This removes the 161 entries. No letter of the Quran is among them.

    python3 Scripts/font_standins.py [--check]

Run it after anything that writes Uthmani.ttf or UthmaniProse.ttf (build_uthmani_prose_font.py keeps what Uthmani.ttf has).
"""
import sys
from collections import defaultdict
from pathlib import Path

from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.ttLib import TTFont

FONTS = Path(__file__).resolve().parent.parent / "Resources/Fonts"
MANY = 20                                       # no real shape serves this many characters


def standins(font):
    glyphs, shapes = font.getGlyphSet(), defaultdict(list)
    for code, name in font.getBestCmap().items():
        pen = DecomposingRecordingPen(glyphs)
        glyphs[name].draw(pen)
        if pen.value:
            shapes[str(pen.value)].append(code)
    return {code for codes in shapes.values() if len(codes) >= MANY for code in codes}


def main():
    check, stale = "--check" in sys.argv, False
    for name in ("Uthmani.ttf", "UthmaniProse.ttf"):
        font = TTFont(FONTS / name, recalcTimestamp=False)
        gone = standins(font)
        print(name, len(gone), "stand-ins")
        if gone and not check:
            for table in font["cmap"].tables:
                for code in gone & set(table.cmap):
                    del table.cmap[code]
            font.save(FONTS / name)
        stale = stale or bool(gone)
    if check and stale:
        sys.exit("a face still draws discs: run Scripts/font_standins.py")


if __name__ == "__main__":
    main()
