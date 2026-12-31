#!/usr/bin/env python3
"""Build Resources/Fonts/UthmaniProse.ttf from Resources/Fonts/Uthmani.ttf.

WHY: Uthmani.ttf is the KFGQPC Hafs face of the Madinah Mushaf, and the mushaf writes a final or
standalone ya without its two dots. The face therefore draws a final ي exactly like ى: its 'fina'
lookup sends both letters to the same glyph, and every tail after it (jbuf1, jluf4, ...) is
dotless. That is right for the Quran and wrong for prose. In a hadith, رضي reads as رضى, لي as
لى, and علي (the name Ali) cannot be told from على (upon). Abu, 2026-12-07, on a hadith's
Explanation page: "I don't know what's wrong with it".

WHAT THIS BUILD CHANGES (and nothing else; the Quran keeps Uthmani.ttf):
  * a new zero-width mark glyph `yehdots`: the face's own two-dot mark (`d2`, the dots of its
    initial and medial ya), GDEF class mark
  * GSUB: a final U+064A becomes the same tail glyph as before PLUS `yehdots` (a multiple
    substitution in 'fina'); U+0649 keeps the old single substitution, so ى gets no dots
  * GPOS: one mark-to-base lookup in 'mark' hangs `yehdots` under the bowl of each of the
    five final-ya tails the face draws (and the plain final glyph): centred a little left of
    the bowl's lowest point and 110 units below it, where naskh faces put them (Geeza Pro and
    DecoType Naskh draw في and العالي that way, a kasra on the letter before sitting beside the
    dots). The first build hung them inside the bowl, under the joining stroke; at reading sizes
    they touched the stroke and looked like a smudge or a second kasra (Abu, 2026-12-08, on
    العالي: "what happened with uthmani yaa ... where the two dots are there")
  * the standalone ي (`afii57450`, a copy of the ى glyph) gets the dots under its bowl
  * a kasra, a kasratayn or a hamza under that ya hangs from the dots, centred below them. The face puts it where
    the dots now are, and it was drawn over them (Abu, 2026-12-24, on أَيِّ: "yaa with two dots with kasra looks
    chopped"): 45,000 times in the hadiths, most of them in النَّبِيِّ
  * the kasra of the letter BEFORE that ya stands clear of its dots, and one under them hangs as far below as the face
    hangs it below the dots of a baa (Abu, 2026-12-29, on the alphabet: "check all ... yaa kasra some are still
    overlapping"): in تِي and ثِي it touched them, in نِي, قِي, فِي and لِي it nearly did, and at a table's size they were one
    blot. Too light a touch for patch_crowded_marks.py, which counts ink that is covered
  * the punctuation the mushaf has no use for and prose does: . : ! « » " - { } … and the rest (prose_signs.py)
  * new names, so the app can register both faces: "KFGQPC HAFS Uthmanic Prose",
    PostScript KFGQPCHAFSUthmanicProse-Regular

Every lookup the marker could meet either ignores marks (flag 9, almost all of 'calt') or only
matches Quranic sequences (lookup 4's whole-word ligatures, lookup 9's waqf signs), so prose
shapes exactly as before apart from the dots. `--check` proves it: it shapes every word of the
encyclopedia's hadith text in both faces and fails unless the glyphs match with `yehdots`
removed, every final ي carries one, and no ى does.

Run:  python3 Scripts/build_uthmani_prose_font.py [--check], then Scripts/build_uthmani_apart_fonts.py
"""
import sys
from pathlib import Path

from fontTools.ttLib import TTFont, newTable
from fontTools.ttLib.tables import otTables as ot
from fontTools.ttLib.tables._g_l_y_f import Glyph, GlyphComponent

from prose_signs import add_signs

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "Resources/Fonts/Uthmani.ttf"
OUT = ROOT / "Resources/Fonts/UthmaniProse.ttf"
FAMILY = "KFGQPC HAFS Uthmanic Prose"
POSTSCRIPT = "KFGQPCHAFSUthmanicProse-Regular"

YEH, ALEF_MAKSURA = "afii57450", "afii57449"
FINAL = "afii57450.zz04"
DOTS = "yehdots"
# The lowest point of each final tail's bowl (font units, 2048/em), read from the outlines.
TAIL_LOWEST = {
    FINAL: (516, -683),
    "jbuf1": (487, -453),
    "jjuf2": (483, -443),
    "jmuf3": (484, -542),
    "jluf4": (483, -699),
    "jbuf5": (514, -621),
}
# The d2 mark is 442 x 248 with its origin at the bottom left. Its centre goes 40 units left of
# the lowest point (toward the tail's tip, away from a kasra on the letter before, which this face
# hangs under the right half of the bowl) and its top 110 units below it.
DOTS_WIDTH, DOTS_HEIGHT, DOTS_GAP, DOTS_SHIFT = 442, 248, 110, 40
# The two narrow tails, whose letter can hang a kasra right beside them: a little further left again.
NARROW = {"jbuf1": 50, "jluf4": 50}
TAIL_DOTS = {name: (x - DOTS_SHIFT - NARROW.get(name, 0) - DOTS_WIDTH // 2, y - DOTS_GAP - DOTS_HEIGHT)
             for name, (x, y) in TAIL_LOWEST.items()}
ISOLATED_DOTS = (471, -560)
# What is written under a ya, and the air between it and the dots.
UNDER = ["afii57456", "afii57453", "uni0656", "uni0655", "uni0655_afii57456", "uni0655_uni0656", "uni065C", "uni06EA"]
UNDER_GAP = 100
# Of the em, the least the kasra of the letter before keeps from the dots beside it.
BESIDE = 0.07


def component(name: str, x: int, y: int) -> GlyphComponent:
    c = GlyphComponent()
    c.glyphName, c.x, c.y, c.flags = name, x, y, 0x4  # ROUND_XY_TO_GRID
    return c


def build(src: Path = SRC, out: Path = OUT) -> None:
    font = TTFont(src)
    assert font.getBestCmap()[0x064A] == YEH and font.getBestCmap()[0x0649] == ALEF_MAKSURA
    glyf, hmtx = font["glyf"], font["hmtx"]

    # The marker: the face's own two dots as a zero-width mark.
    dots = Glyph()
    dots.numberOfContours = -1
    dots.components = [component("d2", 0, 0)]
    glyf.glyphs[DOTS] = dots
    order = font.getGlyphOrder() + [DOTS]
    font.setGlyphOrder(order)
    glyf.glyphOrder = order
    hmtx.metrics[DOTS] = (0, 0)
    dots.recalcBounds(glyf)
    hmtx.metrics[DOTS] = (0, dots.xMin)
    font["GDEF"].table.GlyphClassDef.classDefs[DOTS] = 3

    # The standalone ya: the dotless glyph it shares with ى, plus the dots under its bowl.
    isolated = glyf[YEH]
    assert isolated.isComposite() and [c.glyphName for c in isolated.components] == [ALEF_MAKSURA]
    isolated.components.append(component("d2", *ISOLATED_DOTS))

    # GSUB: the final ya alone gets the marker after its tail.
    gsub = font["GSUB"].table
    fina = next(fr.Feature for fr in gsub.FeatureList.FeatureRecord if fr.FeatureTag == "fina")
    assert fina.LookupListIndex == [2]
    single = gsub.LookupList.Lookup[2]
    for sub in single.SubTable:
        if sub.mapping.get(YEH) == FINAL:
            del sub.mapping[YEH]
    multiple = ot.MultipleSubst()
    multiple.Format = 1
    multiple.mapping = {YEH: [FINAL, DOTS]}
    lookup = ot.Lookup()
    lookup.LookupType, lookup.LookupFlag = 2, single.LookupFlag
    lookup.SubTable = [multiple]
    lookup.SubTableCount = 1
    gsub.LookupList.Lookup.append(lookup)
    gsub.LookupList.LookupCount = len(gsub.LookupList.Lookup)
    fina.LookupListIndex = [2, len(gsub.LookupList.Lookup) - 1]
    fina.LookupCount = 2

    # GPOS: hang the marker in each tail's bowl.
    gpos = font["GPOS"].table
    mark_base = ot.MarkBasePos()
    mark_base.Format = 1
    mark_base.MarkCoverage = ot.Coverage()
    mark_base.MarkCoverage.glyphs = [DOTS]
    mark_base.ClassCount = 1
    mark_array = ot.MarkArray()
    record = ot.MarkRecord()
    record.Class = 0
    record.MarkAnchor = anchor(0, 0)
    mark_array.MarkRecord = [record]
    mark_array.MarkCount = 1
    mark_base.MarkArray = mark_array
    bases = sorted(TAIL_DOTS, key=font.getGlyphID)
    mark_base.BaseCoverage = ot.Coverage()
    mark_base.BaseCoverage.glyphs = bases
    base_array = ot.BaseArray()
    base_array.BaseRecord = []
    for name in bases:
        base = ot.BaseRecord()
        base.BaseAnchor = [anchor(*TAIL_DOTS[name])]
        base_array.BaseRecord.append(base)
    base_array.BaseCount = len(bases)
    mark_base.BaseArray = base_array
    pos_lookup = ot.Lookup()
    pos_lookup.LookupType, pos_lookup.LookupFlag = 4, 1
    pos_lookup.SubTable = [mark_base]
    pos_lookup.SubTableCount = 1
    gpos.LookupList.Lookup.append(pos_lookup)
    gpos.LookupList.LookupCount = len(gpos.LookupList.Lookup)
    mark = next(fr.Feature for fr in gpos.FeatureList.FeatureRecord if fr.FeatureTag == "mark")
    mark.LookupListIndex = mark.LookupListIndex + [len(gpos.LookupList.Lookup) - 1]
    mark.LookupCount = len(mark.LookupListIndex)

    hang_under_dots(font)
    print("signs added: " + " ".join(add_signs(font)))

    # Names: a face of its own beside Uthmani.ttf.
    for rec in font["name"].names:
        if rec.nameID in (1, 3, 4, 16, 18):
            rec.string = FAMILY
        elif rec.nameID == 6:
            rec.string = POSTSCRIPT
    font["post"].formatType = 2.0
    font.save(out)
    print(f"wrote {out.name} ({out.stat().st_size:,} bytes)")


def hang_under_dots(font: TTFont) -> None:
    """The marks under a ya, below its dots. After a tail they hang from `yehdots` (mark to mark, whatever is written
    over the ya in between); the standalone ya, whose dots are part of the letter, gets a lower place for them."""
    glyf, gdef, gpos = font["glyf"], font["GDEF"].table, font["GPOS"].table
    boxes = {}
    for name in UNDER:
        glyf[name].recalcBounds(glyf)
        boxes[name] = glyf[name]

    sets = ot.MarkGlyphSetsDef()
    sets.MarkSetTableFormat, sets.Coverage = 1, [ot.Coverage()]
    sets.Coverage[0].glyphs = sorted([DOTS, *UNDER], key=font.getGlyphID)
    sets.MarkSetCount = 1
    gdef.Version, gdef.MarkGlyphSetsDef = 0x00010002, sets

    hung = ot.MarkMarkPos()
    hung.Format, hung.ClassCount = 1, 1
    hung.Mark1Coverage, hung.Mark2Coverage = ot.Coverage(), ot.Coverage()
    hung.Mark1Coverage.glyphs, hung.Mark2Coverage.glyphs = sorted(UNDER, key=font.getGlyphID), [DOTS]
    hung.Mark1Array, hung.Mark2Array = ot.Mark1Array(), ot.Mark2Array()
    hung.Mark1Array.MarkRecord = []
    for name in hung.Mark1Coverage.glyphs:
        record = ot.MarkRecord()
        record.Class = 0
        record.MarkAnchor = anchor((boxes[name].xMin + boxes[name].xMax) // 2, boxes[name].yMax)
        hung.Mark1Array.MarkRecord.append(record)
    hung.Mark1Array.MarkCount = len(UNDER)
    under = ot.Mark2Record()
    under.Mark2Anchor = [anchor(DOTS_WIDTH // 2, -UNDER_GAP)]
    hung.Mark2Array.Mark2Record, hung.Mark2Array.Mark2Count = [under], 1
    lookup = ot.Lookup()
    lookup.LookupType, lookup.LookupFlag, lookup.MarkFilteringSet = 6, 0x10, 0
    lookup.SubTable, lookup.SubTableCount = [hung], 1
    lookups = gpos.LookupList.Lookup
    lookups.append(lookup)
    gpos.LookupList.LookupCount = len(lookups)
    mark = next(fr.Feature for fr in gpos.FeatureList.FeatureRecord if fr.FeatureTag == "mark")
    mark.LookupListIndex = mark.LookupListIndex + [len(lookups) - 1]
    mark.LookupCount = len(mark.LookupListIndex)

    # One place for all of them here, so it is the highest one, the kasratayn, that keeps the gap.
    found = 0
    for held in lookups:
        for sub in held.SubTable:
            if type(sub).__name__ != "MarkBasePos" or YEH not in sub.BaseCoverage.glyphs or UNDER[0] not in sub.MarkCoverage.glyphs:
                continue
            marks = {name: sub.MarkArray.MarkRecord[sub.MarkCoverage.glyphs.index(name)] for name in UNDER}
            kind = marks[UNDER[0]].Class
            kasra = UNDER[0]
            x = ISOLATED_DOTS[0] + DOTS_WIDTH // 2 - (boxes[kasra].xMin + boxes[kasra].xMax) // 2 + marks[kasra].MarkAnchor.XCoordinate
            y = ISOLATED_DOTS[1] - UNDER_GAP - max(boxes[name].yMax - marks[name].MarkAnchor.YCoordinate for name in UNDER[:2])
            sub.BaseArray.BaseRecord[sub.BaseCoverage.glyphs.index(YEH)].BaseAnchor[kind] = anchor(x, y)
            found += 1
    assert found == 1, found


def step_aside(path: Path, words: list[str], tool: Path) -> None:
    """The kasra of the letter before a last ya moves right, back under its own letter, until it stands clear of the
    dots. Written for that run of glyphs alone: the letter, the kasra, the tail, the dots."""
    import patch_crowded_marks as crowded

    def apart(one, other):
        step, best = one.ink.step, float("inf")
        theirs = other.strips()
        for column, spans in one.strips().items():
            for near, others in theirs.items():
                across = max(0, abs(column - near) - 1) * step
                if across < best:
                    best = min([best, *((across ** 2 + max(0, a - d, c - b) ** 2) ** 0.5 for a, b in spans for c, d in others)])
        return best

    font = TTFont(path, lazy=False)
    room, asked = BESIDE * font["head"].unitsPerEm, {}
    for _, glyphs in crowded.shaped(path, words, tool, font):
        for i, dots in enumerate(glyphs):
            if dots.name != DOTS or i < 3 or glyphs[i - 2].name != "afii57456":
                continue
            kasra, first = glyphs[i - 2], i - 3
            while first > 0 and glyphs[first].name in ("afii57457", "afii57457_afii57455"):
                first -= 1
            key = (tuple(g.name for g in glyphs[first:i - 2]), kasra.name, (glyphs[i - 1].name, DOTS))
            if key in asked or not kasra.near(dots, room):
                continue
            aside = 0
            while apart(kasra.moved(aside, 0), dots) < room:
                aside += 10
            if aside:
                asked[key] = (aside, 0)
    crowded.write(font, asked)
    font.save(path)
    print(f"{len(asked)} letters whose kasra stood too near the dots: " + ", ".join(f"{'+'.join(k[0])} {v[0]}" for k, v in sorted(asked.items())))


def anchor(x: int, y: int) -> ot.Anchor:
    a = ot.Anchor()
    a.Format, a.XCoordinate, a.YCoordinate = 1, x, y
    return a


def corpus_words() -> list[str]:
    """Every distinct Arabic word of the Hadith Encyclopedia (its hadith, explanations, benefits and
    titles): the prose this face is for."""
    import re
    sys.path.insert(0, str(ROOT / "Scripts"))
    import build_hadeethenc_pack as henc
    words = set()
    for entry in henc.read_pack()["full"]:
        for key, value in entry["ar"].items():
            for text in (value if isinstance(value, list) else [value]):
                words.update(re.findall(r"[ء-ٰٟ-ۓۖ-ۭ]+", text))
    return sorted(words)


def make(src: Path, out: Path, words: list[str], tool: Path) -> None:
    """The whole face: the dots, then the signs around the ya once it has them; every other word is as `src` has it."""
    import patch_crowded_marks
    build(src, out)
    with_ya = [word for word in words if "ي" in word]
    step_aside(out, [word for word in with_ya if "\u0650ي" in word], tool)
    patch_crowded_marks.patch(out, with_ya, tool)


if __name__ == "__main__":
    import patch_crowded_marks
    make(SRC, OUT, patch_crowded_marks.every_word(), patch_crowded_marks.shaper())
    if "--check" in sys.argv:
        import subprocess, tempfile
        with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False, encoding="utf-8") as f:
            f.write("\n".join(corpus_words()))
        sys.exit(subprocess.call(["swift", str(ROOT / "Scripts/check_uthmani_prose_font.swift"), str(SRC), str(OUT), f.name]))
