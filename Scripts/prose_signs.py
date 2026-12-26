#!/usr/bin/env python3
"""The punctuation the mushaf's faces never needed, for the ones that also write hadiths, duas and articles.

WHY: no ayah has a full stop, so Uthmani.ttf (and UthmaniProse.ttf, built from it) has no . : ! « » " - { } or …, and
iOS set each of them in some other font: thin, small, off the line, beside heavy naskh letters. Every hadith is full of
them (Abu, 2026-12-25: "Punctuation is weird for Hadith and islam"). In Indopak.ttf ( ) - and – are there and empty, so
what stood in brackets stood in nothing, and a dash was a gap.

WHAT: the signs of Warsh.ttf, the same complex's other face, drawn by the same hand at the same size (its ا is 1,298
units tall, Uthmani's 1,296). Four it lacks are made from what is there: ? is ؟ turned round, … is three full stops, and
– and — are the hyphen drawn out. { and } are drawn here, to the height and weight of the round brackets.

`add_signs` is called by build_uthmani_prose_font.py. Run by itself after that, this fills Indopak's brackets and dashes from
the face it built, and its ١ to ٩ from its own ۱ to ۹:
    python3 Scripts/prose_signs.py
Nothing already in a face is touched. REBOOT the simulator before looking (in-place ttf edits poison its font cache).
"""
import math
from pathlib import Path

from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont

FONTS = Path(__file__).resolve().parent.parent / "Resources/Fonts"
SIGNS = ".,:;!«»\"'-/*“”‘’﴾﴿%"


def drawn(font: TTFont, char: str):
    """The outline of a character of `font`, its parts put together, and its width."""
    name, glyphs = font.getBestCmap()[ord(char)], font.getGlyphSet()
    pen = DecomposingRecordingPen(glyphs)
    glyphs[name].draw(pen)
    return pen, font["hmtx"][name][0]


def glyph(outline, *places):
    """`outline` as a glyph, once for each place (an affine transform)."""
    pen = TTGlyphPen(None)
    for place in places or [(1, 0, 0, 1, 0, 0)]:
        outline.replay(TransformPen(pen, place))
    return pen.glyph()


def brace(opens: bool):
    """{ or }, from the round bracket's foot (-345) to its head (1423), 45 units of ink at the ends and 120 in the stem."""
    top, middle, width = 1423, 539, 640
    upper = [((560, top - 24), (300, top - 40), (400, middle + 190), (285, middle + 170)),
             ((285, middle + 170), (230, middle + 60), (180, middle + 20), (95, middle))]

    def at(curve, t):
        a, b, c, d = curve
        f = lambda i: (1 - t) ** 3 * a[i] + 3 * (1 - t) ** 2 * t * b[i] + 3 * (1 - t) * t * t * c[i] + t ** 3 * d[i]
        return f(0), f(1)

    half = [at(curve, step / 8) for curve in upper for step in range(8)] + [upper[1][3]]
    line = half + [(x, 2 * middle - y) for x, y in reversed(half[:-1])]
    left, right = [], []
    for i, (x, y) in enumerate(line):
        before, after = line[max(i - 1, 0)], line[min(i + 1, len(line) - 1)]
        dx, dy = after[0] - before[0], after[1] - before[1]
        length = math.hypot(dx, dy) or 1
        # Thin where the pen lands and lifts and at the point, full between them.
        share = i / (len(line) - 1) * 2 % 1
        ink = 45 + 75 * math.sin(math.pi * share)
        left.append((x + dy / length * ink / 2, y - dx / length * ink / 2))
        right.append((x - dy / length * ink / 2, y + dx / length * ink / 2))
    outline = left + right[::-1]
    if not opens:
        outline = [(width - x, y) for x, y in reversed(outline)]
    pen = TTGlyphPen(None)
    points = [(round(x), round(y)) for x, y in outline]
    pen.moveTo(points[0])
    ends = {len(left) - 1, len(left), len(points) - 1}
    run = []
    for i in range(1, len(points)):
        if i in ends:
            pen.qCurveTo(*run, points[i]) if run else pen.lineTo(points[i])
            run = []
        else:
            run.append(points[i])
    pen.closePath()
    return pen.glyph(), width


def add(font: TTFont, code: int, shape, width: int) -> None:
    name = f"prose{code:04X}"
    glyf = font["glyf"]
    order = font.getGlyphOrder() + [name]
    glyf.glyphs[name] = shape
    font.setGlyphOrder(order)
    glyf.glyphOrder = order
    shape.recalcBounds(glyf)
    font["hmtx"].metrics[name] = (width, shape.xMin)
    if "GDEF" in font and font["GDEF"].table.GlyphClassDef:
        font["GDEF"].table.GlyphClassDef.classDefs[name] = 1
    for table in font["cmap"].tables:
        if table.isUnicode():
            table.cmap[code] = name


def add_signs(font: TTFont) -> list[str]:
    """Every sign `font` lacks. Answers which."""
    source = TTFont(FONTS / "Warsh.ttf")
    assert font["head"].unitsPerEm == source["head"].unitsPerEm == 2048
    has = set(font.getBestCmap())
    shapes = {}
    for char in SIGNS:
        outline, width = drawn(source, char)
        shapes[char] = (glyph(outline), width)
    asks, width = drawn(font, "؟")
    shapes["?"] = (glyph(asks, (-1, 0, 0, 1, width, 0)), width)
    stop, width = drawn(source, ".")
    shapes["…"] = (glyph(stop, *[(1, 0, 0, 1, width * i, 0) for i in range(3)]), width * 3)
    dash, width = drawn(source, "-")
    for char, longer in (("–", 1.3), ("—", 2.2)):
        shapes[char] = (glyph(dash, (longer, 0, 0, 1, 0, 0)), round(width * longer))
    shapes["{"], shapes["}"] = brace(True), brace(False)
    added = [char for char in shapes if ord(char) not in has]
    for char in added:
        add(font, ord(char), *shapes[char])
    return added


def fill_indopak() -> None:
    path = FONTS / "Indopak.ttf"
    font, source = TTFont(path), TTFont(FONTS / "UthmaniProse.ttf")
    for char in "()-–":
        name = font.getBestCmap()[ord(char)]
        # The face lists its hyphen among the vowel marks, which take no room: it lay on the word before it.
        font["GDEF"].table.GlyphClassDef.classDefs[name] = 1
        outline, width = drawn(font, char)
        if outline.value:
            print(f"Indopak {char}: drawn already")
            continue
        outline, width = drawn(source, char)
        shape = glyph(outline)
        font["glyf"][name] = shape
        shape.recalcBounds(font["glyf"])
        font["hmtx"].metrics[name] = (width, shape.xMin)
        print(f"Indopak {char}: filled")
    # ٠ is drawn and ١ to ٩ were empty, so a year or an ayah's number in a hadith was a gap. The face's own numerals stand
    # beside them as ۱ to ۹, in the forms the mushafs of this hand print (۴ ۵ ۶).
    for digit in range(1, 10):
        name, own = (font.getBestCmap()[base + digit] for base in (0x0660, 0x06F0))
        if drawn(font, chr(0x0660 + digit))[0].value:
            print(f"Indopak {chr(0x0660 + digit)}: drawn already")
            continue
        outline, width = drawn(font, chr(0x06F0 + digit))
        shape = glyph(outline)
        font["glyf"][name] = shape
        shape.recalcBounds(font["glyf"])
        font["hmtx"].metrics[name] = (width, shape.xMin)
        print(f"Indopak {chr(0x0660 + digit)}: filled")
    font.save(path)


if __name__ == "__main__":
    fill_indopak()
