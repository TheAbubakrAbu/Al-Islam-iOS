#!/usr/bin/env python3
"""Give four sajdah words of ad-Duri and as-Susi their overline in Uthmani.ttf, in place.

WHY: the line over a word that calls for the prostration is typed as U+06E4 after the word, and KFGQPC HAFS bakes
the words of Hafs, line and all, into one glyph each (sajda1 to sajda15). Abu Amr's texts write four of them with a
plain alif and its marks where Hafs has the wasl alif, so no bake fits, and the sign was drawn as a short dash on
the baseline after the word: وَاَسۡجُدُواْۤ (22:75), اُ۟سۡجُدُواْۤ (25:60), فَاَسۡجُدُواْۤ (53:61), وَاَسۡجُدۡۤ (96:20).
Found 2026-12-24 with every word of every reading shaped.

HOW: the letters are as wide as in Hafs's bakes, so after these words the sign becomes the same line at the same
height, a mark hung at the last letter's origin with no width of its own.

Idempotent. Run:  python3 Scripts/patch_sajdah_overline.py [--check]
Then rebuild the face with dots (python3 Scripts/build_uthmani_prose_font.py), and REBOOT the simulator before
looking (in-place ttf edits poison its font cache). The four words are 274 units narrower; the mushaf measures its
pages again by itself when a font file changes size (`MushafReader`'s fingerprint).
"""
import subprocess
import sys
import tempfile
from pathlib import Path

from fontTools.ttLib import TTFont
from fontTools.ttLib.tables import otTables as ot

from patch_iqlab_meem_glyphs import FONT, ROOT, anchor, chained, coverage, lookup, quran_words, single
from patch_word_ligature_colors import glyph

SIGN = "uni06E4"
BOTTOM, TOP = 2049, 2148  # the bakes' line
FATHA, DAMMA, CIRCLE, SUKOON = "afii57454", "afii57455", "afii57458", "uni06E1"
ALIF, WAAW, SEEN, JEEM, DAL = "afii57415", "afii57448", "afii57427.init", "afii57420.zz03", "afii57423.zz04"
# سۡجُدُواْ and سۡجُدۡ, last sign first.
PLURAL = [CIRCLE, ALIF, WAAW, DAMMA, DAL, DAMMA, JEEM, SUKOON, SEEN]
ONE = [SUKOON, DAL, DAMMA, JEEM, SUKOON, SEEN]
# (the line's glyph, its two ends, what stands before the sign), the longer rule first.
LINES = [("sajda.fa", -94, 5567, PLURAL + [FATHA, ALIF + ".zz04"]),
         ("sajda.plural", -94, 5192, PLURAL),
         ("sajda.one", -84, 4142, ONE)]


def patch(path=FONT):
    font = TTFont(path, lazy=False)
    order = font.getGlyphOrder()
    if LINES[0][0] in order:
        print(f"{path.name}: the sajdah lines are there - already patched")
        return False
    glyf, hmtx, gdef = font["glyf"], font["hmtx"], font["GDEF"].table.GlyphClassDef.classDefs
    gsub, gpos = font["GSUB"].table, font["GPOS"].table
    lookups = gsub.LookupList.Lookup
    baked, = [i for i, made in enumerate(lookups) if made.LookupType == 4
              for sub in made.SubTable for ligs in sub.ligatures.values() for lig in ligs if lig.LigGlyph == "sajda9"]
    flag, rules = lookups[baked].LookupFlag, []
    for name, left, right, before in LINES:
        glyf.glyphs[name] = glyph(glyf, [[((left, TOP), 1), ((right, TOP), 1), ((right, BOTTOM), 1), ((left, BOTTOM), 1)]])
        hmtx.metrics[name], gdef[name] = (0, left), 3
        order = order + [name]
        lookups.append(lookup(1, flag, [single({SIGN: name})]))
        rules.append(chained(before, [SIGN], [], len(lookups) - 1))
    font.setGlyphOrder(order)
    glyf.glyphOrder = order
    lookups.append(lookup(6, flag, rules))
    gsub.LookupList.LookupCount = len(lookups)
    for record in gsub.FeatureList.FeatureRecord:
        if baked in record.Feature.LookupListIndex:
            record.Feature.LookupListIndex = record.Feature.LookupListIndex + [len(lookups) - 1]
            record.Feature.LookupCount = len(record.Feature.LookupListIndex)

    hang = ot.MarkBasePos()
    hang.Format, hang.ClassCount = 1, 1
    hang.MarkCoverage = coverage(sorted((name for name, _, _, _ in LINES), key=font.getGlyphID))
    hang.BaseCoverage = coverage(sorted((ALIF, DAL), key=font.getGlyphID))
    hang.MarkArray, hang.BaseArray = ot.MarkArray(), ot.BaseArray()
    hang.MarkArray.MarkRecord, hang.BaseArray.BaseRecord = [], []
    for _ in LINES:
        record = ot.MarkRecord()
        record.Class, record.MarkAnchor = 0, anchor(0, 0)
        hang.MarkArray.MarkRecord.append(record)
    for _ in hang.BaseCoverage.glyphs:
        record = ot.BaseRecord()
        record.BaseAnchor = [anchor(0, 0)]
        hang.BaseArray.BaseRecord.append(record)
    hang.MarkArray.MarkCount, hang.BaseArray.BaseCount = len(LINES), len(hang.BaseArray.BaseRecord)
    gpos.LookupList.Lookup.append(lookup(4, 1, [hang]))
    gpos.LookupList.LookupCount = len(gpos.LookupList.Lookup)
    for record in gpos.FeatureList.FeatureRecord:
        if record.FeatureTag == "mark":
            record.Feature.LookupListIndex = record.Feature.LookupListIndex + [len(gpos.LookupList.Lookup) - 1]
            record.Feature.LookupCount = len(record.Feature.LookupListIndex)
    font.save(path)
    print(f"{path.name}: {len(LINES)} sajdah lines for the words with a plain alif")
    return True


if __name__ == "__main__":
    path = Path(sys.argv[sys.argv.index("--font") + 1]) if "--font" in sys.argv else FONT
    before = Path(tempfile.mkdtemp()) / "Uthmani-before.ttf"
    before.write_bytes(path.read_bytes())
    patch(path)
    if "--check" in sys.argv:
        # Every other word must be as it was: only the four are left out of the comparison.
        four = {"وَاَسۡجُدُواْۤ", "اُ۟سۡجُدُواْۤ", "فَاَسۡجُدُواْۤ", "وَاَسۡجُدۡۤ"}
        words = quran_words()
        assert four <= set(words), "the four words are written another way now"
        with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False, encoding="utf-8") as f:
            f.write("\n".join(word for word in words if word not in four))
        sys.exit(subprocess.call(["swift", str(ROOT / "Scripts/check_iqlab_meem_glyphs.swift"),
                                  str(before), str(path), f.name]))
