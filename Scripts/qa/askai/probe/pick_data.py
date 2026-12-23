#!/usr/bin/env python3
"""The data and the scoring for the theme pick probe (pick.swift).

    pick_data.py export [--unsure] [key.json ...] > input.json
        the hand-written themes by group, and the key's questions (`--unsure`: only those the app
        cannot place by its words, which are the ones a pick is for)
    pick_data.py score <results.jsonl> [...] [--key key.json ...]
        per results file: how often the pick is a theme that holds the question's evidence, and
        what the app would then hand over (the app's own match when it is sure, the pick otherwise)
"""

from __future__ import annotations

import json
import sys
from collections import defaultdict
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[2]))
sys.path.insert(0, str(HERE.parent))
import askai_atlas as atlas_module  # noqa: E402
import atlas_eval  # noqa: E402
import keylib  # noqa: E402

AUTHORED_DIR = HERE.parents[2] / "theme_atlas"


def groups() -> list[tuple[str, str]]:
    rows = []
    for line in (AUTHORED_DIR / "groups.txt").read_text(encoding="utf-8").splitlines():
        line = line.split("#")[0].strip()
        if "=" in line:
            name, _, title = line.partition("=")
            rows.append((name.strip(), title.strip()))
    return rows


def themes_of(name: str) -> list[dict]:
    data = json.loads((AUTHORED_DIR / f"{name}.json").read_text(encoding="utf-8"))
    return data["themes"] if isinstance(data, dict) else data


def split_args(argv):
    keys, rest, it = [], [], iter(argv)
    for arg in it:
        if arg == "--key":
            keys.append(next(it))
        else:
            rest.append(arg)
    return keys, rest


def answer_questions(key):
    return [q for q in key.questions if q.get("expects", "answer") == "answer" and q.get("must")]


def export(argv):
    unsure = "--unsure" in argv
    paths = [a for a in argv if not a.startswith("--")]
    out, sys.stdout = sys.stdout, sys.stderr          # the build's own notes go to the error stream
    atlas = atlas_module.cached()
    sys.stdout = out
    resolver = atlas_module.Resolver(atlas)
    key = keylib.Key(keylib.load_questions(paths or None), atlas.library)
    out_groups, out_themes = [], []
    for name, title in groups():
        indices = []
        for theme in themes_of(name):
            indices.append(len(out_themes))
            scope = theme.get("scope", "")
            out_themes.append({"key": theme["id"], "title": theme["title"], "gloss": scope,
                               "names": [theme["title"]] + theme["aliases"] + [part.strip() for part in scope.split(";") if part.strip()]})
        out_groups.append({"title": title, "themes": indices})
    questions = []
    for question in answer_questions(key):
        if unsure and resolver.resolve(question["q"])[1]:
            continue
        questions.append({"id": question["id"], "q": question["q"]})
    json.dump({"groups": out_groups, "themes": out_themes, "questions": questions}, sys.stdout, ensure_ascii=False)
    print(f"{len(out_themes)} themes in {len(out_groups)} groups, {len(questions)} questions", file=sys.stderr)
    return 0


def theme_candidates(atlas, shelf):
    """A theme's passages in its own order, as the lanes would hand them over."""
    verses, narrations = [], []
    for rank, member in enumerate(shelf.members):
        worth = 1 / (1 + 0.15 * rank)
        if isinstance(member, tuple):
            narration = atlas._narrations[member]
            narrations.append((atlas.library.book(narration.slug).reference(narration), 0, worth))
        else:
            verses.append((atlas_module.verse_reference(member), 0, worth))
    return verses, narrations


PAIR_WEIGHTS = (1.0, 0.9, 0.8, 0.7)


def two_headings(atlas, resolver, key, questions, app, picks, by_key):
    """A run that asked for two headings: how often either is right, and what the first eight hold
    when both are opened, the second at each of a few weights beside the first."""
    index_of = {shelf.key: index for index, shelf in enumerate(atlas.shelves) if shelf.kind == atlas_module.AUTHORED}

    def opened(names):
        quran, hadith = resolver.passages([(index_of[name], weight, 1.0) for name, weight in names], 12, 12)
        verses = [(atlas_module.verse_reference(code), shelf, worth) for code, shelf, worth in quran]
        narrations = []
        for member, shelf, worth in hadith:
            narration = atlas._narrations[member]
            narrations.append((atlas.library.book(narration.slug).reference(narration), shelf, worth))
        return atlas_eval.first_eight(verses, narrations)

    def holds(question, name):
        verses, narrations = theme_candidates(atlas, by_key[name])
        return key.must_hits(question, [r for r, _, _ in verses] + [r for r, _, _ in narrations])[0] >= 2

    table = defaultdict(lambda: defaultdict(float))
    saved = []
    for qid, question in questions.items():
        sure, top = app[qid]
        row = picks.get(qid)
        asked = row is not None and not sure
        first = row["pick"] if asked and row["pick"] in by_key else None
        second = row.get("second") if asked else None
        second = second if second in by_key and second != first else None
        tops = {}
        for weight in PAIR_WEIGHTS:
            if sure or not asked or first is None:
                tops[weight] = top if sure else (opened([(second, 1.0)]) if second else [])
            else:
                tops[weight] = opened([(first, 1.0)] + ([(second, weight)] if second else []))
        either = bool(first and holds(question, first)) or bool(second and holds(question, second))
        if asked and either and not (first and holds(question, first)):
            saved.append(f"{qid} ({second})")
        for name in (question["group"], "all"):
            t = table[name]
            t["n"] += 1
            t["asked"] += 1 if asked else 0
            t["second"] += 1 if second else 0
            t["either"] += 1 if asked and either else 0
            for weight in PAIR_WEIGHTS:
                t[weight] += 1 if key.must_hits(question, tops[weight])[0] >= 2 else 0
    print("\n  both headings opened, the second at a weight beside the first:")
    print(f"  {'group':10} {'asked':>6} {'a second':>9} {'either right':>13} "
          + " ".join(f"{'2+ at ' + str(weight):>10}" for weight in PAIR_WEIGHTS))
    for name in keylib.GROUPS + ["all"]:
        t = table.get(name)
        if not t or not t["n"]:
            continue
        asked = t["asked"] or 1
        print(f"  {name:10} {int(t['asked']):6d} {int(t['second']):9d} {t['either'] / asked:13.0%} "
              + " ".join(f"{t[weight] / t['n']:10.0%}" for weight in PAIR_WEIGHTS))
    print("  the second heading was the right one for: " + (", ".join(saved) or "none"))


def score(argv):
    keys, files = split_args(argv)
    atlas = atlas_module.cached()
    resolver = atlas_module.Resolver(atlas)
    key = keylib.Key(keylib.load_questions(keys or None), atlas.library)
    by_key = {shelf.key: shelf for shelf in atlas.shelves if shelf.kind == atlas_module.AUTHORED}
    questions = {q["id"]: q for q in answer_questions(key)}
    app = {}
    for qid, question in questions.items():
        verses, narrations, shelves, sure, terms = resolver.candidates(question["q"], verses=12, narrations=12)
        app[qid] = (sure, atlas_eval.first_eight(verses, narrations))
    base = defaultdict(lambda: defaultdict(float))
    for qid, question in questions.items():
        sure, top = app[qid]
        hits, total = key.must_hits(question, top)
        for name in (question["group"], "all"):
            base[name]["n"] += 1
            base[name]["two"] += 1 if sure and hits >= 2 else 0
    print("the app alone (no pick): " + ", ".join(f"{g} {base[g]['two'] / base[g]['n']:.0%}" for g in keylib.GROUPS + ["all"] if base[g]["n"]))
    # The ceiling: questions for which some hand-written theme holds two of the must-haves among
    # its first eight verses and narrations. No pick can do better than the themes that exist.
    ceiling = defaultdict(float)
    uncovered = []
    for qid, question in questions.items():
        best = 0
        for shelf in by_key.values():
            verses, narrations = theme_candidates(atlas, shelf)
            hits, _ = key.must_hits(question, atlas_eval.first_eight(verses, narrations))
            best = max(best, hits)
        for name in (question["group"], "all"):
            ceiling[name] += 1 if best >= 2 else 0
        if best < 2:
            uncovered.append(qid)
    print("a theme exists that holds two must-haves: "
          + ", ".join(f"{g} {ceiling[g] / base[g]['n']:.0%}" for g in keylib.GROUPS + ["all"] if base[g]["n"]))
    print("  no such theme: " + (", ".join(uncovered) or "none"))
    for path in files:
        rows = [json.loads(line) for line in Path(path).read_text(encoding="utf-8").splitlines() if line.startswith("{")]
        table = defaultdict(lambda: defaultdict(float))
        wrong = []
        picks = {row["id"]: row for row in rows}
        for qid, question in questions.items():
            sure, top = app[qid]
            row = picks.get(qid)
            asked = row is not None and not sure
            picked = by_key.get(row["pick"]) if row else None
            if asked:
                for name in (question["group"], "all"):
                    t = table[name]
                    t["asked"] += 1
                    t["seconds"] += row["seconds"]
                    t["none"] += 1 if row["pick"] in (None, "none") else 0
                    t["error"] += 1 if row.get("error") else 0
                if picked is not None:
                    verses, narrations = theme_candidates(atlas, picked)
                    everything = [r for r, _, _ in verses] + [r for r, _, _ in narrations]
                    holds, _ = key.must_hits(question, everything)
                    for name in (question["group"], "all"):
                        table[name]["right"] += 1 if holds >= 2 else 0
                    if holds < 2:
                        # Was a theme that does hold two on the short list the model chose from?
                        listed = []
                        for place, name in enumerate(row.get("shortlist") or [], start=1):
                            shelf = by_key.get(name)
                            if shelf is None:
                                continue
                            v, n = theme_candidates(atlas, shelf)
                            if key.must_hits(question, [r for r, _, _ in v] + [r for r, _, _ in n])[0] >= 2:
                                listed.append(f"{name} at {place}")
                        for name in (question["group"], "all"):
                            table[name]["listed"] += 1 if listed else 0
                        wrong.append(f"    {qid:22} -> {row['pick']} (holds {holds} of the must-haves); "
                                     + ("short list had " + ", ".join(listed) if listed else "no right theme on the short list"))
                    top = atlas_eval.first_eight(verses, narrations)
                else:
                    wrong.append(f"    {qid:22} -> {row['pick']} {row.get('error') or ''}")
                    top = []
            hits, total = key.must_hits(question, top if (sure or asked) else [])
            for name in (question["group"], "all"):
                table[name]["n"] += 1
                table[name]["two"] += 1 if hits >= 2 else 0
        print(f"\n{path}: {len(rows)} picks")
        print(f"{'group':10} {'n':>4} {'asked':>6} {'right theme':>12} {'none':>5} {'errors':>7} {'seconds':>8} {'2+ must (app + pick)':>21}")
        for name in keylib.GROUPS + ["all"]:
            t = table.get(name)
            if not t or not t["n"]:
                continue
            asked = t["asked"] or 1
            print(f"{name:10} {int(t['n']):4d} {int(t['asked']):6d} {t['right'] / asked:12.0%} {int(t['none']):5d} {int(t['error']):7d} "
                  f"{t['seconds'] / asked:8.1f} {t['two'] / t['n']:21.0%}")
        # How good the short list is by itself: where its first right theme sits.
        places = []
        for qid, question in questions.items():
            row = picks.get(qid)
            if row is None or app[qid][0]:
                continue
            place = None
            for at, name in enumerate(row.get("shortlist") or [], start=1):
                shelf = by_key.get(name)
                if shelf is None:
                    continue
                v, n = theme_candidates(atlas, shelf)
                if key.must_hits(question, [r for r, _, _ in v] + [r for r, _, _ in n])[0] >= 2:
                    place = at
                    break
            places.append(place)
        if places:
            print("  a right theme on the short list: " + ", ".join(
                f"first {limit} {sum(1 for p in places if p and p <= limit) / len(places):.0%}" for limit in (1, 3, 5, 10, 20)))
        missed = table["all"]["asked"] - table["all"]["right"]
        print(f"  of {int(missed)} picks that missed, the short list held a right theme for {int(table['all']['listed'])}")
        print("  picks that are not a theme holding two must-haves:")
        print("\n".join(wrong) or "    none")
        if any(row.get("second") for row in rows):
            two_headings(atlas, resolver, key, questions, app, picks, by_key)
    return 0


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "export":
        sys.exit(export(sys.argv[2:]))
    if len(sys.argv) > 1 and sys.argv[1] == "score":
        sys.exit(score(sys.argv[2:]))
    print(__doc__)
