#!/usr/bin/env python3
"""Score the Theme Atlas alone against the answer key, offline (no app, no simulator).

    atlas_eval.py [key.json ...] [--show id] [--misses] [--labels]

For every question that expects an answer: does the Atlas open a shelf, how many of the question's
must-have passages are among the theme lanes' first 8 and first 24 candidates, and what share of
the first 8 is on the subject. This is the resolver's own score, for tuning it and the authored
themes; the app's score (all lanes fused) comes from score_key.py over a simulator run.

"2+ when sure" is what the app does on its own (the lanes stay quiet when it is unsure);
"2+ must in 8" is what a right pick among the opened shelves would reach. `--labels` scores the
source labels alone, without the authored themes.
"""

from __future__ import annotations

import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
import askai_atlas as atlas_module  # noqa: E402
import keylib  # noqa: E402


def first_eight(verses, narrations, limit=8, cap=5):
    """The theme candidates as the app's pool would hand them over: best first, no family past its cap
    while the other still has candidates."""
    merged = sorted([(w, r, "q") for r, _, w in verses] + [(w, r, "h") for r, _, w in narrations], reverse=True)
    out, counts, held = [], defaultdict(int), []
    for worth, reference, family in merged:
        if len(out) >= limit:
            break
        if counts[family] < cap:
            out.append(reference)
            counts[family] += 1
        else:
            held.append(reference)
    return out + held[: limit - len(out)]


def main(argv):
    show = None
    misses = False
    authored = True
    paths = []
    it = iter(argv)
    for arg in it:
        if arg == "--show":
            show = next(it)
        elif arg == "--misses":
            misses = True
        elif arg == "--labels":
            authored = False
        else:
            paths.append(arg)
    atlas = atlas_module.cached(authored=authored)
    resolver = atlas_module.Resolver(atlas)
    key = keylib.Key(keylib.load_questions(paths or None), atlas.library)
    table = defaultdict(lambda: defaultdict(float))
    for question in key.questions:
        if question.get("expects", "answer") != "answer" or not question.get("must"):
            continue
        verses, narrations, shelves, confident, terms = resolver.candidates(question["q"], verses=12, narrations=12)
        top = first_eight(verses, narrations)
        everything = [r for r, _, _ in verses] + [r for r, _, _ in narrations]
        hit8, total = key.must_hits(question, top)
        hit24, _ = key.must_hits(question, everything)
        on = sum(1 for r in top if key.on_subject(question, r))
        row = table[question["group"]]
        row["n"] += 1
        row["opened"] += 1 if shelves else 0
        row["confident"] += 1 if confident else 0
        row["two"] += 1 if hit8 >= 2 else 0
        row["two_sure"] += 1 if hit8 >= 2 and confident else 0
        row["must8"] += hit8 / total
        row["must24"] += hit24 / total
        row["on"] += on / 8
        row["on_found"] += (on / len(top)) if top else 0
        row["with_top"] += 1 if top else 0
        if show == question["id"] or (misses and hit8 < 2):
            print(f"\n== {question['id']}: {question['q']}\n   terms {terms} confident={confident}  must {hit8}/{total} in 8, {hit24}/{total} in 24, on subject {on}/8")
            for index, score, coverage in shelves[:6]:
                print(f"     {score:6.2f} {coverage:.2f}  {atlas_module.describe(atlas, index)}")
            print("   first 8:", ", ".join(("+" if key.on_subject(question, r) else "-") + r for r in top))
            print("   missing:", ", ".join(item["ref"] for item in question["must"] if not (key.same(item) & set(top))))
    print(f"\n{'group':10} {'n':>3} {'opened':>7} {'sure':>6} {'2+ when sure':>13} {'2+ must in 8':>13} {'must in 8':>10} {'must in 24':>11} {'on subject':>11} {'(of found)':>10}")
    totals = defaultdict(float)
    for group in keylib.GROUPS:
        row = table.get(group)
        if not row:
            continue
        n = row["n"]
        for name, value in row.items():
            totals[name] += value
        print(f"{group:10} {int(n):3d} {row['opened'] / n:7.0%} {row['confident'] / n:6.0%} {row['two_sure'] / n:13.0%} {row['two'] / n:13.0%} "
              f"{row['must8'] / n:10.0%} {row['must24'] / n:11.0%} {row['on'] / n:11.0%} "
              f"{(row['on_found'] / row['with_top'] if row['with_top'] else 0):10.0%}")
    n = totals["n"] or 1
    print(f"{'all':10} {int(n):3d} {totals['opened'] / n:7.0%} {totals['confident'] / n:6.0%} {totals['two_sure'] / n:13.0%} {totals['two'] / n:13.0%} "
          f"{totals['must8'] / n:10.0%} {totals['must24'] / n:11.0%} {totals['on'] / n:11.0%} "
          f"{(totals['on_found'] / totals['with_top'] if totals['with_top'] else 0):10.0%}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
