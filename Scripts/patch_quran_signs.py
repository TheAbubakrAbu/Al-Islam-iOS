#!/usr/bin/env python3
"""Draw the Quran's own signs as the sign they are in every face of the app's Quran, in place.

WHY: the app's texts are typed the way the King Fahd Complex types them, and that way gives several characters
another meaning than Unicode does. The complex's own faces draw them as meant. The others drew Unicode's sign, so
the word on the page had another ending than the word that is read. Found 2026-12-24, when Abu asked for the
hidden problems and every sign was drawn in every face:

  typed    in the Quran texts                     what these faces drew
  U+0657   open tanween fath   (هُدٗى)              a damma turned over (the long oo of Urdu)
  U+065E   open tanween damm   (غَفُورٞ)             Kufi: a fatha with two dots. IndoPak: a tanween FATH, put there
                                                 by patch_quran_font_coverage.py on a wrong reading of the sign
  U+0656   open tanween kasr   (عَظِيمٖ)            a small upright alif under the letter (the long ee of Urdu)
  U+06E6   small yaa, long ee  (بِهِۦ)              IndoPak: a stopping sign far off. Kufi: at the top of the line
  U+06E0   zero read at a stop (أَنَا۠)              IndoPak: a black medallion
  U+06DF   the dot beside an alif that starts     Kufi: the dot over it, which says it starts with a fatha.
           with a damma        (اُ۟عۡبُدُواْ)         IndoPak: a ring over the vowel
  U+06EC   the dot over        (ءَا۬عۡجَمِيّٞ)         IndoPak: a stopping sign. Kufi: on top of the vowel
  U+06EA   the ring under      (مَجۡر۪ىٰهَا)          IndoPak: a stopping sign
  U+06E4   the prostration line (يَسۡجُدُونَۤ)       all three: a madd sign

The three tanweens come 6,643 times in Hafs alone.

HOW: IndoPak's small yaa is its own upright sign under the letter, as its mushafs print بِهٖ. IndoPak and Kufi get the
open tanweens as the Madinah mushaf shows them, the two strokes apart instead of one over the other. The dot beside
the alif takes a place of its own on the line; the other signs hang where the sukoon or the kasra hangs.

BOTH TANWEENS IN INDOPAK (2026-12-30, Abu: "basic and indopak ... only supported one type of tanween instead of both so
can we have it support both"). Mushafs printed in South Asia write one shape for each tanween, and so does the Complex's
own Nastaleeq face, so there is no drawing to take over: `open_tanweens` sets the face's own strokes side by side the
way the Madinah mushaf does. Until then the open ones were drawn as the plain ones.

THE SMALL WAAW OF INDOPAK. In the face as it came, U+06E5 was the stopping sign وقفة, and a space beside a stopping sign
is almost twice as wide. The sign was redrawn as the small waaw in May 2026 and the wide space stayed: a hole after
لَهُۥ, 1,256 times in Hafs. `no_stop` takes it out of the face's list of stopping signs.

THE SMALL ZAA OF 81:24. Ibn Kathir, Abu Amr, al-Kisai and Ruways read بِظَنِينٖ where Hafs reads بِضَنِينٖ. Their prints
keep the daad of the written word and set a small zaa over it, with the fatha over that. There is no character for it, so
the texts type the two letters one after the other (بِضظَنِينٖ), and every face drew them both in full, a word that does
not exist. After a daad the zaa is now drawn small and above, in all of them. No other word has the two together.

SIGNS ON TOP OF EACH OTHER. In the two faces of the King Fahd Complex a stop sign fell on the marks under it where the
face was not made for that text: over the small meem of أَلِيماَۢۖ in Uthmani.ttf (Abu Amr, Abu Jafar, Yaqub), over the
zero of ءَامَنُواْۗ in Warsh.ttf (Hafs in the Maghribi style), and the dot of تُوَ۬اخِذۡنِي on its fatha. `lift` sets them higher.

THE SAME TANWEENS IN UNICODE. Unicode gave the open tanweens characters of their own later, U+08F0, U+08F1 and U+08F2, and
the system's Arabic face draws them there. So the app hands the system's face, and every other app, those
(`QuranSigns` in Globals.swift, `String.sentText` for text that leaves the app), and each face of ours answers to them with the same three shapes.

build_hijazi_font.py draws the same signs for its own faces. `UnitTests/QuranSignTests` holds every face to them.

Idempotent. Run:  python3 Scripts/patch_quran_signs.py [--fonts folder]
Then rebuild the face with dots (python3 Scripts/build_uthmani_prose_font.py), and REBOOT the simulator before looking (in-place ttf edits poison its font cache).
"""
import copy
import sys
from pathlib import Path

from fontTools.ttLib import TTFont
from fontTools.ttLib.tables import otTables as ot

from joined_letters import contours, glyph
from patch_iqlab_meem_glyphs import chained, coverage, lookup, single
from patch_quran_font_coverage import _sorted_insert, _subtables, clone_mark2_records, clone_mark_records, set_cmap

ROOT = Path(__file__).resolve().parent.parent
FONTS = ROOT / "Resources/Fonts"
DOT_BESIDE = "quran.dotbeside"
SMALL_ZAA = "quran.smallzaa"  # in every face this script has been over
OPEN_FATH, OPEN_DAMM, OPEN_KASR = "quran.openfath", "quran.opendamm", "quran.openkasr"
SMALL_TAH = "quran.smalltah"  # the same sign with the dots hidden (Hide Dots writes the daad as a saad and leaves the zaa)


def moved(parts, dx=0, dy=0, sx=1, sy=None):
    sy = sx if sy is None else sy
    return [[((round(x * sx + dx), round(y * sy + dy)), on) for (x, y), on in part] for part in parts]


def box(parts):
    xs, ys = zip(*(point for part in parts for point, _ in part))
    return min(xs), min(ys), max(xs), max(ys)


def centred(parts, x, bottom=None, top=None):
    """The parts with their middle at x, standing on `bottom` or hanging from `top`."""
    x0, y0, x1, y1 = box(parts)
    return moved(parts, x - (x0 + x1) / 2, bottom - y0 if top is None else top - y1)


def bar(x0, x1, y, height):
    return [[((x0, y), 1), ((x0, y + height), 1), ((x1, y + height), 1), ((x1, y), 1)]]


def frame(x0, y0, x1, y1, pen):
    """An upright rectangle drawn as a line."""
    inner = [((x0 + pen, y0 + pen), 1), ((x1 - pen, y0 + pen), 1), ((x1 - pen, y1 - pen), 1), ((x0 + pen, y1 - pen), 1)]
    return bar(x0, x1, y0, y1 - y0) + [inner]


class Face:
    def __init__(self, path):
        self.path = path
        self.font = TTFont(path, lazy=False)
        self.glyf, self.hmtx = self.font["glyf"], self.font["hmtx"]
        self.classes = self.font["GDEF"].table.GlyphClassDef.classDefs

    def shape(self, name):
        return contours(self.glyf, name)

    def redraw(self, name, parts):
        self.glyf.glyphs[name] = glyph(self.glyf, parts)
        self.hmtx.metrics[name] = (self.hmtx[name][0], self.glyf[name].xMin)

    def add(self, name, parts, advance=0, kind=3):
        self.font.setGlyphOrder(self.font.getGlyphOrder() + [name])
        self.glyf.glyphs[name] = glyph(self.glyf, parts)
        self.hmtx.metrics[name] = (advance, self.glyf[name].xMin)
        self.classes[name] = kind
        self.font.getReverseGlyphMap(rebuild=True)

    def sign(self, codepoint, name, parts, like):
        """A new mark for the character, hung where the mark `like` hangs."""
        self.add(name, parts)
        assert clone_mark_records(self.font, like, name), f"{like} hangs nowhere"
        clone_mark2_records(self.font, like, name)
        set_cmap(self.font, codepoint, name)

    def climb(self, name, on, dx, dy):
        """Where the mark stands over or under the vowel `on`: moved by (dx, dy) from where it is drawn."""
        for _, sub in _subtables(self.font["GPOS"].table, (6,)):
            if name in sub.Mark1Coverage.glyphs and on in sub.Mark2Coverage.glyphs:
                mark = sub.Mark1Array.MarkRecord[sub.Mark1Coverage.glyphs.index(name)]
                place = sub.Mark2Array.Mark2Record[sub.Mark2Coverage.glyphs.index(on)].Mark2Anchor[mark.Class]
                mark.MarkAnchor.XCoordinate, mark.MarkAnchor.YCoordinate = place.XCoordinate - dx, place.YCoordinate - dy

    def carry(self, name, like, above):
        """Let a small letter carry marks, over its own middle at the height given."""
        x0, y0, x1, _ = box(self.shape(name))
        self.classes[name] = 1
        for _, sub in _subtables(self.font["GPOS"].table, (4,)):
            if like in sub.BaseCoverage.glyphs:
                record = copy.deepcopy(sub.BaseArray.BaseRecord[sub.BaseCoverage.glyphs.index(like)])
                for anchor, y in zip(record.BaseAnchor, (above, y0 - 70)):
                    anchor.XCoordinate, anchor.YCoordinate = (x0 + x1) // 2, y
                _sorted_insert(self.font, sub.BaseCoverage, sub.BaseArray.BaseRecord, name, record)

    def beside(self, dot, letter, share=0.4, air=0.35):
        """The dot of U+06DF beside the alif, at `share` of its height, with a place of its own on the line."""
        x0, y0, x1, y1 = box(dot)
        width, middle = x1 - x0, box(self.shape(letter))[3] * share
        gap = round(width * air)
        self.add(DOT_BESIDE, moved(dot, gap - x0, middle - (y0 + y1) / 2), round(width + 2 * gap), kind=1)
        set_cmap(self.font, 0x06DF, DOT_BESIDE)

    def hang_like(self, name, like, rise=0):
        """Give a mark the anchors of another one. `rise`: how much taller it stands, for what is set over it."""
        for _, sub in _subtables(self.font["GPOS"].table, (4, 5, 6)):
            pairs = [(sub.Mark1Coverage, sub.Mark1Array.MarkRecord), (sub.Mark2Coverage, sub.Mark2Array.Mark2Record)] \
                if hasattr(sub, "Mark1Coverage") else [(sub.MarkCoverage, sub.MarkArray.MarkRecord)]
            for covered, records in pairs:
                if name in covered.glyphs:
                    at = covered.glyphs.index(name)
                    del covered.glyphs[at], records[at]
                if like in covered.glyphs:
                    record = copy.deepcopy(records[covered.glyphs.index(like)])
                    for anchor in getattr(record, "Mark2Anchor", []):
                        if anchor is not None:
                            anchor.YCoordinate += rise
                    _sorted_insert(self.font, covered, records, name, record)


def small_zaa(font, daad, zaa, fatha, feature, name=SMALL_ZAA, letter=0x0638, size=0.42, gap=None):
    """After a daad the zaa is a small one over it, with no width of its own and its vowel above it. It stays a glyph
    of its own, so it keeps its own colour."""
    glyf, gpos = font["glyf"], font["GPOS"].table
    body, small = contours(glyf, daad), moved(contours(glyf, font.getBestCmap()[letter]), sx=size)
    x0, _, x1, top = box(body)
    air = gap or round(font["head"].unitsPerEm * 0.03)
    small = centred(small, (x0 + x1) / 2, bottom=top + air)
    font.setGlyphOrder(font.getGlyphOrder() + [name])
    glyf.glyphs[name] = glyph(glyf, small)
    font["hmtx"].metrics[name] = (0, glyf[name].xMin)
    font["GDEF"].table.GlyphClassDef.classDefs[name] = 1
    font.getReverseGlyphMap(rebuild=True)
    rise = box(small)[3] - top
    for _, sub in _subtables(gpos, (4,)):
        if daad in sub.BaseCoverage.glyphs:
            record = copy.deepcopy(sub.BaseArray.BaseRecord[sub.BaseCoverage.glyphs.index(daad)])
            if fatha in sub.MarkCoverage.glyphs:
                above = record.BaseAnchor[sub.MarkArray.MarkRecord[sub.MarkCoverage.glyphs.index(fatha)].Class]
                if above is not None:
                    above.XCoordinate, above.YCoordinate = round((x0 + x1) / 2), above.YCoordinate + rise
            _sorted_insert(font, sub.BaseCoverage, sub.BaseArray.BaseRecord, name, record)
    gsub = font["GSUB"].table
    gsub.LookupList.Lookup.append(lookup(1, 0, [single({zaa: name})]))
    gsub.LookupList.Lookup.append(lookup(6, 0, [chained([daad], [zaa], [], len(gsub.LookupList.Lookup) - 1)]))
    gsub.LookupList.LookupCount = len(gsub.LookupList.Lookup)
    records = [r for r in gsub.FeatureList.FeatureRecord if r.FeatureTag == feature]
    assert records, f"no {feature} feature"
    for record in {id(r.Feature): r for r in records}.values():
        record.Feature.LookupListIndex = record.Feature.LookupListIndex + [len(gsub.LookupList.Lookup) - 1]
        record.Feature.LookupCount = len(record.Feature.LookupListIndex)


def lift(font, rules):
    """Set a sign higher where the marks before it have taken its place. Each rule is (the glyphs before it, nearest
    first; the signs; how far up). Letters between are not looked at, only marks count here."""
    gpos = font["GPOS"].table
    lookups, chains = gpos.LookupList.Lookup, []
    for before, signs, up in rules:
        value = ot.ValueRecord()
        value.YPlacement = up
        place = ot.SinglePos()
        place.Format, place.ValueFormat, place.Value = 1, 2, value
        place.Coverage = coverage(sorted(signs, key=font.getGlyphID))
        lookups.append(lookup(1, 0, [place]))
        chain = ot.ChainContextPos()
        chain.Format = 3
        chain.BacktrackCoverage = [coverage(sorted(names, key=font.getGlyphID)) for names in before]
        chain.InputCoverage = [coverage(sorted(signs, key=font.getGlyphID))]
        chain.LookAheadCoverage = []
        chain.BacktrackGlyphCount, chain.InputGlyphCount, chain.LookAheadGlyphCount = len(before), 1, 0
        record = ot.PosLookupRecord()
        record.SequenceIndex, record.LookupListIndex = 0, len(lookups) - 1
        chain.PosLookupRecord, chain.PosCount = [record], 1
        chains.append(chain)
    lookups.append(lookup(8, 0, chains))
    gpos.LookupList.LookupCount = len(lookups)
    for record in gpos.FeatureList.FeatureRecord:
        if record.FeatureTag == "mark":
            record.Feature.LookupListIndex = record.Feature.LookupListIndex + [len(lookups) - 1]
            record.Feature.LookupCount = len(record.Feature.LookupListIndex)


def stops(font):
    """The stop signs, in every shape the face has for them."""
    return [name for name in font.getGlyphOrder() if name.split(".")[0] in {f"uni06D{n}" for n in "6789AB"}]


def uthmani(face):
    font = face.font
    small_zaa(font, "afii57430.zz03", "afii57432.zz03", "afii57454", "calt")
    # The wide stop signs over a shaddah and its damma, any of them over a small meem, the dot over a vowel, and the
    # madd of the opening letters where they are written with their vowels (أَلَٓرَ).
    wide = [name for name in stops(font) if name[:7] in ("uni06D6", "uni06D7")]
    lift(font, [([["uni06E2"]], stops(font), 330),
                ([["afii57455"], ["afii57457"]], wide, 230),
                ([["afii57454"]], ["up"], 260),
                ([["afii57454"]], ["uni0653"], 250),
                ([["afii57455"]], ["uni0653"], 420),
                ([["uni0653"], ["afii57455"]], stops(font), 420),
                ([["afii57456"], ["afii57457"]], ["uni0653"], 250)])


def indopak(face):
    small_zaa(face.font, "uFEC0", "uFEC8", "u064E", "calt")
    # The upright small yaa of the face, set clear of the kasra it always follows.
    face.sign(0x06E6, "quran.longkasra", face.shape("u06E7"), like="u06E7")
    face.climb("quran.longkasra", "u0650", -375, 40)
    x0, y0, x1, y1 = box(face.shape("u0652"))
    middle = (x0 + x1) / 2
    dot, small_ring = face.shape("u065C"), face.shape("u06DF")
    face.beside(dot, "u0627")
    face.sign(0x06EC, "quran.dotover", centred(dot, middle, bottom=y0), like="u0652")
    face.sign(0x06E0, "quran.stopzero", frame(middle - 80, y0, middle + 80, y0 + 290, 40), like="u0652")
    face.sign(0x06EA, "quran.ringunder", centred(small_ring, sum(box(face.shape("u0650"))[::2]) / 2, top=-60), like="u0650")
    face.climb("quran.ringunder", "u0650", -20, -350)
    fatha = box(face.shape("u064E"))
    face.sign(0x06E4, "quran.line", bar(fatha[0] - 60, fatha[2] + 60, fatha[1] + 60, 70), like="u064E")


def open_tanweens(face):
    """The open tanweens of the IndoPak face, from its own strokes. The letters are steep, so the two strokes part along
    their own slope and not only sideways, or they would run into one another."""
    lower, upper = sorted(([part] for part in face.shape("u064B")), key=lambda part: box(part)[1])
    middle = sum(box(face.shape("u064B"))[::2]) / 2

    def pair(size, aside, dy):
        """The stroke, and once more `aside` of its width to the left and `dy` higher, with their middle where the plain
        tanween has its own."""
        stroke = moved(lower, sx=size)
        x0, _, x1, _ = box(stroke)
        both = stroke + moved(stroke, -aside * (x1 - x0), dy)
        left, bottom, right, _ = box(both)
        return moved(both, middle - (left + right) / 2, -bottom)

    fath, kasr = pair(0.8, 0.68, 125), pair(0.8, 0.41, -290)
    damma = moved(face.shape("u064F"), sx=0.86)
    x0, y0, x1, _ = box(damma)
    damma = moved(damma, -x0, -y0)
    damm = damma + moved(damma, -0.86 * (x1 - x0))
    left, _, right, _ = box(damm)
    damm = moved(damm, middle - (left + right) / 2)
    for typed, name, parts, like in ((0x0657, OPEN_FATH, moved(fath, dy=box(face.shape("u064B"))[1]), "u064B"),
                                     (0x065E, OPEN_DAMM, moved(damm, dy=box(face.shape("u064C"))[1]), "u064C"),
                                     (0x0656, OPEN_KASR, moved(kasr, dy=box(face.shape("u064D"))[3] - box(kasr)[3]), "u064D")):
        face.sign(typed, name, parts, like=like)
        stands_as(face.font, name, like)


def rules(font):
    """Every rule of the face that looks at the glyphs around it, with its lists of glyphs."""
    for tag in ("GSUB", "GPOS"):
        for made in font[tag].table.LookupList.Lookup:
            for sub in made.SubTable:
                sub = getattr(sub, "ExtSubTable", sub)
                around = [one for part in ("BacktrackCoverage", "InputCoverage", "LookAheadCoverage")
                          for one in (getattr(sub, part, None) or []) if isinstance(getattr(sub, part), list)]
                yield sub, around


def stands_as(font, name, like):
    """Where the face's rules list the marks a letter can carry, the new one is among them like the old. A list of one
    glyph is a place `patch_crowded_marks.py` measured for that glyph's own ink, and is left."""
    for _, around in rules(font):
        for one in around:
            if like in one.glyphs and len(one.glyphs) > 1 and name not in one.glyphs:
                one.glyphs = sorted({*one.glyphs, name}, key=font.getGlyphID)


def no_stop(font, name="u06E5", stop="u06D6"):
    """Take a sign out of the lists in which the face keeps its stopping signs. True when it was in one."""
    found = False
    for sub, around in rules(font):
        for one in around:
            if name in one.glyphs and stop in one.glyphs:
                one.glyphs, found = [glyph for glyph in one.glyphs if glyph != name], True
        covered = getattr(sub, "Coverage", None)
        if covered is None or name not in covered.glyphs or stop not in covered.glyphs:
            continue
        found, at = True, covered.glyphs.index(name)
        covered.glyphs = [glyph for glyph in covered.glyphs if glyph != name]
        if hasattr(sub, "PairSet"):                          # one list of pairs for each first glyph
            del sub.PairSet[at]
            sub.PairSetCount = len(sub.PairSet)
            for pairs in sub.PairSet:
                pairs.PairValueRecord = [pair for pair in pairs.PairValueRecord if pair.SecondGlyph != name]
                pairs.PairValueCount = len(pairs.PairValueRecord)
        elif isinstance(getattr(sub, "Value", None), list):  # one place for each glyph
            del sub.Value[at]
            sub.ValueCount = len(sub.Value)
    return found


def kufi(face):
    small_zaa(face.font, "uniFEC0", "uniFEC8", "uni064E", "rlig")
    fatha, damma, kasra = (face.shape(name) for name in ("uni064E", "uni064F", "uni0650"))
    face.redraw("uni0657", moved(fatha, 52, 0) + moved(fatha, -52, 96))
    face.hang_like("uni0657", "uni064E", rise=96)
    small = centred(moved(damma, sx=0.82), 0, bottom=box(damma)[1])
    half = (box(small)[2] - box(small)[0]) / 2 + 6
    face.redraw("uni065E", moved(small, half - 25) + moved(small, -half - 25))
    face.hang_like("uni065E", "uni064F")
    face.redraw("uni0656", moved(kasra, 52, 0) + moved(kasra, -34, -128))
    face.hang_like("uni0656", "uni0650", rise=-128)

    dot = face.shape("uni06EC")
    face.beside(dot, "uni0627")
    # Over a vowel the dot climbs on it, as every other mark does: it was missing from the set that climbs.
    above = face.font["GDEF"].table.MarkGlyphSetsDef.Coverage[1].glyphs
    if "uni06EC" not in above:
        above.append("uni06EC")
        above.sort(key=face.font.getGlyphID)
    yaa = face.shape("uni06E6")
    face.redraw("uni06E6", moved(yaa, dy=-box(yaa)[1] - 60))
    # The small waaw and yaa carry marks of their own (ءَاتَىٰنِۦَ, لَهُۥٓ), which hung in the air beside them.
    face.carry("uni06E5", like="uni0640", above=430)
    face.carry("uni06E6", like="uni0640", above=270)
    x0, y0, x1, _ = box(face.shape("uni06E4"))
    face.redraw("uni06E4", bar(-150, 150, y0, 46))


def warsh(face):
    small_zaa(face.font, "uniFEC0", "uniFEC8", "afii57454", "calt")
    # Hafs's stop signs over the marks of a last letter: the face was made for a mushaf that has only one of them.
    marks = ["afii57458", "uni0657", "uni065E", "afii57451", "afii57452", "afii57454", "afii57455"]
    lift(face.font, [([["uni06E2"]], stops(face.font), 330),
                     ([marks], ["uni06D7"], 230),
                     ([["afii57458"]], ["uni06DA", "uni06DB"], 170),
                     ([["afii57455"]], ["uni0653"], 250)])
    x0, y0, x1, _ = box(face.shape("uni06E4"))
    face.redraw("uni06E4", bar(x0 - 40, x1 + 40, y0, 70))


# The saad, the zaa and the fatha of each face, and the feature the small zaa is set in.
SMALL_TAHS = {"Uthmani.ttf": ("afii57429.zz03", "afii57432.zz03", "afii57454", "calt"),
              "Indopak.ttf": ("uFEBC", "uFEC8", "u064E", "calt"),
              "Kufi.ttf": ("uniFEBC", "uniFEC8", "uni064E", "rlig"),
              "Warsh.ttf": ("uniFEBC", "uniFEC8", "afii57454", "calt")}
FACES = {"Uthmani.ttf": uthmani, "Indopak.ttf": indopak, "Kufi.ttf": kufi, "Warsh.ttf": warsh}


def standard_tanweens(font):
    """The open tanweens at Unicode's own characters for them too. True when that changed the face."""
    drawn = font.getBestCmap()
    changed = [(new, drawn[typed]) for new, typed in ((0x08F0, 0x0657), (0x08F1, 0x065E), (0x08F2, 0x0656))
               if drawn.get(new) != drawn[typed]]
    for new, name in changed:
        set_cmap(font, new, name)
    return bool(changed)


def patch(path):
    face = Face(path)
    drawn = SMALL_ZAA in face.font.getGlyphOrder()
    if not drawn:
        FACES[path.name](face)
    tah = SMALL_TAH in face.font.getGlyphOrder()
    if not tah:
        small_zaa(face.font, *SMALL_TAHS[path.name], name=SMALL_TAH, letter=0x0637)
    indopak_added = False
    if path.name == "Indopak.ttf":
        indopak_added = no_stop(face.font)
        if OPEN_FATH not in face.font.getGlyphOrder():
            open_tanweens(face)
            indopak_added = True
    if not standard_tanweens(face.font) and drawn and tah and not indopak_added:
        print(f"{path.name}: the signs are there - already patched")
        return False
    face.font.save(path)
    print(f"{path.name}: the Quran's signs drawn")
    return True


if __name__ == "__main__":
    folder = Path(sys.argv[sys.argv.index("--fonts") + 1]) if "--fonts" in sys.argv else FONTS
    for name in FACES:
        patch(folder / name)
