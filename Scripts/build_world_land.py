#!/usr/bin/env python3
"""Build Resources/Data/Islam/WorldLand.bin: the world's coastlines, for Flight Mode's globe.

Abu, 2026-12-12: "would be cool if u can download Apple Maps on the zoomed out see the whole globe and I
can see where I am on the plane. How much storage? Just from far away". An app cannot download Apple's
maps (MapKit has no offline download for third-party apps, and the Maps app's own offline regions stop
far short of a hemisphere), so the globe is drawn from this file instead: land outlines only, which is
all a view of the whole Earth shows. It needs no network, which is the point in the air.

Source: Natural Earth, 1:50m "land" (public domain, naturalearthdata.com). Download
    https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson/ne_50m_land.geojson
and pass its path:

    python3 -I Scripts/build_world_land.py /path/to/ne_50m_land.geojson
    ./Scripts/compress_shipped.py --codec lzfse Resources/Data/Islam/WorldLand.bin

What is kept: every outline of at least MIN_AREA square kilometres, thinned (Douglas-Peucker) until no
dropped point lay more than TOLERANCE degrees from the line. At a globe 200 points across, a point of
screen is about 60 km, so 0.05 degrees (5 km) is finer than a pixel. The one hole in the data, the
Caspian Sea, is kept as a hole.

The file (little-endian), read by `WorldLand` in iPhone/Adhan/Location/FlightGlobe.swift:
    "WLND"  u16 version (1)  u16 ring count
    per ring:  u16 point count  u8 flags (1 = a hole)  u8 0
               point count x (i16 longitude, i16 latitude), hundredths of a degree
A ring's last point is not repeated; the reader closes it.
"""
import json
import math
import os
import struct
import sys

TOLERANCE = 0.05
MIN_AREA = 400.0
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Resources", "Data", "Islam", "WorldLand.bin")


def area_km2(ring):
    total = 0.0
    for (x1, y1), (x2, y2) in zip(ring, ring[1:]):
        total += math.radians(x2 - x1) * (2 + math.sin(math.radians(y1)) + math.sin(math.radians(y2)))
    return abs(total * 6371.0 ** 2 / 2)


def thinned(points, tolerance):
    if len(points) < 3:
        return points
    keep = [False] * len(points)
    keep[0] = keep[-1] = True
    stack = [(0, len(points) - 1)]
    while stack:
        a, b = stack.pop()
        ax, ay = points[a]
        bx, by = points[b]
        dx, dy = bx - ax, by - ay
        length = dx * dx + dy * dy
        worst, at = -1.0, -1
        for i in range(a + 1, b):
            px, py = points[i]
            if length == 0:
                d = (px - ax) ** 2 + (py - ay) ** 2
            else:
                t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / length))
                d = (px - ax - t * dx) ** 2 + (py - ay - t * dy) ** 2
            if d > worst:
                worst, at = d, i
        if worst > tolerance * tolerance:
            keep[at] = True
            stack.append((a, at))
            stack.append((at, b))
    return [p for p, k in zip(points, keep) if k]


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    with open(sys.argv[1], encoding="utf-8") as handle:
        features = json.load(handle)["features"]
    rings = []
    for feature in features:
        geometry = feature["geometry"]
        polygons = [geometry["coordinates"]] if geometry["type"] == "Polygon" else geometry["coordinates"]
        for polygon in polygons:
            if area_km2(polygon[0]) < MIN_AREA:
                continue
            for index, ring in enumerate(polygon):
                if index > 0 and area_km2(ring) < MIN_AREA:
                    continue
                points = thinned([(float(x), float(y)) for x, y in ring], TOLERANCE)
                if points[0] == points[-1]:
                    points = points[:-1]
                quantized = []
                for x, y in points:
                    q = (max(-18000, min(18000, round(x * 100))), max(-9000, min(9000, round(y * 100))))
                    if not quantized or quantized[-1] != q:
                        quantized.append(q)
                if len(quantized) >= 3 and len(quantized) < 65536:
                    rings.append((1 if index > 0 else 0, quantized))
    # Largest first: the continents are what a reader looks for, and what is drawn first.
    rings.sort(key=lambda ring: -len(ring[1]))
    blob = bytearray(b"WLND")
    blob += struct.pack("<HH", 1, len(rings))
    for flags, points in rings:
        blob += struct.pack("<HBB", len(points), flags, 0)
        for x, y in points:
            blob += struct.pack("<hh", x, y)
    with open(OUT, "wb") as handle:
        handle.write(blob)
    print(f"{len(rings)} rings, {sum(len(p) for _, p in rings)} points, {len(blob)} bytes -> {os.path.normpath(OUT)}")


if __name__ == "__main__":
    main()
