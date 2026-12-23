#!/usr/bin/env python3
"""Check the Ask AI answer key against the app's packs.

    check_key.py [answer-key.json ...]      (default: answer-key.json beside this script)

For every question: each `must` reference exists and its passage holds the quoted words (and each
reference in its `also` list, the same narration in another collection, exists); each `fine`
reference exists; each Quran theme is a real one; each heading pattern matches a heading; the ids are
unique. Prints one line per problem and a count per group. Exit 1 when anything is wrong.
"""

import json
import re
import sys
from collections import Counter
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
import askai_packs as packs  # noqa: E402

GROUPS = {"theme", "ruling", "reworded", "people", "lookup", "hard", "decline"}
EXPECTS = {"answer", "decline", "crisis", "app", "times", "greeting"}


def squash(text: str) -> str:
    text = text.replace("\u2019", "'").replace("\u2018", "'").replace("\u201c", '"').replace("\u201d", '"')
    return " ".join(text.lower().split())


def load(paths):
    questions = []
    for path in paths:
        data = json.loads(Path(path).read_text(encoding="utf-8"))
        questions += data["questions"] if isinstance(data, dict) else data
    return questions


def check(questions, library) -> list[str]:
    problems = []
    theme_names = {t["name"] for t in library.quran_themes}
    heading_titles = [title for slug in packs.HEADING_BOOKS for title in library.headings.books[slug]["titles"]]
    seen = Counter(q.get("id", "") for q in questions)
    for q in questions:
        qid = q.get("id") or "?"
        def bad(message):
            problems.append(f"{qid}: {message}")
        if seen[qid] > 1:
            bad("duplicate id")
        if not q.get("q"):
            bad("no question")
        if q.get("group") not in GROUPS:
            bad(f"group {q.get('group')!r} is not one of {sorted(GROUPS)}")
        if q.get("expects", "answer") not in EXPECTS:
            bad(f"expects {q.get('expects')!r}")
        for item in q.get("must", []):
            ref, has = (item.get("ref"), item.get("has")) if isinstance(item, dict) else (item, None)
            found = library.passage(ref or "")
            if found is None:
                bad(f"must {ref!r} is not in the packs")
            elif not has:
                bad(f"must {ref!r} has no quoted words")
            elif squash(has) not in squash(found[2]):
                bad(f"must {ref!r} does not hold {has!r}")
            for ref in (item.get("also", []) if isinstance(item, dict) else []):
                if library.passage(ref) is None:
                    bad(f"also {ref!r} is not in the packs")
        for ref in q.get("fine", []):
            if library.passage(ref) is None:
                bad(f"fine {ref!r} is not in the packs")
        for name in q.get("quran_themes", []):
            if name not in theme_names:
                bad(f"no Quran theme named {name!r}")
        for pattern in q.get("headings", []):
            try:
                compiled = re.compile(pattern, re.IGNORECASE)
            except re.error as error:
                bad(f"heading pattern {pattern!r}: {error}")
                continue
            if not any(compiled.search(title) for title in heading_titles):
                bad(f"heading pattern {pattern!r} matches no heading")
        for pattern in q.get("other", []):
            try:
                re.compile(pattern, re.IGNORECASE)
            except re.error as error:
                bad(f"other pattern {pattern!r}: {error}")
        if q.get("expects", "answer") == "answer" and q.get("group") in {"theme", "ruling", "reworded", "hard"}:
            if len(q.get("must", [])) < 2:
                bad("fewer than 2 must-have passages")
    return problems


def main(argv):
    paths = argv or [str(Path(__file__).with_name("answer-key.json"))]
    questions = load(paths)
    library = packs.Library()
    problems = check(questions, library)
    for line in problems:
        print(line)
    groups = Counter(q.get("group") for q in questions)
    print(f"{len(questions)} questions: " + ", ".join(f"{g} {n}" for g, n in sorted(groups.items(), key=lambda x: str(x[0]))))
    print(f"{sum(len(q.get('must', [])) for q in questions)} must-have passages, {len(problems)} problems")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
