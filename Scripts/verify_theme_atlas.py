#!/usr/bin/env python3
"""Check the authored themes of the Theme Atlas (Scripts/theme_atlas/*.json) against the packs.

    verify_theme_atlas.py [--alone] [file.json ...]      (default: every file in Scripts/theme_atlas)

`--alone` checks the named files without reading the others (for a file still being written beside
other unfinished ones; the aliases are then compared within those files only).

A theme is one subject people ask about: the ways it is asked for (`aliases`) and its key evidence
in labelled groups (`facets`). The checks:

    every id is lower-case words joined by hyphens, and used once;
    a title, a scope (a few words on what the theme covers, 120 characters at most), 4 to 20
    aliases of at most 7 words each, none of them twice in one theme;
    2 to 7 facets, each with a label and 1 to 7 passages; 6 to 28 passages in all, none twice in one
    section (two sections may rest on one passage, since each can be shown alone);
    every passage exists in the packs under exactly that reference;
    no narration graded weak (the app's grade data) is key evidence;
    an alias means the same words in at most one theme (two themes answering to one alias is an
    error unless both list it under "shared");
    `related` names existing ids;
    names.txt (what a plain name means when it is all a question asks) names existing ids, each name once;
    `at` (optional) maps a long passage to the words its window starts at, when the point of the
    passage lies past the 500 characters the on-device model is handed: the words must be in the
    passage as the packs hold it, and not at its opening;
    no long dash anywhere.

Prints one line per problem. Exit 1 when anything is wrong.
"""

import json
import re
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import askai_atlas  # noqa: E402
import askai_packs as packs  # noqa: E402

DIR = Path(__file__).resolve().parent / "theme_atlas"
WEAK = re.compile(r"da'?if|daif|mawdu|munkar|weak|fabricat|batil|shadh|no basis|rejected", re.IGNORECASE)
ID = re.compile(r"[a-z0-9]+(-[a-z0-9]+)*")


def is_weak(narration) -> bool:
    if narration.slug in ("bukhari", "muslim") or not narration.grade:
        return False
    entries = narration.grade.split("\x1e")
    verdict = next((e for e in entries if e.startswith("Al-Albani")), entries[0]).partition("\x1f")[2]
    return bool(WEAK.search(verdict))


def check(paths, all_paths) -> tuple[list[str], int]:
    library = packs.Library()
    words = packs.Words()
    problems = []
    every = {}
    for path in all_paths:
        try:
            for theme in json.loads(Path(path).read_text(encoding="utf-8")):
                every.setdefault(theme.get("id"), (path, theme))
        except (json.JSONDecodeError, TypeError, AttributeError) as error:
            problems.append(f"{Path(path).name}: not a JSON list of themes ({error})")
    alias_owners = defaultdict(list)
    for key, (path, theme) in every.items():
        for alias in [theme.get("title", "")] + list(theme.get("aliases", [])):
            stems = tuple(sorted(set(words.stems(alias, words.question_words))))
            if stems:
                alias_owners[stems].append((key, alias))
    count = 0
    for path in paths:
        try:
            themes = json.loads(Path(path).read_text(encoding="utf-8"))
        except json.JSONDecodeError:
            continue
        for theme in themes:
            count += 1
            key = theme.get("id") or "?"

            def bad(message):
                problems.append(f"{Path(path).name} {key}: {message}")

            if not ID.fullmatch(key):
                bad("the id is not lower-case words joined by hyphens")
            if every.get(key, (path,))[0] != path:
                bad(f"the id is also used in {Path(every[key][0]).name}")
            if "\u2014" in json.dumps(theme, ensure_ascii=False):
                bad("a long dash")
            if not (theme.get("title") or "").strip():
                bad("no title")
            # A few words on what the theme covers: the model reads it beside the title when it
            # files a question (AskAIThemeResolver), and the resolver reads it as the label's context.
            scope = theme.get("scope") or ""
            if not scope.strip():
                bad("no scope (a few words on what the theme covers)")
            elif len(scope) > 120:
                bad(f"the scope is {len(scope)} characters (120 at most)")
            elif scope != scope.strip() or scope.endswith(".") or "\n" in scope:
                bad("the scope has stray space, a line break or a full stop at its end")
            aliases = theme.get("aliases", [])
            # Many: the everyday ways people ask (situations, feelings, plain words for a term) are
            # what a reworded question is found by.
            if not 4 <= len(aliases) <= 40:
                bad(f"{len(aliases)} aliases (4 to 40)")
            seen_alias = set()
            for alias in aliases:
                if len(alias.split()) > 7:
                    bad(f"alias {alias!r} is longer than 7 words")
                stems = tuple(sorted(set(words.stems(alias, words.question_words))))
                if not stems:
                    bad(f"alias {alias!r} has no searchable word")
                elif stems in seen_alias:
                    bad(f"alias {alias!r} repeats another alias of this theme")
                seen_alias.add(stems)
                others = {owner for owner, _ in alias_owners.get(stems, []) if owner != key}
                shared = set(theme.get("shared", []))
                if others and alias not in shared:
                    bad(f"alias {alias!r} is also an alias or the title of {', '.join(sorted(others))}")
            facets = theme.get("facets", [])
            if not 2 <= len(facets) <= 7:
                bad(f"{len(facets)} facets (2 to 7)")
            seen = set()
            for facet in facets:
                label = (facet.get("label") or "").strip()
                if not label:
                    bad("a facet with no label")
                keys = facet.get("key", [])
                if not 1 <= len(keys) <= 7:
                    bad(f"facet {label!r} has {len(keys)} passages (1 to 7)")
                for reference in keys:
                    found = library.passage(reference)
                    if found is None:
                        bad(f"{reference!r} is not in the packs")
                        continue
                    if keys.count(reference) > 1:
                        bad(f"{reference!r} is listed twice in {label!r}")
                    seen.add(reference)
                    if found[0] == "hadith" and is_weak(found[1]):
                        bad(f"{reference!r} is graded weak")
            if not 6 <= len(seen) <= 28:
                bad(f"{len(seen)} passages in all (6 to 28)")
            # `at`: the words a long passage's window starts at. They must be the passage's own, as
            # the app holds it: a narration's narrator line, then its text. Words in the narrator
            # line are fine (it often tells the story the saying answers); words that open the
            # whole thing are not a hint, and words that straddle the two parts are fragile.
            for reference, start in (theme.get("at") or {}).items():
                found = library.passage(reference)
                if reference not in seen or found is None:
                    bad(f"at: {reference!r} is not a passage of this theme")
                    continue
                narrator = found[1].narrator.strip().lower() if found[0] == "hadith" else ""
                body = str(found[2]).strip().lower()
                hinted = start.lower()
                if not start.strip() or start != start.strip():
                    bad(f"at: {reference!r} has no words, or stray space")
                elif hinted not in body and hinted not in narrator:
                    bad(f"at: {reference!r} does not hold the words {start!r}")
                elif (narrator or body).startswith(hinted):
                    bad(f"at: {reference!r} already opens with {start!r}")
            for other in theme.get("related", []):
                if other not in every:
                    bad(f"related {other!r} is not a theme")
    return problems, count


def main(argv):
    alone = "--alone" in argv
    argv = [a for a in argv if a != "--alone"]
    all_paths = sorted(str(p) for p in DIR.glob("*.json"))
    paths = argv or all_paths
    problems, count = check(paths, paths if alone else sorted(set(all_paths) | set(paths)))
    if not alone:
        names, wrong = askai_atlas.plain_names()
        ids = {theme["id"] for path in all_paths for theme in json.loads(Path(path).read_text(encoding="utf-8"))}
        problems += wrong + [f"names.txt: no theme {key!r}" for key in sorted(set(names.values()) - ids)]
    for line in problems:
        print(line)
    print(f"{count} themes, {len(problems)} problems")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
