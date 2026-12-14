#!/usr/bin/env python3
"""scoreboard.py [tag]: the tables of one scoreboard.sh run, as markdown, read from $QA_OUT (tag "base" by default)."""
import re, sys, statistics, collections, os

qa = os.environ.get("QA_OUT") or sys.exit("set QA_OUT to the folder scoreboard.sh wrote to")
tag = sys.argv[1] if len(sys.argv) > 1 else "base"

def fields(line):
    out = {}
    for token in line.split()[1:]:
        if "=" in token:
            key, value = token.split("=", 1)
            out[key] = value
    return out

def num(value, default=0.0):
    try:
        return float(str(value).rstrip("+"))
    except (TypeError, ValueError):
        return default

def med(values):
    return statistics.median(values) if values else 0

# Transitions
path = f"{qa}/transitions-{tag}-all.txt"
if os.path.exists(path):
    rows = collections.OrderedDict()
    load = "?"
    for line in open(path, errors="replace"):
        if line.startswith("#"):
            m = re.search(r"load=([\d.]+)", line)
            load = m.group(1) if m else "?"
            continue
        if not line.startswith("TRANSITION "):
            continue
        f = fields(line)
        rows.setdefault(f.get("name", "?"), []).append((f, load))
    print("### Transitions (median of runs; ms)\n")
    print("| Transition | main CPU | longest freeze | until quiet | frames over 100 ms | spinner | settled | runs | load |")
    print("|---|---|---|---|---|---|---|---|---|")
    table = []
    for name, runs in rows.items():
        fs = [r[0] for r in runs]
        if any("found" not in f or f.get("found") == "0" for f in fs) or "TIMEOUT" in name:
            table.append((-1, f"| {name} | NOT RUN ({fs[0].get('found', 'timeout')}) | | | | | | {len(fs)} | |"))
            continue
        main = med([num(f.get("main")) for f in fs])
        worst = med([num(f.get("worst")) for f in fs])
        busy = med([num(f.get("busy")) for f in fs])
        over = max(int(num(f.get("over100"))) for f in fs)
        spin = max(int(num(f.get("spinner"))) for f in fs)
        settled = min(int(num(f.get("settled"))) for f in fs)
        loads = "/".join(str(int(num(r[1]))) for r in runs)
        table.append((main, f"| {name} | {main:.0f} | {worst:.0f} | {busy:.0f} | {over} | {spin} | {settled} | {len(fs)} | {loads} |"))
    for _, row in sorted(table, key=lambda t: -t[0]):
        print(row)
    print()

# Scroll
path = f"{qa}/scroll-{tag}-all.txt"
if os.path.exists(path):
    rows = []
    for line in open(path, errors="replace"):
        if not line.startswith("SCROLLPROBE "):
            continue
        rows.append(fields(line))
    print("### Scrolling (one run each)\n")
    print("| Screen | main ms/s | fps | late ms/s | worst frame | frames over 100 ms | sections | rows | relayout ms | open main s | mem MB | load |")
    print("|---|---|---|---|---|---|---|---|---|---|---|---|")
    def key(f):
        return -num(f.get("main"), -1)
    for f in sorted(rows, key=key):
        if f.get("view") in ("none", "TIMEOUT") or "main" not in f:
            print(f"| {f.get('label')} | NO LIST ({f.get('view')}) | | | | | | | | {f.get('openMain', '')} | | {f.get('load', '')} |")
            continue
        print(f"| {f.get('label')} | {f.get('main')} | {f.get('fps')} | {f.get('hitch')} | {f.get('worst')} | {f.get('over100')} | {f.get('sections', '')} | {f.get('items', '')} | {f.get('relayout', '')} | {f.get('openMain')} | {f.get('mem')} | {f.get('load', '')} |")
    print()

for name, title in (("launch", "Launch"), ("idle", "Standing still"), ("settings-actions", "One settings change")):
    path = f"{qa}/{name}-{tag}.txt"
    if os.path.exists(path):
        print(f"### {title}\n\n```")
        print(open(path, errors="replace").read().rstrip())
        print("```\n")
