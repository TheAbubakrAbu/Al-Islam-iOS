#!/usr/bin/env python3
"""Write the Arabic search text of the hadith packs again with the app's own fold, and renew what is stamped with it.

Every .hpk holds, beside each hadith, its Arabic and its English as the search reads them (`HadithFold`), and the app
trusts that text only while the fold's fingerprint in the pack is its own. So after a change to the Arabic half of
iPhone/Hadith/Models/HadithFold.swift (a copy of Hadith-JSON-Engine/tools/pack/HadithFold.swift: change both) the packs
have to be folded again. This compiles that very file and folds the Arabic of every hadith and chapter name with it.
What the reader sees in a pack is never touched, nor is the English search text, which holds more than a fold makes
(transliteration_packs.py adds the other spellings of a chapter's name). `--check` writes nothing and fails when a pack
is not what the fold makes.

A pack's size changes with its search text, and two files name the sizes of the packs they were built from: the typo
list (HadithVocabulary.txt.xz) and the vectors of the AI search (hadith-all.svec.lzfse). Both are made of the English,
which stays, so only the stamp is renewed; a stamp that was stale before is left for a new export from the app
(build_hadith_vocabulary.py; Performance Guide, section 15).

    python3 Scripts/refold_hadith_packs.py            # about a minute
    python3 Scripts/refold_hadith_packs.py --check

After it: build_hadith_search_parts.py and build_hadith_lexicon.py (both hold the fold in Python), then
verify_tilawa_packs.py.
"""
import argparse
import hashlib
import json
import lzma
import multiprocessing
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_hadith_vocabulary as vocabulary
import compress_shipped as shipped
import reblock_packs as packs

ROOT = Path(__file__).resolve().parent.parent
HADITH = ROOT / "Resources/Data/Hadith"
VECTORS = ROOT / "Resources/Data/Semantic/hadith-all.svec"
FOLD = ROOT / "iPhone/Hadith/Models/HadithFold.swift"
MAIN = """
import Foundation
let input = try! Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
var out = Data(String(HadithFold.foldFingerprint, radix: 16).utf8)
for text in input.split(separator: 0, omittingEmptySubsequences: false) {
    out.append(0)
    out.append(contentsOf: HadithFold.arabic(String(decoding: text, as: UTF8.self)).utf8)
}
try! out.write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
"""


def folds(tool, texts):
    """The fingerprint, and the Arabic fold of each text, by the compiled fold."""
    with tempfile.TemporaryDirectory() as folder:
        source, target = Path(folder) / "in", Path(folder) / "out"
        source.write_bytes(b"\0".join(texts))
        subprocess.run([tool, source, target], check=True)
        fingerprint, *out = target.read_bytes().split(b"\0")
    assert len(out) == len(texts)
    return int(fingerprint, 16), out


def refold(job):
    tool, path, write = job
    old = path.read_bytes()
    pack = packs.Hpk(old)
    rows, stored = pack.text_rows(), pack.search_rows()
    fingerprint, made = folds(tool, [r[0] for r in rows] + [strings[0] for _, _, _, strings in pack.chapters])
    arabic, names, english = made[:len(rows)], made[len(rows):], [s[1] for s in stored]
    changed = sum(a != s[0] for a, s in zip(arabic, stored))
    changed_names = sum(name != strings[2] for name, (_, _, _, strings) in zip(names, pack.chapters))
    if not (changed or changed_names or fingerprint != pack.fold_fp):
        return path.stem, 0, 0, None
    if not write:
        return path.stem, changed, changed_names, "stale"
    pack.fold_fp = fingerprint
    spans = [[] for _ in pack.blocks]
    for row, record in enumerate(pack.rows):
        spans[record[5]].append(row)
    for block, members in zip(pack.blocks, spans):
        assert members == list(range(block["first_row"], block["first_row"] + len(members)))
        a = b"".join(arabic[row] + b"\0" for row in members)
        e = b"".join(english[row] + b"\0" for row in members)
        lengths = [len(arabic[row]) for row in members] + [len(english[row]) for row in members]
        block["search"] = struct.pack(f"<II{len(lengths)}I", len(members), len(a), *lengths) + a + e
    chapters = [(*head, [strings[0], strings[1], name, strings[3]]) for (*head, strings), name in zip(pack.chapters, names)]
    pack.eager = bytearray(b"".join(map(packs.string_field, pack.titles)) + struct.pack("<I", len(chapters)) + b"".join(
        struct.pack("<iII", *head) + b"".join(map(packs.string_field, strings)) for *head, strings in chapters
    ) + bytes(pack.eager[pack.hadith_records_offset - 4:]))
    new = pack.serialize()
    again = packs.Hpk(new)
    assert again.text_rows() == rows and again.search_rows() == list(zip(arabic, english)) and again.rows == pack.rows
    assert again.titles == pack.titles and again.chapters == chapters
    return path.stem, changed, changed_names, new


def shelf_line():
    sizes = {p.stem: p.stat().st_size for p in HADITH.glob("*.hpk") if p.stem not in vocabulary.OFF_SHELF}
    return "hadith-all:" + ",".join(f"{slug}:{sizes[slug]}" for slug in sorted(sizes))


def vectors_stamp():
    """The vectors, and where the line naming their packs stands in them (its length is the u32 before it)."""
    raw = shipped.read_shipped(VECTORS)
    at = raw.index(b"hadith-all:")
    length = struct.unpack_from("<I", raw, at - 4)[0]
    return raw, at, length


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--check", action="store_true", help="write nothing; fail when anything is stale")
    write = not parser.parse_args().check
    raw, at, length = vectors_stamp()
    fresh_before = (raw[at:at + length].decode() == shelf_line(),
                    vocabulary.read_shipped(vocabulary.OUT)[0] == vocabulary.shelf_fingerprint())
    with tempfile.TemporaryDirectory() as folder:
        source = Path(folder) / "main.swift"
        source.write_text(MAIN)
        tool = Path(folder) / "fold"
        subprocess.run(["xcrun", "swiftc", "-O", FOLD, source, "-o", tool], check=True)
        jobs = [(str(tool), path, write) for path in sorted(HADITH.glob("*.hpk"), key=lambda p: -p.stat().st_size)]
        with multiprocessing.Pool(4) as pool:
            results = pool.map(refold, jobs, chunksize=1)
    stale = 0
    for slug, arabic, names, size in sorted(results, key=lambda result: result[0]):
        stale += size is not None
        print(f"{slug:22} hadiths {arabic:6}  chapter names {names:3}  {'' if size is None else size if size == 'stale' else len(size)}")
    if not write:
        print("up to date" if not stale and all(fresh_before) else f"STALE: {stale} packs, vectors and typo list fresh: {fresh_before}")
        sys.exit(1 if stale or not all(fresh_before) else 0)

    # Nothing is written before every book has been folded and read back.
    for slug, _, _, new in results:
        if new is not None:
            (HADITH / f"{slug}.hpk").write_bytes(new)
    manifest_path = HADITH / "manifest.json"
    manifest = json.loads(manifest_path.read_text())
    for entry in manifest["books"]:
        data = (HADITH / f"{entry['slug']}.hpk").read_bytes()
        entry["bytes"], entry["sha256"] = len(data), hashlib.sha256(data).hexdigest()
        manifest["foldFingerprint"] = f"{packs.Hpk(data).fold_fp:016x}"
    manifest["totalPackBytes"] = sum(entry["bytes"] for entry in manifest["books"])
    manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n")

    if not all(fresh_before):
        print("A stamp was stale before: export the typo list and the vectors from the app again.")
        return
    line = shelf_line().encode()
    shipped.write_shipped(VECTORS, raw[:at - 4] + struct.pack("<I", len(line)) + line + raw[at + length:])
    text = lzma.decompress(vocabulary.OUT.read_bytes()).decode()
    words = text.split("\n", 1)[1]
    vocabulary.OUT.write_bytes(lzma.compress((vocabulary.HEADER + vocabulary.shelf_fingerprint() + "\n" + words).encode(),
                                             preset=9 | lzma.PRESET_EXTREME))
    print("vectors and typo list stamped for", vocabulary.shelf_fingerprint())


if __name__ == "__main__":
    main()
