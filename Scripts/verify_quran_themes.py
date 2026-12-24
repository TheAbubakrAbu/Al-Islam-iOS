#!/usr/bin/env python3
"""Gate for ThematicTopics.json.xz + SurahSections.json.xz.

Checks the packs ON DISK: they inflate as raw deflate; every topic ayah ref and
every section range is a real ayah of this app's Quran; sections stay in order;
every one of the 114 surahs carries at least one passage; and (when the Tilawa
sources are reachable) a fresh build reproduces both packs byte for byte.

Run:  python3 Scripts/verify_quran_themes.py [tilawa-root]
"""

from __future__ import annotations

import importlib.util
import json
import pathlib
import subprocess
import sys
import lzma

ROOT = pathlib.Path(__file__).resolve().parent.parent

_spec = importlib.util.spec_from_file_location("b", ROOT / "Scripts" / "build_quran_themes.py")
_builder = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_builder)


def inflate(path: pathlib.Path):
    blob = path.read_bytes()
    return blob, json.loads(lzma.decompress(blob).decode("utf-8"))


def main() -> None:
    for p in (_builder.OUT_TOPICS, _builder.OUT_SECTIONS):
        if not p.exists():
            raise SystemExit(f"pack missing: {p}")

    counts = _builder.ayah_counts()
    problems: list[str] = []

    blob_t, topics = inflate(_builder.OUT_TOPICS)
    assignments = 0
    for topic in topics.get("topics", []):
        for field in ("id", "name", "ayahs"):
            if not topic.get(field):
                problems.append(f"topic {topic.get('id')}: missing {field}")
        for key in topic.get("ayahs", []):
            assignments += 1
            parts = key.split(":")
            try:
                surah, ayah = int(parts[0]), int(parts[1])
            except (ValueError, IndexError):
                problems.append(f"topic {topic.get('id')}: bad ref {key}")
                continue
            if surah not in counts or not 1 <= ayah <= counts[surah]:
                problems.append(f"topic {topic.get('id')}: unknown ayah {key}")

    blob_s, sections = inflate(_builder.OUT_SECTIONS)
    rows = 0
    for surah_key, entry in sections.items():
        surah = int(surah_key)
        if surah not in counts:
            problems.append(f"unknown surah {surah_key}")
            continue
        last_start = 0
        for row in entry.get("sections", []):
            rows += 1
            start, end = row[0], row[1]
            if not 1 <= start <= end <= counts[surah]:
                problems.append(f"surah {surah}: bad range {start}-{end}")
            if start < last_start:
                problems.append(f"surah {surah}: sections out of order at {start}")
            last_start = start
            if not (row[2] or row[3]):
                problems.append(f"surah {surah}: titleless section {start}-{end}")
            if len(row) > 4 and row[4] == 1:
                # The whole-surah row stands in for an outline, so it must be the only row and
                # must cover the surah end to end.
                if len(entry.get("sections", [])) != 1 or (start, end) != (1, counts[surah]):
                    problems.append(f"surah {surah}: whole-surah row is not the surah's one passage")
            if len(row) > 4 and row[4] not in (1, _builder.ADDED_ROW, _builder.WIDENED_ROW):
                problems.append(f"surah {surah}: unknown row marker {row[4]} at {start}-{end}")
            if len(row) > 4 and row[4] == _builder.WIDENED_ROW:
                # A widened row carries the range the source gave it (the outline prints that one):
                # a real range, inside the widened one and narrower than it.
                source = row[5:]
                if not (len(source) == 2 and all(isinstance(n, int) for n in source)
                        and start <= source[0] <= source[1] <= end and tuple(source) != (start, end)):
                    problems.append(f"surah {surah}: widened row {start}-{end} has no source range inside it")
            elif len(row) > 5:
                problems.append(f"surah {surah}: row {start}-{end} has elements nothing reads")

    # Every surah is washed by "Highlight Every Passage": al-Fatihah once had no passage at all,
    # because its only source row is an overview and overviews were dropped.
    for surah in sorted(counts):
        if not sections.get(str(surah), {}).get("sections"):
            problems.append(f"surah {surah}: no passage, so thematic highlighting skips it")

    # And every AYAH: the wash is by passage, and an ayah in none stayed bare between two washed
    # ones (76:4, and 19 more the outline skipped; see GAP_FILLS in the builder).
    for surah in sorted(counts):
        covered: set[int] = set()
        for row in sections.get(str(surah), {}).get("sections", []):
            covered.update(range(row[0], row[1] + 1))
        for ayah in range(1, counts[surah] + 1):
            if ayah not in covered:
                problems.append(f"{surah}:{ayah} is in no passage, so thematic highlighting leaves it bare")

    tilawa = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else _builder.DEFAULT_TILAWA
    if (tilawa / "assets" / "quran" / "thematic-topics.json").exists():
        # The builder writes over the shipped files, and a fresh build has none of the marks: put them back.
        try:
            subprocess.run([sys.executable, str(ROOT / "Scripts" / "build_quran_themes.py"), str(tilawa)],
                           check=True, capture_output=True)
            fresh_t, fresh_s = inflate(_builder.OUT_TOPICS)[1], inflate(_builder.OUT_SECTIONS)[1]
        finally:
            _builder.OUT_TOPICS.write_bytes(blob_t)
            _builder.OUT_SECTIONS.write_bytes(blob_s)
        sys.path.insert(0, str(ROOT / "Scripts"))
        import transliteration_marks  # noqa: F401  the packs' script imports it by name
        import transliteration_packs as marks
        if (marks.as_shipped("Quran/ThematicTopics.json.xz", fresh_t), marks.as_shipped("Quran/SurahSections.json.xz", fresh_s)) != (topics, sections):
            problems.append("packs do not match a fresh build from source")
    else:
        print(f"note: Tilawa sources not found at {tilawa} - skipped the rebuild check")

    if problems:
        print(f"FAILED: {len(problems)} problem(s)", file=sys.stderr)
        for line in problems[:20]:
            print(f"  {line}", file=sys.stderr)
        raise SystemExit(1)

    print(f"OK: {len(topics['topics'])} topics / {assignments:,} refs; "
          f"{len(sections)} surahs / {rows} section rows; all references valid")


if __name__ == "__main__":
    main()
