#!/usr/bin/env python3
"""Give the iqlab meem its own glyph in Uthmani.ttf wherever the face bakes it into the letter, in place.

WHY: iqlab is coloured on the small meem that marks it, above (U+06E2) or below (U+06ED), and the
letter keeps its own rule. CoreText draws a glyph in the colour of its FIRST character, so the meem
can only take the iqlab colour where it is a glyph of its own. KFGQPC HAFS bakes it into the letter
in 136 places (21 ligatures in GSUB lookup 4: the laam of حِلُّۢ with its shadda and damma, the taa
of مُحِيطُۢ, the raa of كَافِرِۭ, the noon of أَنۢبِئۡهُم ...), and there the whole letter had to be
painted. Abu, 2026-12-08, on حِلُّۢ in the Word Study card: "the tiny meem isnt colored the whole
letter is i thought we fixed that".
Deleting the ligatures is no fix: unbaked, the meem lands on the letter or on its vowel (checked
2026-10-27, `iqlab-meem-follows-the-glyph`).

HOW: each baked glyph G is split into two NEW glyphs drawn from G's own outlines:
  * G.base: every contour of G except the meem's, with G's advance (GDEF base)
  * G.meem: the meem's contours only, zero advance (GDEF mark)
and lookup 4's rule  [letter, marks..., meem] -> G  becomes, at the same point of 'calt':
  * a chained lookup: [letter, marks...] followed by the meem -> G.base
  * a chained lookup: the meem after G.base -> G.meem
plus a mark-to-base lookup in 'mark' that hangs G.meem at G.base's origin, so the meem lands where
it sat inside G. Together the two glyphs draw exactly G, with the same advance, so line breaks and
mushaf pages do not move; only the meem now maps to its own character. `--check` proves it with
CoreText on every distinct word of every Quran text the app ships.

The 21 baked glyphs are outputs of lookup 4 only: no other substitution or positioning names them,
so nothing after them can tell G.base and G.meem from G. The old glyphs stay in the font, unreached,
so the glyph order other patches index into (`patch_dotless_glyphs.py`, the medallion patches) is
unchanged; the new glyphs are appended after it.

NOT the kasra + low meem of قِۭ (61 places, `liga` lookup 8, the mark `afii57456_uni06E2`): it is a
mark that 11 other lookups name in their contexts, and there the paint covers only the kasra and the
meem, never the letter. (That mark is cut too since 2026-12-24: patch_word_ligature_colors.py,
`split_kasra_meem`.)

Idempotent: a face with no meem in lookup 4's ligatures is reported and left alone.
Run:  python3 Scripts/patch_iqlab_meem_glyphs.py [--check]
Then REBOOT the simulator before visual verification (in-place ttf edits poison its font cache).
"""
import subprocess
import sys
import tempfile
from pathlib import Path

from fontTools.ttLib import TTFont
from fontTools.ttLib.tables import otBase
from fontTools.ttLib.tables import otTables as ot
from fontTools.ttLib.tables import ttProgram
from fontTools.ttLib.tables._g_l_y_f import Glyph, GlyphCoordinates

ROOT = Path(__file__).resolve().parent.parent
FONT = ROOT / "Resources/Fonts/Uthmani.ttf"
MEEMS = ("uni06E2", "uni06ED")
LIGATURE_LOOKUP = 4

# The meem's contours inside each baked glyph (its body, and the hole or tail where the face draws
# them apart), read off the outlines drawn one colour per contour. With each, the glyph's contour count
# and the meem contours' point counts, so a different build of the face stops the patch instead of
# cutting the wrong outline.
MEEM_CONTOURS = {
    # glyph: (contours in the glyph, {meem contour: its points})
    "gly04": (5, {2: 41, 4: 8}),          # ج + kasra + low meem
    "gly035": (4, {1: 41, 3: 8}),         # ر + kasra + low meem
    "gly06": (3, {1: 47}),                # س + kasra + low meem
    "gly07": (5, {3: 47}),                # ش + kasra + low meem
    "gly09": (3, {1: 49}),                # م + kasra + low meem
    "gly020": (6, {3: 28, 4: 8, 5: 22}),  # ي + hamza below + kasra + low meem
    "gly034": (5, {0: 41, 2: 8}),         # ـا + hamza below + kasra + low meem
    "gly018": (6, {5: 49}),               # ـة + damma + high meem
    "gly019": (5, {3: 49}),               # ـة + fatha + high meem
    "gly05": (4, {2: 41, 3: 8}),          # ـح + kasra + low meem
    "gly036": (4, {1: 41, 3: 8}),         # ـر + kasra + low meem
    "gly08": (3, {1: 47}),                # ـس + kasra + low meem
    "gly011": (5, {4: 49}),               # ـط + damma + high meem
    "gly012": (6, {2: 49}),               # ـظ + damma + high meem
    "gly013": (4, {1: 41, 3: 8}),         # ـل + kasra + low meem
    "gly014": (5, {4: 56}),               # ـل + shadda + damma + high meem
    "gly033": (5, {1: 41, 3: 8}),         # ـل + shadda + kasra + low meem
    "gly010": (6, {3: 23, 4: 7, 5: 24}),  # ـم + kasra + low meem
    "gly015": (5, {2: 41, 4: 8}),         # ـن + kasra + low meem
    "gly016": (3, {0: 49}),               # نـ + high meem
    "gly017": (3, {2: 49}),               # ـنـ + high meem
}


def meem_ligatures(font):
    """(subtable, first glyph, ligature) for every ligature of lookup 4 that takes in a small meem."""
    lookup = font["GSUB"].table.LookupList.Lookup[LIGATURE_LOOKUP]
    assert lookup.LookupType == 4, "lookup 4 is no longer the ligature lookup"
    found = []
    for subtable in lookup.SubTable:
        for first, ligatures in subtable.ligatures.items():
            for ligature in ligatures:
                if ligature.Component and ligature.Component[-1] in MEEMS:
                    found.append((subtable, first, ligature))
    return found


def split_glyph(glyf, name):
    """G's outlines as two simple glyphs: everything but the meem, and the meem."""
    glyph = glyf[name]
    expected_count, meem_points = MEEM_CONTOURS[name]
    assert not glyph.isComposite() and glyph.numberOfContours == expected_count, \
        f"{name}: {glyph.numberOfContours} contours, expected {expected_count}"
    coords, ends, flags = glyph.getCoordinates(glyf)
    coords, flags = [tuple(point) for point in coords], list(flags)
    contours, start = [], 0
    for end in ends:
        contours.append((list(coords[start:end + 1]), list(flags[start:end + 1])))
        start = end + 1
    for index, points in meem_points.items():
        assert len(contours[index][0]) == points, \
            f"{name}: contour {index} has {len(contours[index][0])} points, expected {points}"

    def build(indices):
        out = Glyph()
        out.numberOfContours = len(indices)
        all_coords, all_flags, end_points = [], [], []
        for i in indices:
            points, point_flags = contours[i]
            all_coords += points
            all_flags += point_flags
            end_points.append(len(all_coords) - 1)
        out.coordinates = GlyphCoordinates(all_coords)
        out.flags = bytearray(all_flags)
        out.endPtsOfContours = end_points
        # The face's hints index the whole glyph's points; iOS does not run TrueType hints.
        out.program = ttProgram.Program()
        out.program.fromBytecode(b"")
        out.recalcBounds(glyf)
        return out

    rest = [i for i in range(len(contours)) if i not in meem_points]
    return build(rest), build(sorted(meem_points))


def lookup(kind, flag, subtables):
    made = ot.Lookup()
    made.LookupType, made.LookupFlag = kind, flag
    made.SubTable = subtables
    made.SubTableCount = len(subtables)
    return made


def single(mapping):
    sub = ot.SingleSubst()
    sub.Format = 2
    sub.mapping = mapping
    return sub


def ligature_subst(first, rest, out):
    sub = ot.LigatureSubst()
    sub.Format = 1
    lig = ot.Ligature()
    lig.Component = list(rest)
    lig.CompCount = len(rest) + 1
    lig.LigGlyph = out
    sub.ligatures = {first: [lig]}
    return sub


def coverage(glyphs):
    cov = ot.Coverage()
    cov.glyphs = list(glyphs)
    return cov


def chained(backtrack, inputs, lookahead, nested_index):
    sub = ot.ChainContextSubst()
    sub.Format = 3
    sub.BacktrackCoverage = [coverage([g]) for g in backtrack]
    sub.BacktrackGlyphCount = len(backtrack)
    sub.InputCoverage = [coverage([g]) for g in inputs]
    sub.InputGlyphCount = len(inputs)
    sub.LookAheadCoverage = [coverage([g]) for g in lookahead]
    sub.LookAheadGlyphCount = len(lookahead)
    record = ot.SubstLookupRecord()
    record.SequenceIndex, record.LookupListIndex = 0, nested_index
    sub.SubstLookupRecord = [record]
    sub.SubstCount = 1
    return sub


def shift_lookup_records(node, at, by):
    """Every nested lookup index at or past `at` moves up by `by` (contextual lookups name others)."""
    if isinstance(node, list):
        for item in node:
            shift_lookup_records(item, at, by)
    elif isinstance(node, otBase.BaseTable):
        if type(node).__name__ in ("SubstLookupRecord", "PosLookupRecord"):
            if node.LookupListIndex >= at:
                node.LookupListIndex += by
            return
        for value in vars(node).values():
            if isinstance(value, (list, otBase.BaseTable)):
                shift_lookup_records(value, at, by)


def anchor(x, y):
    a = ot.Anchor()
    a.Format, a.XCoordinate, a.YCoordinate = 1, x, y
    return a


def patch(path=FONT):
    font = TTFont(path, lazy=False)
    if any(name + ".base" in font.getGlyphOrder() for name in MEEM_CONTOURS):
        print(f"{path.name}: the baked meems are already split - already patched")
        return False
    found = meem_ligatures(font)
    if not found:
        print(f"{path.name}: no small meem baked into a letter in lookup {LIGATURE_LOOKUP}, skipped")
        return False
    names = sorted(lig.LigGlyph for _, _, lig in found)
    assert names == sorted(MEEM_CONTOURS), f"baked meem glyphs changed: {names}"

    glyf, hmtx = font["glyf"], font["hmtx"]
    gdef = font["GDEF"].table.GlyphClassDef.classDefs
    gsub = font["GSUB"].table
    gpos = font["GPOS"].table
    assert getattr(gsub, "FeatureVariations", None) is None

    # Glyphs, appended after the existing order.
    order = font.getGlyphOrder()
    added = []
    for _, _, lig in found:
        base, meem = split_glyph(glyf, lig.LigGlyph)
        for suffix, glyph, advance, glyph_class in ((".base", base, hmtx[lig.LigGlyph][0], 1), (".meem", meem, 0, 3)):
            name = lig.LigGlyph + suffix
            glyf.glyphs[name] = glyph
            hmtx.metrics[name] = (advance, glyph.xMin)
            gdef[name] = glyph_class
            added.append(name)
    order = order + added
    font.setGlyphOrder(order)
    glyf.glyphOrder = order

    # GSUB. The nested lookups go at the end (no feature runs them); the two chained ones go in
    # front of lookup 4, where the baked ligatures used to form, so they meet the same glyphs.
    flag = gsub.LookupList.Lookup[LIGATURE_LOOKUP].LookupFlag
    nested, form_base, form_meem = [], [], []
    for subtable, first, lig in found:
        g, meem, marks = lig.LigGlyph, lig.Component[-1], list(lig.Component[:-1])
        base_lookup = (lookup(4, flag, [ligature_subst(first, marks, g + ".base")]) if marks
                       else lookup(1, flag, [single({first: g + ".base"})]))
        nested.append((base_lookup, lambda index, first=first, marks=marks, meem=meem:
                       form_base.append(chained([], [first] + marks, [meem], index))))
        meem_lookup = lookup(1, flag, [single({meem: g + ".meem"})])
        nested.append((meem_lookup, lambda index, g=g, meem=meem:
                       form_meem.append(chained([g + ".base"], [meem], [], index))))
        subtable.ligatures[first] = [other for other in subtable.ligatures[first] if other is not lig]
        if not subtable.ligatures[first]:
            del subtable.ligatures[first]
        print(f"  {' + '.join([first] + list(lig.Component))} -> {g}.base + {g}.meem")

    lookups = gsub.LookupList.Lookup
    shift_lookup_records(lookups, LIGATURE_LOOKUP, 2)
    for record in gsub.FeatureList.FeatureRecord:
        record.Feature.LookupListIndex = [i + 2 if i >= LIGATURE_LOOKUP else i
                                          for i in record.Feature.LookupListIndex]
    for made, wire in nested:
        lookups.append(made)
        wire(len(lookups) + 2 - 1)  # its index once the two chained lookups are in front
    lookups.insert(LIGATURE_LOOKUP, lookup(6, flag, form_meem))
    lookups.insert(LIGATURE_LOOKUP, lookup(6, flag, form_base))
    gsub.LookupList.LookupCount = len(lookups)
    for record in gsub.FeatureList.FeatureRecord:
        if LIGATURE_LOOKUP + 2 in record.Feature.LookupListIndex:  # every 'calt' that ran lookup 4
            record.Feature.LookupListIndex = sorted(record.Feature.LookupListIndex
                                                    + [LIGATURE_LOOKUP, LIGATURE_LOOKUP + 1])
            record.Feature.LookupCount = len(record.Feature.LookupListIndex)

    # GPOS: each meem hangs at its letter's origin, where it sat inside the baked glyph.
    bases = sorted((n for n in added if n.endswith(".base")), key=font.getGlyphID)
    meems = sorted((n for n in added if n.endswith(".meem")), key=font.getGlyphID)
    mark_base = ot.MarkBasePos()
    mark_base.Format = 1
    mark_base.MarkCoverage = coverage(meems)
    mark_base.ClassCount = 1
    mark_array = ot.MarkArray()
    mark_array.MarkRecord = []
    for _ in meems:
        record = ot.MarkRecord()
        record.Class, record.MarkAnchor = 0, anchor(0, 0)
        mark_array.MarkRecord.append(record)
    mark_array.MarkCount = len(meems)
    mark_base.MarkArray = mark_array
    mark_base.BaseCoverage = coverage(bases)
    base_array = ot.BaseArray()
    base_array.BaseRecord = []
    for _ in bases:
        record = ot.BaseRecord()
        record.BaseAnchor = [anchor(0, 0)]
        base_array.BaseRecord.append(record)
    base_array.BaseCount = len(bases)
    mark_base.BaseArray = base_array
    gpos.LookupList.Lookup.append(lookup(4, 1, [mark_base]))
    gpos.LookupList.LookupCount = len(gpos.LookupList.Lookup)
    for record in gpos.FeatureList.FeatureRecord:
        if record.FeatureTag == "mark":
            record.Feature.LookupListIndex = record.Feature.LookupListIndex + [len(gpos.LookupList.Lookup) - 1]
            record.Feature.LookupCount = len(record.Feature.LookupListIndex)

    font.save(path)
    print(f"{path.name}: {len(found)} baked meems split into a letter glyph and a meem glyph")
    return True


def quran_words():
    """Every distinct word of every Quran text the app ships (Hafs, the KFGQPC riwayat, the beta ones)."""
    import json
    out = Path(tempfile.mkdtemp(prefix="quran-texts-"))
    source = (ROOT / "Scripts/audit_quran_font_coverage.py").read_text().split("# ----------", 1)[0]
    source = source.replace("pathlib.Path(tempfile.mkdtemp(prefix='quran-texts-'))", f"pathlib.Path({str(out)!r})")
    source = source.replace("pathlib.Path(__file__).resolve().parent.parent", f"pathlib.Path({str(ROOT)!r})")
    exec(compile(source, "audit_quran_font_coverage.py", "exec"), {"__name__": "decode"})
    words = set()
    for path in out.glob("*.json"):
        if path.name == "SurahNames.json":
            continue
        for text in json.loads(path.read_text()).values():
            words.update(text.split())
    return sorted(words)


if __name__ == "__main__":
    before = Path(tempfile.mkdtemp()) / "Uthmani-before.ttf"
    before.write_bytes(FONT.read_bytes())
    patch()
    if "--check" in sys.argv:
        with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False, encoding="utf-8") as f:
            f.write("\n".join(quran_words()))
        sys.exit(subprocess.call(["swift", str(ROOT / "Scripts/check_iqlab_meem_glyphs.swift"),
                                  str(before), str(FONT), f.name]))
