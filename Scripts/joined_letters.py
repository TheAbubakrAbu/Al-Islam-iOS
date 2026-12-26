"""Cutting a glyph that joins two or three letters into one glyph per letter, for the scripts that patch the Quran faces.

A glyph takes one colour, so letters drawn as one glyph cannot show their own tajweed colours. Each cut keeps the
drawing exactly as it was: the outline is parted along a line, the first letter runs on a little under the next so
no seam shows, and every part keeps the origin of the whole. The first part has its whole advance and the others
none, so nothing moves and no line or page breaks differently.

Used by patch_warsh_joined_letters.py (Warsh.ttf), patch_indopak_kufi_joined_letters.py (Indopak.ttf, Kufi.ttf),
patch_word_ligature_colors.py (Uthmani.ttf) and build_hijazi_font.py (Hijazi*.ttf). `check()` proves a patch with CoreText.
"""
import math
import subprocess
import tempfile
from pathlib import Path

from fontTools.ttLib.tables import otTables as ot
from fontTools.ttLib.tables import ttProgram
from fontTools.ttLib.tables._g_l_y_f import Glyph, GlyphCoordinates

from patch_iqlab_meem_glyphs import ROOT, chained, coverage, lookup, quran_words, shift_lookup_records, single

# How far a letter's stroke runs on under the next one, in font units.
OVERLAP = 40


# MARK: Outlines

def contours(glyf, name):
    coords, ends, flags = glyf[name].getCoordinates(glyf)
    out, start = [], 0
    for end in ends:
        out.append([(tuple(coords[i]), flags[i] & 1) for i in range(start, end + 1)])
        start = end + 1
    return out


def glyph(glyf, parts):
    out = Glyph()
    out.numberOfContours = len(parts)
    coords, flags, ends = [], [], []
    for part in parts:
        coords += [(x, y) for (x, y), _ in part]
        flags += [on for _, on in part]
        ends.append(len(coords) - 1)
    out.coordinates, out.flags, out.endPtsOfContours = GlyphCoordinates(coords), bytearray(flags), ends
    # The face's hints index the whole glyph's points; iOS does not run TrueType hints.
    out.program = ttProgram.Program()
    out.program.fromBytecode(b"")
    out.recalcBounds(glyf)
    return out


def segments(points):
    """A TrueType outline as its lines (p, None, q) and curves (p, control, q), in order."""
    full = []
    for i, (p, on) in enumerate(points):
        q, next_on = points[(i + 1) % len(points)]
        full.append((p, on))
        if not on and not next_on:
            full.append((((p[0] + q[0]) / 2, (p[1] + q[1]) / 2), 1))
    start = next(i for i, (_, on) in enumerate(full) if on)
    full = full[start:] + full[:start] + [full[start]]
    out, i = [], 0
    while i < len(full) - 1:
        if full[i + 1][1]:
            out.append((full[i][0], None, full[i + 1][0]))
            i += 1
        else:
            out.append((full[i][0], full[i + 1][0], full[i + 2][0]))
            i += 2
    return out


def between(p, q, t):
    return (p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t)


def at(segment, t):
    p, c, q = segment
    return between(p, q, t) if c is None else between(between(p, c, t), between(c, q, t), t)


def piece(segment, t, u):
    p, c, q = segment
    if c is None:
        return (at(segment, t), None, at(segment, u))
    return (at(segment, t), between(between(p, c, t), between(c, q, t), u), at(segment, u))


def crossings(outline, x):
    """Where the outline crosses the upright line at x: (height, segment, how far along it)."""
    out = []
    for i, (p, c, q) in enumerate(outline):
        a, b, d = p[0] - x, (p[0] if c is None else c[0]) - x, q[0] - x
        if c is None:
            found = [a / (a - d)] if (a < 0) != (d < 0) else []
        else:
            k, m = a - 2 * b + d, 2 * (b - a)
            if abs(k) < 1e-9:
                found = [-a / m] if abs(m) > 1e-9 else []
            else:
                root = m * m - 4 * k * a
                found = [(-m + sign * root ** 0.5) / (2 * k) for sign in (-1, 1)] if root > 0 else []
        out += [(at((p, c, q), t)[1], i, t) for t in found if 0 < t <= 1]
    return sorted(out)


def cut(outline, x, y, left):
    """The part of the outline on one side of an upright cut through the stroke that covers (x, y)."""
    heights = crossings(outline, x)
    below, above = [c for c in heights if c[0] <= y], [c for c in heights if c[0] > y]
    assert below and above and len(below) % 2 == 1, f"no stroke at {x}, {y}: {[round(c[0]) for c in heights]}"
    (_, i, t), (_, j, u) = sorted((below[-1], above[0]), key=lambda c: (c[1], c[2]))
    if i == j:
        one = [piece(outline[i], t, u)]
        two = [piece(outline[i], u, 1)] + outline[i + 1:] + outline[:i] + [piece(outline[i], 0, t)]
    else:
        one = [piece(outline[i], t, 1)] + outline[i + 1:j] + [piece(outline[j], 0, u)]
        two = [piece(outline[j], u, 1)] + outline[j + 1:] + outline[:i] + [piece(outline[i], 0, t)]
    # The first piece leaves the cut to one side or the other. It is closed along the cut, for the next one.
    kept = one if (at(one[0], 0.01)[0] < x) == left else two
    return kept + [(kept[-1][2], None, kept[0][0])]


def turned(outline, degrees):
    """The outline turned clockwise: what lay in the direction `degrees` now lies to the right."""
    c, s = math.cos(math.radians(degrees)), math.sin(math.radians(degrees))

    def turn(p):
        return None if p is None else (p[0] * c + p[1] * s, p[1] * c - p[0] * s)
    return [tuple(turn(p) for p in segment) for segment in outline]


def cut_across(outline, x, y, towards, next_letter, run=0):
    """`cut` along any line through (x, y): the letter before lies in the direction `towards`, in degrees (0 is to
    the right, 90 above), and `run` moves the line on towards the next letter."""
    if towards == 0:
        return cut(outline, x - run, y, next_letter)
    (px, py), _, _ = turned([((x, y), None, (x, y))], towards)[0]
    return turned(cut(turned(outline, towards), px - run, py, next_letter), -towards)


def points(outline):
    """The TrueType points of an outline. A point halfway between two controls is left out, as in the face: rounded
    to whole units it would move the curve."""
    out = []
    for i, (p, c, q) in enumerate(outline):
        before = outline[i - 1][1]
        halfway = c and before and outline[i - 1][2] == p and between(before, c, 0.5) == p
        out += ([] if halfway else [(p, 1)]) + ([] if c is None else [(c, 0)])
    out.append((outline[-1][2], 1))
    out = [((round(x), round(y)), on) for (x, y), on in out]
    out = [p for i, p in enumerate(out) if i == 0 or p != out[i - 1]]
    return out[:-1] if out[0] == out[-1] else out


def size(outline):
    ring = [p for p, _ in outline]
    return abs(sum(p[0] * q[1] - q[0] * p[1] for p, q in zip(ring, ring[1:] + ring[:1])))


def cut_pair(glyf, name, cuts):
    """The outlines of each letter, right to left, cut upright at each (x, y); dots go to their side of the cut."""
    lines = contours(glyf, name)
    lines.sort(key=size, reverse=True)
    rest, parts = segments(lines[0]), []
    for x, y in cuts:
        parts.append([points(cut(rest, x - OVERLAP, y, left=False))])
        rest = cut(rest, x, y, left=True)
    parts.append([points(rest)])
    for line in lines[1:]:
        middle = (min(x for (x, _), _ in line) + max(x for (x, _), _ in line)) / 2
        parts[sum(middle < x for x, _ in cuts)].append(line)
    return parts


# MARK: The font's tables

def split_pairs(font, outlines, over_marks=True):
    """Cut every ligature that joins letters over their marks, or, with `over_marks` False, those that join bare
    letters too. `outlines(name)` gives the outlines of each letter, right to left, or None for a glyph to leave alone.

      * GSUB: where a pair formed, chained lookups now give each letter its own part, in the same words only.
      * GPOS: the pair's anchors for its first letter become the first part's, and so on. An exit goes to the last
        part, an entry to the first.
    """
    glyf, hmtx = font["glyf"], font["hmtx"]
    gdef = font["GDEF"].table.GlyphClassDef.classDefs
    gsub, gpos = font["GSUB"].table, font["GPOS"].table
    lookups = gsub.LookupList.Lookup
    parts = {}

    def joins(made):
        return made.LookupType == 4 and (made.LookupFlag & 8 or not over_marks)

    # The glyphs.
    order = font.getGlyphOrder()
    for made in lookups:
        for sub in made.SubTable if joins(made) else []:
            for first, ligatures in sub.ligatures.items():
                for lig in ligatures:
                    name, letters = lig.LigGlyph, 1 + len(lig.Component)
                    if name in parts:
                        continue
                    cuts = outlines(name)
                    if not cuts or len(cuts) != letters:
                        continue
                    parts[name] = [f"{name}.{i + 1}" for i in range(letters)]
                    for i, (part, lines) in enumerate(zip(parts[name], cuts)):
                        outline = glyph(glyf, lines)
                        glyf.glyphs[part], gdef[part] = outline, 1
                        hmtx.metrics[part] = (hmtx[name][0] if i == 0 else 0, outline.xMin)
                        order = order + [part]
    font.setGlyphOrder(order)
    glyf.glyphOrder = order

    # A later lookup that looked for a pair beside a letter now looks for the part that stands there.
    for table, kind in ((gsub, 6), (gpos, 8)):
        for made in table.LookupList.Lookup:
            for sub in made.SubTable if made.LookupType == kind else []:
                assert sub.Format == 3, "a contextual lookup of another format"
                for covers, which in ((sub.BacktrackCoverage, -1), (sub.LookAheadCoverage, 0)):
                    for place, cover in enumerate(covers):
                        extra = [parts[g][which] for g in cover.glyphs if g in parts]
                        if extra:
                            assert kind == 6 or place == len(covers) - 1, "a pair stands inside a context"
                            cover.glyphs = sorted(set(cover.glyphs) | set(extra), key=font.getGlyphID)
                # Spacing between a pair and the letter after it starts at the pair's last part.
                first = sub.InputCoverage[0] if kind == 8 else None
                if first and any(g in parts for g in first.glyphs):
                    first.glyphs = sorted(set(first.glyphs) | {parts[g][-1] for g in first.glyphs if g in parts}, key=font.getGlyphID)

    # GSUB: in front of each lookup that made pairs, one chained lookup for each letter of them.
    for index in range(len(lookups) - 1, -1, -1):
        made, rows = lookups[index], []
        if not joins(made):
            continue
        for sub in made.SubTable:
            for first, ligatures in list(sub.ligatures.items()):
                rows += [([first] + list(lig.Component), parts[lig.LigGlyph]) for lig in ligatures if lig.LigGlyph in parts]
                sub.ligatures[first] = [lig for lig in ligatures if lig.LigGlyph not in parts]
                if not sub.ligatures[first]:
                    del sub.ligatures[first]
        if not rows:
            continue
        count, flag = max(len(letters) for letters, _ in rows), made.LookupFlag
        shift_lookup_records(lookups, index, count)
        chains = []
        for k in range(count):
            rules = []
            for letters, names in rows:
                if k < len(letters):
                    lookups.append(lookup(1, flag, [single({letters[k]: names[k]})]))
                    rules.append(chained(names[:k][::-1], [letters[k]], letters[k + 1:], len(lookups) - 1 + count))
            chains.append(lookup(6, flag, rules))
        lookups[index:index] = chains
        for record in gsub.FeatureList.FeatureRecord:
            old = record.Feature.LookupListIndex
            new = [i + count if i >= index else i for i in old]
            record.Feature.LookupListIndex = sorted(new + (list(range(index, index + count)) if index in old else []))
            record.Feature.LookupCount = len(record.Feature.LookupListIndex)
        # An emptied lookup stays: other lookups are named by their place.
    gsub.LookupList.LookupCount = len(lookups)

    # GPOS: the marks of each letter, where the pair held them.
    positions, index = gpos.LookupList.Lookup, 0
    while index < len(positions):
        made = positions[index]
        if made.LookupType == 5:
            tables = []
            for sub in made.SubTable:
                rows = {}
                for name, attach in zip(sub.LigatureCoverage.glyphs, sub.LigatureArray.LigatureAttach):
                    for part, component in zip(parts.get(name, []), attach.ComponentRecord):
                        rows[part] = ot.BaseRecord()
                        rows[part].BaseAnchor = component.LigatureAnchor
                if rows:
                    hang = ot.MarkBasePos()
                    hang.Format, hang.ClassCount = 1, sub.ClassCount
                    hang.MarkCoverage, hang.MarkArray = sub.MarkCoverage, sub.MarkArray
                    hang.BaseCoverage = coverage(sorted(rows, key=font.getGlyphID))
                    hang.BaseArray = ot.BaseArray()
                    hang.BaseArray.BaseRecord = [rows[name] for name in hang.BaseCoverage.glyphs]
                    hang.BaseArray.BaseCount = len(rows)
                    tables.append(hang)
            if tables:
                index += 1
                shift_lookup_records(positions, index, 1)
                positions.insert(index, lookup(4, made.LookupFlag, tables))
                for record in gpos.FeatureList.FeatureRecord:
                    old = record.Feature.LookupListIndex
                    new = [i + 1 if i >= index else i for i in old] + ([index] if index - 1 in old else [])
                    record.Feature.LookupListIndex, record.Feature.LookupCount = sorted(new), len(new)
        elif made.LookupType == 4:
            # A pair that held its marks as one letter does: every part holds them in the same places.
            for sub in made.SubTable:
                rows = dict(zip(sub.BaseCoverage.glyphs, sub.BaseArray.BaseRecord))
                held = [name for name in rows if name in parts]
                for name in held:
                    rows.update({part: rows[name] for part in parts[name]})
                if held:
                    sub.BaseCoverage.glyphs = sorted(rows, key=font.getGlyphID)
                    sub.BaseArray.BaseRecord = [rows[name] for name in sub.BaseCoverage.glyphs]
                    sub.BaseArray.BaseCount = len(rows)
        elif made.LookupType == 2:
            for sub in made.SubTable:
                extend_kerning(font, sub, parts)
        elif made.LookupType == 3:
            for sub in made.SubTable:
                rows = dict(zip(sub.Coverage.glyphs, sub.EntryExitRecord))
                for name, record in list(rows.items()):
                    for part, kind in ((parts[name][0], "EntryAnchor"), (parts[name][-1], "ExitAnchor")) if name in parts else ():
                        if getattr(record, kind) is not None:
                            rows[part] = ot.EntryExitRecord()
                            rows[part].EntryAnchor = rows[part].ExitAnchor = None
                            setattr(rows[part], kind, getattr(record, kind))
                sub.Coverage.glyphs = sorted(rows, key=font.getGlyphID)
                sub.EntryExitRecord = [rows[name] for name in sub.Coverage.glyphs]
                sub.EntryExitCount = len(rows)
        index += 1
    gpos.LookupList.LookupCount = len(positions)
    print(f"  {len(parts)} joined pairs cut: {' '.join(sorted(parts))}")
    return parts


def extend_kerning(font, sub, parts):
    """Spacing beside a pair: before it, its first part stands there, and after it its last."""
    if sub.Format != 1:
        # Spaced by class: the last part joins the pair's own class.
        assert not any(name in parts for name in sub.ClassDef2.classDefs), "a pair is spaced by class from the letter before it"
        held = [name for name in sub.Coverage.glyphs if name in parts]
        assert not held or not sub.ValueFormat1, "a pair is itself moved"
        for name in held:
            sub.ClassDef1.classDefs[parts[name][-1]] = sub.ClassDef1.classDefs.get(name, 0)
        sub.Coverage.glyphs = sorted(sub.Coverage.glyphs + [parts[name][-1] for name in held], key=font.getGlyphID)
        return
    sets = dict(zip(sub.Coverage.glyphs, sub.PairSet))
    for rows in sets.values():
        for row in list(rows.PairValueRecord):
            if row.SecondGlyph in parts:
                also = ot.PairValueRecord()
                also.SecondGlyph, also.Value1, also.Value2 = parts[row.SecondGlyph][0], row.Value1, row.Value2
                rows.PairValueRecord.append(also)
        rows.PairValueRecord.sort(key=lambda row: font.getGlyphID(row.SecondGlyph))
        rows.PairValueCount = len(rows.PairValueRecord)
    for name in [name for name in sets if name in parts]:
        # The last part has no advance of its own, so only spacing put on the other letter carries over.
        assert all(row.Value1 is None for row in sets[name].PairValueRecord), f"{name} is itself moved"
        sets[parts[name][-1]] = sets[name]
    sub.Coverage.glyphs = sorted(sets, key=font.getGlyphID)
    sub.PairSet = [sets[name] for name in sub.Coverage.glyphs]
    sub.PairSetCount = len(sets)


# MARK: The proof

def check(before, after, *flags):
    """Draw every distinct word of every Quran text with CoreText in both fonts; 0 when none moved."""
    with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False, encoding="utf-8") as f:
        f.write("\n".join(quran_words()))
    return subprocess.call(["swift", str(ROOT / "Scripts/check_iqlab_meem_glyphs.swift"), str(before), str(after), f.name, *flags])


def kept(path):
    """A copy of the font as it is now, to compare with."""
    copy = Path(tempfile.mkdtemp()) / f"{path.stem}-before.ttf"
    copy.write_bytes(path.read_bytes())
    return copy
