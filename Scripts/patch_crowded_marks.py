#!/usr/bin/env python3
"""Set marks clear of each other, and over their own letter, where a face meets a word it was not drawn for.

WHY: every face was made for one mushaf, and the app draws nineteen texts in each of them. Where a text writes two
signs together that the face's own mushaf never does, the font has no place for the second one. It fell on the
first, on the letter, or beside another letter. Found 2026-12-24, by shaping every word of every text in every face:

  Warsh.ttf    the madd of ٱلَّٰٓـِٔي lay on the laam and could not be seen; the dot of سِيٓءَ (11:76, 29:33) stood by the
               yaa instead of over the seen, the dot of أَرَٰ۬يۡتَ on the line, the tanween of ضُحٗى beside the word
  Uthmani.ttf  the small meem of عُتُلِّۢ on its shaddah, the hamza of اَ۬لنَّبِيٓـِٕۧنَ on its kasra, stop signs on tanweens
  Kufi.ttf     the small seen of ٱلصِّۜرَٰطَ in its shaddah; ٱلۡغَفّٰرِ broken in two at a shaddah with a small alif
  Hijazi, Indopak  a tanween that touched the alif beside it, a madd on a shaddah

The words are the Quran's, the same as Hide Dots writes them, and all the other Arabic the app holds (hadiths, tafsirs, duas,
articles: 686,000 words), whose tanween and sukoon are other signs: the kasra of وَالنَّسَائِيِّ, the tanween of ٱمْرِئٍ. Those
are measured as they are typed and as the app writes them (`written`: the mushaf's sukoon and madd, a reader's choice).

So are the alphabet's own tables (`alphabet_words`, 2026-12-29): every letter with every mark, which no text has. The
kasra of ئِّ lay on its letter, a sukoon on the fatha of ئَيۡ.

HOW: nothing is placed by eye. Each word is shaped with CoreText (shape_words.swift), and the ink of every mark is
measured against the ink around it. A mark that covers another by more than TOUCH of itself is moved, up if it is
written above and down if below, by as much as clears it and AIR more. Where it runs into the sign of another letter
it goes the shortest way, which may be sideways. `MISPLACED` names the signs that stand in the wrong place. The move is written for that run of glyphs alone (GPOS, chained), so every
other word stays as it was, and no word changes its width.

What it leaves: the small alif that crosses its laam in Warsh.ttf, which is how the Maghribi hand writes it, and the
small yaa and noon on the line (U+06E7, U+06E8), which are teeth of the word and not signs over it.

Idempotent: a second run finds nothing to move. Run it after the other scripts that change these faces
(patch_quran_signs.py, patch_warsh_joined_letters.py ...) and after build_hijazi_font.py:
    python3 Scripts/patch_crowded_marks.py [--fonts folder] [--check] [face ...]
Then rebuild the face with dots (python3 Scripts/build_uthmani_prose_font.py, which clears its own marks with this
script), and REBOOT the simulator before looking (in-place ttf edits poison its font cache). `--check` changes nothing, and fails if a mark is left to move.
"""
import json
import lzma
import re
import subprocess
import sys
import tempfile
import zlib
from collections import defaultdict
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.ttLib import TTFont
from fontTools.ttLib.tables import otTables as ot

from patch_iqlab_meem_glyphs import coverage, lookup, quran_words

ROOT = Path(__file__).resolve().parent.parent
FONTS = ROOT / "Resources/Fonts"
FACES = ["Uthmani", "Warsh", "Indopak", "Kufi", "Hijazi", "Hijazi3", "Hijazi4"]
TOUCH = 0.05     # of the smaller mark, covered by the other
SHOWN_TOUCH = 0.004  # the same in the alphabet's tables, where the mark is the lesson
STOP_TOUCH = 0.01  # the same for a stop sign, which has nothing over it and all the room it needs
AIR = 0.018      # of the em, left between them
STEPS = 200      # columns to the em
ASIDE = 0.2      # of the em, the farthest a mark goes sideways, always back towards its own letter
PASSES = 8
SHARES = 6       # of the words, measured side by side
# The Hijazi letters lean over one another and their signs stand in what room is left, so a light touch is how the
# hand looks. There only a sign that is a quarter covered moves, and only where free room is close by: a high jump
# took it further from its letter than the touch it cured.
CLOSE, COVERED = 0.12, 0.25
# In this face a letter early in the word can push a sign further on aside (the sukoon of اسۡتَفۡتَيۡتُهُ, by its faa). A move
# keyed on the letters next to it also caught 399 words where nothing touched, ءَاتَيۡتُم among them, so here it is keyed on
# the word from its first letter.
WHOLE_WORD = {"Hijazi3"}

UNDER = "\u064D\u0650\u0656\u065C\u06EA\u06ED\u0655\u08F2"
STOPS = "\u06D6\u06D7\u06D8\u06D9\u06DA\u06DB"
SMALL_LETTERS = "\u06E5\u06E6\u06E7\u06E8"
# Signs in the wrong place that touch nothing: the text around them, the sign (m) and the letter or sign it belongs
# over (on). Moved only where it stands outside it.
MISPLACED = {
    "Warsh": [
        (r"(?P<on>س)(?P<m>\u06EC)[يى]", "over"),
        (r"(?P<on>\u0670)(?P<m>\u06EC)", "over"),
        (r"ل[\u064E\u0650]?(?P<on>ا)\u064E?(?P<m>\u06EC)", "over"),
        (r"(?P<on>[حلت\u066E])\u0651?(?P<m>\u0657)ى", "over"),
        (r"(?P<on>س)\u0670(?P<m>\u065C)ر", "under"),
    ],
}


# What Hide Dots makes of a letter (`ArabicRasm` in Globals.swift): its words have other glyphs, and the same signs.
DOTLESS = str.maketrans("أإآٱؤئبتثنيجخذزشضظغفقة", "اااا\u0648\u0649\u066E\u066E\u066E\u06BA\u0649\u062D\u062D\u062F\u0631\u0633\u0635\u0637\u0639\u06A1\u066F\u0647")


def is_letter(c):
    return "\u0621" <= c <= "\u064A" and c != "\u0640" or c in "\u0671\u066E\u066F\u06A1\u06BA"


# A joined laam-alif is cut into parts for its colours; an alif part can carry the place of a sign.
PART = re.compile(r"\.(laam|alif|hamza|stem|part\d*)$")


def is_mark(c):
    return "\u064B" <= c <= "\u065F" or c == "\u0670" or "\u06D6" <= c <= "\u06ED" and c not in SMALL_LETTERS + "\u06DE\u06E9"


def alphabet_words():
    """What the Arabic Alphabet's tables write (ArabicLetterViews.swift): each letter with each mark, its long vowels,
    tanweens and shaddahs, and with yaa and waaw after it. إ has its kasra alone, as in every text."""
    fatha, damma, kasra, shaddah = "\u064E", "\u064F", "\u0650", "\u0651"
    vowels = [fatha, kasra, damma, fatha + "ا", kasra + "ي", damma + "و", "\u064Bا", "\u064Bى", "\u064D", "\u064C"]
    marks = [*vowels, fatha + "\u0670\u0640", kasra + "\u06E6", damma + "\u06E5", fatha + "ا\u0653", kasra + "ي\u0653",
             damma + "و\u0653", "\u0652", "\u06E1", shaddah, *(shaddah + vowel for vowel in vowels), fatha + "ى", fatha + "ى\u0670",
             fatha + "ى\u0670\u0653", kasra + "\u06E6\u0653", damma + "\u06E5\u0653",
             *(fatha + ending for ending in ("ي", "و", "ي\u0652", "و\u0652", "ي\u06E1", "و\u06E1"))]
    letters = "ابتثجحخدذرزسشصضطظعغفقكلمنهويءأئؤةى"
    return [*(letter + mark for letter in letters for mark in marks), *("إ" + mark for mark in marks if mark[0] == kasra),
            *(joined + letter + mark for joined in ("ب" + fatha, "س" + kasra) for letter in "بلنيئ" for mark in marks)]


SHOWN = frozenset(alphabet_words())


class Ink:
    """The ink of each glyph as upright strips: {column: [(bottom, top)]}."""

    def __init__(self, font):
        self.set, self.step = font.getGlyphSet(), font["head"].unitsPerEm / STEPS
        self.kept, self.areas, self.boxes = {}, {}, {}

    def lines(self, name):
        pen, out, at, start = DecomposingRecordingPen(self.set), [], None, None
        self.set[name].draw(pen)
        for kind, points in pen.value:
            if kind == "moveTo":
                at = start = points[0]
            elif kind == "lineTo":
                out.append((at, points[0]))
                at = points[0]
            elif kind == "qCurveTo":
                points = list(points)
                if points[-1] is None:
                    on = tuple((a + b) / 2 for a, b in zip(points[-2], points[0]))
                    points[-1], at, start = on, on, on
                for i, control in enumerate(points[:-1]):
                    end = points[-1] if i == len(points) - 2 else tuple((a + b) / 2 for a, b in zip(control, points[i + 1]))
                    was = at
                    for k in range(1, 7):
                        t = k / 6
                        new = tuple((1 - t) ** 2 * a + 2 * t * (1 - t) * c + t * t * b for a, c, b in zip(was, control, end))
                        out.append((at, new))
                        at = new
            elif kind == "curveTo":
                was = at
                for k in range(1, 9):
                    t = k / 8
                    new = tuple((1 - t) ** 3 * a + 3 * t * (1 - t) ** 2 * b + 3 * t * t * (1 - t) * c + t ** 3 * d
                                for a, b, c, d in zip(was, *points))
                    out.append((at, new))
                    at = new
            elif kind == "closePath" and at != start:
                out.append((at, start))
        return out

    def strips(self, name):
        if name not in self.kept:
            crossings = defaultdict(list)
            for (x0, y0), (x1, y1) in self.lines(name):
                if x0 == x1:
                    continue
                way = 1 if x1 > x0 else -1
                (x0, y0), (x1, y1) = sorted(((x0, y0), (x1, y1)))
                column = int(x0 // self.step)
                while (column + 0.5) * self.step < x1:
                    x = (column + 0.5) * self.step
                    if x >= x0:
                        crossings[column].append((y0 + (y1 - y0) * (x - x0) / (x1 - x0), way))
                    column += 1
            strips = {}
            for column, hits in crossings.items():
                winding, begun, spans = 0, None, []
                for y, way in sorted(hits):
                    if winding == 0:
                        begun = y
                    winding += way
                    if winding == 0 and y > begun:
                        spans.append((begun, y))
                strips[column] = spans
            self.kept[name] = strips
        return self.kept[name]

    def area(self, name):
        if name not in self.areas:
            self.areas[name] = sum(b - a for spans in self.strips(name).values() for a, b in spans)
        return self.areas[name]

    def box(self, name):
        if name not in self.boxes:
            strips = {column: spans for column, spans in self.strips(name).items() if spans}
            self.boxes[name] = (min(strips) * self.step, min(spans[0][0] for spans in strips.values()),
                                (max(strips) + 1) * self.step, max(spans[-1][1] for spans in strips.values())) if strips else (0, 0, 0, 0)
        return self.boxes[name]


class Glyph:
    def __init__(self, ink, name, place, x, y):
        self.ink, self.name, self.place, self.x, self.y, self.kept = ink, name, place, x, y, None
        self.box = ink.box(name)

    def strips(self):
        if self.kept is None:
            shift = round(self.x / self.ink.step)
            self.kept = {column + shift: [(a + self.y, b + self.y) for a, b in spans]
                         for column, spans in self.ink.strips(self.name).items() if spans}
        return self.kept

    def area(self):
        return self.ink.area(self.name)

    def near(self, other, space=0):
        (a, b, c, d), (e, f, g, h) = self.box, other.box
        dx, dy = other.x - self.x, other.y - self.y
        return a - space < g + dx and e + dx < c + space and b - space < h + dy and f + dy < d + space

    def covers(self, other):
        if not self.near(other, self.ink.step):
            return 0
        mine, theirs = self.strips(), other.strips()
        return sum(max(0, min(b, d) - max(a, c)) for column in mine.keys() & theirs.keys()
                   for a, b in mine[column] for c, d in theirs[column])

    def sides(self):
        columns = self.strips()
        return (min(columns) * self.ink.step, (max(columns) + 1) * self.ink.step) if columns else (self.x, self.x)

    def middle(self):
        return sum(self.sides()) / 2

    def moved(self, dx, dy):
        return Glyph(self.ink, self.name, self.place, self.x + dx, self.y + dy)


def shaped(font_path, words, tool, font):
    """Each word with its glyphs in the order they are written."""
    with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False, encoding="utf-8") as f:
        f.write("\n".join(words))
    ink, unit = Ink(font), font["head"].unitsPerEm / 4800
    for row in subprocess.run([str(tool), str(font_path), f.name], capture_output=True, text=True, check=True).stdout.splitlines():
        word, _, glyphs = row.partition("\t")
        if "!" in glyphs:        # a letter this face does not have
            continue
        yield word, [Glyph(ink, m[1], int(m[2]), int(m[3]) * unit, int(m[4]) * unit)
                     for m in re.finditer(r"(\S+?)\[(\d+)\]@(-?\d+),(-?\d+)", glyphs)][::-1]


def clearance(mover, others, up, air):
    """How far the mark has to go to stand clear of the others, in the columns they share."""
    mine, need = mover.strips(), 0
    for other in others:
        theirs = other.strips()
        for column in mine.keys() & theirs.keys():
            if mine[column] and theirs[column]:
                need = max(need, max(b for _, b in theirs[column]) - min(a for a, _ in mine[column]) + air if up
                           else max(b for _, b in mine[column]) - min(a for a, _ in theirs[column]) + air)
    return need


def way_out(mover, others, up, air, back, highest):
    """The shortest way to a place where the mark stands clear of all the others. Sideways counts half as much again."""
    step, wide = mover.ink.step, round(air / mover.ink.step)
    taken = defaultdict(list)
    for other in others:
        if other.near(mover, STEPS * step):
            for column, spans in other.strips().items():
                for near in range(column - wide, column + wide + 1):
                    taken[near] += [(a - air, b + air) for a, b in spans]
    best = None
    for aside in range(0, back * round(ASIDE * STEPS) + back, back):
        if best and 1.5 * abs(aside) * step >= best[0]:
            break
        away, hit = 0, True
        while hit:
            hit = False
            for column, spans in mover.strips().items():
                for a, b in spans:
                    for c, d in taken.get(column + aside, ()):
                        if a + away < d - 0.01 and c < b + away - 0.01:
                            away, hit = (d - a if up else c - b), True
        if abs(away) > highest:
            continue
        cost = abs(away) + 1.5 * abs(aside) * step
        if best is None or cost < best[0]:
            best = (cost, aside * step, away)
    return best and best[1:]


def moves(name, word, glyphs, air):
    """What this word asks for: {(the glyphs before, the mark, the glyphs after): (dx, dy)}."""
    asked, highest = {}, (CLOSE if name.startswith("Hijazi") else 1) * STEPS * glyphs[0].ink.step
    touch = COVERED if name.startswith("Hijazi") else SHOWN_TOUCH if word in SHOWN else TOUCH
    seats = [i for i, g in enumerate(glyphs) if (is_letter(word[g.place]) or word[g.place] in SMALL_LETTERS + "\u0640") and g.name != "yehdots"]

    def own(i):
        """The letter a mark belongs to, and the marks between."""
        return max((s for s in seats if s < i), default=0)

    def ask(i, dx, dy, first=None, last=None):
        # From the letter the other mark stands on: the same mark stands elsewhere on another letter.
        first = own(i) if first is None else min(first if first in seats else own(first), own(i))
        first = 0 if name in WHOLE_WORD else first
        key = (tuple(g.name for g in glyphs[first:i]), glyphs[i].name, tuple(g.name for g in glyphs[i + 1:(last or i) + 1]))
        asked[key] = (round(dx), round(dy))

    for pattern, side in MISPLACED.get(name, ()):
        for m in re.finditer(pattern, word):
            here = [i for i, g in enumerate(glyphs) if g.place == m.start("m")]
            on = [i for i, g in enumerate(glyphs) if g.place == m.start("on")]
            if not here or not on or here[0] in on:
                continue
            i, seat = here[0], glyphs[on[-1]]
            left, right = seat.sides()
            stack = [g for g in glyphs[on[0]:i]]
            top = clearance(glyphs[i], stack, side == "over", 0) > 0.05 * air
            if left <= glyphs[i].middle() <= right and not top:
                continue
            dx = (left + right) / 2 - glyphs[i].middle()
            dy = clearance(glyphs[i].moved(dx, 0), stack, side == "over", air)
            if side == "over":
                ask(i, dx, dy)
            else:
                ask(i, dx, -dy)
            return asked  # one at a time: the next pass sees the rest

    for i, g in enumerate(glyphs):
        sign = word[g.place]
        if not is_mark(sign) or not g.area() or PART.search(g.name):
            continue
        for j, other in enumerate(glyphs):
            theirs = word[other.place]
            if j == i or other.place == g.place or (g.name, g.x, g.y) == (other.name, other.x, other.y) or is_mark(theirs) and j > i or not other.area():
                continue
            if name == "Warsh" and sign == "\u0670" and theirs == "ل":
                continue
            size = min(g.area(), other.area()) if is_mark(theirs) else g.area()
            if g.covers(other) < (STOP_TOUCH if sign in STOPS and touch == TOUCH else touch) * size:
                continue
            up, home = sign not in UNDER, min(own(i), j)
            small_letter = sign == "\u06ED" or sign in "\u06E2\u06DC" and not is_mark(theirs)
            if sign in STOPS or own(i) <= j < i and not small_letter:
                dy = clearance(g, glyphs[home:i], up, air)
                if dy > highest:
                    continue
                ask(i, 0, dy if up else -dy, first=j)
            else:
                free = way_out(g, [one for one in glyphs if one.place != g.place and one.area()], up, air, 1 if j > i else -1, highest)
                if free is None:
                    continue
                ask(i, *free, first=j, last=max(i, j))
            return asked
    return asked


def write(font, asked):
    """The moves as chained positioning, the longest run of glyphs first."""
    gpos = font["GPOS"].table
    lookups, chains, places = gpos.LookupList.Lookup, [], {}
    for (before, mark, after), (dx, dy) in sorted(asked.items(), key=lambda item: (-len(item[0][0]) - len(item[0][2]), item[0])):
        if (mark, dx, dy) not in places:
            value = ot.ValueRecord()
            value.XPlacement, value.YPlacement = dx, dy
            place = ot.SinglePos()
            place.Format, place.ValueFormat, place.Value, place.Coverage = 1, 3, value, coverage([mark])
            lookups.append(lookup(1, 0, [place]))
            places[mark, dx, dy] = len(lookups) - 1
        chain = ot.ChainContextPos()
        chain.Format = 3
        chain.BacktrackCoverage = [coverage([glyph]) for glyph in reversed(before)]
        chain.InputCoverage = [coverage([mark])]
        chain.LookAheadCoverage = [coverage([glyph]) for glyph in after]
        chain.BacktrackGlyphCount, chain.InputGlyphCount, chain.LookAheadGlyphCount = len(before), 1, len(after)
        record = ot.PosLookupRecord()
        record.SequenceIndex, record.LookupListIndex = 0, places[mark, dx, dy]
        chain.PosLookupRecord, chain.PosCount = [record], 1
        chains.append(chain)
    lookups.append(lookup(8, 0, chains))
    gpos.LookupList.LookupCount = len(lookups)
    for record in gpos.FeatureList.FeatureRecord:
        if record.FeatureTag == "mark" and len(lookups) - 1 not in record.Feature.LookupListIndex:
            record.Feature.LookupListIndex = record.Feature.LookupListIndex + [len(lookups) - 1]
            record.Feature.LookupCount = len(record.Feature.LookupListIndex)


def part_shaddah_and_alif(font):
    """Kufi.ttf had one glyph for a shaddah with a small alif, made to stand alone: it took a place on the line and
    broke the word there. As two marks they hang over the letter, and the alif takes its own colour."""
    done = False
    for made in font["GSUB"].table.LookupList.Lookup:
        for sub in made.SubTable:
            sub = getattr(sub, "ExtSubTable", sub)
            for first, rest in list(getattr(sub, "ligatures", {}).items()):
                left = [one for one in rest if one.LigGlyph != "uniFC63"]
                if len(left) != len(rest):
                    done = True
                    if left:
                        sub.ligatures[first] = left
                    else:
                        del sub.ligatures[first]
    return done


def asks(job):
    """What a share of the words asks for, with a word that shows each."""
    path, name, words, tool = job
    font, asked, examples = TTFont(path), {}, {}
    air = font["head"].unitsPerEm * AIR
    for word, glyphs in shaped(path, words, tool, font):
        for key, (dx, dy) in (moves(name, word, glyphs, air) if glyphs else {}).items():
            was = asked.get(key, (0, 0))
            asked[key] = (dx if abs(dx) > abs(was[0]) else was[0], dy if abs(dy) > abs(was[1]) else was[1])
            examples.setdefault(key, word)
    return asked, examples


def patch(path, words, tool, check_only=False):
    font, name = TTFont(path, lazy=False), path.stem
    changed = name == "Kufi" and part_shaddah_and_alif(font)
    if changed and check_only:
        print(f"{path.name}: a shaddah with a small alif still breaks its word")
        return True
    if changed:
        font.save(path)
    for turn in range(PASSES):
        asked, examples = {}, {}
        with ProcessPoolExecutor(SHARES) as pool:
            for theirs, shown in pool.map(asks, [(path, name, words[i::SHARES], tool) for i in range(SHARES)]):
                for key, (dx, dy) in theirs.items():
                    was = asked.get(key, (0, 0))
                    asked[key] = (dx if abs(dx) > abs(was[0]) else was[0], dy if abs(dy) > abs(was[1]) else was[1])
                    examples.setdefault(key, shown[key])
        asked = {key: move for key, move in asked.items() if move != (0, 0)}
        print(f"{path.name}: pass {turn + 1}, {len(asked)} places to clear")
        for key, move in asked.items():
            if "--list" in sys.argv:
                print("   ", examples[key], " ".join(key[0]), "[", key[1], "]", " ".join(key[2]), move)
        if not asked or check_only:
            return bool(asked) or changed
        write(font, asked)
        font.save(path)
        font, changed = TTFont(path, lazy=False), True
    return changed


def prose_words():
    """Every distinct Arabic word the app holds outside the Quran's own packs: the hadith books and their
    explanations, the tafsirs, the duas, the articles. A word with two vowels on one letter is a slip of its source."""
    import build_hadeethenc_pack
    import build_tafsir_keywords
    import islam_packs
    import reblock_packs
    words, word = set(), re.compile("[\u0621-\u065F\u0670\u0671\u06D6-\u06ED\u08F0-\u08F2]+")

    def add(value):
        if isinstance(value, str):
            words.update(word.findall(value.replace("\u0622", "\u0627\u0653")))      # as `decomposingAlefMadda` writes it
        elif isinstance(value, (dict, list)):
            for one in value.values() if isinstance(value, dict) else value:
                add(one)

    data = ROOT / "Resources/Data"
    for path in sorted((data / "Hadith").glob("*.hpk")):
        for arabic, *_ in reblock_packs.Hpk(path.read_bytes()).text_rows():
            add(bytes(arabic).decode("utf-8"))
        add([chapter["arabic"] for chapter in islam_packs.Hadith(path.stem).chapters])
    add([entry["ar"] for entry in build_hadeethenc_pack.read_pack()["full"]])
    for path in sorted((data / "Tafsir").glob("*.tpk")):
        add(list(build_tafsir_keywords.read_edition(path.stem)[1].values()))
    for path in sorted([*data.rglob("*.json.xz"), *data.rglob("*.json.deflate")]):
        if path.parent.name != "Quran":
            raw = path.read_bytes()
            add(json.loads(lzma.decompress(raw) if path.suffix == ".xz" else zlib.decompress(raw, -15)))
    for path in sorted((ROOT / "iPhone").rglob("*.swift")):
        add(path.read_text(encoding="utf-8"))
    # A sign on a bare tatweel is set as no script at all, and none of this reaches it. A piece that begins with a sign is
    # the end of a word its book broke in two.
    # The same for a sign after an ayah's ring (حٰمۗ۝ۚ): the ring is no letter, and no rule reaches past it.
    typed = sorted(one for one in words if is_letter(one[0]) and not re.search("[\u064B-\u0650\u0652]{2}|\u06DD[\u06D6-\u06ED]", one))
    return sorted({*typed, *written(typed)})


def written(words):
    """The words as the app writes them outside the Quran, with the mushaf's sukoon and madd: عَنۡهُ, ءَامَنَ, بِـَٔايَةٍ."""
    built = Path(tempfile.mkdtemp()) / "written_words"
    subprocess.run(["swiftc", "-O", "-parse-as-library", str(ROOT / "iPhone/Helpers/UI/ArabicWriting.swift"),
                    str(ROOT / "Scripts/written_words.swift"), "-o", str(built)], check=True)
    return subprocess.run([str(built)], input="\n".join(words), capture_output=True, text=True, check=True).stdout.splitlines()


def shaper():
    built = Path(tempfile.mkdtemp()) / "shape_words"
    subprocess.run(["swiftc", "-O", str(ROOT / "Scripts/shape_words.swift"), "-o", str(built)], check=True)
    return built


def every_word():
    texts = quran_words()
    return list(dict.fromkeys([*texts, *(word.translate(DOTLESS) for word in texts if "ضظ" not in word), *prose_words(), *alphabet_words()]))


if __name__ == "__main__":
    folder = Path(sys.argv[sys.argv.index("--fonts") + 1]) if "--fonts" in sys.argv else FONTS
    wanted = [face for face in FACES if face in sys.argv] or FACES
    built, texts = shaper(), every_word()
    left = [face for face in wanted if patch(folder / f"{face}.ttf", texts, built, "--check" in sys.argv)]
    if "--check" in sys.argv:
        sys.exit(1 if left else 0)
