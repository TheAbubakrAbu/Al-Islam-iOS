#!/usr/bin/env python3
"""Cut two whole-word glyphs of Uthmani.ttf into their parts, so each part takes its own tajweed colour, in place.

WHY: a glyph takes one colour, and KFGQPC HAFS draws these two runs of letters as one glyph each. Abu,
2026-12-22: "fix those three tajweed colors on the page too".
  * لِيَسُـُٔواْ (17:7, `gly030`) is read liyasuuʾuu: a long uu held for the hamza after it (madd muttaSil). The
    KFGQPC text leaves that uu out of its characters and the face draws it anyway, a small waaw under a madd
    sign, inside the glyph that also draws the lam, the yaa, the seen, the hamza and the last waaw. The madd
    could not be shown, and the last waaw's gold ran over all of it.
  * رَٰءۡ of فَٱدَّٰرَٰءۡتُمۡ (2:72, `gly031`): the heavy raa's blue ran over the hamza and its seat.

HOW: each is cut into glyphs drawn from its own outlines, all with the ligature's origin, the first with its whole
advance and the others with none, so not even the rounding of a glyph's place can move them:
  * gly030.letters (lam, yaa, seen), gly030.waaw (the small waaw and its madd sign, on the tatweel's character),
    gly030.hamza (the hamza and its damma), gly030.end (the last waaw). The joined stroke is cut where the last
    waaw's bowl begins, and runs on a little under the bowl, as any two joined letters of the face overlap, so
    no seam shows.
  * gly031.raa (the raa and its fatha), gly031.hamza (the seat, the hamza and its sukoon).
They are formed by chained lookups in front of the one that made the ligature, in the same words only. Together
they draw what the ligature drew, with the same advance, so no line or mushaf page breaks differently. `--check`
proves it with CoreText on every distinct word of every Quran text the app ships.

The painter puts the madd of 17:7 on the tatweel (`TajweedStore.collectMaddAndWaslPaintOps`).

Idempotent. Run:  python3 Scripts/patch_word_ligature_colors.py [--check]
Then rebuild the face with dots (python3 Scripts/build_uthmani_prose_font.py), and REBOOT the simulator before
looking (in-place ttf edits poison its font cache).
"""
import subprocess
import sys
import tempfile
from pathlib import Path

from fontTools.ttLib import TTFont
from fontTools.ttLib.tables import otTables as ot
from fontTools.ttLib.tables import ttProgram
from fontTools.ttLib.tables._g_l_y_f import Glyph, GlyphCoordinates

from patch_iqlab_meem_glyphs import (FONT, ROOT, anchor, chained, coverage, ligature_subst, lookup, quran_words,
                                     shift_lookup_records, single)

# The stroke of gly030 runs from the lam to the last waaw: how far it goes on under that waaw's bowl.
OVERLAP = 60


def contours(glyf, name):
    coords, ends, flags = glyf[name].getCoordinates(glyf)
    out, start = [], 0
    for end in ends:
        out.append([(tuple(coords[i]), flags[i] & 1) for i in range(start, end + 1)])
        start = end + 1
    return out


def cut_stroke(points):
    """(the letters' part, the last waaw's part) of gly030's stroke: cut between the two corners where the
    bowl of the waaw meets the joining stroke, the only two corners that stand one over the other there."""
    corners = [(i, p) for i, (p, on) in enumerate(points) if on and 600 <= p[0] <= 612 and -60 <= p[1] <= 200]
    pairs = [(a, b) for a in corners for b in corners
             if a[0] < b[0] and abs(a[1][0] - b[1][0]) <= 12 and 100 <= abs(a[1][1] - b[1][1]) <= 220]
    assert len(pairs) == 1, f"the last waaw's join is not where it was: {corners}"
    (i, p), (j, q) = pairs[0]
    one, two = points[i:j + 1], points[j:] + points[:i + 1]
    left, right = sorted((one, two), key=lambda part: min(x for (x, _), _ in part))
    # Under the bowl the stroke keeps its two heights.
    first, last = right[0][0], right[-1][0]
    right = right + [((last[0] - OVERLAP, last[1]), 1), ((first[0] - OVERLAP, first[1]), 1)]
    return right, left


def glyph(glyf, parts):
    out = Glyph()
    out.numberOfContours = len(parts)
    coords, flags, ends = [], [], []
    for part in parts:
        coords += [(x, y) for (x, y), _ in part]
        flags += [on for _, on in part]
        ends.append(len(coords) - 1)
    out.coordinates, out.flags, out.endPtsOfContours = GlyphCoordinates(coords), bytearray(flags), ends
    out.program = ttProgram.Program()
    out.program.fromBytecode(b"")
    out.recalcBounds(glyf)
    return out


def cut_liyasuuu(glyf):
    """The parts of gly030, in the order of its characters: (name, how many characters, outlines, GDEF class)."""
    lines = contours(glyf, "gly030")
    assert [len(line) for line in lines] == [45, 14, 24, 183, 21, 15, 24, 47, 14, 46, 15, 57, 39], "gly030 changed"
    letters, end = cut_stroke(lines[3])
    return [(".letters", 6, [letters] + [lines[i] for i in (2, 4, 6, 7, 8)], 1),
            (".waaw", 1, [lines[i] for i in (9, 10, 12)], 3),
            (".hamza", 2, [lines[i] for i in (0, 1, 11)], 3),
            (".end", 1, [end, lines[5]], 1)]


def cut_raa_hamza(glyf):
    lines = contours(glyf, "gly031")
    assert [len(line) for line in lines] == [25, 52, 57, 40, 18], "gly031 changed"
    return [(".raa", 2, [lines[3], lines[4]], 1), (".hamza", 3, [lines[0], lines[1], lines[2]], 1)]


LIGATURES = {"gly030": cut_liyasuuu, "gly031": cut_raa_hamza}


def split(font, ligature, cut):
    glyf, hmtx = font["glyf"], font["hmtx"]
    gdef = font["GDEF"].table.GlyphClassDef.classDefs
    gsub, gpos = font["GSUB"].table, font["GPOS"].table
    lookups = gsub.LookupList.Lookup
    found = [(index, sub, first, lig) for index, made in enumerate(lookups) if made.LookupType == 4
             for sub in made.SubTable for first, ligs in sub.ligatures.items() for lig in ligs if lig.LigGlyph == ligature]
    assert len(found) == 1, f"{ligature} is made in {len(found)} places"
    at, subtable, first, lig = found[0]
    characters = [first] + list(lig.Component)
    parts = cut(glyf)
    assert sum(count for _, count, _, _ in parts) == len(characters), characters

    order = font.getGlyphOrder()
    for place, (suffix, _, outlines, kind) in enumerate(parts):
        name, outline = ligature + suffix, glyph(glyf, outlines)
        glyf.glyphs[name], gdef[name] = outline, kind
        hmtx.metrics[name] = (hmtx[ligature][0] if place == 0 else 0, outline.xMin)
        order = order + [name]
    font.setGlyphOrder(order)
    glyf.glyphOrder = order

    # GSUB: one chained lookup for each part, where the ligature formed, each seeing the part before it.
    flag = lookups[at].LookupFlag
    subtable.ligatures[first] = [other for other in subtable.ligatures[first] if other is not lig]
    if not subtable.ligatures[first]:
        del subtable.ligatures[first]
    count = len(parts)
    shift_lookup_records(lookups, at, count)
    chains, start, before = [], 0, []
    for suffix, size, _, _ in parts:
        mine, after = characters[start:start + size], characters[start + size:]
        name = ligature + suffix
        lookups.append(lookup(4, flag, [ligature_subst(mine[0], mine[1:], name)]) if size > 1
                       else lookup(1, flag, [single({mine[0]: name})]))
        chains.append(lookup(6, flag, [chained(before, mine, after, len(lookups) - 1 + count)]))
        start, before = start + size, [name]
    lookups[at:at] = chains
    gsub.LookupList.LookupCount = len(lookups)
    for record in gsub.FeatureList.FeatureRecord:
        indices = [i + count if i >= at else i for i in record.Feature.LookupListIndex]
        if at + count in indices:
            indices = sorted(indices + list(range(at, at + count)))
        record.Feature.LookupListIndex, record.Feature.LookupCount = indices, len(indices)

    # GPOS: a part that is a mark hangs at the first part's origin, where it sat inside the ligature.
    marks = sorted((ligature + suffix for suffix, _, _, kind in parts if kind == 3), key=font.getGlyphID)
    if marks:
        hang = ot.MarkBasePos()
        hang.Format, hang.ClassCount = 1, 1
        hang.MarkCoverage, hang.BaseCoverage = coverage(marks), coverage([ligature + parts[0][0]])
        hang.MarkArray, hang.BaseArray = ot.MarkArray(), ot.BaseArray()
        hang.MarkArray.MarkRecord = []
        for _ in marks:
            record = ot.MarkRecord()
            record.Class, record.MarkAnchor = 0, anchor(0, 0)
            hang.MarkArray.MarkRecord.append(record)
        hang.MarkArray.MarkCount = len(marks)
        base = ot.BaseRecord()
        base.BaseAnchor = [anchor(0, 0)]
        hang.BaseArray.BaseRecord, hang.BaseArray.BaseCount = [base], 1
        gpos.LookupList.Lookup.append(lookup(4, 1, [hang]))
        gpos.LookupList.LookupCount = len(gpos.LookupList.Lookup)
        for record in gpos.FeatureList.FeatureRecord:
            if record.FeatureTag == "mark":
                record.Feature.LookupListIndex = record.Feature.LookupListIndex + [len(gpos.LookupList.Lookup) - 1]
                record.Feature.LookupCount = len(record.Feature.LookupListIndex)
    print(f"  {ligature} -> {' + '.join(ligature + suffix for suffix, _, _, _ in parts)}")


def patch(path=FONT):
    font = TTFont(path, lazy=False)
    order = font.getGlyphOrder()
    left = [name for name in LIGATURES if not any(glyph.startswith(name + ".") for glyph in order)]
    if not left:
        print(f"{path.name}: both word glyphs are already in parts - already patched")
        return False
    for name in left:
        split(font, name, LIGATURES[name])
    font.save(path)
    print(f"{path.name}: {len(left)} word glyphs cut into their parts")
    return True


if __name__ == "__main__":
    path = Path(sys.argv[sys.argv.index("--font") + 1]) if "--font" in sys.argv else FONT
    before = Path(tempfile.mkdtemp()) / "Uthmani-before.ttf"
    before.write_bytes(path.read_bytes())
    patch(path)
    if "--check" in sys.argv:
        with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False, encoding="utf-8") as f:
            f.write("\n".join(quran_words()))
        sys.exit(subprocess.call(["swift", str(ROOT / "Scripts/check_iqlab_meem_glyphs.swift"),
                                  str(before), str(path), f.name]))
