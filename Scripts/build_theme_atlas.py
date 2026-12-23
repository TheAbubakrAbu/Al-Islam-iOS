#!/usr/bin/env python3
"""Build Resources/Data/Islam/ThemeAtlas.json.xz: the Theme Atlas Ask AI opens a subject with.

    build_theme_atlas.py [--check] [--labels-only]

The Atlas joins the labels the app already ships (Quran themes and topics, titled passages, hadith
chapter headings and books, Encyclopedia subjects) with the themes written by hand in
Scripts/theme_atlas/*.json, ranks each shelf's members, and writes the stem index both sides match
on (Scripts/askai_atlas.py holds the model and the reference resolver; the app's ThemeAtlas.swift
mirrors it). Run Scripts/verify_theme_atlas.py first: a theme with a problem is not shipped.

`--labels-only` leaves the hand-written themes out (the source labels alone), to measure what
they add. `--check` builds and compares with the shipped file without writing (exit 1 when they differ), for
the corpus checks.

Rebuild after: a change to any hadith pack, to the chapter headings, to the Quran themes, to
Scripts/theme_atlas, or to the app's stemmer (AskAIWords in AskAIPassageSearch.swift).
"""

import json
import lzma
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import askai_atlas  # noqa: E402
import askai_packs as packs  # noqa: E402

OUT = packs.DATA / "Islam" / "ThemeAtlas.json.xz"


def xz_compress(body: bytes) -> bytes:
    """An xz stream the app's Compression framework reads (COMPRESSION_LZMA), as the other packs."""
    dict_size = 1 << 16
    while dict_size < len(body) and dict_size < (1 << 26):
        dict_size <<= 1
    filters = [{"id": lzma.FILTER_LZMA2, "preset": 9 | lzma.PRESET_EXTREME, "dict_size": dict_size}]
    return lzma.compress(body, format=lzma.FORMAT_XZ, check=lzma.CHECK_CRC32, filters=filters)


def main(argv):
    atlas = askai_atlas.Atlas(authored="--labels-only" not in argv)
    if atlas.authored_problems:
        for line in atlas.authored_problems:
            print("authored theme:", line)
        print("Fix these first (Scripts/verify_theme_atlas.py).")
        return 1
    body = json.dumps(atlas.pack(), ensure_ascii=False, separators=(",", ":"), sort_keys=True).encode("utf-8")
    if "\u2014".encode("utf-8") in body:
        print("a long dash in the pack")
        return 1
    if "--check" in argv:
        current = lzma.decompress(OUT.read_bytes()) if OUT.is_file() else b""
        same = current == body
        print(f"{OUT.name}: {'up to date' if same else 'OUT OF DATE (run Scripts/build_theme_atlas.py)'}")
        return 0 if same else 1
    blob = xz_compress(body)
    OUT.write_bytes(blob)
    kinds = {}
    for shelf in atlas.shelves:
        kinds[askai_atlas.KINDS[shelf.kind]] = kinds.get(askai_atlas.KINDS[shelf.kind], 0) + 1
    print(f"{OUT.name}: {len(body):,} raw -> {len(blob):,} xz; " + ", ".join(f"{n} {k}" for k, n in kinds.items()))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
