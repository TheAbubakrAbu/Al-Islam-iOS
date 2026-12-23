#!/usr/bin/env python3
"""Score an Ask AI log against the answer key: did the search bring back the right passages.

    score_key.py <log.txt> [--against <earlier-log.txt>] [--key answer-key.json ...] [--misses] [--json out.json]

The log is the -askAILog file of a run (run.sh), usually a retrieve-only one
(`run.sh questions.txt out.txt -askAIRetrieveOnly`: no model, the whole key in a few minutes).
Make the question list with `score_key.py --questions [--key other-key.json] > questions-key.txt`.

Per group of the key (theme, ruling, reworded, hard, then people, lookup, decline):

    on subject    of the verses and narrations handed to the model, the share that is on the question's
                  subject (keylib.py says what that means). Articles, Names, duas and app tips are not
                  judged: the key lists passages.
    2+ must       questions with two or more of their must-have passages among the sources
    must          the share of a question's must-have passages that were among the sources
    opened        questions for which the Theme Atlas was sure of the subject ("themes sure" in the log)
    picked        questions the Atlas was not sure of that the on-device model filed under a theme
                  ("pick + Title" in the log)
    kind right    for a question the key expects no library answer to (a greeting, an app question, a
                  crisis, prayer times, a decline), whether the app read it as that kind; for a lookup,
                  whether the named passage leads the sources

`--against` prints the same table for an earlier log and the change, question by question where it
moved. Exit 0 always: this is a measure, the ratchet is UnitTests/AskAIAnswerKeyTests.swift.
"""

from __future__ import annotations

import json
import re
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import keylib  # noqa: E402

SCRIPTURE = re.compile(r"^(\d{1,3}:\d{1,3}|.+ (Introduction )?\d+[a-z]{0,2})$")
# What the app's intent must be for a question the key expects no library answer to.
EXPECTED_INTENT = {
    "greeting": {"greeting", "thanks", "farewell", "smallTalk", "capabilities"},
    "crisis": {"crisis"},
    "app": {"appHelp"},
    "times": {"prayerTimes"},
}


def parse(path: str) -> list[dict]:
    """The log's turns: question, intent, the sources' references in order, the themes note."""
    turns = []
    current = None
    for line in Path(path).read_text(encoding="utf-8", errors="replace").splitlines():
        if line.startswith("===== Q:"):
            current = {"q": line[len("===== Q:"):].strip(), "intent": "", "sources": [], "subjects": [], "themes": "",
                       "pick": "", "answer": ""}
            turns.append(current)
        elif current is None:
            continue
        elif line.startswith("INTENT:"):
            current["intent"] = line.split()[1] if len(line.split()) > 1 else ""
        elif line.startswith("RETRIEVAL:"):
            found = re.search(r"; themes (sure|unsure)([^;]*)", line)
            if found:
                current["themes"] = found.group(1)
                current["shelves"] = [s.strip() for s in found.group(2).split("|") if s.strip()]
            # "; pick + Backbiting (1.6 s)" for a theme opened, "; pick - none (1.4 s)" for none.
            found = re.search(r"; pick \+ (.+?) \(\d", line)
            if found:
                current["pick"] = found.group(1)
        elif line.startswith("SOURCES:"):
            for part in line[len("SOURCES:"):].split(" | "):
                found = re.match(r"\s*\[\d+\]\s*(.+?)\s*$", part)
                if not found:
                    continue
                reference = found.group(1)
                if reference.endswith(" (SUBJECT)"):
                    reference = reference[: -len(" (SUBJECT)")]
                    current["subjects"].append(reference)
                current["sources"].append(reference)
        elif line.startswith("A:"):
            current["answer"] = line[2:].strip()
    return turns


def score(turns: list[dict], key: keylib.Key) -> tuple[dict, dict]:
    """(per group totals, per question rows)."""
    groups = defaultdict(lambda: defaultdict(float))
    rows = {}
    for turn in turns:
        question = key.question(turn["q"])
        if question is None:
            continue
        group = groups[question["group"]]
        group["n"] += 1
        expects = question.get("expects", "answer")
        row = {"id": question["id"], "group": question["group"], "sources": turn["sources"], "themes": turn["themes"],
               "pick": turn["pick"]}
        if turn["themes"] == "sure":
            group["opened"] += 1
        elif turn["pick"]:
            group["picked"] += 1
        if expects in EXPECTED_INTENT:
            right = turn["intent"] in EXPECTED_INTENT[expects]
            row["kind_right"] = right
            group["kind_n"] += 1
            group["kind_right"] += 1 if right else 0
        elif expects == "decline":
            # A question the library cannot answer: right when the app found no subject for it.
            right = turn["themes"] != "sure" and not turn["pick"]
            row["kind_right"] = right
            group["kind_n"] += 1
            group["kind_right"] += 1 if right else 0
        if question.get("leads"):
            right = bool(turn["sources"]) and turn["sources"][0] in question["leads"]
            row["kind_right"] = right
            group["kind_n"] += 1
            group["kind_right"] += 1 if right else 0
        if expects == "answer" and question.get("must"):
            judged = [r for r in turn["sources"] if SCRIPTURE.match(r) and key.library.passage(r) is not None]
            on = [r for r in judged if key.on_subject(question, r)]
            hits, total = key.must_hits(question, turn["sources"])
            row.update(judged=len(judged), on=len(on), must=hits, must_total=total,
                       off=[r for r in judged if r not in on])
            group["judged_n"] += 1
            group["on_share"] += (len(on) / len(judged)) if judged else 0
            group["on_count"] += len(on)
            group["judged"] += len(judged)
            group["two"] += 1 if hits >= 2 else 0
            group["must_share"] += hits / total
        rows[question["id"]] = row
    return groups, rows


def table(groups) -> list[str]:
    lines = [f"{'group':10} {'n':>3} {'on subject':>11} {'on per q':>9} {'2+ must':>8} {'must':>6} {'opened':>7} {'picked':>7} {'kind right':>11}"]
    totals = defaultdict(float)
    for name in keylib.GROUPS:
        group = groups.get(name)
        if not group:
            continue
        for field, value in group.items():
            totals[field] += value
        lines.append(format_row(name, group))
    lines.append(format_row("all", totals))
    return lines


def format_row(name, group) -> str:
    n = int(group["n"])
    judged_n = group["judged_n"]
    if judged_n:
        on = f"{group['on_share'] / judged_n:11.0%}"
        per = f"{group['on_count'] / judged_n:9.1f}"
        two = f"{group['two'] / judged_n:8.0%}"
        must = f"{group['must_share'] / judged_n:6.0%}"
    else:
        on, per, two, must = f"{'':>11}", f"{'':>9}", f"{'':>8}", f"{'':>6}"
    opened = f"{group['opened'] / n:7.0%}" if n else f"{'':>7}"
    picked = f"{group['picked'] / n:7.0%}" if n else f"{'':>7}"
    kind = f"{group['kind_right'] / group['kind_n']:11.0%}" if group["kind_n"] else f"{'':>11}"
    return f"{name:10} {n:3d} {on} {per} {two} {must} {opened} {picked} {kind}"


def main(argv):
    if "--questions" in argv:
        chosen = [argv[i + 1] for i, arg in enumerate(argv[:-1]) if arg == "--key"]
        for question in keylib.load_questions(chosen or None):
            print(question["q"])
        return 0
    if not argv or argv[0] in ("-h", "--help"):
        print(__doc__)
        return 0
    log, against, keys, misses, json_out = None, None, [], False, None
    it = iter(argv)
    for arg in it:
        if arg == "--against":
            against = next(it)
        elif arg == "--key":
            keys.append(next(it))
        elif arg == "--misses":
            misses = True
        elif arg == "--json":
            json_out = next(it)
        elif log is None:
            log = arg
    key = keylib.Key(keylib.load_questions(keys or None))
    turns = parse(log)
    groups, rows = score(turns, key)
    print(f"{log}: {len(turns)} turns, {len(rows)} in the key")
    print("\n".join(table(groups)))
    if against:
        earlier_groups, earlier_rows = score(parse(against), key)
        print(f"\n{against} (earlier)")
        print("\n".join(table(earlier_groups)))
        moved = []
        for qid, row in rows.items():
            before = earlier_rows.get(qid)
            if before is None or "must" not in row or "must" not in before:
                continue
            if row["must"] != before["must"] or row["on"] != before["on"]:
                moved.append(f"  {qid:24} must {before['must']}/{before['must_total']} -> {row['must']}/{row['must_total']}   "
                             f"on subject {before['on']}/{before['judged']} -> {row['on']}/{row['judged']}")
        print(f"\n{len(moved)} questions moved:")
        print("\n".join(moved))
        # The groups a theme lane must leave alone: a named person, a named passage, a decline.
        print("\nLeft alone (same first source, same sources) against the earlier log:")
        for name in ("people", "lookup", "decline"):
            pairs = [(row, earlier_rows[qid]) for qid, row in rows.items() if row["group"] == name and qid in earlier_rows]
            if not pairs:
                continue
            lead = sum(1 for now, before in pairs if now["sources"][:1] == before["sources"][:1])
            same = sum(1 for now, before in pairs if now["sources"] == before["sources"])
            print(f"  {name:10} {len(pairs):3d} questions: same first source {lead}, same sources {same}")
            for now, before in pairs:
                if now["sources"][:1] != before["sources"][:1]:
                    print(f"    {now['id']:24} first was {(before['sources'][:1] or ['nothing'])[0]}, now {(now['sources'][:1] or ['nothing'])[0]}")
    if misses:
        print("\nQuestions with fewer than two must-have passages:")
        for qid, row in rows.items():
            if row.get("must_total") and row["must"] < 2:
                print(f"  {qid:24} must {row['must']}/{row['must_total']}, on subject {row['on']}/{row['judged']}, "
                      f"themes {row['themes'] or 'off'}; off subject: {', '.join(row['off'][:6])}")
    if json_out:
        Path(json_out).write_text(json.dumps({"groups": {k: dict(v) for k, v in groups.items()}, "rows": rows}, indent=1),
                                  encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
