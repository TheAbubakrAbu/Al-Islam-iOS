#!/usr/bin/env python3
"""Cut the glyphs of Warsh.ttf that join two letters into one glyph per letter, so each takes its own tajweed colour.

WHY: a glyph takes one colour, and KFGQPC Warsh (Warsh and Qaloon, and every reading in the Maghribi style) draws
about 90 pairs of letters as one glyph each: ير, ني, شي, لا, لن, عا and so on. In Warsh 1,180 coloured letters did
not show (the light raa of خَيۡرٞ, the open yaa of إِنِّيَ, the leen yaa of شَيۡءٖ), and 580 plain ones took the
colour of the letter beside them (كَثِيرٗا). Found 2026-12-24, when Abu asked about al-Akhirah being gold all over
and "other qiraat too" (the same fault in Uthmani.ttf: patch_word_ligature_colors.py).

HOW: the joined stroke is cut upright at the dip between the two letters (`STROKES`), and the right part runs on
OVERLAP units under the left one, inside the old outline, so no seam shows. Dots and the holes of round letters go
to the letter on their side of the cut. Both parts keep the pair's origin; the first has its whole advance and the
second none, so nothing moves and no line or page breaks differently.
  * GSUB: where a pair formed, chained lookups now give each letter its own part, in the same words only.
  * GPOS: the pair's anchors for its first letter become the first part's, and so on. An exit goes to the last
    part, an entry to the first.

THE LAAM ALIF: in the Maghribi hand the laam is the LEFT arm and the alif the right one. The font says so itself:
the laam's fatha hangs over the left arm, and the hamza of لأ stands by the right one. So .laam is the left arm
with the crossing and the foot, and .alif the right arm.

THE WHOLE WORDS (`WORDS`): a few words, or parts of one, are one glyph with their marks (وَإِ, أَئِ, لِأٓ). They
are cut as patch_word_ligature_colors.py cuts them.

Left as they are: ٱلرَّحۡمَٰنِ's حمن, حَيِيَ, and the one-word glyphs nothing colours in part.

Idempotent. Run:  python3 Scripts/patch_warsh_joined_letters.py [--check]
`--check` draws every distinct word of every Quran text with CoreText before and after, and fails on any that
moved. REBOOT the simulator before looking (in-place ttf edits poison its font cache).
"""
import subprocess
import sys
import tempfile
from pathlib import Path

from fontTools.ttLib import TTFont
from fontTools.ttLib.tables import otTables as ot

from patch_iqlab_meem_glyphs import ROOT, chained, coverage, lookup, quran_words, shift_lookup_records, single
from patch_word_ligature_colors import contours, glyph, split

FONT = ROOT / "Resources/Fonts/Warsh.ttf"
OVERLAP = 40

# One pair for each joined stroke, and where it is cut: (x, a height inside the stroke there), right to left.
# The other pairs drawn with the same stroke (ير, بر, تر, نر ...) are cut in the same place.
STROKES = {
    "uniFEF4_uniFEAE": [(780, 240)],            # ير
    "uniFEB8_uniFEAE": [(820, 210)],            # شر, joined to the letter before
    "uniFEB3_uniFEAE": [(820, 210)],            # سر
    "uniFEBC_uniFEAE": [(820, 210)],            # صر, joined
    "uniFEBF_uniFEAE": [(820, 210)],            # ضر
    "uniFEF4_uniFEE6": [(1100, 350)],           # ين
    "_..007": [(1480, 400)],                    # ني
    "_k.005": [(1480, 80)],                     # بي, joined
    "_n.003": [(1650, 320)],                    # شي
    "_n.001": [(1650, 40)],                     # شي, joined
    "_n.007": [(1620, 330)],                    # صي
    "_.009": [(1620, 130)],                     # ضي, joined
    "_.006": [(1500, 340)],                     # طي
    "_p": [(1540, 270)],                        # حي
    "n6": [(1540, 80)],                         # حي, joined
    "uniFECB_uniFEF0": [(1520, 320)],           # عي
    "uniFECC_uniFEF0": [(1500, 90)],            # عي, joined
    "uniFED7_uniFEF0": [(1480, 380)],           # قي
    "uniFED8_uniFEF0": [(1500, 80)],            # قي, joined
    "uniFEE3_uniFEF0": [(1490, 370)],           # مي
    "uniFEE4_uniFEF0": [(1480, 130)],           # مي, joined
    "uniFEEB_uniFEF0": [(1530, 340)],           # هي
    "uniFEEC_uniFEF0": [(1530, 340)],           # هي, joined
    "uniFEDB_uniFEF0": [(1450, 340)],           # لى
    "uniFEDC_uniFEF0": [(1480, 160)],           # لى, joined
    "uniFEDF_uniFE92": [(1850, 280), (1480, 320)],  # على
    "afii62965_uniFEA0": [(650, 180)],          # لن
    "uniFEDB_uniFEA8": [(650, 180)],            # لث
    "_.016": [(740, 90)],                       # لد
    "uniFE98.calt": [(740, 60)],                # لد, joined
    "_.015": [(600, 110)],                      # له
    "afii62965_uniFEA8": [(390, 130)],          # عا
    "uniFDF2": [(1200, 180), (700, 50)],         # لله
}
# The laam alifs: how many points the stroke and the triangle inside it have, and the corners named in `laam_alif`.
LAAM_ALIF_PAIRS = ("uniFEF5", "uniFEF6", "uniFEF7", "uniFEF8", "uniFEF9", "uniFEFA", "uniFEFB", "uniFEFC")
LAAM_ALIFS = {75: (0, 21, 43, 48), 93: (82, 11, 48, 55)}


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
    # The first piece leaves the cut to one side or the other.
    return one if (at(one[0], 0.01)[0] < x) == left else two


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
    """The outlines of each letter, right to left."""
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


def laam_alif(lines):
    """(the laam, the alif) of a laam alif's stroke and triangle: `top` and `right` are the corners of the crossing
    under the two arms and under the right one, `foot` where the left leg meets the foot, `left` the crossing's
    left corner."""
    stroke = max(lines, key=size)
    top, right, foot, left = LAAM_ALIFS[len(stroke)]
    # The triangle inside, its lowest left corner first.
    inside, = [line for line in lines if min(y for (_, y), _ in line) > 60 and max(y for (_, y), _ in line) < 320]
    peak = max(range(len(inside)), key=lambda i: inside[i][0][1])
    (x0, y0), (x1, y1) = inside[0][0], stroke[foot][0]
    assert inside[0][1] and inside[peak][1] and all(stroke[i][1] for i in (top, right, foot, left))

    def run(a, b):
        return stroke[a:b + 1] if a <= b else stroke[a:] + stroke[:b + 1]
    laam = [stroke[top]] + run(right, foot) + inside[:peak + 1] + run(left, top)[:-1]
    alif = (run(top, right) + inside[peak:] + inside[:1]
            + [((x0 - 30, y0 - OVERLAP), 1), ((x1 - 30, y1 - OVERLAP), 1)] + run(foot, left))
    return laam, alif, [line for line in lines if line is not stroke and line is not inside]


def same_stroke(glyf, name):
    """The pair of STROKES drawn with the same stroke as `name`, if any."""
    stroke = max(contours(glyf, name), key=size)
    return next((pair for pair in STROKES if max(contours(glyf, pair), key=size) == stroke), None)


def split_pairs(font):
    glyf, hmtx = font["glyf"], font["hmtx"]
    gdef = font["GDEF"].table.GlyphClassDef.classDefs
    gsub, gpos = font["GSUB"].table, font["GPOS"].table
    lookups = gsub.LookupList.Lookup
    parts = {}

    def outlines(name):
        if name in LAAM_ALIF_PAIRS:
            laam, alif, rest = laam_alif(contours(glyf, name))
            return [[laam], [alif] + rest]
        pair = same_stroke(glyf, name)
        return cut_pair(glyf, name, STROKES[pair]) if pair else None

    # The glyphs.
    order = font.getGlyphOrder()
    for made in lookups:
        for sub in made.SubTable if made.LookupType == 4 and made.LookupFlag & 8 else []:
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
    for made in lookups:
        for sub in made.SubTable if made.LookupType == 6 else []:
            for covers, which in ((sub.BacktrackCoverage, -1), (sub.LookAheadCoverage, 0)):
                for cover in covers:
                    extra = [parts[g][which] for g in cover.glyphs if g in parts]
                    if extra:
                        cover.glyphs = sorted(set(cover.glyphs) | set(extra), key=font.getGlyphID)

    # GSUB: in front of each lookup that made pairs, one chained lookup for each letter of them.
    for index in range(len(lookups) - 1, -1, -1):
        made, rows = lookups[index], []
        if made.LookupType != 4 or not made.LookupFlag & 8:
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
                assert all(other.LookupType not in (7, 8) for other in positions), "a contextual lookup names others"
                positions.insert(index, lookup(4, made.LookupFlag, tables))
                for record in gpos.FeatureList.FeatureRecord:
                    old = record.Feature.LookupListIndex
                    new = [i + 1 if i >= index else i for i in old] + ([index] if index - 1 in old else [])
                    record.Feature.LookupListIndex, record.Feature.LookupCount = sorted(new), len(new)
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


def pick(name, sizes, *parts):
    """A cut that only shares out whole outlines: (suffix, how many characters, which outlines, GDEF class)."""
    def share(glyf):
        lines = contours(glyf, name)
        assert [len(line) for line in lines] == sizes, f"{name} changed: {[len(line) for line in lines]}"
        return [(suffix, count, [lines[i] for i in which], kind) for suffix, count, which, kind in parts]
    return share


def cut_laam_hamza_alif(name, letters):
    """لَأٓ and its like: the laam with its mark, then the hamza with its fatha and the alif."""
    def share(glyf):
        laam, alif, rest = laam_alif(contours(glyf, name))
        # The hamza and its fatha stand to the right of the alif, the laam's marks over or under the left arm.
        beside = [line for line in rest if min(x for (x, _), _ in line) > 960]
        assert len(beside) == 2, f"{name} changed"
        return [(".laam", letters, [laam] + [line for line in rest if line not in beside], 1), (".alif", 2, [alif] + beside, 1)]
    return share


def cut_liyasuuu(name):
    def share(glyf):
        lines = contours(glyf, name)
        assert [len(line) for line in lines] == [24, 193, 21, 15, 24, 48, 15, 57, 39, 18, 18], f"{name} changed"
        letters, end = (points(cut(segments(lines[1]), x, 80, left)) for x, left in ((620 - OVERLAP, False), (620, True)))
        return [(".letters", 6, [letters] + [lines[i] for i in (0, 2, 4, 9)], 1), (".waaw", 1, [lines[i] for i in (5, 6, 8)], 3),
                (".hamza", 2, [lines[i] for i in (7, 10)], 3), (".end", 1, [end, lines[3]], 1)]
    return share


def cut_nzi(name):
    def share(glyf):
        lines = contours(glyf, name)
        assert [len(line) for line in lines] == [70, 34, 13, 13, 13, 13, 16], f"{name} changed"
        noon, zay = (points(cut(segments(lines[0]), x, 80, left)) for x, left in ((640 - OVERLAP, False), (640, True)))
        return [(".alif", 3, [lines[i] for i in (1, 4, 6)], 1), (".noon", 1, [noon, lines[2]], 1), (".zay", 2, [zay, lines[3], lines[5]], 1)]
    return share


WORDS = {name: make(name) for name, make in {
    "alefwithhamzaabove_afii57455": lambda n: pick(n, [16, 49, 60, 25, 20, 34], (".waw", 2, [0, 1, 4], 1), (".alif", 2, [2, 3, 5], 1)),
    "uniFEDF_uniFB51": lambda n: pick(n, [42, 12, 12, 33, 45, 13, 16], (".alif", 2, [3, 4, 5], 1), (".yaa", 2, [0, 1, 2, 6], 1)),
    "arabicalef_afii57454_uni06DF_thal_afii57454_arabicalef":
        lambda n: pick(n, [34, 13, 52, 13, 13, 33, 16], (".alif", 3, [0, 1, 6], 1), (".thal", 2, [2, 3, 4], 1), (".end", 1, [5], 1)),
    "arabicalef_afii57456_uniFEF3_uniFEE0_afii57454_uni0670":
        lambda n: pick(n, [33, 16, 62, 13], (".alif", 2, [0, 1], 1), (".laam", 2, [2, 3], 1)),
    "arabicalef_uni06DF_lam_afii57454":
        lambda n: pick(n, [34, 13, 16, 54, 15, 13], (".alif", 3, [0, 1, 2], 1), (".laam", 2, [3, 5], 1), (".small", 1, [4], 3)),
    "_960": lambda n: pick(n, [98, 21, 13, 32, 13], (".alif", 2, [3, 4], 1), (".laam", 4, [0, 1, 2], 1)),
    "arabicalef_afii57454_uni06DF_uniFEE7_uniFEB0_afii57456": cut_nzi,
    "uniFEDF_afii57454_uniFE84_uni0653": lambda n: cut_laam_hamza_alif(n, 2),
    "_936": lambda n: cut_laam_hamza_alif(n, 2),
    "_939": lambda n: cut_laam_hamza_alif(n, 3),
    "uniFEDF_afii57456_uniFEF4_afii57454_uniFEB4_afii57455_zerojoin__.011_afii57455_uniFEEE": cut_liyasuuu,
}.items()}


def patch(path=FONT):
    font = TTFont(path, lazy=False)
    if "uniFEFB.1" in font.getGlyphOrder():
        print(f"{path.name}: the joined letters are already cut - already patched")
        return False
    for name, share in WORDS.items():
        split(font, name, share)
    split_pairs(font)
    font.save(path)
    return True


if __name__ == "__main__":
    path = Path(sys.argv[sys.argv.index("--font") + 1]) if "--font" in sys.argv else FONT
    before = Path(tempfile.mkdtemp()) / "Warsh-before.ttf"
    before.write_bytes(path.read_bytes())
    patch(path)
    if "--check" in sys.argv:
        with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False, encoding="utf-8") as f:
            f.write("\n".join(quran_words()))
        sys.exit(subprocess.call(["swift", str(ROOT / "Scripts/check_iqlab_meem_glyphs.swift"),
                                  str(before), str(path), f.name, "--meems-as-before"]))
