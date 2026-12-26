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
are cut as patch_word_ligature_colors.py cuts them. The second half of that list came later the same day, when
every reading was measured in this face and not only Warsh and Qaloon: Hafs in the Maghribi style spilled 1,115
colours (the small alif of وَلَٰكِن onto its laam, the iqlab meem of أَنۢبِـُٔونِي onto its noon) and Khalaf 164 (وَّإِن).

Left as they are: the one-word glyphs nothing colours in part.

Idempotent. Run:  python3 Scripts/patch_warsh_joined_letters.py [--check]
`--check` draws every distinct word of every Quran text with CoreText before and after, and fails on any that
moved. REBOOT the simulator before looking (in-place ttf edits poison its font cache).
"""
import sys
from pathlib import Path

from fontTools.ttLib import TTFont

from joined_letters import OVERLAP, check, contours, cut, cut_across, cut_pair, kept, points, segments, size, split_pairs
from patch_iqlab_meem_glyphs import ROOT
from patch_word_ligature_colors import split

FONT = ROOT / "Resources/Fonts/Warsh.ttf"
# The last commit with the face as KFGQPC drew it: every cut is made in one run, from there.
UNCUT = "da27be45"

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
    "uniFEA3_uni06E1_uniFEE4_afii57454_uni0670_uniFEE6_afii57456": [(1800, 540), (1200, 90)],  # ٱلرَّحۡمَٰنِ's حمن
}
# The laam alifs: how many points the stroke and the triangle inside it have, and the corners named in `laam_alif`.
LAAM_ALIF_PAIRS = ("uniFEF5", "uniFEF6", "uniFEF7", "uniFEF8", "uniFEF9", "uniFEFA", "uniFEFB", "uniFEFC",
                    "uniFEFB.wasl", "uniFEFC.wasl")
LAAM_ALIFS = {75: (0, 21, 43, 48), 93: (82, 11, 48, 55)}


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


def pair_outlines(glyf):
    """The outlines of each letter of a pair, for `split_pairs`."""
    def outlines(name):
        if name in LAAM_ALIF_PAIRS:
            laam, alif, rest = laam_alif(contours(glyf, name))
            return [[laam], [alif] + rest]
        pair = same_stroke(glyf, name)
        return cut_pair(glyf, name, STROKES[pair]) if pair else None
    return outlines


def pick(name, sizes, *parts):
    """A cut that only shares out whole outlines: (suffix, how many characters, which outlines, GDEF class)."""
    def share(glyf):
        lines = contours(glyf, name)
        assert [len(line) for line in lines] == sizes, f"{name} changed: {[len(line) for line in lines]}"
        return [(suffix, count, [lines[i] for i in which], kind) for suffix, count, which, kind in parts]
    return share


def cut_laam_hamza_alif(name, letters):
    """لَأٓ and its like: the laam with its mark, the hamza with its fatha (on the أ), and the alif (on the madd sign),
    as in Uthmani.ttf, so a madd shows on the alif alone."""
    def share(glyf):
        laam, alif, rest = laam_alif(contours(glyf, name))
        # The hamza and its fatha stand to the right of the alif, the laam's marks over or under the left arm.
        beside = [line for line in rest if min(x for (x, _), _ in line) > 960]
        assert len(beside) == 2, f"{name} changed"
        return [(".laam", letters, [laam] + [line for line in rest if line not in beside], 1),
                (".hamza", 1, beside, 3), (".alif", 1, [alif], 1)]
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


def cut_laam_alif_word(name, letters):
    """لِاَ۬ (19:18): the laam and its kasra, then the alif and every mark over it."""
    def share(glyf):
        laam, alif, rest = laam_alif(contours(glyf, name))
        under = [line for line in rest if max(y for (_, y), _ in line) < 0]
        return [(".laam", letters, [laam] + under, 1), (".alif", 2, [alif] + [line for line in rest if line not in under], 1)]
    return share


def cut_word(name, sizes, cuts, *parts):
    """A word whose letters are one stroke: `cuts` part the largest outline, right to left (`cut_across`), and the
    piece that makes each letter's stroke is named "stroke" among its outlines."""
    def share(glyf):
        lines = contours(glyf, name)
        assert [len(line) for line in lines] == sizes, f"{name} changed: {[len(line) for line in lines]}"
        rest, strokes = segments(max(lines, key=size)), []
        for x, y, towards in cuts:
            strokes.append(points(cut_across(rest, x, y, towards, False, run=OVERLAP)))
            rest = cut_across(rest, x, y, towards, True)
        strokes.append(points(rest))
        return [(suffix, count, [strokes.pop(0) if i == "stroke" else lines[i] for i in which], kind)
                for suffix, count, which, kind in parts]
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
    # A laam with a small alif over it (وَلَٰكِن, أُوْلَٰٓئِكَ, وَٱلَّٰتِي): the alif, and its madd sign, on their own.
    # Here and below, a longer run comes before a shorter one that begins it: the glyph cut first is looked for first.
    "uniFEDF_afii57457_afii57454_uni0670": lambda n: pick(n, [54, 15, 13, 34], (".laam", 2, [0, 2], 1), (".alif", 2, [1, 3], 3)),
    "uniFEE0_afii57454_uni0670_uni0653": lambda n: pick(n, [57, 15, 13, 34], (".laam", 2, [0, 2], 1), (".alif", 2, [1, 3], 3)),
    "uniFEDF_uni0670_uni0653": lambda n: pick(n, [54, 15, 13], (".laam", 2, [0, 2], 1), (".alif", 1, [1], 3)),
    "uniFEE0_uni0670_uni0653": lambda n: pick(n, [57, 15, 13], (".laam", 2, [0, 2], 1), (".alif", 1, [1], 3)),
    "uniFEDF_afii57454_uni0670": lambda n: pick(n, [54, 15, 63, 13], (".laam", 3, [0, 2, 3], 1), (".alif", 1, [1], 3)),
    "uniFEE0_afii57454_uni0670": lambda n: pick(n, [57, 15, 63, 13], (".laam", 3, [0, 2, 3], 1), (".alif", 1, [1], 3)),
    # ءَٰٓ and ءَٰ
    "hamza_afii57454_uni0670": lambda n: pick(n, [62, 24, 25, 33], (".hamza", 2, [0, 1], 1), (".alif", 2, [2, 3], 3)),
    "_880": lambda n: pick(n, [62, 24, 25], (".hamza", 2, [0, 1], 1), (".alif", 1, [2], 3)),
    # وَّإِ
    "arabicalef_uni06EC_afii57455": lambda n: pick(n, [63, 21, 16, 49, 60, 25, 34], (".waw", 3, [0, 1, 2, 3], 1), (".alif", 2, [4, 5, 6], 1)),
    # The small meem of an iqlab, and the tanween of أَيَّامٖ, off their letters.
    "uniFEE7_uni06E2": lambda n: pick(n, [49, 40, 13], (".noon", 1, [1, 2], 1), (".meem", 1, [0], 3)),
    "uniFEE8_uni06E2": lambda n: pick(n, [53, 13, 49], (".noon", 1, [0, 1], 1), (".meem", 1, [2], 3)),
    "uniFE94_afii57455_uni06E2_uni06DA": lambda n: pick(n, [13, 54, 25, 49, 18], (".taa", 2, [0, 1, 2, 4], 1), (".meem", 1, [3], 3)),
    "uniFE8B_afii57456_uniFECE_uni065E": lambda n: pick(n, [13, 54, 25, 49, 20], (".taa", 2, [0, 1, 2, 4], 1), (".meem", 1, [3], 3)),
    "uniFEC2_afii57455_uni06E2": lambda n: pick(n, [71, 16, 49, 19], (".taa", 2, [0, 1, 3], 1), (".meem", 1, [2], 3)),
    "uniFEC6_afii57455_uni06E2": lambda n: pick(n, [80, 15, 13, 49, 19], (".zaa", 2, [0, 1, 2, 4], 1), (".meem", 1, [3], 3)),
    "uniFEDE_afii57457_afii57455_uni06E2": lambda n: pick(n, [77, 68, 56, 18], (".laam", 3, [0, 1, 3], 1), (".meem", 1, [2], 3)),
    "_897": lambda n: pick(n, [66, 13, 13], (".meem", 1, [0], 1), (".tanween", 1, [1, 2], 3)),
    # Words that are one glyph from end to end: نِۦَ (27:36), سَآئِغٞ (35:12), كُلَّۢا (7:46), لِاَ۬هَبَ (19:18), حَيِيَ (8:43).
    "_959": lambda n: pick(n, [62, 13, 85, 13], (".noon", 2, [0, 1], 1), (".yaa", 2, [2, 3], 3)),
    "uniFEF4_afii57457_afii57456_uniFEF0_uni0655_afii57456":
        lambda n: cut_word(n, [117, 60, 25, 13, 22, 20, 20], [(880, 80, 0)],
                           (".yaa", 2, ["stroke", 1, 2], 1), (".ghayn", 2, ["stroke", 3, 4, 5, 6], 1)),
    "uniFEDB_afii57455_uniFEE0_afii57457_afii57454_uni06E2_uniFE8E":
        lambda n: cut_word(n, [163, 63, 23, 49, 48, 14], [(1150, 80, 0), (728, 420, -60)],
                           (".kaf", 2, ["stroke", 4, 5], 1), (".laam", 3, ["stroke", 1, 2], 1), (".meem", 1, [3], 3), (".alif", 1, ["stroke"], 1)),
    "uniFEDF_afii57456_uniFE8E_afii57454": lambda n: cut_laam_alif_word(n, 2),
    "uniFE97_afii57454_uniFE8E__.011_uni06E1_uniFEE3_afii57454_uniFEE8_afii57457_afii57454_uniFE8E":
        lambda n: cut_word(n, [124, 22, 13, 13, 13], [(1620, 330, 0), (1250, 270, 0)],
                           (".haa", 2, ["stroke", 4], 1), (".yaa", 2, ["stroke", 1, 2], 1), (".end", 2, ["stroke", 3], 1)),
}.items()}


def patch(path=FONT):
    font = TTFont(path, lazy=False)
    if "_880.alif" in font.getGlyphOrder():
        print(f"{path.name}: the joined letters are already cut - already patched")
        return False
    assert "uniFEFB.1" not in font.getGlyphOrder(), f"start from the uncut face: git show {UNCUT}:Resources/Fonts/Warsh.ttf"
    for name, share in WORDS.items():
        split(font, name, share)
    split_pairs(font, pair_outlines(font["glyf"]))
    font.save(path)
    return True


if __name__ == "__main__":
    path = Path(sys.argv[sys.argv.index("--font") + 1]) if "--font" in sys.argv else FONT
    before = kept(path)
    patch(path)
    if "--check" in sys.argv:
        sys.exit(check(before, path, "--meems-as-before"))
