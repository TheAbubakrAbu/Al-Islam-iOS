#!/usr/bin/env python3
"""Cut the glyphs of Indopak.ttf and Kufi.ttf that join letters into one glyph per letter, so each takes its own
tajweed colour.

WHY: a glyph takes one colour. The IndoPak face draws 71 runs of letters as one glyph each (لا, لله, في, ين,
ير, نهم, على), so in Hafs 6,845 coloured letters did not show and 6,144 plain ones took the colour of a letter
beside them: the heavy laam's blue ran over all of لله, the madd of فِي never showed. The Kufi face joins only the
laam alif, which hid 3,070 (لَا with its madd, and the silent alif of وَٱلۡأَرۡضِ after a laam). Found 2026-12-24,
when Abu asked for the hidden problems after the laam alif of al-Akhirah was fixed in the other two faces
(patch_word_ligature_colors.py for Uthmani.ttf, patch_warsh_joined_letters.py for Warsh.ttf).

HOW: joined_letters.py, which keeps the drawing and every advance as they were. Here:
  * INDOPAK: a cut across the stroke where one letter ends, given as (x, y, towards the letter before, in degrees:
    0 the right, 90 above). A yaa that hangs under its letter is cut at the neck between them. The list after it names
    the outlines (dots, holes) of the last letter, and a second list those of the middle one; the rest are the first's.
  * LAAM_ALIFS: the two arms are drawn apart, so they are only shared out. In this hand, as in Kufi, the laam is
    the RIGHT arm with the foot and the alif the left one (the reverse of the Maghribi face): the laam's own fatha
    hangs over the right arm, and the hamza of لأ stands by the left.
  * KUFI: the alif stands on the laam's foot and is cut off where it meets it.

Idempotent. Run:  python3 Scripts/patch_indopak_kufi_joined_letters.py [--check]
`--check` draws every distinct word of every Quran text with CoreText before and after, and fails on any that
moved. REBOOT the simulator before looking (in-place ttf edits poison its font cache).
"""
import sys
from pathlib import Path

from fontTools.ttLib import TTFont

from joined_letters import OVERLAP, check, contours, cut_across, kept, points, segments, size, split_pairs
from patch_iqlab_meem_glyphs import ROOT

FONTS = ROOT / "Resources/Fonts"

TOOTH_HAA_MEEM = [(1900, 300, 0), (1130, 200, 0)]     # يهم, نهم
TOOTH_NOON, TOOTH_RAA = [(1200, 400, 0)], [(740, 340, 0)]
OVER_YAA = [(920, 430, 90)]                           # ني: the neck under the letter
LOOP_OVER_YAA, LAAM_OVER_YAA = [(950, 440, 90)], [(890, 410, 90)]
TOOTH_YAA = [(1100, 680, 0)]                          # ـني: the arch from the tooth to the yaa
SEEN_YAA, SAAD_YAA, LOOP_YAA, TAA_YAA = [(1080, 680, 0)], [(1100, 640, 0)], [(900, 470, 45)], [(850, 420, 45)]

INDOPAK = {
    "uni064406440647.liga.init.medi.fina": ([(1260, 130, 0), (700, 130, 0)], [1]),  # لله
    "uFCCD": (TOOTH_HAA_MEEM, [2], [1, 3]),                    # يهم
    "uFCCE": (TOOTH_HAA_MEEM, [2], [1, 3]),                    # تهم
    "uFCCF": (TOOTH_HAA_MEEM, [2], [1, 3]),                    # نهم
    "uFCD0": (TOOTH_HAA_MEEM, [2], [1, 3]),                    # ثهم
    "uFCD1": (TOOTH_HAA_MEEM, [2], [1, 3]),                    # بهم
    "uFCD4": (TOOTH_HAA_MEEM, [2], [1, 3]),                    # ىٰهم
    "uFC94": (TOOTH_NOON, [1]),                                # ين
    "uFC6D": (TOOTH_NOON, [1]),                                # بن
    "uFC73": (TOOTH_NOON, [1]),                                # تن
    "uni06440646.liga.medi.fina": ([(1130, 350, 0)], [1]),     # لن
    "uFC91": (TOOTH_RAA, []),                                  # ير
    "uFC70": (TOOTH_RAA, []),                                  # تر
    "uFC6A": (TOOTH_RAA, []),                                  # بر
    "uni06460632.liga.medi.fina": (TOOTH_RAA, [2]),            # نز
    "uFC50": (OVER_YAA, [1, 2]),                               # ني
    "uFC0A": (OVER_YAA, [2, 3]),                               # بي
    "uFC10": (OVER_YAA, [1, 2]),                               # تي
    "uFC4F": (OVER_YAA, []),                                   # نى
    "uFC09": (OVER_YAA, []),                                   # بى
    "uni062A0649.liga.init.fina": (OVER_YAA, []),              # تى
    "uFC32": (LOOP_OVER_YAA, [1, 2]),                          # في
    "uFC31": (LOOP_OVER_YAA, []),                              # فى
    "uni0642064A.liga.init.fina": (LOOP_OVER_YAA, [1, 2]),     # قي
    "uni06420649.liga.init.fina": (LOOP_OVER_YAA, []),         # قى
    "uFC44": (LAAM_OVER_YAA, [1, 2]),                          # لي
    "uFC43": (LAAM_OVER_YAA, []),                              # لى
    "uni06440649.liga.medi.fina": ([(930, 400, 60)], []),      # ـلى
    "uFC8F": (TOOTH_YAA, [1, 2]),                              # ـني
    "uFC75": (TOOTH_YAA, [3, 4]),                              # ـتي
    "uFC6F": (TOOTH_YAA, [2, 3]),                              # ـبي
    "uFC6E": (TOOTH_YAA, []),                                  # ـبى
    "uFC8E": (TOOTH_YAA, []),                                  # ـنى
    "uFC74": (TOOTH_YAA, []),                                  # ـتى
    "uni06450649.liga.medi.fina": ([(1050, 570, 0)], []),      # ـمى
    "uni06330649.liga.init.fina": (SEEN_YAA, []),              # سى
    "uni06330649.liga.medi.fina": (SEEN_YAA, []),              # ـسى
    "uni06340649.liga.medi.fina": (SEEN_YAA, []),              # ـشى
    "uni06350649.liga.init.fina": (SAAD_YAA, []),              # صى
    "uni06350649.liga.medi.fina": (SAAD_YAA, []),              # ـصى
    "uni06360649.liga.init.fina": (SAAD_YAA, []),              # ضى
    "uni06360649.liga.medi.fina": (SAAD_YAA, []),              # ـضى
    "uni06410649.liga.medi.fina": (LOOP_YAA, []),              # ـفى
    "uni06420649.liga.medi.fina": (LOOP_YAA, []),              # ـقى
    "uni06370649.liga.init.fina": ([(900, 500, 45)], []),      # طى
    "uni06370649.liga.medi.fina": (TAA_YAA, []),               # ـطى
    "uni06380649.liga.medi.fina": (TAA_YAA, []),               # ـظى
    "uni063A0649.liga.medi.fina": ([(900, 470, 30)], []),      # ـغى
    "uni062D0649.liga.medi.fina": ([(950, 520, 30)], []),      # ـحى
    "uni06470649.liga.medi.fina": ([(950, 440, 30)], []),      # ـهى
    # The rest join only where no mark stands between the letters, so with Hide Tashkeel on.
    "uFDF2": ([(1180, 110, 0), (700, 110, 0)], [3], [0, 1]),   # لله, drawn with its shaddah and small alif
    "uFC95": (TOOTH_YAA, []),                                  # ـيى
    "uni0626064A.liga.medi.fina": (TOOTH_YAA, [1, 2]),         # ـئي
    "uni06A90649.liga.init.fina": ([(930, 430, 90)], []),      # كى
    "uni06A90649.liga.medi.fina": ([(930, 420, 90)], []),      # ـكى
    "uni06390649.liga.init.fina": ([(850, 480, 45)], []),      # عى
    "uni06390649.liga.medi.fina": ([(880, 495, 30)], []),      # ـعى
    "uni062D0649.liga.init.fina": ([(900, 620, 30)], []),      # حى
    "uni062C06CC.liga.medi.fina": ([(950, 530, 30)], []),      # ـجى
    "uni06470649.liga.init.fina": ([(890, 500, 30)], []),      # هى
    "uni06450649.liga.init.fina": ([(900, 530, 30)], []),      # مى
}
# The laam's outline in each laam alif: its first in those that start a word, its second in those that are joined.
LAAM_ALIFS = {"uFEFB": 0, "uFEF7": 0, "uFEF5": 0, "uFEF9": 0, "uni06440671.liga.init.fina": 0,
              "uFEFC": 1, "uFEF8": 1, "uFEF6": 1, "uFEFA": 1, "uni06440671.liga.medi.fina": 1}
KUFI = ("uniFEFB.isol", "uniFEF7.isol", "uniFEF5.isol", "uniFEF9.isol", "lam_alefWaslaar.isol",
        "uniFEFC", "uniFEF8", "uniFEF6", "uniFEFA", "lam_alefWaslaar.fina")


def cut_letters(glyf, name, cuts, last, middle=()):
    lines = contours(glyf, name)
    whole = max(range(len(lines)), key=lambda i: size(lines[i]))
    rest, parts = segments(lines[whole]), []
    for x, y, towards in cuts:
        parts.append([points(cut_across(rest, x, y, towards, False, run=OVERLAP))])
        rest = cut_across(rest, x, y, towards, True)
    parts.append([points(rest)])
    for i, line in enumerate(lines):
        # The face has a few stray outlines of one or two points, which draw nothing.
        if i != whole and len(line) > 2:
            parts[-1 if i in last else 1 if i in middle else 0].append(line)
    return parts


def indopak(glyf):
    def outlines(name):
        if name in LAAM_ALIFS:
            lines = contours(glyf, name)
            laam = lines[LAAM_ALIFS[name]]
            return [[laam], [line for line in lines if line is not laam and len(line) > 2]]
        return cut_letters(glyf, name, *INDOPAK[name]) if name in INDOPAK else None
    return outlines


def kufi(glyf):
    def outlines(name):
        if name not in KUFI:
            return None
        lines = contours(glyf, name)
        both = max(lines, key=size)
        # The top of the laam's foot is at 79.
        alif = points(cut_across(segments(both), 315, 81, -90, True))
        laam = points(cut_across(segments(both), 315, 81, -90, False, run=10))
        return [[laam], [alif] + [line for line in lines if line is not both]]
    return outlines


FACES = {"Indopak.ttf": (indopak, "uFEFB.1"), "Kufi.ttf": (kufi, "uniFEFC.1")}


def patch(path):
    font = TTFont(path, lazy=False)
    outlines, done = FACES[path.name]
    if done in font.getGlyphOrder():
        print(f"{path.name}: the joined letters are already cut - already patched")
        return False
    print(path.name)
    split_pairs(font, outlines(font["glyf"]), over_marks=False)
    font.save(path)
    return True


if __name__ == "__main__":
    folder = Path(sys.argv[sys.argv.index("--fonts") + 1]) if "--fonts" in sys.argv else FONTS
    moved = 0
    for name in FACES:
        path = folder / name
        before = kept(path)
        patch(path)
        if "--check" in sys.argv:
            moved |= check(before, path, "--meems-as-before")
    sys.exit(moved)
