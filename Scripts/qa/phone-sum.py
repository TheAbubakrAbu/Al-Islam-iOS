"""phone-sum.py [sim]: reads what phone-run.sh left in $QA_OUT/phone and prints it ("sim": the
rehearsal's results in $QA_OUT/sim).

A: each step of the hadith walk, card rows off against on: the median main-thread ms and the median
   worst frame, the change in percent, then the whole walk run by run and its median.
B, D: one line a measured step (the link from another tab, each tab switch).
C: each chapter state's two pictures compared the way card-rows.sh compares them (a pixel differs when
   any channel is more than 12 apart), below the status bar, where the clock moves between two
   launches. A pair that differs leaves <name>-diff.png, the differing pixels in red.
Lines named "mark" are the end marker phone-probe.sh adds and are left out.
"""
import glob, os, statistics, sys

P = os.path.join(os.environ.get("QA_OUT") or exit("set QA_OUT to the scratch folder the run used"),
                 sys.argv[1] if len(sys.argv) > 1 else "phone")
if os.path.exists(f"{P}/run-info.txt"):
    print(open(f"{P}/run-info.txt").read())


def lines(path):
    out = []
    for l in open(path):
        if not l.startswith("TRANSITION "):
            continue
        f = dict(kv.split("=", 1) for kv in l.split()[1:] if "=" in kv)
        f["name"] = f["name"].split("/", 1)[-1]
        if "screen=" in l:  # the last field, and a screen's name may hold spaces
            f["screen"] = l.split("screen=", 1)[1].strip()
        if f["name"] != "mark":
            out.append(f)
    return out


def num(f, k):
    try:
        return float(f.get(k, "nan"))
    except ValueError:
        return float("nan")


runs = {"off": [], "on": []}
for side in runs:
    for p in sorted(glob.glob(f"{P}/ab*-{side}.txt")):
        runs[side].append(lines(p))
if runs["off"] and runs["on"]:
    names = [f["name"] for f in runs["off"][0]]
    print(f"A: card rows off against on, {len(runs['off'])} and {len(runs['on'])} runs; medians, main-thread ms and worst frame ms")
    print(f"{'step':20} {'main off':>9} {'main on':>9} {'change':>8}   {'worst off':>9} {'worst on':>9}   settled found")
    tot = {"off": [0.0] * len(runs["off"]), "on": [0.0] * len(runs["on"])}
    for i, n in enumerate(names):
        row = {}
        for side in ("off", "on"):
            got = [(j, r[i]) for j, r in enumerate(runs[side]) if i < len(r) and r[i]["name"] == n]
            for j, g in got:
                tot[side][j] += num(g, "main")
            got = [g for _, g in got]
            row[side] = got and (statistics.median(num(g, "main") for g in got), statistics.median(num(g, "worst") for g in got),
                                 "".join(g.get("settled", "?") for g in got), "".join(g.get("found", "1") for g in got))
        if not row["off"] or not row["on"]:
            print(f"{n:20} missing from every {'off' if not row['off'] else 'on'} run")
            continue
        ch = (row["on"][0] / row["off"][0] - 1) * 100 if row["off"][0] else float("nan")
        print(f"{n:20} {row['off'][0]:9.0f} {row['on'][0]:9.0f} {ch:+7.1f}%   {row['off'][1]:9.0f} {row['on'][1]:9.0f}   {row['off'][2]}/{row['on'][2]} {row['off'][3]}/{row['on'][3]}")
    print("whole walk, each run:  off", [round(t) for t in tot["off"]], " on", [round(t) for t in tot["on"]])
    mo, mn = statistics.median(tot["off"]), statistics.median(tot["on"])
    print(f"whole walk, median:    off {mo:.0f}  on {mn:.0f}  ({(mn / mo - 1) * 100:+.1f}%)")
for pat, title in (("link[0-9].txt", "B: link from the Adhan tab, the Hadith tab built ahead of time"), ("linkcold*.txt", "B: the same, Hadith tab never built"), ("tabs*.txt", "D: tab switches")):
    files = sorted(glob.glob(f"{P}/{pat}"))
    if not files:
        continue
    print("\n" + title)
    for p in files:
        for f in lines(p):
            print(f"  {os.path.basename(p)[:-4]:10} {f['name']:16} found={f.get('found','1')} did={f.get('did','?')} first={f.get('first','?')} worst={f.get('worst','?')} busy={f.get('busy','?')} settled={f.get('settled','?')} main={f.get('main','?')} screen={f.get('screen','?')}")


def compare(off, on, diff):
    """How many pixels of two pictures differ under the status bar (190 of an iPhone 18 Pro Max's 2,868 rows)."""
    from PIL import Image, ImageChops
    a, b = Image.open(off).convert("RGB"), Image.open(on).convert("RGB")
    if a.size != b.size:
        return f"sizes differ {a.size} {b.size}"
    top = round(a.size[1] * 190 / 2868)
    d = ImageChops.difference(a, b).convert("L").point(lambda v: 255 if v > 12 else 0)
    d.paste(0, (0, 0, a.size[0], top))
    n, box = d.histogram()[255], d.getbbox()
    if os.path.exists(diff):
        os.remove(diff)
    if box:
        Image.composite(Image.new("RGB", a.size, (255, 0, 0)), b, d).save(diff)
    return f"{n} px differ" + (f", inside {box}" if box else "")


pairs = [(p, p[:-8] + "-on.png") for p in sorted(glob.glob(f"{P}/pic-*-off.png"))]
pairs += [(f"{P}/pic-closing-note-off.png", p) for p in sorted(glob.glob(f"{P}/pic-closing-note-on[0-9].png"))]
if pairs:
    print("\nC: chapter pictures, card rows off against on (0 px is the same picture)")
    for off, on in pairs:
        name = os.path.basename(on)[4:-4]
        if not (os.path.exists(off) and os.path.exists(on)):
            print(f"  {name:20} a picture is missing")
            continue
        print(f"  {name:20} {compare(off, on, on[:-4] + '-diff.png')}")
shots = sorted(glob.glob(f"{P}/link*.png"))
if shots:
    print(f"\nB's pictures, to look at: {' '.join(os.path.basename(p) for p in shots)}")
