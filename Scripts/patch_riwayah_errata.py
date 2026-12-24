#!/usr/bin/env python3
"""Apply the corrections in Scripts/riwayah_errata.json to the twelve riwayah texts lifted from print.

    python3 Scripts/patch_riwayah_errata.py            # patch, rebuild qiraah.solidpack, verify
    python3 Scripts/patch_riwayah_errata.py --dry-run  # count what would change, write nothing
    python3 Scripts/patch_riwayah_errata.py --check    # fail unless every correction is in the texts

The twelve texts (Hisham, Ibn Dhakwan, Khalaf, Khallad, ad-Duri and Abu al-Harith from al-Kisai, Ibn
Wardan, Ibn Jammaz, Ruways, Rawh, Ishaq, Idris) were lifted by machine from the printed volumes, and
the lifting lost or misplaced marks: a shaddah on a joined first letter, the long-a sign on a hamza,
the dot of a softened hamza, a tanween, an imalah dot. The list was built on 2026-12-23 and every row
was checked against the print itself, not against another text:

  * the shaddah rows against the outline of each printed glyph (the shaddah is one fixed contour in
    the print's fonts), in a sweep of every word of all twelve volumes;
  * the long-a hamza and the softened-hamza rows against the glyph the print draws there, and the
    new spelling is the one the seven verified texts use for that same shape;
  * the single-word rows on the page.

A reason that ends "(print slip ...)" marks a word the printed page itself sets wrong; those follow
the sister narrator's volume, the same word elsewhere in the same volume and the verified texts.
Docs/Quran/Qiraat Sources Audit.md has the method, the counts and what is still open.

A row names a word by surah, the text's OWN ayah number (the counts differ between readers) and its
place in the ayah split on spaces, with the word as it was and as it should be. A word that already
has the new spelling is left alone, so a second run changes nothing; anything else at that place
stops the run before a file is written. No row joins or splits words, so the word counts that the
print-line packs, the wasl-sign codes and the print flags are keyed by do not move.

After a run: rebuild the wasl-sign codes (Quran-Tajweed-Engine/scripts/al-islam/build_wasl_signs.py
--app <this repo>), export QiraatPlaces.json.xz again (-exportQiraatPlaces) and run the Qiraat tests.

These corrections live in the app's copy of the texts. Emitting the texts again from the lifting
pipeline (Quran-Tajweed-Engine/sources/Qiraat/_staging-riwayat) would undo them: run this after it.
"""
from __future__ import annotations

import json
import pathlib
import sys
import zlib

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import build_solidpacks  # noqa: E402

ROOT = HERE.parent
DATA = ROOT / "Resources" / "Data" / "Quran"
ERRATA = HERE / "riwayah_errata.json"


def dumps(obj) -> bytes:
    return json.dumps(obj, ensure_ascii=False, separators=(",", ":")).encode("utf-8")


def inflate(raw: bytes) -> bytes:
    return zlib.decompressobj(-zlib.MAX_WBITS).decompress(raw)


def deflate(payload: bytes) -> bytes:
    packer = zlib.compressobj(9, zlib.DEFLATED, -zlib.MAX_WBITS)
    return packer.compress(payload) + packer.flush()


def patch(name: str, rows: list, reasons: list[str], write: bool) -> tuple[int, int]:
    """Returns (words changed, words that already had the new spelling)."""
    path = DATA / f"{name}.json.deflate"
    payload = inflate(path.read_bytes())
    data = json.loads(payload)
    if dumps(data) != payload:
        raise SystemExit(f"{path.name}: not the compact JSON this script knows how to rewrite losslessly")
    ayahs = {(int(surah), ayah["id"]): ayah for surah, rows_ in data.items() for ayah in rows_}
    split: dict[tuple[int, int], list[str]] = {}
    changed = already = 0
    for surah, ayah, index, old, new, reason in rows:
        key = (surah, ayah)
        if key not in ayahs:
            raise SystemExit(f"{name} {surah}:{ayah}: no such ayah")
        words = split.setdefault(key, ayahs[key]["text"].split(" "))
        if index >= len(words):
            raise SystemExit(f"{name} {surah}:{ayah}: no word {index}")
        if words[index] == new:
            already += 1
        elif words[index] == old:
            words[index] = new
            changed += 1
        else:
            raise SystemExit(f"{name} {surah}:{ayah} word {index}: found {words[index]}, expected {old} "
                             f"(to become {new}: {reasons[reason]})")
    if changed and write:
        for key, words in split.items():
            ayahs[key]["text"] = " ".join(words)
        path.write_bytes(deflate(dumps(data)))
    return changed, already


def main() -> None:
    dry_run, check = "--dry-run" in sys.argv, "--check" in sys.argv
    errata = json.loads(ERRATA.read_text(encoding="utf-8"))
    reasons = errata["reasons"]
    total = pending = 0
    for name, rows in errata["texts"].items():
        changed, already = patch(name, rows, reasons, write=not (dry_run or check))
        total += len(rows)
        pending += changed
        print(f"  {name:18} {len(rows):4} corrections: {changed} {'to apply' if dry_run or check else 'applied'}, {already} already in the text")
    print(f"{total} corrections in {len(errata['texts'])} texts")
    if check:
        if pending:
            raise SystemExit(f"ERROR: {pending} corrections are not in the texts; run Scripts/patch_riwayah_errata.py")
        print("every correction is in the texts")
        return
    if dry_run or not pending:
        return
    # Only the pack these texts go into: the other families have their own builders and owners.
    build_solidpacks.build("qiraah.solidpack", build_solidpacks.FAMILIES["qiraah.solidpack"])
    print("next: build_wasl_signs.py --app (engine checkout), -exportQiraatPlaces, the Qiraat tests")


if __name__ == "__main__":
    main()
