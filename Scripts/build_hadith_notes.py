#!/usr/bin/env python3
"""Build Resources/Data/Hadith/HadithNotes.json: where the footnotes stand inside the English hadiths (2026-12-25).

Some books came to us with their translator's notes run straight into the hadith: James Robson's in Mishkat
al-Masabih (most of them), the publisher's in Sunan an-Nasa'i and Ibn Majah, a few elsewhere. A star or a number
in the text answers to a sentence at its end. The reader then meets "...the elephant's ear.* Cf. Qur'an, 105"
with no sign of where the hadith stops. The app draws the hadith by itself, a small raised number where each
mark stood, and the notes beneath behind the Footnotes button (iPhone/Hadith/Models/EnglishHadithNotes.swift).

The stored texts are NOT changed, so search, sharing and copied text are what they were. This file only says
where things are, counted in words (what whitespace separates), because the packs are rewritten now and then
(transliteration marks, vowels) and a rewrite changes letters but never the number of words. An entry carries
the word counts it was made from, and the app ignores one that no longer fits.

    python3 Scripts/build_hadith_notes.py             build and write
    python3 Scripts/build_hadith_notes.py --check     compare with what ships, write nothing
    python3 Scripts/build_hadith_notes.py --show mishkat_almasabih 700 790    print those hadiths split up

How a note is found
  * a paragraph that begins with a star is a note, or several ("* ... ** ..."): `starred`
  * a star, then a second star further on: the second begins the note, which runs to the line naming who
    transmitted the hadith (`END`): `starred`
  * numbers: the last run of "1. ... 2. ..." or "[1] ... [2] ..." is the notes: `numbered`
Every irregular one is ruled on by hand in the tables below, each read in full on 2026-12-25. A mark whose note
the source lost (some 200) is listed too, so the app can leave it out instead of showing a star that leads nowhere.

Per hadith: "w" [words in the narrator line, words in the text], "n" the notes in order, each
[first word, how many words, then per mark: 0 for the narrator line or 1 for the text, the word, the mark as
written], "x" marks without a note [line, word, mark, ...], "d" words not drawn at all [first word, how many]
(a note printed twice), "o" 1 when the notes open by themselves (a caution the reader must not miss).
"""
import json
import re
import sys
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "Scripts"))
import compress_shipped as SHIP          # noqa: E402
import reblock_packs as PACKS            # noqa: E402

DATA = ROOT / "Resources/Data/Hadith"
OUT = DATA / "HadithNotes.json"

# --------------------------------------------------------------------------- where a note ends

NAMES = (r"(?:Bukhari|Muslim|Tirmidhi|Dirimi|Abu Dawud|Nasai|Ibn Maja?h?|Darimi|Ahmad|Bayhaqi|Malik|Shafii|Razin|"
         r"Daraqutni|Ibn Hibban|Rudhain|Ruzain|Abu Nuaym|Hakim)")
CREDIT = (r"(?:\(?\s*(?:" + NAMES + r"[^.]{0,160}?\b(?:transmitted|said|mentioned|gives?|has|have|reported|and "
          + NAMES + r"\.?\))|" + NAMES + r"(?:,| and |\.\)|\)))|(?:It|This|These|The (?:first|two|former|latter)|Both)"
          r"[^.]{0,60}?(?:is|was|are|were|transmit)[^.]{0,20}transmit|In (?:a|another) version|A version|"
          r"Another version)")
END = re.compile(r"(?:(?<=[.?!\")\]\d])|(?<=^)|(?<=\n))\s*(?=" + CREDIT + ")")
END_LOOSE = re.compile(r"\s+(?=" + CREDIT + ")")
CF = re.compile(r"\bC ?f\.\s*$")

# --------------------------------------------------------------------------- Mishkat al-Masabih, stars

# The note's last words, where the rule above would stop too early or too late.
STAR_END = {
    271: "fa-yusbighu.", 1077: "a month.", 2927: "close friend\".", 3315: "inner motives.", 3348: "given first.",
    3846: "now returning.", 1346: "near Madinah.", 4823: "literally.", 4948: "reference to himself,",
    750: "i.e. prostration", 714: "73.", 947: "Salat, 186.", 3567: "Maghazi, 60.", 4524: "i.e., Ibn Masʿūd",
    4534: "i.e., the dajjal", 4535: "i.e., the dajjal", 4759: "the dajjal will perform", 4961: "the battle of Uhud",
    5004: "Abu Bakr and ʿUmar", 2327: "'meaningless talk'", 4932: "'of which I disapproved'",
}
# The source cut these four in two at a colon inside the note, half in the narrator line: drawn as they are.
CUT_IN_TWO = {1862, 2082, 2655, 2908}
# --------------------------------------------------------------------------- numbers

NUMBERED = {
    "mishkat_almasabih": [
        535, 586, 594, 637, 678, 740, 757, 765, 777, 780, 784, 785, 786, 787, 788, 789, 790, 805, 806, 832, 851,
        855, 957, 968, 1115, 1205, 1220, 1221, 1308, 1347, 1403, 1424, 2161, 2168, 2177, 2251, 2351, 2370, 2384, 2388,
        2390, 2650, 2703, 2728, 2735, 2820, 2825, 3172, 3181, 3184, 3199, 3249, 3252, 3308, 3353, 3402, 3418,
        3460, 3596, 3599, 3671, 3724, 3756, 3763, 3768, 3795, 3807, 3823, 3843, 3877, 3897, 3943, 3952, 3953, 3972,
        4079, 4081, 4436, 4444, 4451, 4464, 4510, 4529, 4536, 4548, 4574, 4575, 4589, 4601, 4616, 4627, 4659,
        4731, 4750, 4801, 4872, 4881, 4901, 4910, 4926, 4927, 4931, 4953, 4993, 5003,
    ],
}
# How a numbered row differs from the rest: the style of its labels, its last note's last words, or that it has
# one note only (a "2." further on belongs to the note).
NUMBERED_HOW = {
    2161: {"only_one": True, "last": "n. 2."}, 4451: {"style": "[n]"}, 4616: {"style": "[n]", "last": "70:4"},
    4529: {"style": "n-"}, 4589: {"last": "5:117 f"},
}
# Notes that lost their numbers: how each begins, in the order of the marks; then where the last one ends.
HAND = {("mishkat_almasabih", k): v for k, v in {
    4452: (["Used figuratively", "Ahjar az-Zayt, an"], "Abu Dawud transmitted"),
    4475: (["Mirqat, 5:159.", "i.e., Jesus."], "Muslim transmitted"),
    4489: (["A man who has these", "Contention which leads", "The point of the tradition"], "(Bukhari and"),
    4518: (["Cf. Quran, 44:10.", "Cf. Quran, 27:82.", "Cf. Quran, 18:94;"], "Muslim transmitted"),
    4573: (["Quran, 9:33", "i.e., Idol worship"], "Muslim transmitted"),
    4583: (["Quran; 74:8", "Quran; 79:6", "Quran; 79:7"], "Bukhari transmitted"),
    4622: (["Quran; 11:45", "Quran; 17:79"], "(Bukhari and"),
    4628: (["Quran, 48:42", "Presumably the Prophets,"], "(Bukhari and"),
    4630: (["i.e., they will have", "The name of a plant"], "(Bukhari and"),
    4694: (["To the NE of", "Capital of the"], "Tirmidhi transmitted"),
    4708: (["Quran; 75:23", "Quran; 83:15."], "It is transmitted"),
    4719: (["There are various places", "A place not far"], "Tirmidhi transmitted"),
    4724: (["Quran; 22:19", "Quran; 22:20", "Quran; 4:56"], "Tirmidhi transmitted"),
    4725: (["Quran; 14:16", "Quran; 47:15", "Quran; 18:29"], "Tirmidhi transmitted"),
    4728: (["Quran; 3:102", "A tree growing"], "Tirmidhi transmitted"),
    4746: (["Quran; 4:13,", "Quran; 3:59"], "Muslim transmitted"),
    4749: (["Quran, 37: 89.", "Quran, 21: 63.", "Cf. Genesis,", "This is said to be a general"], "(Bukhari and"),
    4753: (["Quran, 39:68.", "Quran, 7:143."], "(Bukhari and"),
    4769: (["Al-Wasiti (d.206),", "The word 'ama'"], None),
    4778: (["This is the reading", "Literally, \"it would", "Quran, 57:3.", "Tirmidhi says in", "Cf. Quran; 7:54;"], None),
    4795: (["Quran; 33:45.", "Reminiscent of"], "Bukhari transmitted"),
    4813: (["One of the transmitters", "i.e., ʿAishah's"], "Tirmidhi transmitted"),
    4814: (["This is the kunya", "Quran; 21:29", "Quran; 48:1", "Quran; 14:4", "Quran; 34:28"], "(Darimi)."),
    4822: (["Indicating that she", "Mirqat, 5:378,"], "Bukhari transmitted"),
    4885: (["Quran; 26:214", "Quran; 111"], "(Bukhari and"),
    4887: (["Ibn 'Abd Yalil belonged", "Yaqut, Mu'jam, 4:72,", "Two hills near"], "(Bukhari and"),
    4890: (["Quran, 74.", "Quran, 94."], "(Bukhari and"),
    4896: (["Because there will be", "As alms."], "Bukhari transmitted"),
    4950: (["Hays (special dish", "This is what the Arabic"], "(Bukhari and"),
    4989: (["He was Khalid ibn", "He was Rufayʿ ibn"], "Tirmidhi transmitted"),
    4992: (["i.e., Ka'b al-Ahbar", "On the day of"], "Darimi transmitted"),
    5006: (["Quran; 110", "This is taken as"], "Darimi transmitted"),
}.items()}


# --------------------------------------------------------------------------- the texts

APOSTROPHES = "'‘’`ʿʾʻʼ´"


def fold(text):
    """The text without the marks a transliteration adds or drops: "Abū Dāwūd" is "Abu Dawud", "Masʿūd" is "Masud".
    Never a word more or less (a word of nothing but apostrophes stays one), so positions counted in words hold."""
    text = "".join(unicodedata.normalize("NFD", c)[0] for c in text).replace("“", '"').replace("”", '"')
    out = re.sub(f"[{APOSTROPHES}]+", "", text)
    return out if len(out.split()) == len(text.split()) else re.sub(
        r"\S+", lambda m: re.sub(f"[{APOSTROPHES}]+", "", m.group()) or "'", text)


class Text:
    """A hadith's English, with its words counted the way the app counts them. The rules and the tables below read
    it folded; `raw` is what the reader sees."""

    def __init__(self, slug, number, narrator, text):
        self.slug, self.number, self.raw = slug, number, (narrator, text)
        self.lines = tuple(fold(line) for line in self.raw)
        self.text = self.lines[1]
        self.spans = [[(m.start(), m.end()) for m in re.finditer(r"\S+", line)] for line in self.lines]
        self.notes, self.orphans, self.dropped, self.open = [], [], [], False

    def fail(self, why):
        raise SystemExit(f"{self.slug} {self.number}: {why}\n{self.text[-900:]}")

    def word(self, line, at):
        for i, (a, b) in enumerate(self.spans[line]):
            if a <= at < b:
                return i
        self.fail(f"no word at {at}")

    def mark(self, line, a, b):
        """[line, word, mark] for the characters a..<b, which must be found again as the word's last such run."""
        word = self.word(line, a)
        start, end = self.spans[line][word]
        text = self.lines[line]
        if b > end or start + text[start:end].rindex(text[a:b]) != a:
            self.fail(f"the mark {text[a:b]!r} cannot be named inside {text[start:end]!r}")
        if self.raw[line].split()[word].count(text[a:b]) != text[start:end].count(text[a:b]):
            self.fail(f"the mark {text[a:b]!r} is not in the word as written")
        return [line, word, text[a:b]]

    def span(self, a, b):
        """[first word, count] of a stretch that begins and ends between words."""
        inside = [i for i, (s, e) in enumerate(self.spans[1]) if s < b and e > a]
        if not inside:
            self.fail(f"an empty note at {a}")
        if self.spans[1][inside[0]][0] < a or self.spans[1][inside[-1]][1] > b:
            self.fail(f"a note cut inside a word: {self.text[a:b][:60]!r} ... {self.text[a:b][-30:]!r}")
        return [inside[0], len(inside)]

    def note(self, a, b, *marks):
        self.notes.append(self.span(a, b) + [part for m in marks for part in m])

    def entry(self):
        if not (self.notes or self.orphans or self.dropped):
            return None
        out = {"w": [len(self.spans[0]), len(self.spans[1])]}
        if self.notes:
            out["n"] = self.notes
        if self.orphans:
            out["x"] = [part for m in self.orphans for part in m]
        if self.dropped:
            out["d"] = [part for d in self.dropped for part in d]
        if self.open:
            out["o"] = 1
        return out


def ends(text, start, loose=False):
    """Where the note that starts at `start` ends: the transmitters' line, or the end of the hadith."""
    for m in (END_LOOSE if loose else END).finditer(text, start + 1):
        if not CF.search(text[start:m.start() + 1]):
            return m.start()
    return len(text)


# --------------------------------------------------------------------------- stars

STAR = re.compile(r"\[\*\]|\*+")


def starred(t, end_after=None, orphans=False):
    text = t.text
    end_after = end_after and fold(end_after)
    marks = [(line, m.start(), m.end()) for line in (0, 1) for m in STAR.finditer(t.lines[line])]
    if orphans:
        t.orphans = [t.mark(*m) for m in marks]
        return
    # Paragraphs that begin with a star, each cut again at " ** " and " *** ".
    sections, taken = [], set()
    for p in re.finditer(r"(?m)^[ \t]*(?=(?:\[\*\]|\*+)[^\n])[^\n]*", text):
        cuts = [m for m in STAR.finditer(text, p.start(), p.end())
                if m.start() == p.start() + len(p.group()) - len(p.group().lstrip())
                or (len(m.group().strip("[]")) > 1 and text[m.start() - 1].isspace())]
        for cut, after in zip(cuts, cuts[1:] + [None]):
            stop = after.start() if after else p.end() if end_after == "" else (
                text.index(end_after, cut.start()) + len(end_after) if end_after else min(ends(text, cut.start()), p.end()))
            sections.append((cut.start(), stop, cut.group().strip("[]")))
            taken.add(cut.start())
        for m in STAR.finditer(text, p.start(), p.end()):
            taken.add(m.start())
    body = [m for m in marks if not (m[0] == 1 and m[1] in taken)]
    if not sections:                                       # inline: the last star that can start a note does
        if len(body) < 2:
            t.orphans = [t.mark(*m) for m in body]
            return
        groups = {}
        for m in body:
            groups.setdefault(t.lines[m[0]][m[1]:m[2]].strip("[]"), []).append(m)
        starts = sorted(g[-1][1] for g in groups.values() if len(g) > 1 and g[-1][0] == 1)
        if not starts and len(groups) > 1 and body[-1][0] == 1:
            t.fail("stars written differently: rule on it by hand")
        if not starts:
            t.orphans = [t.mark(*m) for m in body]
            return
        for a, after in zip(starts, starts[1:] + [None]):
            if end_after and not after:
                b = text.index(end_after, a) + len(end_after)
            else:
                b = after if after else ends(text, a)
            sections.append((a, b, STAR.match(text, a).group().strip("[]")))
        body = [m for m in body if not (m[0] == 1 and m[1] in starts)]
    left = list(body)
    pairs = []
    for a, b, label in sections:
        mine = next((m for m in left if t.lines[m[0]][m[1]:m[2]].strip("[]") == label), None)
        if mine:
            left.remove(mine)
        pairs.append([a, b, [mine] if mine else []])
    for pair in pairs:                                     # what is left answers in order
        if not pair[2] and left:
            pair[2] = [left.pop(0)]
    if left and len(pairs) == 1:                           # one note under two marks
        pairs[0][2] += left
        left = []
    for a, b, mine in pairs:
        t.note(a, b, *[t.mark(*m) for m in mine])
    t.orphans = [t.mark(*m) for m in left]


# --------------------------------------------------------------------------- numbers

STYLES = {"n.": r"%d\.", "n-": r"%d-", "n:": r"%d:(?=\s)", "[n]": r"\[%d\]", "(n)": r"\(%d\)"}


def chain(text, style, start=0):
    """The longest run of labels 1, 2, 3... of one style, the last such run if two are as long: [(n, where)]."""
    def labels(n):
        return [m.start() for m in re.finditer(r"(?<!\S)" + STYLES[style] % n, text) if m.start() >= start
                and not re.search(r"(?:\bpp?\.|\bn\.|;)\s*$", text[:m.start()])]
    best = []
    for first in labels(1):
        run, n = [(1, first)], 2
        while True:
            following = next((at for at in labels(n) if at > run[-1][1]), None)
            if following is None:
                break
            run.append((n, following))
            n += 1
        if len(run) >= len(best):
            best = run
    return best


def number_marks(t, n, before, behind, after=(0, -1)):
    """The mark n in the narrator line or in the text around the notes: "[n]", "(n)", a digit glued to a word or
    standing alone. After the previous mark, so that a verse number is not taken for one."""
    stop = r"[.,;:?!\")\]]"
    look = [r"\[%d\]" % n, r"\(%d\)" % n, r"(?<=[A-Za-z.,;:?!\")\]])%d(?=%s*(?:\s|$))" % (n, stop),
            r"(?<=\s)%d(?:\.|(?=[\s,]))(?=[\s,])" % n]
    for pattern in look:
        for line, text in ((0, t.lines[0]), (1, t.text[:before]), (1, " " * behind + t.text[behind:])):
            for m in re.finditer(pattern, text):
                if (line, m.start()) > after:
                    return line, m.start(), m.end()
    return None


def numbered(t, style="n.", hand=None, last=None, before=None, only_one=False, start=0):
    """The notes behind numbers. `hand` names each note's first words instead (their numbers were lost)."""
    text = t.text
    if hand:
        begins, stop = hand
        limit = text.rindex(fold(stop)) if stop else len(text)
        cuts, position = [], limit
        for words in reversed(begins):
            position = text.rindex(fold(words), 0, position)
            cuts.insert(0, position)
        run = list(enumerate(cuts, 1))
    else:
        run = chain(text, style, start)
        if not run:
            t.fail(f"no notes labelled {style}")
        if only_one:
            run = run[:1]
        if last:
            limit = text.index(fold(last), run[-1][1]) + len(fold(last))
        elif before is not None:
            limit = text.index(fold(before), run[-1][1]) if before else len(text)
        else:
            limit = min(ends(text, run[-1][1]), paragraph_end(text, run[-1][1]))
    previous = (0, -1)
    for (n, a), b in zip(run, [at for _, at in run[1:]] + [limit]):
        mine = number_marks(t, n, run[0][1], limit, previous)
        if mine:
            previous = mine[:2]
        t.note(a, b, *([t.mark(*mine)] if mine else []))


def paragraph_end(text, at):
    end = text.find("\n", at)
    return len(text) if end < 0 else end


# --------------------------------------------------------------------------- everything else, by hand

def by_phrase(t, *pieces, open=False, orphans=(), drop=()):
    """Notes named by their words: (first words, last words or None for the end, [marks]); a mark is
    (words it ends, the mark) and is looked for at the end of those words, or None for a note no mark leads to."""
    def where(words, mark):
        words = fold(words)
        for line in (0, 1):
            at = t.lines[line].find(words + mark)
            if at >= 0:
                return t.mark(line, at + len(words), at + len(words) + len(mark))
        t.fail(f"no {words + mark!r}")
    def stretch(begins, stops):
        begins, stops = fold(begins), stops and fold(stops)
        a = t.text.rindex(begins)
        return a, t.text.index(stops, a) + len(stops) if stops else len(t.text)
    for begins, stops, marks in pieces:
        t.note(*stretch(begins, stops), *[where(*m) for m in marks])
    t.orphans += [where(*m) for m in orphans]
    for words in drop:
        t.dropped.append(t.span(*stretch(*words)))
    t.open = open


def rows(slug):
    pack = PACKS.Hpk((DATA / f"{slug}.hpk").read_bytes())
    return {row[1]: Text(slug, row[1], bytes(narrator).decode(), bytes(english).decode())
            for row, (_, narrator, english, _) in zip(pack.rows, pack.text_rows())}


def split(t):
    """(the hadith without its notes, [the notes]) as the app draws them: for reading the result."""
    lines, cuts = [], []
    marks = {}
    for i, note in enumerate(t.notes, 1):
        cuts.append((note[0], note[0] + note[1]))
        for k in range(2, len(note), 3):
            marks[(note[k], note[k + 1], note[k + 2])] = f"‹{i}›"
    for m in t.orphans:
        marks[tuple(m)] = "‹x›"
    cuts += [(a, a + n) for a, n in t.dropped]
    for line in (0, 1):
        words = []
        for i, word in enumerate(t.raw[line].split()):
            if line and any(x <= i < y for x, y in cuts):
                continue
            for (l, w, mark), shown in marks.items():
                if (l, w) == (line, i):
                    at = word.rindex(mark)
                    word = word[:at] + shown + word[at + len(mark):]
            words.append(word)
        lines.append(" ".join(words))
    notes = [" ".join(t.raw[1].split()[n[0]:n[0] + n[1]]) for n in t.notes]
    return lines, notes


# Ruled on one by one.
HANDMADE = {
    ("mishkat_almasabih", 26): lambda t: by_phrase(t, ("1 i.e. Book XXIV,", None, [("Hypocrisy and Pride", "1")])),
    ("mishkat_almasabih", 2389): lambda t: by_phrase(t, ("2. cf. page", "n. 1.", [("for Thy love, ", "2")])),
    ("mishkat_almasabih", 4074): lambda t: by_phrase(
        t, ("1. It it noteworthy", "are addressed.", [("hand my soul is, you ", "1")]),
        ("2. See p. 684.", None, [("wedding-feast. ", "2")])),
    ("mishkat_almasabih", 4705): lambda t: by_phrase(
        t, ("Quran; 53:11", "53:11", [("what it saw", "[1]")]), ("Quran; 53:13", "53:13", [("another descent", "[2]")]),
        ("*Quran; 6:103", "6:103", [("perceives the eyes", "[*]")])),
    ("mishkat_almasabih", 4706): lambda t: by_phrase(
        t, ("[1] Quran; 53:18", "53:18", [("signs of his Lord", "1")]),
        ("[2] Quran; 31:34", "31:34", [("sends down the rain ", "2")]),
        ("[3] A place in", "of Makkah.", [("once at Ajyad", "3")]),
        ("[4] Quran; 53:8", None, [("away or nearer", "[4]")])),
    ("mishkat_almasabih", 4803): lambda t: by_phrase(
        t, ("1. Cf. Quran; 4:125.", "4:125.", [("Abraham as a friend", "[1]")]),
        ("2. Cf. Quran; 4:164.", "4:164.", [("direct to Moses", "[2]")]),
        ("3. Cf. Quran; 4:171.", "4:171.", [("word and spirit", "[3]")]),
        ("4. Cf. Quran; 3:33", "3:33", [("chose Adam", "[4]")])),
    ("mishkat_almasabih", 4904): lambda t: by_phrase(
        t, ("1, i.e., Ibn", "Masʿūd.", [("ʿAbdullāh", "[1]")]), ("2 Quran, 53:16", "53:16", [("what overshadows\"", "[2]")])),
    ("mishkat_almasabih", 1431): lambda t: by_phrase(t, ("1. An ancient people", "11:50 ff., etc.", [("‘Ad", "*")])),
    ("mishkat_almasabih", 2030): lambda t: by_phrase(t, ("*Or will be enough", "for him.", [])),
    ("mishkat_almasabih", 3189): lambda t: by_phrase(t, ("*That is the mutual", "chapter deals.", [("", "*")])),
    ("mishkat_almasabih", 1994): lambda t: by_phrase(
        t, ("*An alternative, the transmitter not being sure which word was used. *An", "word was used.",
            [("(or sign)", "*")]), drop=[("*An alternative", "word was used.")]),
    ("mishkat_almasabih", 3278): lambda t: by_phrase(t, ("Bukhari, al-Ayman wan-nudhur", None, [("your oath.’", "*")])),
    ("mishkat_almasabih", 3917): lambda t: by_phrase(t, ("*He was Usama", "No. 1059.", [("‘Ushara’", "*")])),
    ("mishkat_almasabih", 4969): lambda t: by_phrase(
        t, ('*Literally, "no blame', "in Mirqat, 5:478.", [("deeds in future", "*")]), drop=[("'", "'")]),
    ("mishkat_almasabih", 4064): lambda t: by_phrase(
        t, ("*Taribat yadahu.", "but nothing more.", [("covered with dust!”", "*")]),
        orphans=[("Tirmidhi transmitted it", "*")]),
}
CONTAGION = "The majority of scholars interpret this to mean"


def lone(t):
    """Every star, "[n]" and "(n)" of a hadith whose notes the source lost: out of sight, nothing beneath."""
    t.orphans = [t.mark(line, m.start(), m.end()) for line in (0, 1)
                 for m in re.finditer(r"\[\d\]|\(\d\)|\[\*\]|\*+", t.lines[line])]


def lone_digits(t):
    """The same, where the marks are bare digits at the end of a word, or a word by themselves."""
    t.orphans = [t.mark(line, m.start(), m.end()) for line in (0, 1) for m in re.finditer(
        r"(?<=[A-Za-z.,\"\])\s])(?:80|\[1\d\]|[1-9])(?=[\s,\"]|$)", t.lines[line])]
    if not t.orphans:
        t.fail("no lone digits")


def nasai(t):
    """The publisher's notes, "[1] ... [2] ..." at the very end. The first label seen again is the first note's."""
    n = t.number
    labels = re.findall(r"\[\d\]", t.text)
    if n == 3224:
        by_phrase(t, ("*Mukatab: the slave", None, []))
    elif n in (4891, 120, 599, 2450, 2453, 2455, 2459, 2465, 2478, 2480, 2486, 2499, 2500, 2503, 2505, 2531, 2535, 2559,
               2571, 2584, 4145, 4735, 4742, 4743, 4759, 4791, 4792, 4811):
        lone(t)
    elif labels and n != 2497 and (len(labels) > len(set(labels)) or n in (104, 503, 700)):
        numbered(t, "[n]", before="")


def mishkat(t):
    n = t.number
    if ("mishkat_almasabih", n) in HANDMADE:
        HANDMADE[("mishkat_almasabih", n)](t)
    elif ("mishkat_almasabih", n) in HAND:
        numbered(t, hand=HAND[("mishkat_almasabih", n)])
    elif n in NUMBERED["mishkat_almasabih"]:
        numbered(t, **NUMBERED_HOW.get(n, {}))
    elif n not in CUT_IN_TWO and any("*" in line for line in t.lines):
        starred(t, STAR_END.get(n))


def ibnmajah(t):
    n = t.number
    if n in (674, 745, 757, 759, 774, 786, 789, 795, 807, 895, 903, 909, 1036, 1037, 1038, 1227, 2844, 3270, 3271,
             805, 2810):
        starred(t, "")
    elif n == 1678:
        numbered(t, "n:", before="")
    elif n == 1764:
        by_phrase(t, ("[1] (65:40),", "(65:40),", [("concerning women", "[l]")]),
                  ("[2] (2:234)", None, [("after (the Verses", "[2]")]))
    elif n == 2214:
        numbered(t, "[n]", before="")
    elif n == 4165:
        by_phrase(t, ("Note: " + CONTAGION, None, []), open=True)
    elif n == 4303:
        by_phrase(t, ('Note: "Seeking knowledge', None, []), open=True)
    elif n in (1775, 1838, 1847, 1970, 1974, 1978, 1997, 1800, 1886, 1896, 1905, 1920, 1924, 1932, 1934, 1946, 1954,
               1957, 1962, 1967, 1990, 1991, 1999, 2033):
        lone(t)
    elif any("*" in line for line in t.lines):
        t.orphans = [t.mark(line, m.start(), m.end()) for line in (0, 1) for m in STAR.finditer(t.lines[line])]


def qudsi(t):
    """The translators' notes, "(1) ..." after the hadith and before the line "It was related by ..."."""
    n = t.number
    credit = t.text.rfind("It was related")
    before = t.text[credit:] if credit > 0 else ""
    if n == 2:
        by_phrase(t, ("i.e., bring me back", "after death.", [("made me at first ", "(1)")]), orphans=[("comparable to Me.", "(1)")])
    elif n == 3:
        by_phrase(t, ("(2) The pre-Islamic", "Disposer of all things.", [("disbeliever in the stars ", "(2)")]))
    elif n in (4, 8, 13, 15, 21, 27, 31, 37, 38):
        numbered(t, "(n)", before=before)


def others(t):
    where = (t.slug, t.number)
    if where in WITH_STARS:
        starred(t, "")
        t.open = fold(CONTAGION) in t.text
    elif where in WITH_NOTE:
        by_phrase(t, (WITH_NOTE[where], None, []), open=True)
    elif where in LONE:
        lone(t)
    elif where in LONE_DIGITS:
        lone_digits(t)
    elif where == ("muslim", 441):
        numbered(t, "[n]", before="")
    elif where == ("tirmidhi", 2802):
        numbered(t, "(n)", before="")


WITH_STARS = {("aladab_almufrad", 915), ("muslim", 1660), ("abudawud", 3917), ("bukhari", 3218), ("riyad_assalihin", 1327),
              ("riyad_assalihin", 1381), ("riyad_assalihin", 1389), ("riyad_assalihin", 1875)}
# "Note:" with no mark that leads to it. They stay in sight: the notes of these hadiths open by themselves.
WITH_NOTE = {
    ("abudawud", 3912): "Note: The majority", ("bukhari", 5490): "Note: The majority", ("malik", 1856): "Note: The majority",
    ("muslim", 5639): "Note: The majority", ("muslim", 5646): "Note: The majority", ("muslim", 5651): "Note: The majority",
    ("muslim", 5656): "Note: The majority", ("tirmidhi", 2211): "Note: The majority",
    ("tirmidhi", 1616): "Footnote: Ghulul refers", ("virtues_quran", 36): "Note: Jumu'ah is not",
    ("riyad_assalihin", 109): "Editor's note: The Qamīṣ",
}
LONE = {(slug, n) for slug, numbers in {
    "aladab_almufrad": (264, 530, 564, 572, 772, 794, 916, 974, 1178), "riyad_assalihin": (1220,),
    "muslim": (1834, 5157), "bulugh_almaram": (161, 1527),
    "bukhari": (1884, 2215, 2481),
}.items() for n in numbers}

LONE_DIGITS = {(slug, n) for slug, numbers in {
    "bulugh_almaram": (175, 177), "abudawud": (95, 149, 281, 287), "tirmidhi": (68, 662),
}.items() for n in numbers}

BOOKS = {"mishkat_almasabih": mishkat, "nasai": nasai, "ibnmajah": ibnmajah, "qudsi40": qudsi}
BOOKS.update({slug: others for slug in sorted({slug for slug, _ in WITH_STARS | set(WITH_NOTE) | LONE | LONE_DIGITS})})


def main(argv):
    out, only = {}, None
    if argv[:1] == ["--show"]:
        only = argv[1]
        wanted = range(int(argv[2]), int(argv[3]) + 1) if len(argv) > 3 else range(10 ** 6)
    for slug, rule in BOOKS.items():
        if only and slug != only:
            continue
        book = {}
        for number, t in sorted(rows(slug).items()):
            if only and number not in wanted:
                continue
            try:
                rule(t)
            except (SystemExit, ValueError) as why:
                if not only:
                    raise
                print(f"## {number} FAILS: {why}")
                continue
            entry = t.entry()
            if not entry:
                continue
            book[str(number)] = entry
            if only:
                lines, notes = split(t)
                print(f"## {number}", lines, notes, sep="\n   ")
        out[slug] = book
        print(f"{slug}: {len(book)} hadiths, {sum(len(e.get('n', [])) for e in book.values())} notes, "
              f"{sum(len(e.get('x', [])) // 3 for e in book.values())} marks without one", file=sys.stderr)
    if only:
        return
    data = json.dumps(out, ensure_ascii=False, separators=(",", ":"), sort_keys=True).encode()
    if "--check" in argv:
        same = SHIP.read_shipped(OUT) == data
        print("the shipped file is this one" if same else "the shipped file DIFFERS")
        sys.exit(0 if same else 1)
    SHIP.write_shipped(OUT, data)


if __name__ == "__main__":
    main(sys.argv[1:])
