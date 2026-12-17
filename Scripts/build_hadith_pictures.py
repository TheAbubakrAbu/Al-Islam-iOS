#!/usr/bin/env python3
"""What the Hadith pictures draw and no other pack already holds, counted ahead of time:
Resources/Data/Hadith/HadithPictures.bin.

Abu, 2026-12-15: "Go go go more in Hadith", after the In Numbers round. Four things the app would
otherwise have to walk every chain, every similar list and every text to know:

  links    who narrates from whom: for each narrator, everyone the chains put straight above him (whom
           he heard from), each with how many narrations do. Read the other way round it is also whom he
           passed on to. A narration counts once for a link however many of its roads carry it, so the
           count is the number of rows the narrator's page lists for it.
  roads    the three generations from the Prophet ﷺ down that the most hadiths travelled together
           (Companion, Successor, the one after), most first.
  shared   for each two books, how many hadiths of the first the second carries too, in the same words
           or nearly (the Similar Hadiths lists).
  <slug>   per hadith of a book: the words of its text after the chain of narrators, and its grade
           (`grade_category`, the six counts a narrator's page gives).

A relation the chain leaves unnamed ("from his father") has no number, so it makes no link, and the
chain is picked up again under it. The ids are HadithNarrators.qpk's: rerun this after
build_hadith_chains.py, build_similar_hadiths.py, build_hadith_search_parts.py or any .hpk rebuild.
The app checks the counts and draws nothing from a file measured on other packs.

    python3 Scripts/build_hadith_pictures.py           # writes the file and reads it back
    python3 Scripts/build_hadith_pictures.py --show 1  # one narrator's links

Layout (little-endian): "HPIC", u16 version 1, u16 blob count; per blob: u8 name length, the name, u32
offset, u32 compressed length, u32 raw length (LZFSE). links: u32 narrators, u32 links, then u16 how
many each narrator heard from, u16 their ids, u16 counts, the most first. roads: u16 count, then three
u16 ids and a u16 count each. shared: u16 books, per book u8 length and slug, then books x books u16.
<slug>: u32 rows, u16 words each, u8 grade each.
"""
import struct
import sys
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "Scripts"))
from islam_packs import Hadith  # noqa: E402
import build_hadith_chains as chains  # noqa: E402
import build_hadith_search_parts as parts  # noqa: E402
import build_isnad_trees as trees  # noqa: E402
import reblock_packs as packs  # noqa: E402

OUT = ROOT / "Resources/Data/Hadith/HadithPictures.bin"
MAGIC = b"HPIC"
VERSION = 1
ROADS = 12


def every_code():
    """(slug, idInBook, parsed code) for every chain the app carries, those with no link of the
    compiler's own included: their narrators heard from one another all the same."""
    eager, blocks, _ = chains.read_container(chains.OUT)
    pos, books = 4, []
    for _ in range(struct.unpack_from("<I", eager, 0)[0]):
        found = []
        for _ in range(2):
            length = struct.unpack_from("<I", eager, pos)[0]
            found.append(eager[pos + 4:pos + 4 + length].decode("utf-8"))
            pos += 4 + length
        books.append((found[0], struct.unpack_from("<I", eager, pos)[0]))
        pos += 4
    for (slug, count), block in zip(books, blocks):
        for id_in_book, payload in chains.rows_of(block, count):
            yield slug, id_in_book, trees.parse_code(payload.decode("ascii"))


def read_links():
    """({student: Counter(teacher)}, Counter(road)) over every chain."""
    up, roads = defaultdict(Counter), Counter()
    for _, _, parsed in every_code():
        links, tops = set(), set()
        for path in trees.paths(parsed):
            above = None
            for node in path:
                if node.narrator and above and above != node.narrator:
                    links.add((node.narrator, above))
                above = node.narrator or None
            if parsed["prophet"] and len(path) >= 3 and all(node.narrator for node in path[:3]):
                tops.add(tuple(node.narrator for node in path[:3]))
        for student, teacher in links:
            up[student][teacher] += 1
        roads.update(tops)
    return up, roads


def words_after(arabic, cut):
    """The words of a text after its chain: a token with an Arabic letter in it, so a mark standing
    alone is not a word."""
    return sum(1 for token in arabic.split()[cut:] if any("ء" <= c <= "ي" for c in token))


def build():
    names = trees.read_names()
    count = len(names)
    assert set(names) == set(range(1, count + 1)) and count < 0xFFFF
    up, roads = read_links()
    per, ids, counts = [], [], []
    for student in range(1, count + 1):
        # The most first; an even count in the order of the ids, so a rebuild writes the same bytes.
        ranked = sorted(up[student].items(), key=lambda item: (-item[1], item[0])) if student in up else []
        per.append(len(ranked))
        ids += [teacher for teacher, _ in ranked]
        counts += [min(found, 0xFFFF) for _, found in ranked]
    blobs = [("links", struct.pack("<II", count, len(ids)) + struct.pack(f"<{count}H", *per)
              + struct.pack(f"<{len(ids)}H", *ids) + struct.pack(f"<{len(counts)}H", *counts))]
    best = sorted(roads.items(), key=lambda item: (-item[1], item[0]))[:ROADS]
    blobs.append(("roads", struct.pack("<H", len(best)) + b"".join(struct.pack("<4H", *road, found) for road, found in best)))

    similar = trees.read_similar()
    grid = Counter()
    for (slug, _), matches in similar.items():
        for other in {match[0] for match in matches}:
            grid[slug, other] += 1
    slugs = trees.SLUGS
    blobs.append(("shared", struct.pack("<H", len(slugs))
                  + b"".join(struct.pack("<B", len(s.encode())) + s.encode() for s in slugs)
                  + struct.pack(f"<{len(slugs) ** 2}H", *(grid[a, b] for a in slugs for b in slugs))))

    cuts = parts.read_back(parts.OUT.read_bytes())
    for slug in slugs:
        shelf = Hadith(slug)
        n = len(shelf.rows)
        assert len(cuts[slug]) == 6 * n, f"{slug}: HadithSearchParts.bin was cut on other rows"
        cut = struct.unpack(f"<{n}H", cuts[slug][2 * n:4 * n])
        items = [shelf.item(row) for row in range(n)]
        words = [min(words_after(item.arabic, cut[row]), 0xFFFF) for row, item in enumerate(items)]
        grades = [chains.grade_category(slug, item.grades) for item in items]
        blobs.append((slug, struct.pack("<I", n) + struct.pack(f"<{n}H", *words) + bytes(grades)))
    return blobs, names, up, best


def write(blobs):
    header = bytearray(MAGIC + struct.pack("<HH", VERSION, len(blobs)))
    cursor = len(header) + sum(1 + len(name.encode()) + 12 for name, _ in blobs)
    entries, payloads = bytearray(), bytearray()
    for name, raw in blobs:
        blob = packs.encode(packs.CODEC_LZFSE, raw)
        entries += struct.pack("<B", len(name.encode())) + name.encode() + struct.pack("<III", cursor, len(blob), len(raw))
        payloads += blob
        cursor += len(blob)
        print(f"  {name:22} {len(raw):8} -> {len(blob):7}")
    data = bytes(header + entries + payloads)
    OUT.write_bytes(data)
    at = 8
    for name, raw in blobs:
        size = data[at]
        assert data[at + 1:at + 1 + size].decode() == name
        offset, length, raw_length = struct.unpack_from("<III", data, at + 1 + size)
        assert packs.decode(packs.CODEC_LZFSE, data[offset:offset + length], raw_length) == raw, name
        at += 13 + size
    print(f"{OUT.relative_to(ROOT)}: {len(data)} bytes, read back and verified")


def main():
    blobs, names, up, best = build()
    if "--show" in sys.argv:
        who = int(sys.argv[sys.argv.index("--show") + 1])
        print(names[who], "HEARD FROM", [(names[a], c) for a, c in up[who].most_common(12)])
        down = Counter({student: found[who] for student, found in up.items() if who in found})
        print("PASSED ON TO", [(names[a], c) for a, c in down.most_common(12)])
        return
    write(blobs)
    for road, found in best:
        print(f"  {found:5}  " + " <- ".join(names[one] for one in road))


if __name__ == "__main__":
    main()
