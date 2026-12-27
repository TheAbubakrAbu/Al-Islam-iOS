#!/usr/bin/env python3
"""The index of Similar Ayahs the list reader and the hold menus read: for every ayah, its CLOSE
matches (the ayahs the two curated tables list: the verified mutashabihat and QUL's similar-ayah
table), in the sheet's order, as references alone. Every one of them, no cap (Abu, 2026-11-29: "Huh
why only 12?"). The matcher's related rows come after them in the sheet and are shown there, never
counted: its list stops at 16 by design, so a count of it would say only that.

Abu, 2026-11-28: "in list view for Quran you should mention how many similar ayahs in how many surahs
(and mention it all when I hold down an ayah)". The sheet's pack (SimilarAyahs.json.xz, built by
build_similar_ayahs.py and gated by verify_similar_ayahs.py) is 4.5 MB of JSON once inflated, parsed
when the sheet first opens; a row of the list cannot wait on that to say "5 ayahs in 3 surahs", and a
menu cannot either. So this reads the pack once, here, and writes what a row and a menu need, mapped
by the app and read in place: Resources/Data/Quran/SimilarAyahIndex.bin. Nothing is ranked or counted
in the app. Rerun after any rebuild of SimilarAyahs.json.xz or Mutashabihat.json.xz (the app's tests
compare them).

After the matches it says how many repeated phrases (mutashabihat) each ayah shares with others, for the
count on Mutashabihat (Abu, 2026-12-26: "also mention count for mutashabihaat too").

    python3 Scripts/build_similar_ayah_index.py

Layout (little endian): "SAI1"; u16 the first ayah of each surah in the Quran's order, 115 of them
(the last is 6236, the ayah count); u32 per ayah, 6237 of them, where its matches start, counted in
matches; then the matches, 4 bytes each: u8 surah, u16 ayah, u8 flags (bit 0: a verified match, the
classical mutashabihat, which the sheet shows first); then u8 per ayah, 6236 of them, its repeated phrases.
"""
import json
import lzma
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PACK = ROOT / "Resources/Data/Quran/SimilarAyahs.json.xz"
PHRASES = ROOT / "Resources/Data/Quran/Mutashabihat.json.xz"
OUT = ROOT / "Resources/Data/Quran/SimilarAyahIndex.bin"

# The ayahs of each surah, 1 to 114 (Hafs, the count the app's Quran and the pack's keys use).
AYAHS = [7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128, 111, 110, 98, 135, 112, 78, 118,
         64, 77, 227, 93, 88, 69, 60, 34, 30, 73, 54, 45, 83, 182, 88, 75, 85, 54, 53, 89, 59, 37, 35, 38, 29, 18,
         45, 60, 49, 62, 55, 78, 96, 29, 22, 24, 13, 14, 11, 11, 18, 12, 12, 30, 52, 52, 44, 28, 28, 20, 56, 40, 31,
         50, 40, 46, 42, 29, 19, 36, 25, 22, 17, 19, 26, 30, 20, 15, 21, 11, 8, 8, 19, 5, 8, 8, 11, 11, 8, 3, 9, 5,
         4, 7, 3, 6, 3, 5, 4, 5, 6]


def close(row):
    """A close match: verified, or a pair QUL's table lists (it carries QUL's score)."""
    return row[2] == 1 or row[5] is not None


def main():
    assert len(AYAHS) == 114 and sum(AYAHS) == 6236
    starts = [0]
    for count in AYAHS:
        starts.append(starts[-1] + count)
    pack = json.loads(lzma.decompress(PACK.read_bytes()))
    assert pack.get('v') == 2, 'SimilarAyahs.json.xz is not version 2'
    table = pack['ayahs']
    offsets, matches = [0], bytearray()
    total, ayahs_with = 0, 0
    for surah, count in enumerate(AYAHS, start=1):
        for ayah in range(1, count + 1):
            rows = [row for row in table.get(f'{surah}:{ayah}', []) if close(row)]
            for row in rows:
                target_surah, target_ayah, verified = row[0], row[1], row[2]
                assert 1 <= target_surah <= 114 and 1 <= target_ayah <= AYAHS[target_surah - 1], (surah, ayah, row)
                assert (target_surah, target_ayah) != (surah, ayah)
                matches += struct.pack('<BHB', target_surah, target_ayah, 1 if verified == 1 else 0)
            total += len(rows)
            ayahs_with += 1 if rows else 0
            offsets.append(total)
    for key in table:
        surah, ayah = (int(x) for x in key.split(':'))
        assert 1 <= surah <= 114 and 1 <= ayah <= AYAHS[surah - 1], key
    index = json.loads(lzma.decompress(PHRASES.read_bytes()))['index']
    phrases = bytes(len(index.get(f'{surah}:{ayah}', [])) for surah, count in enumerate(AYAHS, start=1) for ayah in range(1, count + 1))
    assert sum(phrases) == sum(len(ids) for ids in index.values()), 'a phrase is on an ayah the Quran does not have'
    out = b'SAI1' + struct.pack(f'<{len(starts)}H', *starts) + struct.pack(f'<{len(offsets)}I', *offsets) + bytes(matches) + phrases
    OUT.write_bytes(out)
    # Read back as the app will.
    data = OUT.read_bytes()
    assert data[:4] == b'SAI1'
    read_starts = struct.unpack_from('<115H', data, 4)
    read_offsets = struct.unpack_from('<6237I', data, 4 + 230)
    base = 4 + 230 + 6237 * 4
    for surah, count in enumerate(AYAHS, start=1):
        for ayah in range(1, count + 1):
            index_of = read_starts[surah - 1] + ayah - 1
            found = [struct.unpack_from('<BHB', data, base + 4 * n)[:2] for n in range(read_offsets[index_of], read_offsets[index_of + 1])]
            assert found == [(r[0], r[1]) for r in table.get(f'{surah}:{ayah}', []) if close(r)], (surah, ayah)
            assert data[base + 4 * read_offsets[-1] + index_of] == len(index.get(f'{surah}:{ayah}', [])), (surah, ayah)
    assert len(data) == base + 4 * read_offsets[-1] + 6236
    print(f'{OUT.relative_to(ROOT)}: {ayahs_with} ayahs with close matches, {total} matches, {sum(1 for n in phrases if n)} ayahs with repeated phrases, {len(out)} bytes, read back and verified')


if __name__ == '__main__':
    main()
