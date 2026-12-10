#!/usr/bin/env python3
"""Build Resources/Data/Quran/TajweedLessons.json.xz - the structured tajweed
course behind Islam tab -> Tajweed -> Structured Lessons.

SOURCE
------
Tilawa's src/data/tajweed-course/*.ts: a hand-authored curriculum by Jamil
Hammoudeh (four stages -> ten chapters -> lessons, each with a definition card,
a trigger/action/hold rule card, body paragraphs, key points, letter sets, a
comparison table, common mistakes, curated example ayahs, Qaida-Noorania-style
drills and a self-check quiz). Ported with his permission; see CreditsView.

The chapter files are data plus TypeScript dressing. Rather than hand-copying
the prose (which would drift from Tilawa), this script strips the types,
evaluates the chapter literals with node in the order tajweedLessons.ts lists
them, and re-emits them as JSON, so a Tilawa content fix is a rebuild away.
Tilawa-authored prose has its spaced hyphens and em dashes re-punctuated (the
app's house rule); teaching Arabic is carried as written, ayah text never is
(see below).

VALIDATION (build fails, writing nothing, if violated)
------------------------------------------------------
* every example's (surahId, ayahNumber) exists in this app's Quran, and the
  words the example points at are found in that ayah;
* every lesson has an id, English title, and at least one body paragraph;
* lesson ids are unique across chapters; every `related` id resolves;
* every quiz answer indexes its choices.

QURAN WORDS ARE SPANS, NOT TEXT: the pack carries no copy of an ayah or of a
phrase from one; it stores where the words sit in this app's own Hafs text
(`quran_spans.py`: a 0-based inclusive range of the ayah's whitespace tokens)
and the app reads them out of the ayah at render time, so they can never drift
from the mushaf text.

* Examples (version 3): the source gives each example the words to listen at
  as a string (`word`); the pack stores `wordSpan` located in the cited ayah
  (a piece cut inside a word, like the لنَّاسِ of ٱلنَّاسِ, spans the whole
  token).
* Drills, rule-card fragments and quiz lines (version 4): `drills[].text`,
  `ruleCard.fragments[].text` and `quiz[].arabic` are Tilawa's teaching Arabic
  with no citation, and some of them are ayahs. Every one is folded
  (`quran_spans.fold`) and searched across all 6,236 ayahs for a contiguous
  run of its tokens (`quran_reference`). The string is replaced by
  `"ayah": [surah, ayahNumber, first, last]` when the match is unambiguous:
  the words are a whole ayah (a whole ayah that recurs, like a basmalah, takes
  its first place in mushaf order), or a run of two or more tokens found in
  exactly one ayah. Everything else stays text: a single token (too ambiguous,
  unless it is a one-word ayah found exactly once, like وَٱلۡفَجۡرِ 89:1), a run
  found in several ayahs, a list of snippets joined by / -> + = ..., whole
  ayahs one after another or an ayah plus other words (the isti'adhah then the
  basmalah), and the letters, syllables and invented words that are not Quran.
  A token that folds to nothing (the standalone sakta sign a drill puts between
  مَنۡ and رَاقٖ, the ۞ that opens a rub') does not take part in the match.
  `caption`, `translit`, the quiz `prompt`, `choices`, `answer` and `explain`
  are kept beside the reference. Scripts/verify_tajweed_lessons.py re-runs the
  search over every string still shipped as text, so a rebuild cannot bring a
  copy back.

MERGED WITH TAJWEED FOUNDATIONS (version 5): Al-Islam's own tajweed pages are
folded into these lessons (Scripts/tajweed_foundations.py: its docstring maps
every Foundations topic to the lessons it went into). After the chapters are
evaluated and before anything is validated, `apply_foundations` renames the
chapters it names, inserts the lessons that exist only on the Al-Islam side,
and applies each lesson's merge, where every Tilawa list item must be placed
exactly once. The merge adds six fields to a lesson, each validated here:
`words` (groups of Arabic words with their reading; the Arabic goes through
`quran_reference` like the drills), `videos`, `images`, `families` (LetterTraits
family ids, checked against ArabicLetterTraits.swift), `doors`, `extras` and
`legend` (a TajweedLegendCategory raw value, checked against TajweedRules.swift).

OUTPUT: xz over {"version": 5, "stages": [...], "ruleCounts": {...},
        "chapters": [...]} in the source's own order (narrationUrl dropped:
        no recordings exist).

RUN:  python3 Scripts/build_tajweed_lessons.py [tilawa-root]
"""

from __future__ import annotations

import collections
import copy
import json
import pathlib
import re
import sys
import unicodedata

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from quran_spans import fold, locate_slice  # noqa: E402
from tilawa_ts import eval_modules, load_softener, xz_compress  # noqa: E402
import tajweed_foundations as foundations  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parent.parent
QURAN_JSON = ROOT.parent / "Quran-Tajweed-Engine" / "sources" / "Quran.json"
OUT = ROOT / "Resources" / "Data" / "Quran" / "TajweedLessons.json.xz"
DEFAULT_TILAWA = ROOT.parent / "Tilawa"
PACK_VERSION = 5
LETTER_TRAITS_SWIFT = ROOT / "iPhone" / "Islam" / "Arabic" / "ArabicLetterTraits.swift"
TAJWEED_RULES_SWIFT = ROOT / "iPhone" / "Quran" / "Tajweed" / "TajweedRules.swift"
ASSETS = ROOT / "Resources" / "Images.xcassets"

# The list fields a Foundations merge may reorder or extend (see tajweed_foundations.py).
MERGE_LIST_FIELDS = ("body", "keyPoints", "letterSets", "mistakes", "examples", "drills", "quiz")
_REF = re.compile(r"@(\d+)")

PROSE_KEYS = ("summary", "focus", "caption", "literal", "technical", "trigger", "action", "hold",
              "gloss", "note", "wrong", "right", "why", "prompt", "explain", "label", "title",
              "subtitle", "blurbEn")
PROSE_LIST_KEYS = ("body", "keyPoints", "choices")

# The Arabic fields that may hold Quran words with no citation: (row list, field), see quran_reference.
# `words` is the Foundations merge's word lists (each group's items).
ARABIC_FIELDS = {"drills": "text", "fragments": "text", "quiz": "arabic", "words": "text"}

# A folded token with no Arabic letter in it (/ -> + = ...) separates snippets; such a string is a
# list of pieces, not one run of Quran words.
_LETTER = re.compile("[ء-يٱ]")

# How quran_reference reads a string that stays text.
TEXT_REASONS = {
    "single": "a single token (not a one-word ayah found once)",
    "ambiguous": "a run found in several ayahs",
    "pieces": "snippets joined by / -> + = ...",
    "joined": "whole ayahs one after another, or an ayah plus other words",
    "none": "not Quran (letters, syllables, invented words, the isti'adhah)",
}


def ayah_counts() -> dict[int, int]:
    quran = json.loads(QURAN_JSON.read_text(encoding="utf-8"))
    return {s["id"]: len(s["ayahs"]) for s in quran}


def ayah_tokens() -> dict[tuple[int, int], list[str]]:
    """This app's Hafs text, one whitespace token list per ayah, in mushaf order."""
    quran = json.loads(QURAN_JSON.read_text(encoding="utf-8"))
    return {(s["id"], a["id"]): a["textArabic"].split() for s in quran for a in s["ayahs"]}


def quran_index(tokens: dict[tuple[int, int], list[str]]):
    """The whole Quran folded for the run search: per ayah, its folded tokens with the original index
    of each (a token that folds to nothing, the ۞ of a rub', is skipped, so a run may start after
    it), and for every folded token the ayah positions it occurs at, in mushaf order."""
    ayahs: dict[tuple[int, int], tuple[list[str], list[int]]] = {}
    starts: dict[str, list[tuple[tuple[int, int], int]]] = collections.defaultdict(list)
    for key, toks in tokens.items():
        folded, positions = [], []
        for index, token in enumerate(toks):
            word = fold(token)
            if word:
                folded.append(word)
                positions.append(index)
        ayahs[key] = (folded, positions)
        for at, word in enumerate(folded):
            starts[word].append((key, at))
    return ayahs, starts


def quran_reference(text: str, index) -> tuple[list[int] | None, str, int]:
    """Where `text` sits in the Quran when that is unambiguous.

    Returns (reference, kind, places): the reference is [surah, ayahNumber, first, last], the
    0-based inclusive token span in this app's text, with kind "whole" (the words are a whole ayah;
    `places` counts the ayahs they are the whole of, the first in mushaf order taken) or "slice"
    (a run of two or more tokens found in exactly one ayah). When the text stays text the reference
    is None and kind is a TEXT_REASONS key ("single", "ambiguous", "pieces", "joined", "none").
    """
    words = [word for word in (fold(token) for token in text.split()) if word]
    if not words:
        return None, "none", 0
    if not all(_LETTER.search(word) for word in words):
        return None, "pieces", 0
    ayahs, starts = index
    n = len(words)
    whole: list[list[int]] = []
    slices: list[list[int]] = []
    for key, at in starts.get(words[0], ()):
        folded, positions = ayahs[key]
        if folded[at:at + n] == words:
            hit = [key[0], key[1], positions[at], positions[at + n - 1]]
            (whole if n == len(folded) else slices).append(hit)
    if n == 1:
        if len(whole) == 1:
            return whole[0], "whole", 1
        return None, "single", len(whole) or len({(h[0], h[1]) for h in slices})
    if whole:
        return whole[0], "whole", len(whole)
    in_ayahs = {(h[0], h[1]) for h in slices}
    if len(in_ayahs) == 1:
        return slices[0], "slice", 1
    if in_ayahs:
        return None, "ambiguous", len(in_ayahs)
    # No run at all: is a whole ayah inside the string (ayahs read one after another, or an ayah
    # after words that are not Quran)?
    for at, word in enumerate(words):
        for key, j in starts.get(word, ()):
            if j:
                continue
            folded = ayahs[key][0]
            if words[at:at + len(folded)] == folded:
                return None, "joined", 1
    return None, "none", 0


def reference_arabic(row: dict, field: str, index, tally: collections.Counter) -> str | None:
    """Replace `row[field]` by `row["ayah"]` when the text is one unambiguous run of Quran words
    (`quran_reference`), else leave it as text. Returns a note when a whole ayah recurs."""
    text = row.get(field)
    if not isinstance(text, str):
        return None
    reference, kind, places = quran_reference(text, index)
    tally[kind] += 1
    if reference is None:
        return None
    del row[field]
    row["ayah"] = reference
    if kind == "whole" and places > 1:
        return f"{text!r} is a whole ayah in {places} places; the first, {reference[0]}:{reference[1]}, taken"
    return None


def chapter_files(tilawa: pathlib.Path) -> tuple[list[pathlib.Path], list[str]]:
    """The chapter modules in the order tajweedLessons.ts assembles them."""
    assembly = (tilawa / "src" / "data" / "tajweedLessons.ts").read_text(encoding="utf-8")
    literal = assembly[assembly.index("export const TAJWEED_CHAPTERS"):]
    literal = literal[:literal.index("];")]
    names = re.findall(r"^\s+(\w+Chapter),\s*$", literal, re.M)
    course = tilawa / "src" / "data" / "tajweed-course"
    by_name = {}
    for path in sorted(course.glob("*.ts")):
        text = path.read_text(encoding="utf-8")
        m = re.search(r"^export const (\w+Chapter):", text, re.M)
        if m:
            by_name[m.group(1)] = path
    missing = [n for n in names if n not in by_name]
    if missing:
        raise SystemExit(f"chapter modules not found: {missing}")
    return [by_name[n] for n in names], names


# ---------------------------------------------------------------------------------------------
# The Tajweed Foundations merge (Scripts/tajweed_foundations.py).

def known_family_ids() -> set[str]:
    """The LetterTraits family ids the app can open, read from its Swift source."""
    return set(re.findall(r'\bid: "(\w+)"', LETTER_TRAITS_SWIFT.read_text(encoding="utf-8")))


def known_legends() -> set[str]:
    """The TajweedLegendCategory cases, read from its Swift source."""
    text = TAJWEED_RULES_SWIFT.read_text(encoding="utf-8")
    start = text.index("enum TajweedLegendCategory")
    end = text.index("enum Section", start)
    return set(re.findall(r"^\s*case (\w+)\s*$", text[start:end], re.M))


def asset_exists(name: str) -> bool:
    return any(ASSETS.rglob(f"{name}.imageset"))


def resolve_merged_list(upstream: list, spec: list, where: str, problems: list[str]) -> list:
    """A merged list in order: "@i" is Tilawa's item i, {"@": i, ...} is item i with those fields
    replaced, anything else is a new item. Every Tilawa item must be placed exactly once."""
    out, used = [], collections.Counter()
    for item in spec:
        ref = None
        if isinstance(item, str):
            match = _REF.fullmatch(item)
            if match:
                ref = int(match.group(1))
        elif isinstance(item, dict) and "@" in item:
            ref = item["@"]
        if ref is None:
            out.append(copy.deepcopy(item))
            continue
        if not isinstance(ref, int) or not 0 <= ref < len(upstream):
            problems.append(f"{where}: @{ref} is not one of the {len(upstream)} Tilawa items")
            continue
        used[ref] += 1
        base = copy.deepcopy(upstream[ref])
        if isinstance(item, dict):
            if isinstance(base, dict):
                base.update({key: copy.deepcopy(value) for key, value in item.items() if key != "@"})
            else:
                problems.append(f"{where}: @{ref} replaces fields on an item that has none")
        out.append(base)
    missing = [i for i in range(len(upstream)) if used[i] == 0]
    twice = sorted(i for i, n in used.items() if n > 1)
    if missing:
        problems.append(f"{where}: Tilawa items {missing} are not placed (every one must be)")
    if twice:
        problems.append(f"{where}: Tilawa items {twice} are placed more than once")
    return out


def normalise_words(groups, where: str, problems: list[str]) -> list[dict]:
    """The merge's (arabic, reading[, note]) tuples as pack rows."""
    out = []
    for g, group in enumerate(groups or []):
        label, items = group.get("label"), group.get("items") or []
        if not isinstance(label, str) or not label or not items:
            problems.append(f"{where}.words[{g}]: a group needs a label and items")
            continue
        rows = []
        for i, item in enumerate(items):
            if isinstance(item, dict) and ("text" in item or "ayah" in item):
                rows.append(item)
            elif isinstance(item, (list, tuple)) and 2 <= len(item) <= 3 and all(isinstance(v, str) and v for v in item):
                row = {"text": item[0], "translit": item[1]}
                if len(item) == 3:
                    row["note"] = item[2]
                rows.append(row)
            else:
                problems.append(f"{where}.words[{g}].items[{i}]: expected (arabic, reading[, note])")
        entry = {"label": label, "items": rows}
        if group.get("note"):
            entry["note"] = group["note"]
        out.append(entry)
    return out


def string_hits(chapters: list[dict], old: str) -> list:
    """Every string of the evaluated chapters holding `old`, with a setter that replaces it in place."""
    hits = []

    def walk(node, setter):
        if isinstance(node, str):
            if old in node:
                hits.append((node, setter))
        elif isinstance(node, dict):
            for key in node:
                walk(node[key], lambda value, n=node, k=key: n.__setitem__(k, value))
        elif isinstance(node, list):
            for index in range(len(node)):
                walk(node[index], lambda value, n=node, i=index: n.__setitem__(i, value))

    walk(chapters, None)
    return hits


def apply_corrections(chapters: list[dict], problems: list[str]) -> None:
    """tajweed_foundations.CORRECTIONS: each `old` must sit in exactly one string of Tilawa's text.
    tajweed_foundations.ORDER_CORRECTIONS: each `old` must occur exactly `count` times, all replaced
    (one drill can recur in several lessons)."""
    for old, new in foundations.CORRECTIONS:
        hits = string_hits(chapters, old)
        if len(hits) != 1 or hits[0][0].count(old) != 1:
            problems.append(f"foundations: correction {old[:60]!r} matches {len(hits)} Tilawa strings (needs exactly one)")
            continue
        text, setter = hits[0]
        setter(text.replace(old, new))
    for old, new, count in foundations.ORDER_CORRECTIONS:
        hits = string_hits(chapters, old)
        found = sum(text.count(old) for text, _ in hits)
        if found != count:
            problems.append(f"foundations: order correction {old[:60]!r} occurs {found} times in Tilawa's text (needs {count})")
            continue
        for text, setter in hits:
            setter(text.replace(old, new))


def apply_foundations(chapters: list[dict], problems: list[str]) -> dict:
    """Fold tajweed_foundations.py into the evaluated chapters, in place."""
    apply_corrections(chapters, problems)
    by_id = {chapter["id"]: chapter for chapter in chapters}
    for cid, edit in foundations.CHAPTERS.items():
        if cid in by_id:
            by_id[cid].update(edit)
        else:
            problems.append(f"foundations: chapter {cid} does not exist")

    for entry in foundations.NEW_LESSONS:
        chapter = by_id.get(entry["chapter"])
        ids = [lesson["id"] for lesson in chapter["lessons"]] if chapter else []
        if entry["after"] not in ids:
            problems.append(f"foundations: new lesson {entry['lesson'].get('id')} goes after "
                            f"{entry['after']}, which is not in chapter {entry['chapter']}")
            continue
        chapter["lessons"].insert(ids.index(entry["after"]) + 1, copy.deepcopy(entry["lesson"]))

    lessons = {lesson["id"]: lesson for chapter in chapters for lesson in chapter["lessons"]}
    for lid, spec in foundations.MERGES.items():
        lesson = lessons.get(lid)
        if lesson is None:
            problems.append(f"foundations: merge target {lid} does not exist")
            continue
        where = f"foundations[{lid}]"
        for key, value in spec.items():
            if key.endswith("+"):
                field = key[:-1]
                current = lesson.get(field) or []
                if not isinstance(current, list) or not isinstance(value, list):
                    problems.append(f"{where}: {key} appends to a list")
                    continue
                lesson[field] = current + copy.deepcopy(value)
            elif key in MERGE_LIST_FIELDS:
                lesson[key] = resolve_merged_list(lesson.get(key) or [], value, f"{where}.{key}", problems)
            elif key == "related":
                # A whole list of lesson ids: it may add and reorder, never drop one of Tilawa's.
                dropped = [r for r in lesson.get("related") or [] if r not in value]
                if dropped:
                    problems.append(f"{where}.related drops Tilawa's {dropped}")
                lesson["related"] = list(value)
            elif key == "table":
                table = lesson.get("table")
                if table is None:
                    if any(isinstance(row, str) for row in value.get("rows", [])):
                        problems.append(f"{where}.table: @ rows on a lesson with no Tilawa table")
                    lesson["table"] = copy.deepcopy(value)
                else:
                    table = copy.deepcopy(table)
                    for tkey, tvalue in value.items():
                        table[tkey] = (resolve_merged_list(table.get("rows") or [], tvalue, f"{where}.table.rows", problems)
                                       if tkey == "rows" else copy.deepcopy(tvalue))
                    lesson["table"] = table
            else:
                lesson[key] = copy.deepcopy(value)
    for lesson in lessons.values():
        if "words" in lesson:
            lesson["words"] = normalise_words(lesson["words"], f"foundations[{lesson['id']}]", problems)
    return {"merged": len(foundations.MERGES), "new": len(foundations.NEW_LESSONS)}


def check_foundations_fields(lesson: dict, problems: list[str], families: set[str], legends: set[str]) -> None:
    """The Al-Islam fields of one lesson, against what the app can render."""
    lid = lesson.get("id")
    for video in lesson.get("videos") or []:
        if not video.get("title") or not str(video.get("url", "")).startswith("https://www.youtube.com/"):
            problems.append(f"lesson {lid}: video {video!r} needs a title and a youtube.com url")
    for image in lesson.get("images") or []:
        name = image.get("name")
        if name not in foundations.IMAGES or not asset_exists(name):
            problems.append(f"lesson {lid}: image {name!r} is not in the asset catalog")
    for family in lesson.get("families") or []:
        if family not in families:
            problems.append(f"lesson {lid}: family {family!r} is not a LetterTraits family id")
    for door in lesson.get("doors") or []:
        if door not in foundations.DOORS:
            problems.append(f"lesson {lid}: door {door!r} is not one the app opens")
    for extra in lesson.get("extras") or []:
        if extra not in foundations.EXTRAS:
            problems.append(f"lesson {lid}: extra {extra!r} is not one the app draws")
    legend = lesson.get("legend")
    if legend is not None and legend not in legends:
        problems.append(f"lesson {lid}: legend {legend!r} is not a TajweedLegendCategory case")
    if not isinstance(lesson.get("minutes"), int) or lesson["minutes"] <= 0:
        problems.append(f"lesson {lid}: minutes must be a positive whole number")


def soften_tree(node, soften):
    """Re-punctuate every Tilawa-authored prose field, leaving Arabic and ayah text alone."""
    if isinstance(node, dict):
        out = {}
        for key, value in node.items():
            if key in PROSE_KEYS and isinstance(value, str):
                out[key] = soften(value)
            elif key in PROSE_LIST_KEYS and isinstance(value, list):
                out[key] = [soften(v) if isinstance(v, str) else v for v in value]
            elif key == "rows" and isinstance(value, list):
                out[key] = [[soften(c) if isinstance(c, str) else c for c in row] for row in value]
            elif key == "columns" and isinstance(value, list):
                out[key] = [soften(c) if isinstance(c, str) else c for c in value]
            else:
                out[key] = soften_tree(value, soften)
        return out
    if isinstance(node, list):
        return [soften_tree(v, soften) for v in node]
    return node


_ASCII_LETTER = re.compile(r"[A-Za-z]")


# A tatweel standing for a letter: not after a letter or a mark (the mushaf's own إِبۡرَٰهِـۧمَ and
# يَٰٓـَٔادَمُ carry marks on a tatweel inside a word), carrying marks, and with no letter after them
# (an ending written on a tatweel, ـُونَ or ـَانِ, is a suffix, and stays one).
_LONE_TATWEEL = re.compile("(?<![\u0621-\u064A\u0671-\u06D3\u064B-\u065F\u0670\u06D6-\u06ED])"
                           "\u0640(?=[\u064B-\u065F\u0670\u06D6-\u06ED]+(?![\u0621-\u064A\u0671-\u06D3\u0640]))")


def carry_marks(node):
    """An Arabic mark shown on its own ("a sukoon (ۡ) printed on a letter", "the slanted forms ٗ ٞ
    ٖ", Tilawa's ـٌ = ـُ + نْ) sits on a baa (بۡ, بٌ = بُ + نْ), the carrier the app's own letter
    pages use. A bare mark floats over whatever precedes it, and one on a tatweel reads as a dash
    with a speck on it: Abu, 2026-12-07, "the sukoon isnt very clear". Inside English prose a bare
    mark gets the baa; in every string a tatweel carrying a mark and nothing else becomes one.
    Arabic-only text keeps its bare marks: a sakta sign standing between two words the way the
    mushaf writes it is left as written."""
    if isinstance(node, dict):
        return {key: carry_marks(value) for key, value in node.items()}
    if isinstance(node, list):
        return [carry_marks(value) for value in node]
    if not isinstance(node, str):
        return node
    if _ASCII_LETTER.search(node):
        out = []
        for index, char in enumerate(node):
            if unicodedata.category(char) == "Mn":
                before = node[index - 1] if index else " "
                if before.isspace() or (before.isascii() and not before.isalnum()):
                    out.append("\u0628")
            out.append(char)
        node = "".join(out)
    return _LONE_TATWEEL.sub("\u0628", node)


def ltr_prose(node):
    """English that opens with an Arabic word ("تام and كافٍ: stop, then start from the next word")
    takes its paragraph direction from that first letter and is laid out right to left, full stop
    first. A left-to-right mark at the front sets the direction back to the English one (Tilawa's
    app does the same with a writing-direction style). Arabic-only strings are left alone."""
    if isinstance(node, dict):
        return {key: ltr_prose(value) for key, value in node.items()}
    if isinstance(node, list):
        return [ltr_prose(value) for value in node]
    if isinstance(node, str) and _ASCII_LETTER.search(node) and not node.startswith("\u200e"):
        for char in node:
            if char.isascii() and char.isalpha():
                return node
            if unicodedata.bidirectional(char) in ("R", "AL"):
                return "\u200e" + node
    return node


# Arabic letters, marks and the tatweel: what a list item inside English prose is made of.
_ARABIC = "؀-ۿݐ-ݿࢠ-ࣿﭐ-﷿ﹰ-﻿"
# An Arabic item, a comma, and the next Arabic item ("the س, ت, م and ي"), with no mark set yet.
_ARABIC_COMMA = re.compile(rf"(?<=[{_ARABIC}]),(?!‎)(?= ?[{_ARABIC}])")
# Two or more Arabic tokens in a row, one space apart ("ق ط ب ج د", "(س ل م)").
_ARABIC_GROUP = re.compile(rf"(?<![^\s(‎])[{_ARABIC}]+(?: [{_ARABIC}]+)+(?![^\s).,;:!?‎])")


def ordered_lists(node):
    """Arabic items listed inside English read in the order they are written (Abu, 2026-11-29: the
    lesson's "the س, ت, م and ي are not" showed its letters out of order). A comma between two Arabic
    items is laid out right to left with them, so "س, ت, م and ي" showed as "م ,ت ,س and ي", and a
    run of single letters one space apart ("ق ط ب ج د") ran right to left inside the left-to-right
    sentence. A left-to-right mark after each such comma, and after each letter of such a run, keeps
    every item in its written place. A run counts only when every token in it is one letter (its marks
    and a tatweel aside), so an Arabic phrase of several words is never split. Arabic-only strings
    (drills, ayah text) are left alone."""
    if isinstance(node, dict):
        return {key: ordered_lists(value) for key, value in node.items()}
    if isinstance(node, list):
        return [ordered_lists(value) for value in node]
    if not (isinstance(node, str) and _ASCII_LETTER.search(node)):
        return node
    text = _ARABIC_COMMA.sub(",‎", node)

    def one_letter(token: str) -> bool:
        return sum(1 for char in token if unicodedata.category(char) != "Mn") == 1

    def mark(match: re.Match) -> str:
        tokens = match.group(0).split(" ")
        if not all(one_letter(token) for token in tokens):
            return match.group(0)
        return " ".join(token + "‎" for token in tokens)

    return _ARABIC_GROUP.sub(mark, text)


def dashes_left(node, path="") -> list[str]:
    found = []
    if isinstance(node, dict):
        for key, value in node.items():
            found += dashes_left(value, f"{path}.{key}")
    elif isinstance(node, list):
        for i, value in enumerate(node):
            found += dashes_left(value, f"{path}[{i}]")
    elif isinstance(node, str):
        # Every string, Arabic ones included, and a digit either side too ("18:1 - the denial" got
        # through when only letters were checked). The house rule: no em dash, and no spaced hyphen
        # standing in for one.
        if "\u2014" in node or _SPACED_HYPHEN.search(node):
            found.append(f"{path}: {node[:70]}")
    return found


# A hyphen with a space either side, between words, numbers or brackets: an em dash in disguise.
_SPACED_HYPHEN = re.compile(r"(?<=[A-Za-z0-9)\u0600-\u06FF]) - (?=[A-Za-z0-9(\u0600-\u06FF])")

# A table cell that leads with an ayah reference and a spaced hyphen ("18:1 - the denial of
# crookedness runs into the word straight") reads as the explanation with the reference after it.
_REF_LEAD = re.compile(r"^(\d+:\d+) - (.+)$", re.S)


def ref_last(node):
    """Tilawa's "18:1 - text" table cells as "text (18:1)" (the house rule has no spaced hyphens)."""
    if isinstance(node, dict):
        out = {key: ref_last(value) for key, value in node.items()}
        if isinstance(out.get("rows"), list):
            out["rows"] = [[_REF_LEAD.sub(r"\2 (\1)", cell) if isinstance(cell, str) else cell for cell in row]
                           if isinstance(row, list) else row for row in out["rows"]]
        return out
    if isinstance(node, list):
        return [ref_last(value) for value in node]
    return node


def main() -> None:
    tilawa = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT_TILAWA
    if not (tilawa / "src" / "data" / "tajweedLessons.ts").exists():
        raise SystemExit(f"source not found under {tilawa}")

    soften = load_softener()
    counts = ayah_counts()
    tokens = ayah_tokens()
    index = quran_index(tokens)
    files, names = chapter_files(tilawa)
    assembly = tilawa / "src" / "data" / "tajweedLessons.ts"
    rule_counts_file = tilawa / "src" / "data" / "tajweed-course" / "ruleCounts.ts"
    modules = files + [rule_counts_file, assembly]
    evaluated = eval_modules(modules, names + ["STAGE_ORDER", "STAGE_META", "RULE_CORPUS_COUNTS"])
    chapters = [evaluated[n] for n in names]
    stage_order = evaluated["STAGE_ORDER"]
    stage_meta = evaluated["STAGE_META"]
    rule_counts = evaluated["RULE_CORPUS_COUNTS"] or {}

    problems: list[str] = []
    notes: list[str] = []
    # Al-Islam's Tajweed Foundations, folded in before anything is checked, so its additions pass
    # through exactly the validation, span location and Quran-reference pass Tilawa's content does.
    merge = apply_foundations(chapters, problems)
    family_ids, legend_ids = known_family_ids(), known_legends()
    seen_ids: set[str] = set()
    lessons = examples = drills = fragments = quizzes = words = 0
    # Per Arabic field, how quran_reference read each string ("whole", "slice", or why it stays text).
    tally = {name: collections.Counter() for name in ARABIC_FIELDS}
    all_ids = {l["id"] for c in chapters for l in c.get("lessons", [])}

    for chapter in chapters:
        if chapter.get("stage") not in stage_order:
            problems.append(f"chapter {chapter.get('id')}: unknown stage {chapter.get('stage')}")
        for lesson in chapter.get("lessons", []):
            lessons += 1
            lid = lesson.get("id", "")
            if not lid or not lesson.get("titleEn") or not lesson.get("body"):
                problems.append(f"lesson {lid or '<missing id>'}: missing id/title/body")
            if lid in seen_ids:
                problems.append(f"duplicate lesson id {lid}")
            seen_ids.add(lid)
            lesson.pop("narrationUrl", None)
            for example in lesson.get("examples", []):
                examples += 1
                surah, ayah = example.get("surahId"), example.get("ayahNumber")
                if surah not in counts or not 1 <= (ayah or 0) <= counts[surah]:
                    problems.append(f"lesson {lid}: bad example {surah}:{ayah}")
                    continue
                # The words to listen at: located in the app's own text, stored as a span, never
                # as a copy of the words.
                word = (example.pop("word", None) or "").strip()
                if word:
                    span = locate_slice(word.split(), tokens[(surah, ayah)])
                    if span is None:
                        problems.append(f"lesson {lid}: example words {word!r} are not in {surah}:{ayah}")
                    else:
                        example["wordSpan"] = [span[0], span[1]]
            # The uncited Arabic of drills, rule-card fragments and quiz lines: a string that is one
            # unambiguous run of Quran words becomes a reference into the app's text.
            for drill in lesson.get("drills") or []:
                drills += 1
                if note := reference_arabic(drill, "text", index, tally["drills"]):
                    notes.append(f"lesson {lid} drill: {note}")
            for fragment in (lesson.get("ruleCard") or {}).get("fragments") or []:
                fragments += 1
                if note := reference_arabic(fragment, "text", index, tally["fragments"]):
                    notes.append(f"lesson {lid} fragment: {note}")
            for question in lesson.get("quiz") or []:
                quizzes += 1
                choices = question.get("choices") or []
                if not 0 <= int(question.get("answer", -1)) < len(choices):
                    problems.append(f"lesson {lid}: quiz answer out of range")
                if note := reference_arabic(question, "arabic", index, tally["quiz"]):
                    notes.append(f"lesson {lid} quiz: {note}")
            for related in lesson.get("related") or []:
                if related not in all_ids:
                    problems.append(f"lesson {lid}: related {related} does not exist")
            # The Foundations fields: word lists go through the same Quran-reference pass as the
            # drills; the rest are checked against what the app can render.
            for group in lesson.get("words") or []:
                for item in group.get("items") or []:
                    words += 1
                    if note := reference_arabic(item, "text", index, tally["words"]):
                        notes.append(f"lesson {lid} words: {note}")
            check_foundations_fields(lesson, problems, family_ids, legend_ids)

    softened = ordered_lists(ltr_prose(ref_last(carry_marks(soften_tree(chapters, soften)))))
    stages = [{"id": s, "titleEn": soften(stage_meta[s]["titleEn"]), "titleAr": stage_meta[s]["titleAr"],
               "blurb": soften(stage_meta[s]["blurbEn"])} for s in stage_order]
    problems += dashes_left(softened, "chapters") + dashes_left(stages, "stages")

    if problems:
        print(f"FAILED: {len(problems)} problem(s)", file=sys.stderr)
        for line in problems[:40]:
            print(f"  {line}", file=sys.stderr)
        raise SystemExit(1)

    pack = {"version": PACK_VERSION, "stages": stages, "ruleCounts": rule_counts, "chapters": softened}
    body = json.dumps(pack, ensure_ascii=False, separators=(",", ":"), sort_keys=True).encode("utf-8")
    blob = xz_compress(body)
    OUT.write_bytes(blob)

    print(f"{len(chapters)} chapters, {lessons} lessons, {examples} examples, {drills} drills, "
          f"{fragments} fragments, {quizzes} quiz questions, {words} words")
    print(f"  Tajweed Foundations: {merge['merged']} lessons merged, {merge['new']} added")
    for name, counter in tally.items():
        refs = counter["whole"] + counter["slice"]
        kept = sum(count for kind, count in counter.items() if kind not in ("whole", "slice"))
        reasons = ", ".join(f"{count} {kind}" for kind, count in sorted(counter.items()) if kind in TEXT_REASONS)
        print(f"  {name}: {refs} as ayah references ({counter['whole']} whole ayahs, {counter['slice']} slices), "
              f"{kept} kept as text ({reasons})")
    for note in notes:
        print(f"  note: {note}")
    print(f"{OUT.name}: {len(body):,} raw -> {len(blob):,} xz")


if __name__ == "__main__":
    main()
