#!/usr/bin/env python3
"""Build Resources/Data/Islam/LetterStrokes.json.xz: how each Arabic letter is WRITTEN, for Trace the Letters.

WHY: the alphabet pages say how a letter sounds and what its forms look like, and nothing taught the hand
(Abu, 2026-12-24, picked from a list of what Arabic still lacked: "tracing letters with a finger").

Every shape is the app's own naskh face (UthmaniProse.ttf, the mushaf face with the dots of a final yaa), so
what the finger follows is what the reader shows. For each of a letter's written forms the pack holds

  w  the form's advance, in font units (2048 to the em)
  o  its outline, an SVG path of M, L, Q and Z, y pointing up, the baseline at 0
  s  its strokes, in the order they are written: the body (from the right, or from the top), then a stem or a
     bar, then a hamzah; each a flat list x, y, x, y ... along the middle of the pen's line
  d  its dots, written last: right to left, and the top one of three at the end

The middle of the line comes from the outline's skeleton. Which way the pen goes along it cannot be read off a
shape, so ROUTES says it by hand, a list of points for every body (69 of them: baa, taa and thaa share one).
A point is a fraction of the body's box (x from the left, y from the bottom), taken to the nearest point of the
skeleton; ('F', x, y) is a free point, for the filled heads of a middle and final 'ayn, which have no skeleton
of their own. The loops of saad, Taa, faa, qaaf, meem and waaw go clockwise, so they run on into the tail.

The build fails when a stroke leaves its letter, when strokes and dots do not cover it, or when a letter has a
shape no route is written for.

Needs numpy, scipy, scikit-image, uharfbuzz, Pillow and fontTools (a venv will do).
Run:  python3 Scripts/build_letter_strokes.py [--check]
"""
import json
import lzma
import math
import sys
from pathlib import Path

import numpy as np
import uharfbuzz as hb
from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt
from skimage.morphology import skeletonize

ROOT = Path(__file__).resolve().parent.parent
FONT = ROOT / "Resources/Fonts/UthmaniProse.ttf"
OUT = ROOT / "Resources/Data/Islam/LetterStrokes.json.xz"

ALPHABET = "ابتثجحخدذرزسشصضطظعغفقكلمنهوي"
SPECIAL = "ءأإآؤئةى"
#: Never join the letter after them: written alone, or at the end.
NO_JOIN = set("اأإآدذرزوؤةى")
FORMS = ("alone", "start", "middle", "end")
ZWJ = "\u200d"
PX = 5      # font units to a pixel of the skeleton's picture
PAD = 8
STEP = 26   # font units between two points of a stroke

F = "F"
# letter + the form that first has the body (0 alone, 1 start, 2 middle, 3 end); "+" is its second part
ROUTES = {
    "ا0": [[(0.325, 1.0), (0.7, 0.012)]],
    "ا2": [[(0.818, 0.058), (0.121, 1.0)]],
    "ب0": [[(0.891, 0.993), (0.072, 0.836)]],
    "ب1": [[(0.691, 0.991), (0.191, 0.136)]],
    "ب2": [[(0.871, 0.216), (0.531, 0.541), (0.571, 1.0), (0.531, 0.541), (0.116, 0.23)]],
    "ب3": [[(0.948, 0.145), (0.8, 0.374), (0.834, 0.527), (0.8, 0.374), (0.08, 0.977)]],
    "ج0": [[(0.008, 0.856), (0.404, 0.909), (0.76, 0.978), (0.404, 0.909), (0.988, 0.106)]],
    "ج1": [[(0.121, 0.651), (0.625, 0.514), (0.996, 0.587), (0.625, 0.514), (0.071, 0.147)]],
    "ج2": [[(0.936, 0.136), (0.716, 0.653), (0.553, 0.653), (0.08, 0.72), (0.553, 0.653), (0.064, 0.136)]],
    "ج3": [[(0.814, 0.7), (0.494, 0.916), (0.411, 0.912), (0.02, 0.856), (0.411, 0.912), (0.992, 0.103)]],
    "د0": [[(0.365, 0.967), (0.017, 0.252)]],
    "د2": [[(0.911, 0.103), (0.589, 0.365), (0.49, 0.994), (0.589, 0.365), (0.021, 0.301)]],
    "ر0": [[(0.775, 0.995), (0.031, 0.062)]],
    "ر2": [[(0.907, 0.762), (0.795, 0.769), (0.634, 1.0), (0.795, 0.769), (0.015, 0.075)]],
    "س0": [[(0.979, 0.995), (0.78, 0.756), (0.804, 0.928), (0.78, 0.756), (0.56, 0.651), (0.489, 0.866), (0.56, 0.651), (0.076, 0.679)]],
    "س1": [[(0.968, 1.0), (0.699, 0.425), (0.745, 0.874), (0.699, 0.425), (0.324, 0.276), (0.435, 0.805), (0.324, 0.276), (0.088, 0.184)]],
    "س2": [[(0.943, 0.205), (0.76, 0.507), (0.767, 0.959), (0.76, 0.507), (0.516, 0.466), (0.562, 0.959), (0.516, 0.466), (0.247, 0.329), (0.329, 0.932), (0.247, 0.329), (0.064, 0.205)]],
    "س3": [[(0.951, 0.709), (0.826, 0.821), (0.831, 0.995), (0.826, 0.821), (0.65, 0.796), (0.678, 0.969), (0.65, 0.796), (0.463, 0.694), (0.412, 0.929), (0.463, 0.694), (0.061, 0.719)]],
    "ص0": [[(0.551, 0.576), (0.75, 0.92), (0.98, 0.82), (0.75, 0.55), (0.551, 0.576), (0.492, 0.576), (0.441, 0.765), (0.492, 0.576), (0.067, 0.609)]],
    "ص1": [[(0.408, 0.248), (0.65, 0.93), (0.98, 0.7), (0.7, 0.25), (0.408, 0.248), (0.267, 0.409), (0.274, 0.635), (0.267, 0.409), (0.058, 0.234)]],
    "ص2": [[(0.942, 0.234), (0.77, 0.27), (0.38, 0.248), (0.65, 0.93), (0.77, 0.27), (0.38, 0.248), (0.239, 0.409), (0.245, 0.635), (0.239, 0.409), (0.052, 0.234)]],
    "ص3": [[(0.95, 0.561), (0.814, 0.577), (0.505, 0.573), (0.8, 0.95), (0.814, 0.577), (0.505, 0.573), (0.453, 0.573), (0.403, 0.766), (0.453, 0.573), (0.062, 0.607)]],
    "ط0": [[(0.335, 0.055), (0.7, 0.36), (0.97, 0.2), (0.6, 0.04), (0.335, 0.055), (0.008, 0.114)], [(0.402, 0.993), (0.417, 0.86), (0.335, 0.055)]],
    "ط1": [[(0.203, 0.063), (0.7, 0.36), (0.97, 0.2), (0.5, 0.05), (0.203, 0.063), (0.082, 0.059)], [(0.275, 1.0), (0.295, 0.859), (0.203, 0.063)]],
    "ط2": [[(0.918, 0.059), (0.649, 0.085), (0.171, 0.063), (0.294, 0.237), (0.62, 0.36), (0.649, 0.085), (0.171, 0.063), (0.069, 0.059)], [(0.233, 1.0), (0.249, 0.859), (0.171, 0.063)]],
    "ط3": [[(0.932, 0.059), (0.705, 0.081), (0.291, 0.055), (0.404, 0.243), (0.65, 0.36), (0.705, 0.081), (0.291, 0.055), (0.007, 0.114)], [(0.349, 0.993), (0.366, 0.86), (0.291, 0.055)]],
    "ع0": [[(0.477, 0.948), (0.05, 0.85), (0.28, 0.699), (0.665, 0.84), (0.28, 0.699), (0.979, 0.081)]],
    "ع1": [[(0.801, 0.772), (0.384, 0.215), (1.0, 0.462), (0.384, 0.215), (0.09, 0.101)]],
    "ع2": [[(0.909, 0.134), (0.535, 0.482), ('F', 0.27, 0.7), ('F', 0.34, 0.88), ('F', 0.52, 0.9), ('F', 0.66, 0.74), (0.535, 0.482), (0.091, 0.134)]],
    "ع3": [[(0.694, 0.709), (0.365, 0.85), ('F', 0.13, 0.9), ('F', 0.22, 0.965), ('F', 0.36, 0.965), ('F', 0.45, 0.91), (0.365, 0.85), (0.988, 0.106)]],
    "ف0": [[(0.939, 0.667), (0.83, 0.58), (0.765, 0.72), (0.85, 0.88), (0.939, 0.667), (0.074, 0.76)]],
    "ف1": [[(0.845, 0.62), (0.55, 0.52), (0.42, 0.65), (0.55, 0.88), (0.845, 0.62), (0.147, 0.106)]],
    "ف2": [[(0.897, 0.125), (0.605, 0.258), (0.438, 0.266), (0.45, 0.6), (0.65, 0.93), (0.605, 0.258), (0.438, 0.266), (0.092, 0.125)]],
    "ف3": [[(0.951, 0.226), (0.8, 0.349), (0.727, 0.356), (0.79, 0.85), (0.86, 0.95), (0.8, 0.349), (0.727, 0.356), (0.068, 0.918)]],
    "ق0": [[(0.902, 0.707), (0.72, 0.63), (0.63, 0.77), (0.72, 0.93), (0.902, 0.707), (0.13, 0.755)]],
    "ق3": [[(0.911, 0.641), (0.804, 0.641), (0.769, 0.641), (0.56, 0.78), (0.65, 0.93), (0.804, 0.641), (0.107, 0.783)]],
    "ك0": [[(0.833, 0.996), (0.034, 0.186)]],
    "ك0+": [[(0.93, 1.0), (0.014, 0.075)]],
    "ك1": [[(0.09, 0.6), (0.196, 0.523), (0.089, 0.052)], [(0.995, 1.0), (0.09, 0.6)]],
    "ك2": [[(0.935, 0.047), (0.423, 0.299), (0.06, 0.56), (0.423, 0.299), (0.054, 0.047)], [(0.842, 1.0), (0.06, 0.56)]],
    "ك3": [[(0.939, 0.119), (0.783, 0.281), (0.732, 1.0), (0.783, 0.281), (0.086, 0.484)]],
    "ل0": [[(0.782, 1.0), (0.806, 0.878), (0.141, 0.429)]],
    "ل1": [[(0.673, 0.993), (0.714, 0.853), (0.173, 0.059)]],
    "ل2": [[(0.89, 0.06), (0.521, 0.207), (0.411, 1.0), (0.521, 0.207), (0.11, 0.06)]],
    "ل3": [[(0.91, 0.378), (0.734, 0.409), (0.635, 1.0), (0.734, 0.409), (0.113, 0.392)]],
    "م0": [[(0.254, 0.828), (0.19, 0.01)]],
    "م1": [[(0.553, 0.466), (0.6, 0.8), (0.98, 0.6), (0.7, 0.42), (0.553, 0.466), (0.106, 0.136)]],
    "م2": [[(0.898, 0.268), (0.673, 0.354), (0.592, 0.232), (0.362, 0.463), (0.5, 0.85), (0.673, 0.354), (0.592, 0.232), (0.362, 0.463), (0.092, 0.268)]],
    "م3": [[(0.904, 0.791), (0.621, 0.806), (0.45, 0.8), (0.215, 0.83), (0.45, 0.96), (0.621, 0.806), (0.45, 0.8), (0.215, 0.83), (0.147, 0.004)]],
    "ن0": [[(0.801, 1.0), (0.134, 0.714)]],
    "ن3": [[('F', 0.95, 0.76), (0.806, 0.741), (0.727, 0.989), (0.806, 0.741), (0.11, 0.751)]],
    "ه0": [[(0.382, 0.819), (0.08, 0.4), (0.5, 0.12), (0.93, 0.5), (0.382, 0.819)]],
    "ه1": [[(0.495, 0.77), (0.626, 0.708), (0.97, 0.4), (0.571, 0.273), (0.39, 0.28), (0.28, 0.55), (0.495, 0.77), (0.626, 0.708), (0.62, 0.5), (0.571, 0.273), (0.39, 0.28), (0.099, 0.093)]],
    "ه2": [[(0.913, 0.439), (0.609, 0.418), (0.467, 0.444), (0.402, 0.444), (0.293, 0.434), (0.35, 0.75), (0.598, 0.898), (0.467, 0.444), (0.609, 0.418), (0.72, 0.2), (0.5, 0.07), (0.33, 0.4), (0.103, 0.439)]],
    "ه3": [[(0.885, 0.098), (0.513, 0.421), (0.442, 0.695), (0.449, 0.994), (0.442, 0.695), (0.08, 0.3), (0.513, 0.421)]],
    "و0": [[(0.927, 0.729), (0.72, 0.66), (0.65, 0.8), (0.8, 0.95), (0.927, 0.729), (0.018, 0.053)]],
    "و2": [[(0.918, 0.651), (0.794, 0.651), (0.55, 0.68), (0.5, 0.8), (0.65, 0.95), (0.778, 0.651), (0.015, 0.058)]],
    "ي0": [[(0.975, 0.786), (0.113, 0.686)]],
    "ي3": [[(0.934, 0.905), (0.111, 0.94)]],
    "ء0": [[(0.628, 0.664), (0.389, 0.327), (0.982, 0.478), (0.389, 0.327), (0.018, 0.027)]],
    "أ0": [[(0.389, 0.988), (0.639, 0.012)]],
    "أ0+": [[(0.627, 0.671), (0.386, 0.341), (0.988, 0.494), (0.386, 0.341), (0.024, 0.047)]],
    "أ2": [[(0.818, 0.059), (0.121, 1.0)]],
    "أ2+": [[(0.633, 0.679), (0.38, 0.346), (1.0, 0.5), (0.38, 0.346), (0.025, 0.051)]],
    "إ0": [[(0.351, 1.0), (0.703, 0.004)]],
    "آ0+": [[(0.983, 0.942), (0.009, 0.077)]],
    "ؤ2": [[(0.915, 0.649), (0.778, 0.649), (0.55, 0.68), (0.5, 0.8), (0.62, 0.95), (0.778, 0.649), (0.009, 0.059)]],
    "ئ1": [[(0.817, 0.991), (0.118, 0.139)]],
    "ئ2": [[(0.909, 0.208), (0.645, 0.681), (0.66, 0.958), (0.645, 0.681), (0.091, 0.208)]],
}


class Face:
    def __init__(self):
        self.tt = TTFont(FONT)
        self.glyphs = self.tt.getGlyphSet()
        self.order = self.tt.getGlyphOrder()
        self.font = hb.Font(hb.Face(hb.Blob.from_file_path(str(FONT))))

    def shape(self, letter, form):
        text = [letter, letter + ZWJ, ZWJ + letter + ZWJ, ZWJ + letter][form]
        buffer = hb.Buffer()
        buffer.add_str(text)
        buffer.direction, buffer.script, buffer.language = "rtl", "Arab", "ar"
        hb.shape(self.font, buffer, {})
        x, out = 0, []
        for info, pos in zip(buffer.glyph_infos, buffer.glyph_positions):
            name = self.order[info.codepoint]
            if name != "space":
                out.append((name, x + pos.x_offset, pos.y_offset))
            x += pos.x_advance
        return out, x

    def contours(self, letter, form):
        """Each contour as (flat points, path commands), and the form's advance."""
        placed, advance = self.shape(letter, form)
        out = []
        for name, ox, oy in placed:
            pen = DecomposingRecordingPen(self.glyphs)
            self.glyphs[name].draw(pen)
            flat, path = [], []
            for op, args in pen.value:
                args = [(x + ox, y + oy) for x, y in args]
                if op == "moveTo":
                    flat, path = [args[0]], [("M", args[0])]
                elif op == "lineTo":
                    flat.append(args[0])
                    path.append(("L", args[0]))
                elif op == "qCurveTo":
                    start = flat[-1]
                    offs, last = args[:-1], args[-1]
                    for i, c in enumerate(offs):
                        end = last if i == len(offs) - 1 else ((c[0] + offs[i + 1][0]) / 2, (c[1] + offs[i + 1][1]) / 2)
                        for k in range(1, 11):
                            u = k / 10
                            flat.append(tuple((1 - u) ** 2 * start[a] + 2 * u * (1 - u) * c[a] + u * u * end[a] for a in (0, 1)))
                        path.append(("Q", c, end))
                        start = end
                elif op == "curveTo":
                    sys.exit(f"{name}: a cubic outline; this face has none")
                elif op in ("closePath", "endPath"):
                    out.append((flat, path))
        return out, advance


def area(c):
    return sum(c[i - 1][0] * c[i][1] - c[i][0] * c[i - 1][1] for i in range(len(c))) / 2


def box(c):
    xs, ys = [p[0] for p in c], [p[1] for p in c]
    return min(xs), min(ys), max(xs), max(ys)


def parts(contours):
    """The outline's separate pieces, biggest first: [outer, hole, hole ...]."""
    flats = sorted((c for c, _ in contours), key=lambda c: -abs(area(c)))
    sign = np.sign(area(flats[0]))
    pieces = [[c] for c in flats if np.sign(area(c)) == sign]
    for hole in (c for c in flats if np.sign(area(c)) != sign):
        b = box(hole)
        inside = [p for p in pieces if box(p[0])[0] <= b[0] and box(p[0])[1] <= b[1] and box(p[0])[2] >= b[2] and box(p[0])[3] >= b[3]]
        if inside:
            min(inside, key=lambda p: abs(area(p[0]))).append(hole)
    return pieces


def is_dots(piece):
    b = box(piece[0])
    return len(piece) == 1 and abs(area(piece[0])) < 70000 and (
        max(b[2] - b[0], b[3] - b[1]) < 260 or (b[3] - b[1] < 275 and 400 < b[2] - b[0] < 480 and abs(area(piece[0])) < 62000 and abs(area(piece[0])) > 50000))


def signature(piece):
    b = box(piece[0])
    return (round((b[2] - b[0]) / 12), round((b[3] - b[1]) / 12), round(sum(area(c) for c in piece) / 4000))


class Skeleton:
    def __init__(self, piece):
        self.b = b = box(piece[0])
        w, h = int((b[2] - b[0]) / PX) + 2 * PAD, int((b[3] - b[1]) / PX) + 2 * PAD
        image = Image.new("1", (w * 4, h * 4), 0)
        draw = ImageDraw.Draw(image)
        at = lambda p: (((p[0] - b[0]) / PX + PAD) * 4, ((b[3] - p[1]) / PX + PAD) * 4)
        draw.polygon([at(p) for p in piece[0]], fill=1)
        for hole in piece[1:]:
            draw.polygon([at(p) for p in hole], fill=0)
        self.ink = np.array(image, dtype=float).reshape(h, 4, w, 4).mean((1, 3)) > 0.5
        self.points = {tuple(int(v) for v in p) for p in np.argwhere(skeletonize(self.ink))}
        self.w, self.h = w, h

    def next(self, p):
        out = []
        for i in (-1, 0, 1):
            for j in (-1, 0, 1):
                q = (p[0] + i, p[1] + j)
                if (i or j) and q in self.points and not (i and j and ((q[0], p[1]) in self.points or (p[0], q[1]) in self.points)):
                    out.append(q)
        return out

    def way(self, a, b):
        import heapq
        best, back, heap = {a: 0.0}, {}, [(0.0, a)]
        while heap:
            d, p = heapq.heappop(heap)
            if p == b:
                break
            if d > best[p]:
                continue
            for q in self.next(p):
                n = d + math.dist(p, q)
                if n < best.get(q, 1e9):
                    best[q], back[q] = n, p
                    heapq.heappush(heap, (n, q))
        out = [b]
        while out[-1] != a:
            out.append(back[out[-1]])
        return out[::-1]

    def stroke(self, route):
        stops = []
        for point in route:
            free, (x, y) = point[0] == F, point[-2:]
            at = (PAD + (1 - y) * (self.h - 2 * PAD), PAD + x * (self.w - 2 * PAD))
            stops.append((free, at if free else min(self.points, key=lambda p: (p[0] - at[0]) ** 2 + (p[1] - at[1]) ** 2)))
        path = [stops[0][1]]
        for (free_a, a), (free_b, b) in zip(stops, stops[1:]):
            if free_a or free_b:
                n = max(2, int(math.dist(a, b)))
                path += [(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n) for i in range(1, n + 1)]
            else:
                path += self.way(a, b)[1:]
        line = resample(smooth(np.array(path, float)) * PX, STEP)
        return [(self.b[0] - PAD * PX + float(c), self.b[3] + PAD * PX - float(r)) for r, c in line]


def resample(line, step):
    along = np.r_[0, np.cumsum(np.hypot(*np.diff(line, axis=0).T))]
    at = np.linspace(0, along[-1], max(1, int(round(along[-1] / step))) + 1)
    return np.c_[np.interp(at, along, line[:, 0]), np.interp(at, along, line[:, 1])]


def smooth(line, sigma=5.0, reach=7):
    """The staircase of pixels taken off, but not the sharp turns: a tooth's tip stays a tip."""
    line = resample(line, 1.0)
    n, sharp = len(line), []
    for i in range(reach, n - reach):
        a, b = line[i] - line[i - reach], line[i + reach] - line[i]
        c = float(np.dot(a, b) / (np.linalg.norm(a) * np.linalg.norm(b) + 1e-9))
        if c < -0.35:
            sharp.append((c, i))
    turns = []
    for _, i in sorted(sharp):
        if all(abs(i - t) > reach * 1.6 for t in turns):
            turns.append(i)
    cuts, out = [0] + sorted(turns) + [n - 1], []
    for a, b in zip(cuts, cuts[1:]):
        run = line[a:b + 1]
        k = min(int(sigma * 3), len(run) - 1)
        # reflected through its own ends, which stay where they are
        wide = np.vstack([2 * run[0] - run[k:0:-1], run, 2 * run[-1] - run[-2:-k - 2:-1]])
        g = np.exp(-0.5 * (np.arange(-k, k + 1) / sigma) ** 2)
        g /= g.sum()
        soft = np.c_[np.convolve(wide[:, 0], g, "valid"), np.convolve(wide[:, 1], g, "valid")]
        out.append(soft if not out else soft[1:])
    return np.vstack(out)


def dots(pieces):
    """The centers of the dots, right to left, the lone top one of three last."""
    out = []
    for piece in sorted(pieces, key=lambda p: -(box(p[0])[2] - box(p[0])[0])):
        x0, y0, x1, y1 = box(piece[0])
        y = (y0 + y1) / 2
        out += [(x1 - (x1 - x0) * 0.26, y), (x0 + (x1 - x0) * 0.26, y)] if x1 - x0 > 300 else [((x0 + x1) / 2, y)]
    return out


def build():
    face, routes = Face(), {}
    for key, strokes in ROUTES.items():
        pieces = [p for p in parts(face.contours(key[0], int(key[1]))[0]) if not is_dots(p)]
        routes[signature(pieces[key.count("+")])] = strokes
    letters = {}
    for letter in ALPHABET + SPECIAL:
        entry = {}
        for form, name in enumerate(FORMS):
            if (letter == "ء" and form) or (letter in NO_JOIN and form in (1, 2)):
                continue
            contours, advance = face.contours(letter, form)
            pieces = parts(contours)
            strokes = []
            for piece in (p for p in pieces if not is_dots(p)):
                mark = signature(piece)
                near = [r for r in routes if all(abs(r[i] - mark[i]) <= 1 for i in range(3))]
                if not near:
                    sys.exit(f"{letter} {name}: a shape with no route {mark}")
                skeleton = Skeleton(piece)
                best = min(near, key=lambda r: sum(abs(r[i] - mark[i]) for i in range(3)))
                strokes += [skeleton.stroke(route) for route in routes[best]]
            entry[name] = {
                "w": advance,
                "o": "".join(c[0] + " ".join(f"{round(p[0])} {round(p[1])}" for p in c[1:]) for _, path in contours for c in path + [("Z",)]),
                "s": [[round(v) for p in s for v in p] for s in strokes],
                "d": [[round(x), round(y)] for x, y in dots([p for p in pieces if is_dots(p)])],
            }
            check(letter, name, pieces, entry[name])
        letters[letter] = entry
    return {"v": 1, "letters": letters}


def check(letter, name, pieces, entry):
    """The strokes stay in the letter, and a pen as wide as its line inks it."""
    boxes = [box(p[0]) for p in pieces]
    x0, y0 = min(b[0] for b in boxes) - 100, min(b[1] for b in boxes) - 100
    w, h = int((max(b[2] for b in boxes) + 100 - x0) / PX), int((max(b[3] for b in boxes) + 100 - y0) / PX)
    image = Image.new("1", (w, h), 0)
    draw = ImageDraw.Draw(image)
    at = lambda p: ((p[0] - x0) / PX, (p[1] - y0) / PX)
    for piece in pieces:
        for i, c in enumerate(piece):
            draw.polygon([at(p) for p in c], fill=0 if i else 1)
    ink = np.array(image)
    room = distance_transform_edt(ink)
    traced = Image.new("1", (w, h), 0)
    pen = ImageDraw.Draw(traced)
    points = inside = 0
    for s in entry["s"]:
        for p in zip(s[::2], s[1::2]):
            c, r = at(p)
            points += 1
            inside += bool(ink[min(h - 1, int(r)), min(w - 1, int(c))])
            radius = 90 / PX
            pen.ellipse([c - radius, r - radius, c + radius, r + radius], fill=1)
    for p in entry["d"]:
        c, r = at(p)
        assert ink[int(r), int(c)], f"{letter} {name}: a dot off its dot"
        pen.ellipse([c - 130 / PX, r - 130 / PX, c + 130 / PX, r + 130 / PX], fill=1)
    covered = (np.array(traced) & ink).sum() / ink.sum()
    if inside / points < 0.95 or covered < 0.9:
        sys.exit(f"{letter} {name}: {inside / points:.0%} of the strokes inside, {covered:.0%} of the letter covered")
    check.worst = min(check.worst, (covered, letter, name))
    check.stray = min(check.stray, (inside / points, letter, name))


check.worst = check.stray = (1.0, "", "")


def main():
    pack = build()
    raw = json.dumps(pack, ensure_ascii=False, separators=(",", ":")).encode()
    forms = sum(len(v) for v in pack["letters"].values())
    print(f"{len(pack['letters'])} letters, {forms} forms, {sum(len(f['s']) for v in pack['letters'].values() for f in v.values())} strokes; "
          f"least covered {check.worst}, least inside {check.stray}")
    if "--check" in sys.argv:
        shipped = lzma.decompress(OUT.read_bytes())
        sys.exit(0 if shipped == raw else "LetterStrokes.json.xz is not what this script builds")
    OUT.write_bytes(lzma.compress(raw, format=lzma.FORMAT_XZ, preset=9 | lzma.PRESET_EXTREME))
    print(f"{OUT.name}: {OUT.stat().st_size:,} bytes ({len(raw):,} raw)")


if __name__ == "__main__":
    main()
