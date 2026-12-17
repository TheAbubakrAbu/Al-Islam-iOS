#!/usr/bin/env python3
"""perf-gate.py: the stored scoreboard and the comparison behind perf-gate.sh (Performance Guide, section 24, M9).

  perf-gate.py store <transitions file> [<scroll file>]    rewrite perf-baseline.txt from a run's lines
  perf-gate.py check <transitions file> [<scroll file>]    compare a run with perf-baseline.txt

The baseline holds one line per measured step: `transition <name> <main ms> <longest gap ms>` or
`scroll <label> <main ms per second> <fps>`, each the median of the runs it was stored from. A step
"moved" when its main-thread figure differs from the stored one by more than the noise band: 15% and
at least 25 ms for a transition, 10% and at least 20 ms/s for a scroll (the run-to-run spread measured
on 2026-12-14 sits inside both). `check` exits 1 when anything got slower, 0 otherwise.
"""
import os, statistics, sys

HERE = os.path.dirname(os.path.abspath(__file__))
BASELINE = os.environ.get("QA_BASELINE") or os.path.join(HERE, "perf-baseline.txt")


def fields(line):
    return dict(token.split("=", 1) for token in line.split()[1:] if "=" in token)


def number(value):
    try:
        return float(str(value).rstrip("+"))
    except (TypeError, ValueError):
        return None


def medians(path, prefix, name_key, first, second):
    """{name: (median of `first`, median of `second`, runs)} for every complete line in the file."""
    runs = {}
    order = []
    if not path or not os.path.exists(path):
        return runs, order
    for line in open(path, errors="replace"):
        if not line.startswith(prefix + " "):
            continue
        f = fields(line)
        a, b = number(f.get(first)), number(f.get(second))
        name = f.get(name_key)
        if name is None or a is None or b is None or f.get("found") == "0":
            continue
        if name not in runs:
            runs[name] = ([], [])
            order.append(name)
        runs[name][0].append(a)
        runs[name][1].append(b)
    return {n: (statistics.median(v[0]), statistics.median(v[1]), len(v[0])) for n, v in runs.items()}, order


def read_run(transitions, scroll):
    t, t_order = medians(transitions, "TRANSITION", "name", "main", "worst")
    s, s_order = medians(scroll, "SCROLLPROBE", "label", "main", "fps")
    return t, t_order, s, s_order


def read_baseline():
    stored = {"transition": {}, "scroll": {}}
    if not os.path.exists(BASELINE):
        return stored
    for line in open(BASELINE):
        parts = line.split()
        if len(parts) == 4 and parts[0] in stored:
            stored[parts[0]][parts[1]] = (float(parts[2]), float(parts[3]))
    return stored


def store(transitions, scroll):
    t, t_order, s, s_order = read_run(transitions, scroll)
    stored = read_baseline()
    for name in t_order:
        stored["transition"][name] = t[name][:2]
    for name in s_order:
        stored["scroll"][name] = s[name][:2]
    with open(BASELINE, "w") as out:
        out.write("# perf-baseline.txt: the stored scoreboard perf-gate.sh compares a run with.\n")
        out.write("# Written by `perf-gate.sh --store`; the optimized build with the probes, the iPhone 17 Pro simulator.\n")
        out.write("# transition <name> <main-thread ms> <longest gap ms> | scroll <screen> <main ms per second> <fps>\n")
        for kind in ("transition", "scroll"):
            for name in sorted(stored[kind]):
                a, b = stored[kind][name]
                out.write(f"{kind} {name} {a:.0f} {b:.1f}\n")
    print(f"stored {len(t_order)} transitions and {len(s_order)} scroll screens in {BASELINE}")


def check(transitions, scroll):
    t, t_order, s, s_order = read_run(transitions, scroll)
    stored = read_baseline()
    slower = faster = same = unknown = 0
    print(f"{'step':46s} {'stored':>7s} {'now':>7s} {'change':>8s}   second figure (stored / now)")
    for kind, run, order, pct, floor, unit in (
        ("transition", t, t_order, 0.15, 25, "longest gap ms"),
        ("scroll", s, s_order, 0.10, 20, "fps"),
    ):
        for name in order:
            now, second, n = run[name]
            if name not in stored[kind]:
                unknown += 1
                print(f"{name:46s} {'new':>7s} {now:7.0f} {'':>8s}   {unit} {second:.0f}  ({n} runs, not in the baseline)")
                continue
            was, was_second = stored[kind][name]
            delta = now - was
            band = max(was * pct, floor)
            if delta > band:
                verdict, slower = "SLOWER", slower + 1
            elif delta < -band:
                verdict, faster = "faster", faster + 1
            else:
                verdict, same = "", same + 1
            if verdict:
                print(f"{name:46s} {was:7.0f} {now:7.0f} {delta:+8.0f}   {unit} {was_second:.0f} / {second:.0f}  {verdict} ({n} runs)")
    print(f"\n{slower} slower, {faster} faster, {same} inside the noise, {unknown} not in the baseline")
    return 1 if slower else 0


if __name__ == "__main__":
    if len(sys.argv) < 3 or sys.argv[1] not in ("store", "check"):
        sys.exit(__doc__)
    transitions = sys.argv[2]
    scroll = sys.argv[3] if len(sys.argv) > 3 else None
    if sys.argv[1] == "store":
        store(transitions, scroll)
    else:
        sys.exit(check(transitions, scroll))
