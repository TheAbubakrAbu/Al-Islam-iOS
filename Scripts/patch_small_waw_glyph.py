#!/usr/bin/env python3
"""Join the kaf and the noon of Abu Amr's وَأَكُـۥنَ (63:10) in Uthmani.ttf, in place.

WHY: ad-Duri and as-Susi read wa-akuna with a long u that the mushaf leaves out of the letters. Their prints set a
small waaw ABOVE the line that joins the kaf to the noon. Unicode has a sign for it (U+08F3), but none of the app's
faces do, so the texts type the ordinary small waaw (U+06E5) after a tatweel. That one stands on the line and joins
nothing: the word was drawn in two halves, the noon alone at its end. Found 2026-12-24.

HOW: after a tatweel the small waaw becomes a smaller one hung above it, where the small yaa of ٱلنَّبِيِّـۧنَ hangs,
with no width of its own, and a noon after it takes the shape that joins. No other word of any text has a small
waaw after a tatweel.

Idempotent. Run:  python3 Scripts/patch_small_waw_glyph.py [--check]
Then rebuild the face with dots (python3 Scripts/build_uthmani_prose_font.py), and REBOOT the simulator before
looking (in-place ttf edits poison its font cache).
"""
import subprocess
import sys
import tempfile
from pathlib import Path

from fontTools.ttLib import TTFont
from fontTools.ttLib.tables import otTables as ot

from patch_iqlab_meem_glyphs import FONT, ROOT, anchor, chained, coverage, lookup, quran_words, single
from patch_word_ligature_colors import glyph

WORD = "وَأَكُـۥنَ"
TATWEEL, WAAW, NOON, NOON_JOINED = "afii57440", "uni06E5", "afii57446", "afii57446.zz04"
HIGH = "uni06E5.high"
SCALE, BOTTOM = 0.72, 470  # as large beside the damma as in the prints, its foot where the small yaa's is
SIGN_FEATURE = "calt"


def patch(path=FONT):
    font = TTFont(path, lazy=False)
    order = font.getGlyphOrder()
    if HIGH in order:
        print(f"{path.name}: the small waaw above the line is there - already patched")
        return False
    glyf, gsub, gpos = font["glyf"], font["GSUB"].table, font["GPOS"].table
    joins = [sub.mapping.get(NOON) for made in gsub.LookupList.Lookup if made.LookupType == 1
             for sub in made.SubTable if NOON in getattr(sub, "mapping", {})]
    assert NOON_JOINED in joins, f"the joined noon is another glyph now: {joins}"

    waaw, line = glyf[WAAW], glyf[TATWEEL]
    coords, ends, flags = waaw.getCoordinates(glyf)
    width = (waaw.xMax - waaw.xMin) * SCALE
    left = (line.xMin + line.xMax - width) / 2
    parts, start = [], 0
    for end in ends:
        parts.append([((round((x - waaw.xMin) * SCALE + left), round((y - waaw.yMin) * SCALE + BOTTOM)), on)
                      for (x, y), on in zip(coords[start:end + 1], flags[start:end + 1])])
        start = end + 1
    glyf.glyphs[HIGH] = glyph(glyf, parts)
    font["hmtx"].metrics[HIGH] = (0, round(left))
    font["GDEF"].table.GlyphClassDef.classDefs[HIGH] = 3
    order = order + [HIGH]
    font.setGlyphOrder(order)
    glyf.glyphOrder = order

    lookups = gsub.LookupList.Lookup
    at = len(lookups)
    lookups += [lookup(1, 0, [single({WAAW: HIGH})]), lookup(1, 0, [single({NOON: NOON_JOINED})]),
                lookup(6, 0, [chained([TATWEEL], [WAAW], [], at)]), lookup(6, 0, [chained([HIGH], [NOON], [], at + 1)])]
    gsub.LookupList.LookupCount = len(lookups)
    for record in gsub.FeatureList.FeatureRecord:
        if record.FeatureTag == SIGN_FEATURE:
            record.Feature.LookupListIndex = record.Feature.LookupListIndex + [at + 2, at + 3]
            record.Feature.LookupCount = len(record.Feature.LookupListIndex)

    hang = ot.MarkBasePos()
    hang.Format, hang.ClassCount = 1, 1
    hang.MarkCoverage, hang.BaseCoverage = coverage([HIGH]), coverage([TATWEEL])
    mark, base = ot.MarkRecord(), ot.BaseRecord()
    mark.Class, mark.MarkAnchor, base.BaseAnchor = 0, anchor(0, 0), [anchor(0, 0)]
    hang.MarkArray, hang.BaseArray = ot.MarkArray(), ot.BaseArray()
    hang.MarkArray.MarkRecord, hang.MarkArray.MarkCount = [mark], 1
    hang.BaseArray.BaseRecord, hang.BaseArray.BaseCount = [base], 1
    gpos.LookupList.Lookup.append(lookup(4, 1, [hang]))
    gpos.LookupList.LookupCount = len(gpos.LookupList.Lookup)
    for record in gpos.FeatureList.FeatureRecord:
        if record.FeatureTag == "mark":
            record.Feature.LookupListIndex = record.Feature.LookupListIndex + [len(gpos.LookupList.Lookup) - 1]
            record.Feature.LookupCount = len(record.Feature.LookupListIndex)
    font.save(path)
    print(f"{path.name}: the small waaw stands above the line after a tatweel")
    return True


if __name__ == "__main__":
    path = Path(sys.argv[sys.argv.index("--font") + 1]) if "--font" in sys.argv else FONT
    before = Path(tempfile.mkdtemp()) / "Uthmani-before.ttf"
    before.write_bytes(path.read_bytes())
    patch(path)
    if "--check" in sys.argv:
        # Every other word must be as it was.
        words = quran_words()
        assert WORD in words, "the word is written another way now"
        with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False, encoding="utf-8") as f:
            f.write("\n".join(word for word in words if word != WORD))
        sys.exit(subprocess.call(["swift", str(ROOT / "Scripts/check_iqlab_meem_glyphs.swift"),
                                  str(before), str(path), f.name]))
