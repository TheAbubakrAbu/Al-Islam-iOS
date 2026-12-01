#!/usr/bin/env python3
"""Makes the app's page numbers follow the Hafs printed-mushaf PDF.

Abu, 2026-11-30: "Follow page order of Quran from hafs pdf, report all differences first."

The PDF (`Resources/Mushaf PDFs/01-asim-hafs.pdf.xz`) is set on the Madinah 1421 AH page layout
(`layout.json.xz` here, the same pages as the Islamweb Hafs edition). quran.qpk carried the 1441 AH
print's pages instead, which put 56 ayahs on the neighbouring page (36 pages held different ayahs
from the PDF page of the same number). This script reads the layout and rewrites, in quran.qpk:

  - every ayah's page (the page its words sit on; no ayah straddles two pages in this layout),
  - each surah's pageStart, pageEnd and numberOfPages (the pages its TEXT sits on: a surah whose
    name banner closes the previous page, as an-Nisa's does on page 76, still starts where its
    first ayah does).

Only the pack's eager section changes; the text blocks are copied byte for byte.

The pack is built from the engine's `Quran.json` (`../Quran-Tajweed-Engine/sources/`), which is
another repository, so this script leaves it alone unless asked: --engine writes the same numbers
there, so a later pack rebuild keeps them. Until that is run, a rebuild from the engine's JSON
would bring the 1441 AH pages back.

After --apply: `python3 Scripts/build_surah_page_lengths.py` (the surah lengths are measured from
the same layout), and refresh `MushafPageOrderTests.pageStarts` with --page-starts.

Usage: python3 Scripts/mushaf-pdf/sync_pack_pages.py                 report the differences
       python3 Scripts/mushaf-pdf/sync_pack_pages.py --apply         rewrite quran.qpk
       python3 Scripts/mushaf-pdf/sync_pack_pages.py --engine        rewrite the engine's Quran.json
       python3 Scripts/mushaf-pdf/sync_pack_pages.py --page-starts   print the 604 page-opening ayahs
"""
import json
import lzma
import struct
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
LAYOUT = HERE / "layout.json.xz"
PACK = ROOT / "Resources" / "Data" / "Quran" / "quran.qpk"
ENGINE_JSON = ROOT.parent / "Quran-Tajweed-Engine" / "sources" / "Quran.json"
TOTAL_PAGES = 604
HEADER = "<IHBBHHIIIIIQQ"
HEADER_SIZE = struct.calcsize(HEADER)  # 48
XZ_CHECKS = {0: lzma.CHECK_NONE, 1: lzma.CHECK_CRC32, 4: lzma.CHECK_CRC64, 10: lzma.CHECK_SHA256}


def layout_pages():
    """(surah, ayah) -> page, from the PDF's own line layout. Refuses a layout in which an ayah's
    words or its number sit on two pages: the app gives an ayah ONE page."""
    pages = json.loads(lzma.open(LAYOUT).read())["pages"]
    if sorted(map(int, pages)) != list(range(1, TOTAL_PAGES + 1)):
        sys.exit("the layout does not hold pages 1-604")
    page_of = {}
    for number in range(1, TOTAL_PAGES + 1):
        for line in pages[str(number)]:
            for surah, ayah, _ in line["words"]:
                if page_of.setdefault((surah, ayah), number) != number:
                    sys.exit(f"{surah}:{ayah} has words on pages {page_of[(surah, ayah)]} and {number}")
            for surah, ayah in line["ends"]:
                if page_of.get((surah, ayah)) != number:
                    sys.exit(f"{surah}:{ayah} is numbered on page {number}, away from its words")
    return page_of


class Pack:
    """quran.qpk, opened far enough to patch its page numbers (layout in QuranPack.swift)."""

    def __init__(self, path):
        self.raw = path.read_bytes()
        (magic, version, _, _, self.block_count, _, _, _,
         self.eager_offset, self.eager_length, self.eager_raw_length, _, _) = struct.unpack_from(HEADER, self.raw, 0)
        if magic != 0x4B505251 or version != 1:
            sys.exit(f"{path.name} is not a version 1 .qpk")
        self.blocks = [list(struct.unpack_from("<IIII", self.raw, HEADER_SIZE + 16 * i))
                       for i in range(self.block_count)]
        packed = self.raw[self.eager_offset:self.eager_offset + self.eager_length]
        if packed[:6] != b"\xfd7zXZ\x00":
            sys.exit("the eager section is not an xz stream")
        self.check = XZ_CHECKS[packed[7] & 0x0F]
        self.eager = bytearray(lzma.decompress(packed))
        if len(self.eager) != self.eager_raw_length:
            sys.exit("the eager section does not decode to its recorded length")
        self._index()

    def _index(self):
        """Byte offsets of every page field: per surah (pageStart, pageEnd, numberOfPages), per ayah."""
        pos = 0

        def u32():
            nonlocal pos
            value = struct.unpack_from("<I", self.eager, pos)[0]
            pos += 4
            return value

        def skip_string():
            nonlocal pos
            length = u32()  # read first: `pos += u32()` would add to the position from before the read
            pos += length

        self.surahs = []  # (id, ayah count, offset of pageStart)
        for _ in range(u32()):
            sid = u32()
            pos += 1  # makkan flag
            for _ in range(4):
                skip_string()
            ayah_count = u32()
            pages_at = pos
            for _ in range(8):  # pages start/end/count, juz first/last, revelation order, words, letters
                u32()
            pos += 1  # juz changes within the surah
            for _ in range(u32()):
                u32()
            for _ in range(u32()):
                skip_string()
            u32()  # first row
            self.surahs.append((sid, ayah_count, pages_at))
        rows = u32()
        self.ayah_page_at = {}
        row = 0
        for sid, ayah_count, _ in self.surahs:
            for ayah in range(1, ayah_count + 1):
                record = pos + 18 * row  # <IHHIIH: id, juz, page, words, letters, block
                if struct.unpack_from("<I", self.eager, record)[0] != ayah:
                    sys.exit(f"row {row} is not {sid}:{ayah}")
                self.ayah_page_at[(sid, ayah)] = record + 6
                row += 1
        if row != rows:
            sys.exit(f"the pack lists {rows} ayah rows, its surahs add up to {row}")

    def ayah_page(self, key):
        return struct.unpack_from("<H", self.eager, self.ayah_page_at[key])[0]

    def surah_pages(self, pages_at):
        return struct.unpack_from("<III", self.eager, pages_at)

    def rebuilt(self):
        """The pack's bytes with the patched eager section: header and block offsets follow the
        section's new compressed length, the text blocks are copied unchanged."""
        packed = lzma.compress(bytes(self.eager), format=lzma.FORMAT_XZ, check=self.check, preset=6)
        delta = len(packed) - self.eager_length
        header = bytearray(self.raw[:HEADER_SIZE])
        # Header: magic 0, version 4, codecs 6-7, block count 8, reserved 10, records 12, units 16,
        # eager offset 20, eager COMPRESSED length 24, eager raw length 28 (unchanged: same fields).
        struct.pack_into("<I", header, 24, len(packed))
        table = bytearray()
        for first, offset, clen, rlen in self.blocks:
            table += struct.pack("<IIII", first, offset + delta, clen, rlen)
        if self.eager_offset != HEADER_SIZE + 16 * self.block_count:
            sys.exit("the eager section does not follow the block table")
        return bytes(header) + bytes(table) + packed + self.raw[self.eager_offset + self.eager_length:]

    def write(self, path):
        """Verifies the rebuilt pack in a scratch file BEFORE it replaces the real one: it must open,
        hold the same eager bytes, and every text block must be the same bytes at its new offset."""
        out = self.rebuilt()
        scratch = path.with_suffix(".qpk.new")
        scratch.write_bytes(out)
        try:
            check = Pack(scratch)
            if bytes(check.eager) != bytes(self.eager):
                sys.exit("the rebuilt eager section does not read back as written")
            for (_, old_offset, clen, _), (_, new_offset, new_clen, rlen) in zip(self.blocks, check.blocks):
                block = check.raw[new_offset:new_offset + new_clen]
                if new_clen != clen or block != self.raw[old_offset:old_offset + clen]:
                    sys.exit("a text block moved or changed: the pack was not rebuilt correctly")
                if len(lzma.decompress(block)) != rlen:
                    sys.exit("a text block no longer decodes")
            scratch.replace(path)
        finally:
            if scratch.exists():
                scratch.unlink()


def main():
    page_of = layout_pages()
    pack = Pack(PACK)
    if set(page_of) != set(pack.ayah_page_at):
        sys.exit("the layout and the pack do not hold the same ayahs")

    if "--page-starts" in sys.argv:
        first = {}
        for key in sorted(page_of):
            first.setdefault(page_of[key], key)
        entries = [f"{first[p][0]}:{first[p][1]}" for p in range(1, TOTAL_PAGES + 1)]
        for start in range(0, TOTAL_PAGES, 12):
            print("        " + " ".join(entries[start:start + 12]))
        return

    moved = [(key, pack.ayah_page(key), page_of[key]) for key in sorted(page_of)
             if pack.ayah_page(key) != page_of[key]]
    surah_changes = []
    for sid, ayah_count, pages_at in pack.surahs:
        start, end = page_of[(sid, 1)], page_of[(sid, ayah_count)]
        wanted = (start, end, end - start + 1)
        if pack.surah_pages(pages_at) != wanted:
            surah_changes.append((sid, pages_at, pack.surah_pages(pages_at), wanted))

    print(f"{len(moved)} ayahs sit on a different page than the PDF prints them on")
    run = []
    for index, (key, old, new) in enumerate(moved):
        run.append(key)
        following = moved[index + 1] if index + 1 < len(moved) else None
        if following and following[0] == (key[0], key[1] + 1) and following[1:] == (old, new):
            continue
        span = f"{run[0][0]}:{run[0][1]}" + (f"-{run[-1][1]}" if len(run) > 1 else "")
        print(f"  {span:<10} pack page {old} -> PDF page {new}")
        run = []
    print(f"{len(surah_changes)} surahs have a different page range")
    for sid, _, old, new in surah_changes:
        print(f"  surah {sid:<3} pages {old[0]}-{old[1]} ({old[2]}) -> {new[0]}-{new[1]} ({new[2]})")

    if "--apply" in sys.argv:
        if not moved and not surah_changes:
            print("nothing to write")
        else:
            for key, _, new in moved:
                struct.pack_into("<H", pack.eager, pack.ayah_page_at[key], new)
            for _, pages_at, _, new in surah_changes:
                struct.pack_into("<III", pack.eager, pages_at, *new)
            pack.write(PACK)
            print(f"wrote {PACK.relative_to(ROOT)}")

    if "--engine" not in sys.argv:
        return
    if ENGINE_JSON.exists():
        source = ENGINE_JSON.read_text(encoding="utf-8")
        quran = json.loads(source)
        if json.dumps(quran, ensure_ascii=False, separators=(",", ":")) != source:
            sys.exit(f"{ENGINE_JSON} is not in the compact form this script writes back; left alone")
        changed = 0
        for surah in quran:
            sid = surah["id"]
            for ayah in surah["ayahs"]:
                if ayah.get("page") != page_of[(sid, ayah["id"])]:
                    ayah["page"] = page_of[(sid, ayah["id"])]
                    changed += 1
            start, end = page_of[(sid, 1)], page_of[(sid, surah["ayahs"][-1]["id"])]
            for field, value in (("pageStart", start), ("pageEnd", end), ("numberOfPages", end - start + 1)):
                if surah.get(field) != value:
                    surah[field] = value
                    changed += 1
        if changed:
            ENGINE_JSON.write_text(json.dumps(quran, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
            print(f"wrote {changed} page fields to {ENGINE_JSON}")
        else:
            print(f"{ENGINE_JSON.name} already agrees")
    else:
        print(f"no engine checkout at {ENGINE_JSON.parent}: the pack's source JSON still holds the old pages")


if __name__ == "__main__":
    main()
