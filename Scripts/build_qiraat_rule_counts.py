#!/usr/bin/env python3
"""Write iPhone/Quran/Qiraat/QiraatRuleCounts.swift from the app's own count of the rules of the ten.

    build_qiraat_rule_counts.py <qiraat-rules.json>

The JSON is Documents/qiraat-rules.json of a debug build run with "-exportQiraatRules -seedBool betaQiraatEnabled=1"
(QiraatRulesView.swift, QiraatRulesExport). Counts are of places in the Quran, a rule between two words counted once.
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "iPhone/Quran/Qiraat/QiraatRuleCounts.swift"


def order(name, path):
    """The cases of a Swift enum, in order."""
    text = (ROOT / path).read_text()
    body = re.search(r"enum " + name + r"\b[^{]*\{(.*?)\n\n", text, re.S).group(1)
    return [case.strip() for line in re.findall(r"^\s*case ([^\n]+)$", body, re.M) for case in line.split(",")]


def main():
    data = json.loads(pathlib.Path(sys.argv[1]).read_text())
    voices, counts = data["voices"], data["counts"]
    rows = []
    for kind in order("QiraatRuleKind", "iPhone/Quran/Qiraat/QiraatRules.swift"):
        for key in sorted((k for k in counts if k.split("|")[0] == kind), key=lambda k: int(k.split("|")[1])):
            words = [counts[key].get(tag, 0) for tag in voices]
            rows.append(f'        ("{kind}", {key.split("|")[1]}, {words}),')
    text = OUT.read_text()
    text, n = re.subn(r"(words: \[Int\]\)\] = \[).*?\]\n\}", lambda m: m.group(1) + "\n" + "\n".join(rows) + "\n    ]\n}", text, flags=re.S)
    assert n == 1
    OUT.write_text(text)
    print(len(rows), "rows written")


main()
