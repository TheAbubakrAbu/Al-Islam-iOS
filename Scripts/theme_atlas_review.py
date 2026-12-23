#!/usr/bin/env python3
"""A hand-written theme on one screen, with the text of every passage it lists, for checking it.

    theme_atlas_review.py <theme id> [<theme id> ...]     the themes named
    theme_atlas_review.py --file family.json              every theme of one file, ids only
    theme_atlas_review.py --full <theme id>               passages unclipped
    theme_atlas_review.py --long [file.json ...]          every passage longer than the model's window
    theme_atlas_review.py --window "<reference>" "<words>"   what the model reads when its window
                                                          starts at those words
    theme_atlas_review.py --windows <hints.json>          the same for a whole file of them:
                                                          {"hints": {"<theme id>": {"<reference>": "<words>"}}}
    theme_atlas_review.py --sheet <out.md> <theme id> ... the themes named as a page to read through:
                                                          each facet with the opening of every passage

Each passage is printed under its facet with its reference, its grade (every grader's verdict when
they differ) and its text without the narrator's lead-in (the first 900 characters; `--full` or
`Scripts/qa/askai/find.py show "<reference>"` for the rest).

The on-device model is handed 500 characters of a passage (a narration's narrator line included).
`--long` prints, for each longer passage, what the model reads (`READS`) and what it does not
(`LOST`). When the point the facet names lies in the lost part, give the theme an `at` entry: the
passage's reference and the words the window should start at ("at": {"Sahih Muslim 49a": "He who
amongst you sees"}); `--long` then shows the window from there, and Scripts/verify_theme_atlas.py
checks that the words are the passage's own. The window starts exactly at those words, so choose
the start of a sentence that names who is speaking. The words may sit in the narrator line (it
often tells the story the saying answers) or open the narration's own text (the window then drops
only the narrator line, which the source's label carries). `clip` and `clip_from` here are the
app's `AskAISource.clip(_:to:)` and `clip(_:to:startingAt:)`.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import askai_packs as packs  # noqa: E402

AUTHORED_DIR = Path(__file__).resolve().parent / "theme_atlas"
SOUND = {"bukhari": "Sahih al-Bukhari (sound)", "muslim": "Sahih Muslim (sound)"}


def themes_of(path: Path) -> list[dict]:
    data = json.loads(path.read_text(encoding="utf-8"))
    return data["themes"] if isinstance(data, dict) else data


def grades(narration) -> str:
    if narration.slug in SOUND:
        return SOUND[narration.slug]
    if not narration.grade:
        return "NO GRADE in the pack"
    verdicts = []
    for entry in narration.grade.split("\x1e"):
        name, _, verdict = entry.partition("\x1f")
        verdicts.append(f"{name}: {verdict}")
    return "; ".join(verdicts)


WINDOW = 500


def clip(text: str, limit: int) -> str:
    """Cut at a sentence end in the last two fifths of the window, else at a word (the app's rule)."""
    trimmed = text.strip()
    if len(trimmed) <= limit:
        return trimmed
    head = trimmed[:limit]
    floor = limit * 3 // 5
    end = max(head.rfind("."), head.rfind("!"), head.rfind("?"))
    if end >= floor:
        after = head[end + 1] if end + 1 < len(head) else ""
        if after in ("", " ", "\n", "\u201d", '"'):
            cut = end + 2 if after in ("\u201d", '"') else end + 1
            return head[:cut].strip(" ")
    space = head.rfind(" ")
    if space > limit * 2 // 3:
        return head[:space] + "\u2026"
    return head + "\u2026"


def clip_from(text: str, limit: int, words: str):
    """The window started exactly at `words` (the app's rule: it never backs up to an earlier
    sentence); None when the words are not in the text, open it, or the text fits the window."""
    trimmed = text.strip()
    at = trimmed.lower().find(words.lower()) if words else -1
    if len(trimmed) <= limit or at <= 0:
        return None
    return "\u2026 " + clip(trimmed[at:], max(80, limit - 2))


def hint_fault(found, words: str):
    """Why `words` cannot be a window hint for this passage, or None. The verifier's rule: they
    are in the narrator line or in the passage's own text (not straddling the two), and they do
    not open what the app shows."""
    kind, item, text = found
    narrator = item.narrator.strip().lower() if kind == "hadith" else ""
    body = str(text).strip().lower()
    if words.lower() not in body and words.lower() not in narrator:
        return "the words are not in the passage (or straddle its narrator line and its text)"
    if (narrator or body).startswith(words.lower()):
        return "the words open the passage: that is where the window starts anyway"
    return None


def prompt_text(found) -> str:
    """A passage as the app hands it over: a narration with its narrator line before it."""
    kind, item, text = found
    text = str(text).strip()
    if kind == "hadith" and item.narrator.strip():
        return f"{item.narrator.strip()} {text}"
    return text


def long_passages(library, paths):
    count = hinted = 0
    for path in paths:
        for theme in themes_of(path):
            at = theme.get("at") or {}
            for facet in theme["facets"]:
                for reference in facet["key"]:
                    found = library.passage(reference)
                    if found is None:
                        continue
                    text = prompt_text(found)
                    if len(text) <= WINDOW:
                        continue
                    count += 1
                    print(f"\n===== {theme['id']} | {theme['title']}\n  FACET: {facet['label']}\n  {reference}   "
                          f"[{len(text):,} characters]")
                    words = at.get(reference)
                    window = clip_from(text, WINDOW, words) if words else None
                    if words and window is None:
                        print(f"  AT: {words!r} IS NOT IN THE TEXT AS THE APP HOLDS IT")
                    if window is not None:
                        hinted += 1
                        print(f"  AT: {words!r}\n  READS: {window}")
                    else:
                        read = clip(text, WINDOW)
                        kept = len(read.rstrip("\u2026"))
                        print(f"  READS: {read}\n  LOST: {text[kept:kept + 1500].strip()}")
    print(f"\n{count} passages longer than {WINDOW} characters, {hinted} with a window of their own")


def sheet(library, wanted, out: Path):
    """A page a person can read through: per theme its scope, the words people ask it by, and under
    each facet every passage with its grade and the words the model starts reading at."""
    everything = {}
    for path in sorted(AUTHORED_DIR.glob("*.json")):
        for theme in themes_of(path):
            everything[theme["id"]] = theme
    lines = []
    for number, name in enumerate(wanted, start=1):
        theme = everything.get(name)
        if theme is None:
            print(f"no theme with the id {name!r}")
            continue
        at = theme.get("at") or {}
        lines += [f"## {number}. {theme['title']}", "", f"Covers: {theme.get('scope', '')}.", "",
                  "Asked as: " + ", ".join(theme.get("aliases", [])) + ".", ""]
        for facet in theme["facets"]:
            lines += [f"**{facet['label']}**", ""]
            for reference in facet["key"]:
                found = library.passage(reference)
                if found is None:
                    lines.append(f"- {reference}: NOT IN THE PACKS")
                    continue
                words = at.get(reference)
                window = clip_from(prompt_text(found), 260, words) if words else None
                text = " ".join((window or clip(str(found[2]).strip(), 260)).split())
                # The page is written without long dashes: a passage is cut before one.
                if "\u2014" in text:
                    text = text.split("\u2014")[0].rstrip() + "\u2026"
                grade = ""
                if found[0] == "hadith" and found[1].slug not in SOUND:
                    grade = " (" + grades(found[1]) + ")"
                lines.append(f"- {reference}{grade}: \u201C{text}\u201D")
            lines.append("")
    out.write_text("\n".join(lines), encoding="utf-8")
    print(f"wrote {out} ({len(wanted)} themes)")


def main(argv):
    if argv and argv[0] == "--sheet":
        sheet(packs.Library(), argv[2:], Path(argv[1]))
        return 0
    if argv and argv[0] == "--long":
        paths = [AUTHORED_DIR / name for name in argv[1:]] or sorted(AUTHORED_DIR.glob("*.json"))
        long_passages(packs.Library(), paths)
        return 0
    if argv and argv[0] == "--windows":
        library = packs.Library()
        hints = json.loads(Path(argv[1]).read_text(encoding="utf-8")).get("hints", {})
        bad = 0
        for theme, entries in hints.items():
            for reference, words in entries.items():
                found = library.passage(reference)
                if found is None:
                    bad += 1
                    print(f"\n{theme} | {reference}\n  NOT IN THE PACKS")
                    continue
                window = clip_from(prompt_text(found), WINDOW, words)
                fault = hint_fault(found, words)
                if window is None or fault:
                    bad += 1
                    print(f"\n{theme} | {reference}\n  NO WINDOW for {words!r}: "
                          f"{fault or f'the passage fits the window ({WINDOW} characters) as it is'}")
                else:
                    print(f"\n{theme} | {reference}\n  AT: {words!r}\n  READS: {window}")
        print(f"\n{sum(len(e) for e in hints.values())} windows, {bad} that do not work")
        return 1 if bad else 0
    if argv and argv[0] == "--window":
        found = packs.Library().passage(argv[1])
        if found is None:
            print(f"{argv[1]!r} is not in the packs")
            return 1
        text = prompt_text(found)
        window = clip_from(text, WINDOW, argv[2])
        print(window if window is not None else f"NO WINDOW: the words are not in the text, open it, or the text fits "
              f"({len(text)} characters). The app reads: {clip(text, WINDOW)}")
        return 0
    full = "--full" in argv
    argv = [a for a in argv if a != "--full"]
    if not argv:
        print(__doc__)
        return 0
    if argv[0] == "--file":
        for theme in themes_of(AUTHORED_DIR / argv[1]):
            print(f"{theme['id']:34} {theme['title']}")
        return 0
    library = packs.Library()
    everything = {}
    for path in sorted(AUTHORED_DIR.glob("*.json")):
        for theme in themes_of(path):
            everything[theme["id"]] = (path.name, theme)
    for wanted in argv:
        if wanted not in everything:
            print(f"no theme with the id {wanted!r}")
            continue
        name, theme = everything[wanted]
        print(f"\n===== {theme['id']}  ({name})\nTITLE    {theme['title']}")
        if theme.get("scope"):
            print(f"SCOPE    {theme['scope']}")
        print("ALIASES  " + " | ".join(theme.get("aliases", [])))
        if theme.get("related"):
            print("RELATED  " + ", ".join(theme["related"]))
        if theme.get("note"):
            print(f"NOTE     {theme['note']}")
        for facet in theme["facets"]:
            print(f"\n  FACET: {facet['label']}")
            for reference in facet["key"]:
                found = library.passage(reference)
                if found is None:
                    print(f"    {reference}: NOT IN THE PACKS")
                    continue
                kind, item, text = found
                text = " ".join(str(text).split())
                shown = text if full or len(text) <= 900 else text[:900] + f" ... [{len(text):,} characters in all]"
                if kind == "verse":
                    print(f"    {reference}\n        {shown}")
                else:
                    print(f"    {reference}   [{grades(item)}]\n        {shown}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
