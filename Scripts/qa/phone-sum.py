"""phone-sum.py [sim]: reads what phone-run.sh left in $QA_OUT/phone and prints it ("sim": the
rehearsal's results in $QA_OUT/sim).

A: each step of the hadith walk, card rows off against on: the median main-thread ms and the median
   worst frame, the change in percent, then the whole walk run by run and its median.
B, D: one line a measured step (the link from another tab, each tab switch).
C: each chapter state's two pictures compared the way card-rows.sh compares them (a pixel differs when
   any channel is more than 12 apart), below the status bar, where the clock moves between two
   launches. A pair that differs leaves <name>-diff.png, the differing pixels in red.
Lines named "mark" are the end marker phone-probe.sh adds and are left out.

The second session's parts (phone-sum.py phone2, or whatever QA_DIR named the folder):
E: the Adhan tab at rest, the compass on, off, and with its needle turned outside SwiftUI ("layers"):
   main-thread ms a second, and with it how many compass readings a second arrived, how many times the
   compass view's body ran and how many times the layers were moved.
F: the hadith walk plain against two busy threads beside it, each step's median main-thread ms.
G, H: one line a scrolled list (frames a second, late ms a second, main-thread ms a second and a frame).
Last, the processor's speed over the whole session: `clock` is the ms one fixed sum took at the end of each
step, so a session that ran at two speeds shows as two groups of it.
"""
import glob, os, statistics, sys

P = os.path.join(os.environ.get("QA_OUT") or exit("set QA_OUT to the scratch folder the run used"),
                 sys.argv[1] if len(sys.argv) > 1 else "phone")
if os.path.exists(f"{P}/run-info.txt"):
    print(open(f"{P}/run-info.txt").read())


def lines(path, kind="TRANSITION"):
    """The stopwatch's lines of one kind: TRANSITION (a step) or SCROLLPROBE (a `glide` step, named by `label`)."""
    out = []
    for l in open(path):
        if not l.startswith(kind + " "):
            continue
        f = dict(kv.split("=", 1) for kv in l.split()[1:] if "=" in kv)
        f["name"] = f.get("name", f.get("label", "?")).split("/", 1)[-1]
        if "screen=" in l:  # the last field but `bodies`, and a screen's name may hold spaces
            f["screen"] = l.split("screen=", 1)[1].split(" bodies=")[0].strip()
        f["counts"] = dict((k, int(v)) for k, v in (kv.split(":") for kv in f.get("bodies", "").split(",") if ":" in kv))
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


def med(values):
    values = [v for v in values if v == v]
    return statistics.median(values) if values else float("nan")


rests = sorted(glob.glob(f"{P}/rest*.txt")) + sorted(glob.glob(f"{P}/lpm-rest.txt"))
if rests:
    print("\nE: the Adhan tab at rest, a second of it (main-thread ms, every thread's ms, compass readings, the compass view's bodies, the layers' moves)")
    by = {}
    for p in rests:
        for f in lines(p):
            if f["name"] != "rest":
                continue
            secs = num(f, "busy") / 1000 or float("nan")
            row = (num(f, "main") / secs, num(f, "cpu") / secs, f["counts"].get("HeadingSample", 0) / secs,
                   f["counts"].get("QiblaView", 0) / secs, f["counts"].get("QiblaLayerTurn", 0) / secs)
            side = os.path.basename(p)[:-4].split("-", 1)[-1]
            by.setdefault(side, []).append(row[0])
            print(f"  {os.path.basename(p)[:-4]:12} main {row[0]:6.1f}  cpu {row[1]:6.1f}  readings {row[2]:5.1f}  bodies {row[3]:5.1f}  moves {row[4]:5.1f}"
                  f"  quiet at the end={f.get('settled','?')} worst={f.get('worst','?')} clock={f.get('clock','?')} thermal={f.get('thermal','?')} lpm={f.get('lpm','?')}")
    if by.get("on") and by.get("off"):
        on, off = med(by["on"]), med(by["off"])
        print(f"  medians: on {on:.1f}, off {off:.1f} ms a second; the compass's share is {on - off:.1f} ms a second ({(on - off) / on * 100 if on else 0:.0f}% of the tab's standing work)")
        if by.get("layers"):
            layers = med(by["layers"])
            less = f" ({(1 - (layers - off) / (on - off)) * 100:.0f}% less than {on - off:.1f})" if on - off >= 2 else " (no compass to speak of in this run: a simulator has none)"
            print(f"  layers {layers:.1f} ms a second: the compass's share with its needle turned outside SwiftUI is {layers - off:.1f} ms a second{less}")

def plain_against_load(prefix, title):
    """One walk run plain and with two busy threads beside it (`<prefix><n>-plain.txt`, `-load.txt`): medians a step."""
    speed = {"plain": [], "load": []}
    for side in speed:
        for p in sorted(glob.glob(f"{P}/{prefix}[0-9]*-{side}.txt")):
            speed[side].append(lines(p))
    if not (speed["plain"] and speed["load"]):
        return
    print(f"\n{title}, plain against two busy threads beside it ({len(speed['plain'])} and {len(speed['load'])} runs; medians)")
    print(f"{'step':20} {'main plain':>10} {'main load':>10} {'change':>8}   {'worst plain':>11} {'worst load':>10}   {'clock plain':>11} {'clock load':>10}")
    for i, f0 in enumerate(speed["plain"][0]):
        got = {side: [r[i] for r in speed[side] if i < len(r) and r[i]["name"] == f0["name"]] for side in speed}
        if not got["plain"] or not got["load"]:
            continue
        a, b = med(num(g, "main") for g in got["plain"]), med(num(g, "main") for g in got["load"])
        print(f"{f0['name']:20} {a:10.0f} {b:10.0f} {(b / a - 1) * 100 if a else float('nan'):+7.1f}%   "
              f"{med(num(g, 'worst') for g in got['plain']):11.0f} {med(num(g, 'worst') for g in got['load']):10.0f}   "
              f"{med(num(g, 'clock') for g in got['plain']):11.2f} {med(num(g, 'clock') for g in got['load']):10.2f}")


plain_against_load("speed", "F: the hadith walk")
plain_against_load("quran", "Q: the Quran walk (his own reading mode)")
asked = f"{P}/q-ask.txt"
if os.path.exists(asked):
    print("\nQ: what the build on the phone said it guards: " + open(asked).readline().strip())
    opened = [f for p in sorted(glob.glob(f"{P}/quran[0-9]*-*.txt")) for f in lines(p) if f["name"] == "open-kahf"]
    if opened:
        print("Q: the reader that opened: " + opened[0].get("screen", "?")[:90])
for p in sorted(glob.glob(f"{P}/quransearch*.txt")):
    for f in lines(p):
        print(f"Q: {os.path.basename(p)[:-4]:14} {f['name']:12} main={f.get('main','?'):>5} first={f.get('first','?'):>4} worst={f.get('worst','?'):>4} late={f.get('late','?'):>4} clock={f.get('clock','?')}")

glides = [(p, f) for p in sorted(glob.glob(f"{P}/scroll*.txt")) + sorted(glob.glob(f"{P}/lpm-roots.txt")) + sorted(glob.glob(f"{P}/quranscroll*.txt"))
          for f in lines(p, "SCROLLPROBE")]
if glides:
    print("\nG and Q: scrolling, one line a list (a second of it; `a frame` is main-thread ms divided by frames)")
    for p, f in glides:
        if f.get("view") == "none":
            # The calm Adhan tab (2026-12-22) fits its screen, so there is no list to scroll at rest.
            print(f"  {os.path.basename(p)[:-4]:20} {f['name']:17} nothing taller than the screen to scroll")
            continue
        fps, main = num(f, "fps"), num(f, "main")
        print(f"  {os.path.basename(p)[:-4]:20} {f['name']:17} view={f.get('view','?'):24} fps={f.get('fps','?'):>5} late={f.get('hitch','?'):>5} worst={f.get('worst','?'):>4} "
              f"over33={f.get('over33','?')} main={f.get('main','?'):>4} a frame={main / fps if fps else float('nan'):.2f} clock={f.get('clock','?')} lpm={f.get('lpm','?')}")

for pat, title in (("lpm-walk.txt", "H: the hadith walk in Low Power Mode"), ("lpm-tabs.txt", "H: tab switches in Low Power Mode")):
    for p in sorted(glob.glob(f"{P}/{pat}")):
        print("\n" + title)
        for f in lines(p):
            print(f"  {f['name']:18} first={f.get('first','?')} worst={f.get('worst','?')} busy={f.get('busy','?')} settled={f.get('settled','?')} main={f.get('main','?')} clock={f.get('clock','?')} lpm={f.get('lpm','?')} thermal={f.get('thermal','?')}")

clocks = []
for p in sorted(glob.glob(f"{P}/*.txt"), key=os.path.getmtime):
    if os.path.basename(p) in ("run-info.txt", "install-info.txt", "commit.txt", "overlay.txt") or p.endswith(".launch.txt"):
        continue
    got = [num(f, "clock") for kind in ("TRANSITION", "SCROLLPROBE") for f in lines(p, kind)]
    got = [c for c in got if c == c]
    if got:
        clocks.append((os.path.basename(p)[:-4], min(got), med(got), max(got)))
if clocks:
    print("\nThe processor's speed through the session (ms for one fixed sum at the end of each step: least, median, most; launches in the order they ran)")
    for name, low, mid, high in clocks:
        print(f"  {name:22} {low:6.2f} {mid:6.2f} {high:6.2f}")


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
