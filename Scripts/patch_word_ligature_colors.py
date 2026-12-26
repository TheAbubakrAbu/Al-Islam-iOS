#!/usr/bin/env python3
"""Cut the glyphs of Uthmani.ttf that hold several letters into their parts, so each takes its own tajweed colour, in place.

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

THE LAAM ALIF WITH A MADD (2026-12-24, Abu: "what about Al aakhira how the whole thing is gold"): لۡأٓ, لِأٓ, لَأٓ
and لَّأٓ (`laa02` to `laa06`, about 280 places in Hafs) were one glyph each, so the alif's gold ran over the laam,
its mark and the hamza. The face writes three letters there, as in ءَا: the laam, a hamza with its fatha, and the
alif. Cut the same way:
  * .laam (the laam and its mark), .hamza (the hamza and its fatha, on the أ), .alif (the alif, on the madd sign).
    The two strokes are cut where they cross; the laam keeps the crossing and the foot, as in the face's plain لَا,
    and the alif runs on under it, so no seam shows. `FontGlyphs.plainMaddSeatHamza` keeps the hamza plain.
THE HAMZA WITH A SMALL ALIF (same day): ءَٰ of سَوۡءَٰتِهِمَا, ءَٰٓ of بُرَءَٰٓؤُاْ and ـَٰٔ of ٱلۡـَٰٔنَ (`gly02`, `gly01`,
`gly03`) become .hamza (the hamza and its fatha) and .alif (the small alif, with its madd sign).

LATER THE SAME DAY, when Abu asked for the hidden ones:
  * طِيِٕ of شَٰطِيِٕ (28:30, `gly037`): the heavy taa's blue ran over the yaa and its hamza. Its outlines were already
    apart, so they are only shared out: .taa and .yaa.
  * A stretch mark and the letter it leads to are one glyph too (`TATWEELS`), which begins on the stretch mark, so
    the letter took that mark's colour: the noon of ٱلۡـَٰٔنَ as Warsh reads it (4:18) turned gold with its madd, and the
    yaa of ٱلَّـٰٓيۡ (33:4, al-Bazzi and Qunbul) hid its own. The letter now has all of the drawing, and the mark none.
  * THE KASRA OVER A SMALL MEEM (`split_kasra_meem`, 61 iqlabs like سَوَآءِۭ بَيۡنَنَا): one mark, so the iqlab's green ran
    over the kasra as well. The kasra keeps the mark's name, which many contexts look for, and the meem hangs from it.

They are formed by chained lookups in front of the one that made the ligature, in the same words only. Together
they draw what the ligature drew, with the same advance, so no line or mushaf page breaks differently. `--check`
proves it with CoreText on every distinct word of every Quran text the app ships.

The painter puts the madd of 17:7 on the tatweel (`TajweedStore.collectMaddAndWaslPaintOps`).

Idempotent. Run:  python3 Scripts/patch_word_ligature_colors.py [--check]
Then rebuild the face with dots (python3 Scripts/build_uthmani_prose_font.py), and REBOOT the simulator before
looking (in-place ttf edits poison its font cache).
"""
import copy
import sys
from pathlib import Path

from fontTools.ttLib import TTFont
from fontTools.ttLib.tables import otTables as ot

from joined_letters import check, contours, glyph, kept, split_pairs
from patch_iqlab_meem_glyphs import (FONT, anchor, chained, coverage, ligature_subst, lookup, shift_lookup_records,
                                     single)

# The stroke of gly030 runs from the lam to the last waaw: how far it goes on under that waaw's bowl.
OVERLAP = 60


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


def cut_laam_alif(glyf, name, sizes, body, hamza, laam_marks, marks, counter=None):
    """The laam, the hamza and the alif of a laam alif with a madd. `body` is the outline both strokes share,
    `counter` the small triangle inside it (the forms that start a word), `laam_marks` the contours of the laam's
    mark and `marks` how many characters that is."""
    lines = contours(glyf, name)
    assert [len(line) for line in lines] == sizes, f"{name} changed"
    stroke = lines[body]
    if counter is None:
        # The joined form (laa06): the alif comes down onto the laam's sweep and ends there.
        assert len(stroke) == 90
        (x0, y0), (x1, y1) = stroke[43][0], stroke[76][0]
        alif = stroke[43:77] + [((x1 + 30, y1 - 25), 1), ((x0 + 30, y0 - 25), 1)]
        laam = stroke[76:] + stroke[:44]
    else:
        # The strokes cross: 56 and 0 are the crossing's left corners, 31 its right one, the triangle's top the
        # lowest. 36 and the triangle's right corner are where the alif meets the laam's foot.
        assert len(stroke) == 81
        inside = lines[counter]
        top = max(range(len(inside)), key=lambda i: inside[i][0][1])
        assert inside[0][1] and inside[top][1] and stroke[0][1] and all(stroke[i][1] for i in (31, 36, 56))
        (x0, y0), (x1, y1) = stroke[36][0], inside[0][0]
        alif = (stroke[56:] + stroke[:1] + stroke[31:37] + [((x0 - 6, y0 - OVERLAP), 1), ((x1 - 4, y1 - OVERLAP), 1)]
                + inside[:top + 1])
        laam = stroke[:32] + inside[top:] + inside[:1] + stroke[36:57]
    fatha = [i for i in range(len(lines)) if i not in (body, counter, hamza) and i not in laam_marks]
    assert len(fatha) == 1
    return [(".laam", 1 + marks, [laam] + [lines[i] for i in laam_marks], 1),
            (".hamza", 1, [lines[hamza], lines[fatha[0]]], 3),
            (".alif", 1, [alif], 1)]


def cut_small_alif(glyf, name, sizes, letters, alif, characters):
    lines = contours(glyf, name)
    assert [len(line) for line in lines] == sizes, f"{name} changed"
    return [(".hamza", characters[0], [lines[i] for i in letters], 1),
            (".alif", characters[1], [lines[i] for i in alif], 3)]


# In this order: gly02's letters begin gly01's, and the glyph cut first is looked for first.
LIGATURES = {
    "gly030": cut_liyasuuu,
    "gly031": cut_raa_hamza,
    "laa02": lambda glyf: cut_laam_alif(glyf, "laa02", [10, 81, 51, 28, 24], 1, 2, [3], 1, counter=0),
    "laa03": lambda glyf: cut_laam_alif(glyf, "laa03", [55, 12, 81, 53, 23], 2, 3, [0], 1, counter=1),
    "laa04": lambda glyf: cut_laam_alif(glyf, "laa04", [11, 81, 52, 24, 24], 1, 2, [3], 1, counter=0),
    "laa05": lambda glyf: cut_laam_alif(glyf, "laa05", [9, 81, 52, 23, 24, 65], 1, 2, [4, 5], 2, counter=0),
    "laa06": lambda glyf: cut_laam_alif(glyf, "laa06", [90, 51, 55, 24], 0, 1, [2], 1),
    "gly01": lambda glyf: cut_small_alif(glyf, "gly01", [61, 25, 39, 22], [0, 3], [1, 2], (2, 2)),
    "gly02": lambda glyf: cut_small_alif(glyf, "gly02", [61, 25, 22], [0, 2], [1], (2, 1)),
    "gly03": lambda glyf: cut_small_alif(glyf, "gly03", [30, 54, 22, 25], [0, 1, 2], [3], (3, 1)),
    "gly037": lambda glyf: cut_taa_yaa(glyf),
}
# Stretch mark + noon, and stretch mark + yaa. (The rest of the face's k glyphs are in no word that is coloured.)
TATWEELS = ("k97", "k101")
KASRA, KASRA_MEEM = "afii57456", "afii57456_uni06E2"


def cut_taa_yaa(glyf):
    lines = contours(glyf, "gly037")
    assert [len(line) for line in lines] == [70, 16, 80, 54, 24, 20], "gly037 changed"
    return [(".taa", 2, [lines[i] for i in (0, 1, 5)], 1), (".yaa", 3, [lines[i] for i in (2, 3, 4)], 1)]


def split_kasra_meem(font, meem):
    """KASRA_MEEM, one mark for a kasra and the small meem under it, becomes the kasra alone, and `meem` a mark of
    its own hung from it at the same origin. Every context that looks past the pair is given the same rule with the
    meem standing there too."""
    glyf, hmtx = font["glyf"], font["hmtx"]
    gsub, gpos = font["GSUB"].table, font["GPOS"].table
    lookups, name = gsub.LookupList.Lookup, KASRA_MEEM + ".meem"
    if name in font.getGlyphOrder():
        return False
    lines = contours(glyf, KASRA_MEEM)
    # The kasra is the outline above; the meem's stroke and hole are under it.
    top = max(range(len(lines)), key=lambda i: min(y for (_, y), _ in lines[i]))
    assert len(lines) == 3 and min(y for (_, y), _ in lines[top]) > max(
        y for i, line in enumerate(lines) if i != top for (_, y), _ in line), f"{KASRA_MEEM} changed"
    for part, outlines in ((name, [line for i, line in enumerate(lines) if i != top]), (KASRA_MEEM, [lines[top]])):
        glyf.glyphs[part] = glyph(glyf, outlines)
        hmtx.metrics[part] = (0, glyf.glyphs[part].xMin)
    font["GDEF"].table.GlyphClassDef.classDefs[name] = 3
    order = font.getGlyphOrder() + [name]
    font.setGlyphOrder(order)
    glyf.glyphOrder = order

    contexts = 0
    for table, kind in ((gsub, 6), (gpos, 8)):
        for made in table.LookupList.Lookup:
            if made.LookupType != kind or made.LookupFlag & 8:
                continue
            for sub in list(made.SubTable):
                for side in ("BacktrackCoverage", "LookAheadCoverage"):
                    for place, cover in enumerate(getattr(sub, side)):
                        # Behind, the meem stands between the pair and what follows; ahead, only something further on sees it.
                        if KASRA_MEEM not in cover.glyphs or (side == "LookAheadCoverage" and place == len(getattr(sub, side)) - 1):
                            continue
                        also = copy.deepcopy(sub)
                        covers = getattr(also, side)
                        covers[place] = coverage([KASRA_MEEM])
                        covers.insert(place if side == "BacktrackCoverage" else place + 1, coverage([name]))
                        also.BacktrackGlyphCount, also.LookAheadGlyphCount = len(also.BacktrackCoverage), len(also.LookAheadCoverage)
                        made.SubTable.append(also)
                        contexts += 1
                made.SubTableCount = len(made.SubTable)

    # GSUB: the kasra before a meem, then the meem after that kasra, where the pair formed.
    at, first, lig, sub = next((index, first, lig, sub) for index, made in enumerate(lookups) if made.LookupType == 4
                               for sub in made.SubTable for first, ligs in sub.ligatures.items() for lig in ligs
                               if lig.LigGlyph == KASRA_MEEM)
    assert (first, lig.Component) == (KASRA, [meem]), f"{KASRA_MEEM} is made of {first} + {lig.Component}"
    flag = lookups[at].LookupFlag
    sub.ligatures[first] = [other for other in sub.ligatures[first] if other is not lig]
    if not sub.ligatures[first]:
        del sub.ligatures[first]
    shift_lookup_records(lookups, at, 2)
    lookups += [lookup(1, flag, [single({KASRA: KASRA_MEEM})]), lookup(1, flag, [single({meem: name})])]
    lookups[at:at] = [lookup(6, flag, [chained([], [KASRA], [meem], len(lookups))]),
                      lookup(6, flag, [chained([KASRA_MEEM], [meem], [], len(lookups) + 1)])]
    gsub.LookupList.LookupCount = len(lookups)
    for record in gsub.FeatureList.FeatureRecord:
        indices = [i + 2 if i >= at else i for i in record.Feature.LookupListIndex]
        record.Feature.LookupListIndex = sorted(indices + ([at, at + 1] if at + 2 in indices else []))
        record.Feature.LookupCount = len(record.Feature.LookupListIndex)

    # GPOS: the meem hangs from the kasra.
    hang = ot.MarkMarkPos()
    hang.Format, hang.ClassCount = 1, 1
    hang.Mark1Coverage, hang.Mark2Coverage = coverage([name]), coverage([KASRA_MEEM])
    hang.Mark1Array, hang.Mark2Array = ot.Mark1Array(), ot.Mark2Array()
    mark, under = ot.MarkRecord(), ot.Mark2Record()
    mark.Class, mark.MarkAnchor, under.Mark2Anchor = 0, anchor(0, 0), [anchor(0, 0)]
    hang.Mark1Array.MarkRecord, hang.Mark1Array.MarkCount = [mark], 1
    hang.Mark2Array.Mark2Record, hang.Mark2Array.Mark2Count = [under], 1
    gpos.LookupList.Lookup.append(lookup(6, 1, [hang]))
    gpos.LookupList.LookupCount = len(gpos.LookupList.Lookup)
    for record in gpos.FeatureList.FeatureRecord:
        if record.FeatureTag == "mark":
            record.Feature.LookupListIndex = record.Feature.LookupListIndex + [len(gpos.LookupList.Lookup) - 1]
            record.Feature.LookupCount = len(record.Feature.LookupListIndex)
    print(f"  {KASRA_MEEM} -> the kasra + {name}, {contexts} contexts extended")
    return True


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

    # GPOS: a part that is a mark hangs at the origin of the letter before it, which is the ligature's own.
    marks = sorted((ligature + suffix for suffix, _, _, kind in parts if kind == 3), key=font.getGlyphID)
    if marks:
        hang = ot.MarkBasePos()
        hang.Format, hang.ClassCount = 1, 1
        bases = sorted((ligature + suffix for suffix, _, _, kind in parts if kind == 1), key=font.getGlyphID)
        hang.MarkCoverage, hang.BaseCoverage = coverage(marks), coverage(bases)
        hang.MarkArray, hang.BaseArray = ot.MarkArray(), ot.BaseArray()
        hang.MarkArray.MarkRecord = []
        for _ in marks:
            record = ot.MarkRecord()
            record.Class, record.MarkAnchor = 0, anchor(0, 0)
            hang.MarkArray.MarkRecord.append(record)
        hang.MarkArray.MarkCount = len(marks)
        hang.BaseArray.BaseRecord, hang.BaseArray.BaseCount = [], len(bases)
        for _ in bases:
            base = ot.BaseRecord()
            base.BaseAnchor = [anchor(0, 0)]
            hang.BaseArray.BaseRecord.append(base)
        gpos.LookupList.Lookup.append(lookup(4, 1, [hang]))
        gpos.LookupList.LookupCount = len(gpos.LookupList.Lookup)
        for record in gpos.FeatureList.FeatureRecord:
            if record.FeatureTag == "mark":
                record.Feature.LookupListIndex = record.Feature.LookupListIndex + [len(gpos.LookupList.Lookup) - 1]
                record.Feature.LookupCount = len(record.Feature.LookupListIndex)
    # GPOS: where the face hung the next letter on the ligature, it hangs it on the last part that is a letter.
    last = [ligature + suffix for suffix, _, _, kind in parts if kind == 1][-1]
    for made in gpos.LookupList.Lookup:
        for sub in made.SubTable:
            if made.LookupType != 3 or ligature not in sub.Coverage.glyphs:
                continue
            rows = dict(zip(sub.Coverage.glyphs, sub.EntryExitRecord))
            assert rows[ligature].EntryAnchor is None, f"{ligature} hangs on the letter before it"
            rows[last] = rows[ligature]
            sub.Coverage.glyphs = sorted(rows, key=font.getGlyphID)
            sub.EntryExitRecord = [rows[name] for name in sub.Coverage.glyphs]
            sub.EntryExitCount = len(sub.EntryExitRecord)
    print(f"  {ligature} -> {' + '.join(ligature + suffix for suffix, _, _, _ in parts)}")


def patch(path=FONT):
    font = TTFont(path, lazy=False)
    order = font.getGlyphOrder()
    left = [name for name in LIGATURES if not any(glyph.startswith(name + ".") for glyph in order)]
    for name in left:
        split(font, name, LIGATURES[name])
    changed = bool(left)
    if TATWEELS[0] + ".1" not in font.getGlyphOrder():
        split_pairs(font, lambda name: [[], contours(font["glyf"], name)] if name in TATWEELS else None)
        changed = True
    changed = split_kasra_meem(font, "uni06ED") or changed
    if not changed:
        print(f"{path.name}: every glyph is already in parts - already patched")
        return False
    font.save(path)
    print(f"{path.name}: cut into parts")
    return True


if __name__ == "__main__":
    path = Path(sys.argv[sys.argv.index("--font") + 1]) if "--font" in sys.argv else FONT
    before = kept(path)
    patch(path)
    if "--check" in sys.argv:
        sys.exit(check(before, path))
