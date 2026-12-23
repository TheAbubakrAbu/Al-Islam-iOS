#!/usr/bin/env python3
"""Accent colors: contrast, and how far apart colors stay for every kind of color vision.

This is the yardstick behind the color numbers in "Docs/Product/Motto Redesign Research.md"
(the Reference numbers section). It changes nothing: it only prints.

    python3 Scripts/audit_accent_colors.py
        The full report, one block per table in the document, in the document's order.

    python3 Scripts/audit_accent_colors.py gold deepGreen hadithBlue indigo gray
    python3 Scripts/audit_accent_colors.py 250,191,46 "#00812F" 61,143,245
        Your own set: each color's contrast, then every pair's separation. A color is a name
        from the tables below, r,g,b, or #RRGGBB. Add --dark to read named system colors at
        their dark values.

    python3 Scripts/audit_accent_colors.py --uses
        Where the code reads the accent color, by target, folder and kind of use. Run it from
        the project root. The "straight from settings" count is the one that has to reach zero
        before a tab can carry its own color.

    python3 Scripts/audit_accent_colors.py --system-colors
        The system color values this Mac reports today, beside the table below (needs swift).

How it measures
    Contrast    The WCAG 2 contrast ratio.
    Separation  The distance between two colors in OKLab, times 100, after simulating one kind
                of color vision with the Machado, Oliveira and Fernandes (2009) matrices at full
                severity, applied to linear RGB and clamped to 0...1. "Worst" is the smallest
                of the four kinds: typical, protan (red-blind), deutan (green-blind) and tritan
                (blue-blind).
    Scale       Abu could not tell two highlight washes apart at 3.1. The October 2026 fix moved
                them to 6.0. The proposed subject colors hold 10.3.

What it cannot see
    The app passes most colors through AccentContrast.legibleColor, which darkens or lightens a
    color until it reads as text, so the shade on screen is not always the raw value here. A
    set that passes here still has to be looked at on real light and dark screens.
"""

import collections
import itertools
import math
import os
import re
import subprocess
import sys

# MARK: Values

# The system colors, read from AppKit on macOS 27 under the light and dark appearances
# (`--system-colors` prints them again). The Increase Contrast appearances returned the same
# values there, so only these two are kept. Apple calls this set "unified": one set of values
# for every platform.
SYSTEM_LIGHT = {
    "red": (255, 56, 60), "orange": (255, 141, 40), "yellow": (255, 204, 0), "green": (52, 199, 89),
    "mint": (0, 200, 179), "teal": (0, 195, 208), "cyan": (0, 192, 232), "blue": (0, 136, 255),
    "indigo": (97, 85, 245), "purple": (203, 48, 224), "pink": (255, 45, 85), "brown": (172, 127, 94),
    "gray": (142, 142, 147),
}
SYSTEM_DARK = {
    "red": (255, 66, 69), "orange": (255, 146, 48), "yellow": (255, 214, 0), "green": (48, 209, 88),
    "mint": (0, 218, 195), "teal": (0, 210, 224), "cyan": (60, 211, 254), "blue": (0, 145, 255),
    "indigo": (109, 124, 255), "purple": (219, 52, 242), "pink": (255, 55, 95), "brown": (183, 138, 102),
    "gray": (152, 152, 157),
}

# The app's own colors (SettingsTint in iPhone/Settings/SettingsSearch.swift), plus the deep
# green: where system green lands as light-mode text at 4.5 to 1.
APP = {
    "gold": (250, 191, 46), "hadithBlue": (61, 143, 245), "notificationsRed": (237, 92, 82),
    "skyOrange": (250, 148, 61), "creditsGray": (140, 140, 140), "deepGreen": (0, 129, 47),
}

# The hadith grade ladder (HadithVerdictTier.colors in iPhone/Hadith/Views/HadithComponents.swift).
GRADES = {"Sahih": "green", "Hasan": "teal", "Da'if": "orange", "MawDoo'": "red"}

LIGHT_GROUND = (242, 242, 247)
DARK_ROW = (28, 28, 30)
WHITE = (255, 255, 255)
BLACK = (0, 0, 0)

# Machado, Oliveira and Fernandes (2009), severity 1.0.
VISION = {
    "typical": [[1, 0, 0], [0, 1, 0], [0, 0, 1]],
    "protan": [[0.152286, 1.052583, -0.204868], [0.114503, 0.786281, 0.099216], [-0.003882, -0.048116, 1.051998]],
    "deutan": [[0.367322, 0.860646, -0.227968], [0.280085, 0.672501, 0.047413], [-0.011820, 0.042940, 0.968881]],
    "tritan": [[1.255528, -0.076749, -0.178779], [-0.078411, 0.930809, 0.147602], [0.004733, 0.691367, 0.303900]],
}
KINDS = list(VISION)

# MARK: Math


def linear(channel):
    c = channel / 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def to_linear(rgb):
    return [linear(x) for x in rgb]


def luminance(rgb):
    r, g, b = to_linear(rgb)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a, b):
    la, lb = luminance(a), luminance(b)
    return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)


def oklab(r, g, b):
    """OKLab from linear RGB."""
    l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b
    m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b
    s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b
    l_, m_, s_ = [math.copysign(abs(x) ** (1 / 3), x) for x in (l, m, s)]
    return (0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_,
            1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_,
            0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_)


def seen(rgb, kind):
    """The color in linear RGB as one kind of color vision sees it."""
    r, g, b = to_linear(rgb)
    m = VISION[kind]
    return [max(0.0, min(1.0, m[i][0] * r + m[i][1] * g + m[i][2] * b)) for i in range(3)]


def separation(a, b, kind="typical"):
    return math.dist(oklab(*seen(a, kind)), oklab(*seen(b, kind))) * 100


def separations(a, b):
    return [separation(a, b, kind) for kind in KINDS]


def worst(a, b):
    return min(separations(a, b))


def weakest_pair(colors):
    """(distance, name, name) of the closest two colors in a named set, worst vision kind."""
    return min((worst(colors[a], colors[b]), a, b) for a, b in itertools.combinations(colors, 2))


def largest_set(colors, threshold):
    """The largest subset in which every pair stays at least `threshold` apart for every kind."""
    names = list(colors)
    far = {pair: worst(colors[pair[0]], colors[pair[1]]) >= threshold for pair in itertools.combinations(names, 2)}
    for size in range(len(names), 0, -1):
        for combo in itertools.combinations(names, size):
            if all(far[pair] for pair in itertools.combinations(combo, 2)):
                return combo
    return ()


def hex_of(rgb):
    return "#%02X%02X%02X" % tuple(rgb)


def four(values):
    return "  ".join("%5.1f" % v for v in values)


# MARK: Report blocks


def contrast_row(name, rgb):
    return "  %-22s %s   dark row %5.2f   light ground %5.2f   white glyph %5.2f   black glyph %5.2f" % (
        name, hex_of(rgb), contrast(rgb, DARK_ROW), contrast(rgb, LIGHT_GROUND), contrast(WHITE, rgb), contrast(BLACK, rgb))


def block_contrast():
    print("== Contrast")
    print("   A fill on the dark row and on the light ground, then a white and a black glyph on it.")
    rows = [("Deep green", APP["deepGreen"]), ("App gold", APP["gold"]), ("Hadith blue", APP["hadithBlue"]),
            ("System indigo", SYSTEM_LIGHT["indigo"]), ("System teal", SYSTEM_LIGHT["teal"]),
            ("System gray", SYSTEM_LIGHT["gray"]), ("Notifications red", APP["notificationsRed"]),
            ("Sky orange", APP["skyOrange"]), ("System green", SYSTEM_LIGHT["green"])]
    for name, rgb in rows:
        print(contrast_row(name, rgb))
    print("   The other system colors (light values):")
    for name in ("red", "orange", "yellow", "mint", "cyan", "blue", "purple", "pink", "brown"):
        print(contrast_row("System " + name, SYSTEM_LIGHT[name]))
    middle = tuple(round((a + b) / 2) for a, b in zip(APP["gold"], SYSTEM_LIGHT["green"]))
    print("   The middle of a gold-to-green gradient, %s: white glyph %.2f, black glyph %.2f" % (
        hex_of(middle), contrast(WHITE, middle), contrast(BLACK, middle)))


def block_gold_beside_green():
    print("\n== Gold beside green")
    print("   %-52s %s" % ("pair", "  ".join("%5s" % k[:5] for k in KINDS)))
    pairs = [
        ("App gold and system green", APP["gold"], SYSTEM_LIGHT["green"]),
        ("System yellow and system green", SYSTEM_LIGHT["yellow"], SYSTEM_LIGHT["green"]),
        ("The same pair in dark mode (gold and the dark green)", APP["gold"], SYSTEM_DARK["green"]),
        ("App gold and the deep green", APP["gold"], APP["deepGreen"]),
        ("System yellow and the deep green", SYSTEM_LIGHT["yellow"], APP["deepGreen"]),
        ("The two ends of the app icon", (245, 150, 40), (70, 160, 70)),
    ]
    for name, a, b in pairs:
        print("   %-52s %s" % (name, four(separations(a, b))))


def block_how_many():
    print("\n== How many colors can be told apart")
    print("   The largest set of the 13 system colors whose every pair stays this far apart for every kind of vision.")
    for label, colors in (("light", SYSTEM_LIGHT), ("dark", SYSTEM_DARK)):
        for threshold in (4, 6, 8, 10, 12):
            combo = largest_set(colors, threshold)
            print("   %-5s at %2d: %d colors, for example %s" % (label, threshold, len(combo), ", ".join(combo)))
    print("   The pairs that collapse for someone (light values):")
    pairs = sorted((worst(SYSTEM_LIGHT[a], SYSTEM_LIGHT[b]), a, b) for a, b in itertools.combinations(SYSTEM_LIGHT, 2))
    for distance, a, b in pairs[:14]:
        print("   %5.1f  %-7s %-7s [%s]" % (distance, a, b, four(separations(SYSTEM_LIGHT[a], SYSTEM_LIGHT[b]))))


def describe_set(name, colors):
    distance, a, b = weakest_pair(colors)
    print("   %-66s weakest %5.1f (%s and %s)" % (name, distance, a, b))


def block_subject_sets():
    print("\n== Subject color sets (light values)")
    gold, blue, deep = APP["gold"], APP["hadithBlue"], APP["deepGreen"]
    bright = {"gold": gold, "green": SYSTEM_LIGHT["green"], "hadithBlue": blue}
    three = {"gold": gold, "deepGreen": deep, "hadithBlue": blue}

    def plus(*names):
        return dict(three, **{n: SYSTEM_LIGHT[n] for n in names})

    describe_set("Gold, bright green, Hadith blue", bright)
    describe_set("Gold, deep green, Hadith blue", three)
    describe_set("Those three with cyan and gray", plus("cyan", "gray"))
    describe_set("Those three with teal and gray", plus("teal", "gray"))
    describe_set("Those three with orange, teal and gray", plus("orange", "teal", "gray"))
    chips = {"red": APP["notificationsRed"], "gold": gold, "blue": blue, "green": SYSTEM_LIGHT["green"],
             "orange": APP["skyOrange"], "gray": APP["creditsGray"]}
    describe_set("The Settings home chips today (red, gold, blue, green, orange, gray)", chips)
    for a, b in itertools.combinations(chips, 2):
        if worst(chips[a], chips[b]) < 8:
            print("      under 8: %s and %s %.1f [%s]" % (a, b, worst(chips[a], chips[b]), four(separations(chips[a], chips[b]))))

    pool = {k: v for k, v in SYSTEM_LIGHT.items() if k not in ("yellow", "green", "blue")}
    for extra in (2, 3):
        scored = sorted(((weakest_pair(dict(three, **{n: pool[n] for n in combo})), combo)
                         for combo in itertools.combinations(pool, extra)), reverse=True)
        print("   Best %d more beside gold, deep green and Hadith blue:" % extra)
        for (distance, a, b), combo in scored[:4]:
            print("      %5.1f  %-28s weakest: %s and %s" % (distance, ", ".join(combo), a, b))

    print("   A fifth subject color (with gold, deep green, Hadith blue and gray), and how far it stays")
    print("   from each grade color. Teal, cyan and mint sit on the Hasan grade's teal.")
    print("      %-8s %-34s %s" % ("color", "weakest pair in the set of five", "  ".join("%-8s" % g for g in GRADES)))
    for name in ("teal", "cyan", "mint", "indigo", "brown", "pink", "purple"):
        distance, a, b = weakest_pair(plus(name, "gray"))
        to_grades = "  ".join("%-8.1f" % worst(SYSTEM_LIGHT[name], SYSTEM_LIGHT[system]) for system in GRADES.values())
        print("      %-8s %-34s %s" % (name, "%5.1f (%s and %s)" % (distance, a, b), to_grades))


def block_single_hue():
    print("\n== One color for the Islam tab, if it had a single hue")
    print("   Worst distance from each candidate to Adhan gold, Quran green, Hadith blue and Settings gray.")
    tabs = {"Adhan": APP["gold"], "Quran": SYSTEM_LIGHT["green"], "Hadith": APP["hadithBlue"], "Settings": SYSTEM_LIGHT["gray"]}
    candidates = dict((n, SYSTEM_LIGHT[n]) for n in ("indigo", "purple", "teal", "mint", "cyan", "pink", "orange", "brown"))
    candidates["red (notifications)"] = APP["notificationsRed"]
    scored = sorted(((min((worst(rgb, other), tab) for tab, other in tabs.items()), name) for name, rgb in candidates.items()), reverse=True)
    for (distance, tab), name in scored:
        print("   %-20s %5.1f (nearest: %s)" % (name, distance, tab))
    distance, a, b = weakest_pair(tabs)
    print("   Without Islam, the four tabs' weakest pair: %.1f (%s and %s)" % (distance, a, b))


def block_grades():
    print("\n== Hadith blue beside the grade colors")
    print("   %-28s %s   worst" % ("", "  ".join("%5s" % k[:5] for k in KINDS)))
    for label, table in (("light", SYSTEM_LIGHT), ("dark", SYSTEM_DARK)):
        for grade, system in GRADES.items():
            values = separations(APP["hadithBlue"], table[system])
            print("   %-28s %s   %5.1f" % ("%s, %s (%s)" % (label, grade, system), four(values), min(values)))


def report():
    block_contrast()
    block_gold_beside_green()
    block_how_many()
    block_subject_sets()
    block_single_hue()
    block_grades()


# MARK: Your own set


def parse_color(text, dark):
    names = dict(SYSTEM_DARK if dark else SYSTEM_LIGHT)
    names.update(APP)
    if text in names:
        return text, names[text]
    if re.fullmatch(r"#?[0-9A-Fa-f]{6}", text):
        value = text.lstrip("#")
        return "#" + value.upper(), tuple(int(value[i:i + 2], 16) for i in (0, 2, 4))
    parts = re.split(r"[,\s]+", text.strip())
    if len(parts) == 3 and all(p.isdigit() and int(p) <= 255 for p in parts):
        return text, tuple(int(p) for p in parts)
    sys.exit("Not a color: %r. Use a name (%s), r,g,b or #RRGGBB." % (text, ", ".join(names)))


def custom(arguments, dark):
    colors = collections.OrderedDict(parse_color(a, dark) for a in arguments)
    print("== Contrast")
    for name, rgb in colors.items():
        print(contrast_row(name, rgb))
    if len(colors) < 2:
        return
    print("\n== Separation, pair by pair")
    print("   %-36s %s   worst" % ("", "  ".join("%5s" % k[:5] for k in KINDS)))
    for a, b in itertools.combinations(colors, 2):
        values = separations(colors[a], colors[b])
        print("   %-36s %s   %5.1f" % (a + " and " + b, four(values), min(values)))
    distance, a, b = weakest_pair(colors)
    print("\n   Weakest pair: %.1f (%s and %s). Scale: 3.1 could not be told apart, 6.0 was the fix." % (distance, a, b))


# MARK: Where the code reads the accent color

ACCENT_READ = re.compile(r"appearance\.accent\b|\.accent1\b|\.accent2\b|accentColor\.color\b")
TARGETS = ("iPhone", "Widget", "Apple Watch", "Complication")


def kind_of_use(lines, index):
    line = lines[index]
    if re.search(r"\.tint\(|tint:", line):
        return "a tint (a control, or passed on)"
    if re.search(r"\.fill\(|fill:", line):
        return "a fill"
    if re.search(r"stroke|\.border\(|lineWidth", line):
        return "a stroke or border"
    if re.search(r"\.background\(|\.overlay\(|\.shadow\(|opacity\(0\.[0-3]", line):
        return "a background, wash or shadow"
    if re.search(r"foregroundStyle|foregroundColor", line):
        for back in range(index, max(-1, index - 6), -1):
            found = re.findall(r"\b(Image|Text|Label)\(", lines[back])
            if found:
                return {"Image": "the color of a symbol", "Text": "the color of words",
                        "Label": "the color of a label (symbol and words)"}[found[-1]]
        return "a foreground, target unclear"
    return "passed along as a value"


def uses(root):
    if not os.path.isdir(os.path.join(root, "iPhone")):
        sys.exit("Run this from the project root (no iPhone folder in %s)." % os.path.abspath(root))
    by_target = collections.Counter()
    by_folder = collections.Counter()
    by_kind = collections.Counter()
    environment = direct = 0
    for target in TARGETS:
        for folder, _, files in os.walk(os.path.join(root, target)):
            for name in files:
                if not name.endswith(".swift"):
                    continue
                path = os.path.join(folder, name)
                inside = os.path.relpath(path, os.path.join(root, target)).split(os.sep)
                place = inside[0] if len(inside) > 1 else "(top level)"
                with open(path, encoding="utf-8", errors="ignore") as handle:
                    lines = handle.read().split("\n")
                for index, line in enumerate(lines):
                    if not ACCENT_READ.search(line) or line.strip().startswith("//"):
                        continue
                    by_target[target] += 1
                    if target != "iPhone":
                        continue
                    by_folder[place] += 1
                    by_kind[kind_of_use(lines, index)] += 1
                    if "appearance.accent" in line:
                        environment += 1
                    else:
                        direct += 1
    total = sum(by_target.values())
    phone = by_target["iPhone"]
    print("Accent color reads: %d in all (%s)" % (total, ", ".join("%s %d" % (t, by_target[t]) for t in TARGETS)))
    if not phone:
        return
    print("\nIn the phone app: %d through the environment (appearance.accent), %d straight from settings (%.0f%%)" % (
        environment, direct, 100.0 * direct / phone))
    print("\nBy folder inside iPhone:")
    for place, count in by_folder.most_common():
        print("  %5d  %s" % (count, place))
    print("\nBy kind of use (a rough sort by pattern, phone app only):")
    for kind, count in by_kind.most_common():
        print("  %5d  %4.1f%%  %s" % (count, 100.0 * count / phone, kind))


# MARK: What this Mac reports

SYSTEM_COLORS_SWIFT = r"""
import AppKit
let names: [(String, NSColor)] = [
    ("red", .systemRed), ("orange", .systemOrange), ("yellow", .systemYellow), ("green", .systemGreen),
    ("mint", .systemMint), ("teal", .systemTeal), ("cyan", .systemCyan), ("blue", .systemBlue),
    ("indigo", .systemIndigo), ("purple", .systemPurple), ("pink", .systemPink), ("brown", .systemBrown),
    ("gray", .systemGray)
]
let appearances: [(String, NSAppearance.Name)] = [
    ("light", .aqua), ("dark", .darkAqua),
    ("lightContrast", .accessibilityHighContrastAqua), ("darkContrast", .accessibilityHighContrastDarkAqua)
]
for (name, color) in names {
    var parts: [String] = []
    for (label, appearance) in appearances {
        guard let look = NSAppearance(named: appearance) else { continue }
        look.performAsCurrentDrawingAppearance {
            if let c = color.usingColorSpace(.sRGB) {
                parts.append(String(format: "%@=%d,%d,%d", label, Int((c.redComponent * 255).rounded()),
                                    Int((c.greenComponent * 255).rounded()), Int((c.blueComponent * 255).rounded())))
            }
        }
    }
    print(name, parts.joined(separator: " "))
}
"""


def system_colors():
    try:
        result = subprocess.run(["swift", "-"], input=SYSTEM_COLORS_SWIFT, capture_output=True, text=True, timeout=180)
    except (OSError, subprocess.TimeoutExpired) as error:
        sys.exit("Could not run swift: %s" % error)
    if result.returncode != 0:
        sys.exit("swift failed:\n" + result.stderr.strip())
    changed = 0
    for line in result.stdout.strip().split("\n"):
        name, *parts = line.split()
        values = dict(part.split("=") for part in parts)
        notes = []
        for label, table in (("light", SYSTEM_LIGHT), ("dark", SYSTEM_DARK)):
            now = tuple(int(x) for x in values[label].split(","))
            if now != table[name]:
                notes.append("%s differs from this script's table %s" % (label, table[name]))
        changed += len(notes)
        print("%-7s %s%s" % (name, "  ".join("%s %s" % (k, v) for k, v in values.items()),
                             "   <-- " + "; ".join(notes) if notes else ""))
    print("\n%s" % ("Every light and dark value matches this script's table." if not changed
                    else "%d values differ: update SYSTEM_LIGHT and SYSTEM_DARK, then rerun the report." % changed))


# MARK: Entry


def main(arguments):
    if "-h" in arguments or "--help" in arguments:
        print(__doc__)
        return
    if "--uses" in arguments:
        rest = [a for a in arguments if a != "--uses"]
        uses(rest[0] if rest else ".")
        return
    if "--system-colors" in arguments:
        system_colors()
        return
    dark = "--dark" in arguments
    colors = [a for a in arguments if a != "--dark"]
    if colors:
        custom(colors, dark)
    else:
        report()


if __name__ == "__main__":
    main(sys.argv[1:])
