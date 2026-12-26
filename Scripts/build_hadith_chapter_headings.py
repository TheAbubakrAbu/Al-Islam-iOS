#!/usr/bin/env python3
"""The compilers' chapter headings (abwab) over the hadiths of nine books. Writes
Resources/Data/Hadith/HadithChapterHeadings.bin.lzfse and UnitTests/HadithChapterHeadingSamples.swift.

    python3 Scripts/build_hadith_chapter_headings.py [path/to/Hadith-JSON-Engine]   # default: ../Hadith-JSON-Engine
    python3 Scripts/build_hadith_chapter_headings.py --stats     # counts, writes nothing
    python3 Scripts/build_hadith_chapter_headings.py --check     # fails when the shipped file is stale

WHY (Abu, 2026-12-13: "Should we include chapter headings?", then "I'm sure go ahead"). A book's chapters in
the app are its kitabs ("Belief"). Inside each, the compilers divide again into abwab: al-Bukhari's "How the
Divine Revelation started", often opened by a verse or a Companion's saying, and some holding no hadith at
all. The engine has carried them since 2026-12-01 (db/babs/, built from sunnah.com, engine docs/14), and
the app never read them. Bulugh al-Maram is left out: its 21 headings cover a fifth of the book.

WHAT IS TAKEN AS IT IS: everything the engine's db/babs/ holds, in its order: the headings' Arabic and
English, al-Bukhari's opening words (`introArabic`/`introEnglish`) and the rare closing notes
(`endingArabic`/`endingEnglish`). sunnah.com's errors in them are fixed in the engine itself, since
2026-12-13 (its tools/babs_fixes.py, logged in logs/babs-fixes.json, listed in its docs/14): the eight
al-Bukhari Tafsir hadiths filed under the wrong heading (Surat Maryam's six under al-Kahf's), English cut
off mid-word, missing or misspelt, the honorific as "(ﷺ)", untitled placeholders dropped, and headings
with no hadith kept in sunnah.com's order. Those fixes were made here first and moved there; a heading
with no English stops this build, to be fixed in the engine rather than here.

UNTITLED CHAPTERS (Abu, 2026-12-13: "some of them just say baab in Arabic and chapter in English"). The
compilers often open a chapter with the word "باب" alone and no title (al-Bukhari 83 times, at-Tirmidhi 17,
Muslim 10, al-Adab al-Mufrad 6, Abu Dawud and an-Nasa'i 2 each), which sunnah.com renders "Chapter". The
engine keeps them, as the books have them; the reader does not show them: a heading that says only
"Chapter" tells the reader nothing. So here:
  - a heading whose Arabic is "باب" alone (marks and brackets aside) and whose English is "Chapter" is
    left out, and its hadiths read on under the heading above them in their chapter (under none when it
    opened the chapter). That is what the reader sees, and how the commentators read an untitled bab:
    a section of the chapter before it;
  - one with opening words (three of al-Bukhari's: Ibn Ishaq on the raid of Uyaynah, and two runs of word
    glosses in his Tafsir) keeps them with no title, and the reader shows them as they are;
  - a heading whose Arabic is "باب" alone but whose English has a title (207 of at-Tirmidhi's, 31 others)
    keeps the English only, so the Arabic line does not stand there saying "باب".
A heading whose English is only "Chapter" over an Arabic title stops this build, to be translated in the
engine (its tools/babs_fixes.py, TRANSLATED).

THE MARKS (Abu, 2026-12-25): the Arabic's by `arabic_marks.heading`, and those of the Arabic names and words
in the English ("Ihram" is drawn "Iḥrām") by `hadith_english_names.heading`. Searches drop them.

WHERE A HEADING STANDS: above the first hadith it holds, in the pack's own row order. A heading with no
hadith stands with the next heading of the same kitab, above that one's first hadith (so al-Bukhari's
Book of Faith opens on two headings over hadith 8: "Islam is based on five", which holds no hadith and
carries his words "belief is both saying and acting", then "Your invocation means your faith"). A row
belongs to the last heading above it in its chapter: what the reader sees. A closing note stands after
the last hadith of its heading.

THE FILE (little endian), read by HadithChapterHeadings.swift:
  "HCH1", u8 books, then per book: u8 slug length + slug, u32 rows, u32 headings, u32 anchors,
      u32 footers, u32 where the book's block starts
  a book's block:
      rows x u16      the heading a row belongs to (65535: none)
      anchors x (u32 row, u16 first heading, u16 count)    the headings standing above a row, in order
      footers x (u32 row, u16 heading, u16 kind)           after that row: kind 0 the heading's closing
                                                           note, kind 1 the whole heading (one with no
                                                           hadith that closes its kitab)
      (headings + 1) x u32   where each heading's strings start, from the strings' start
      the strings: per heading six of (u16 length + UTF-8): Arabic, English, opening Arabic, opening
      English, closing Arabic, closing English ("" when it has none)

Rerun after any .hpk rebuild (rows are the packs' own order) or any change to the engine's db/babs/.
"""
import json
import re
import struct
import sys
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "Scripts"))
from islam_packs import Hadith  # noqa: E402
import arabic_marks  # noqa: E402
import hadith_english_names  # noqa: E402
import compress_shipped as shipped  # noqa: E402

ARGS = [a for a in sys.argv[1:] if not a.startswith("-")]
ENGINE = Path(ARGS[0]).resolve() if ARGS else ROOT.parent / "Hadith-JSON-Engine"
OUT = ROOT / "Resources/Data/Hadith/HadithChapterHeadings.bin"
SAMPLES = ROOT / "UnitTests/HadithChapterHeadingSamples.swift"

TEXTS = ("arabic", "english", "introArabic", "introEnglish", "endingArabic", "endingEnglish")
BOOKS = ["bukhari", "muslim", "nasai", "abudawud", "tirmidhi", "ibnmajah", "riyad_assalihin",
         "mishkat_almasabih", "aladab_almufrad"]

def says_only_bab(arabic):
    """The Arabic is the word "باب" alone: its marks, tatweel, brackets and punctuation aside."""
    text = "".join(c for c in unicodedata.normalize("NFC", arabic) if not unicodedata.combining(c))
    return re.sub(r"[\s\[\](){}.,:;،؛\-\u0640]", "", text) == "باب"


def says_only_chapter(english):
    return re.fullmatch(r"(?i)\s*chapter[.:]?\s*", english) is not None


def load_book(slug):
    """The book's headings in the engine's order: dicts with the six texts, `book` (sunnah.com's kitab),
    `rows` (idInBook) and `untitled` (no title and no opening or closing words: left out by `drop_untitled`)."""
    babs = json.loads((ENGINE / "db/babs" / f"{slug}.json").read_text(encoding="utf-8"))["babs"]
    out = []
    for bab in babs:
        if not bab.get("english"):
            raise SystemExit(f"{slug}: a heading with no English, {bab.get('arabic')!r}: give it one in the "
                             "engine's tools/babs_fixes.py (TRANSLATED) and rebuild its db/babs/")
        h = {"book": str(bab.get("book") or ""), "arabic": bab.get("arabic") or "", "english": bab["english"],
             "introArabic": bab.get("introArabic") or "", "introEnglish": bab.get("introEnglish") or "",
             "endingArabic": bab.get("endingArabic") or "", "endingEnglish": bab.get("endingEnglish") or "",
             "rows": list(bab.get("hadiths") or []), "untitled": False}
        if says_only_bab(h["arabic"]):
            h["arabic"] = ""
            if says_only_chapter(h["english"]):
                h["english"] = ""
                h["untitled"] = not any(h[f] for f in ("introArabic", "introEnglish", "endingArabic", "endingEnglish"))
        elif says_only_chapter(h["english"]):
            raise SystemExit(f"{slug}: {h['arabic']!r} has only \"Chapter\" in English: translate it in the engine's "
                             "tools/babs_fixes.py (TRANSLATED) and rebuild its db/babs/")
        h["arabic"] = arabic_marks.heading(h["arabic"])
        h.update(zip(TEXTS, hadith_english_names.heading([h[field] for field in TEXTS])))
        out.append(h)
    return out


def drop_untitled(headings, member, anchors, footers, shelf):
    """`place`'s answer with the untitled headings taken out once every heading has its place (taken
    out before, a surah title holding no hadith would wait for the next titled heading, past the untitled
    one holding its hadiths). An anchor left with none goes, the rest are renumbered (a run stays a run:
    only its untitled ones go), and the rows are counted again: an untitled one's now belong to the
    heading above them. The footers stand as placed."""
    keep = [i for i, h in enumerate(headings) if not h["untitled"]]
    new = {old: index for index, old in enumerate(keep)}
    anchors = {row: [new[i] for i in group if i in new] for row, group in anchors.items()}
    anchors = {row: group for row, group in anchors.items() if group}
    footers = [(row, new[i], kind) for row, i, kind in footers if i in new]
    return [headings[i] for i in keep], belonging(anchors, shelf), anchors, footers


def place(slug, headings, shelf):
    """(member, anchors, footers): the heading each row belongs to (None for none), the headings standing
    above each anchor row ({row: [heading index]}), and the closing notes ([(row, heading index)])."""
    order = {row.idInBook: index for index, row in enumerate(shelf.rows)}
    for h in headings:
        h["rows"] = sorted({i for i in h["rows"] if i in order}, key=order.get)
        h["first"] = order[h["rows"][0]] if h["rows"] else None
    anchors, pending, trailing = {}, [], []
    for index, h in enumerate(headings):
        if h["first"] is None:
            # A heading with no hadith goes with the next heading of its kitab.
            pending.append(index)
            continue
        stray = [p for p in pending if headings[p]["book"] != h["book"]]
        trailing += stray
        group = [p for p in pending if headings[p]["book"] == h["book"]] + [index]
        assert h["first"] not in anchors, (slug, h["english"][:60])
        anchors[h["first"]] = group
        pending = []
    trailing += pending
    member = belonging(anchors, shelf)
    # A closing note after the last row of its heading (kind 0); a heading with no hadith that closes its
    # kitab after the kitab's last row (kind 1: al-Bukhari's "The eating (of dead animals etc.) out of
    # necessity", the last of his Book of Slaughtering).
    footers = []
    for index, h in enumerate(headings):
        if h["endingArabic"] or h["endingEnglish"]:
            rows = [r for r, m in enumerate(member) if m == index]
            if rows:
                footers.append((rows[-1], index, 0))
    for index in trailing:
        rows = [r for r, m in enumerate(member) if m is not None and headings[m]["book"] == headings[index]["book"]]
        assert rows, (slug, headings[index]["english"][:60])
        footers.append((rows[-1], index, 1))
    return member, dict(sorted(anchors.items())), sorted(footers)


def belonging(anchors, shelf):
    """The heading each row belongs to: the last one standing above it in its chapter, what the reader
    sees (None before a chapter's first heading)."""
    member, current, last_chapter = [None] * len(shelf.rows), None, None
    for index, row in enumerate(shelf.rows):
        if row.chapterId != last_chapter:
            current, last_chapter = None, row.chapterId
        if index in anchors:
            current = anchors[index][-1]
        member[index] = current
    return member


def text_block(h):
    blob = bytearray()
    for field in ("arabic", "english", "introArabic", "introEnglish", "endingArabic", "endingEnglish"):
        raw = h[field].encode("utf-8")
        assert len(raw) < 0xFFFF, (h["english"][:60], field)
        blob += struct.pack("<H", len(raw)) + raw
    return bytes(blob)


def pack(books):
    data = bytearray(b"HCH1") + struct.pack("<B", len(books))
    table_size = sum(1 + len(slug.encode()) + 20 for slug in books)
    start = len(data) + table_size
    table, body = bytearray(), bytearray()
    for slug, (headings, member, anchors, footers) in books.items():
        block = bytearray()
        block += struct.pack(f"<{len(member)}H", *[0xFFFF if m is None else m for m in member])
        for row, group in anchors.items():
            assert group == list(range(group[0], group[0] + len(group))), (slug, row, group)
            block += struct.pack("<IHH", row, group[0], len(group))
        for row, index, kind in footers:
            block += struct.pack("<IHH", row, index, kind)
        texts, offsets = bytearray(), []
        for h in headings:
            offsets.append(len(texts))
            texts += text_block(h)
        offsets.append(len(texts))
        block += struct.pack(f"<{len(offsets)}I", *offsets) + texts
        table += struct.pack("<B", len(slug.encode())) + slug.encode()
        table += struct.pack("<IIIII", len(member), len(headings), len(anchors), len(footers), start + len(body))
        body += block
    return bytes(data + table + body)


def read_back(data, books):
    """The file as the app reads it, held to what was packed."""
    assert data[:4] == b"HCH1" and data[4] == len(books)
    at = 5
    for slug, (headings, member, anchors, footers) in books.items():
        n = data[at]
        assert data[at + 1:at + 1 + n].decode() == slug
        at += 1 + n
        rows, count, anchor_count, footer_count, start = struct.unpack_from("<IIIII", data, at)
        at += 20
        assert (rows, count, anchor_count, footer_count) == (len(member), len(headings), len(anchors), len(footers))
        got = struct.unpack_from(f"<{rows}H", data, start)
        assert [None if g == 0xFFFF else g for g in got] == member
        here = start + 2 * rows
        for row, group in anchors.items():
            assert struct.unpack_from("<IHH", data, here) == (row, group[0], len(group))
            here += 8
        for row, index, kind in footers:
            assert struct.unpack_from("<IHH", data, here) == (row, index, kind)
            here += 8
        offsets = struct.unpack_from(f"<{count + 1}I", data, here)
        texts = here + 4 * (count + 1)
        for index, h in enumerate(headings):
            spot = texts + offsets[index]
            for field in ("arabic", "english", "introArabic", "introEnglish", "endingArabic", "endingEnglish"):
                length, = struct.unpack_from("<H", data, spot)
                assert data[spot + 2:spot + 2 + length].decode("utf-8") == h[field], (slug, index, field)
                spot += 2 + length


# Rows the tests read back, by citation: al-Bukhari's first heading and its opening verse; his Book of
# Faith, which opens on a heading with no hadith; a Maryam hadith the engine put back under its heading;
# a heading the engine finished; one it translated; a row of one of al-Bukhari's untitled chapters, left
# out, so it reads on under the heading before it; Muslim's first hadith of a kitab that stands under no
# heading.
SAMPLE_ROWS = [("bukhari", "1"), ("bukhari", "8"), ("bukhari", "4730"), ("nasai", "677"), ("tirmidhi", "2134"),
               ("bukhari", "2"), ("muslim", "520a"), ("riyad_assalihin", "1"), ("mishkat_almasabih", "5521")]


def swift_string(text):
    return json.dumps(text, ensure_ascii=False)


def write_samples(books, shelves):
    out = ["// Generated by Scripts/build_hadith_chapter_headings.py. Do not edit: rerun the script.",
           "// A few rows' chapter headings, as HadithChapterHeadings.bin.lzfse must read back.",
           "",
           "enum HadithChapterHeadingSamples {",
           "    /// (book, citation, the row's place in its book, the English of the headings standing above it",
           "    /// joined by \" | \" (\"\" for none), the English of the heading it belongs to (\"\" for none),",
           "    /// whether the first heading above it has opening words)",
           "    static let rows: [(slug: String, citation: String, row: Int, above: String, belongsTo: String, opens: Bool)] = ["]
    for slug, citation in SAMPLE_ROWS:
        headings, member, anchors, _ = books[slug]
        row = next(i for i, r in enumerate(shelves[slug].rows) if r.citation == citation)
        above = [headings[i] for i in anchors.get(row, [])]
        belongs = headings[member[row]]["english"] if member[row] is not None else ""
        opens = bool(above and (above[0]["introArabic"] or above[0]["introEnglish"]))
        out.append(f'        ("{slug}", "{citation}", {row}, {swift_string(" | ".join(h["english"] for h in above))}, '
                   f'{swift_string(belongs)}, {"true" if opens else "false"}),')
    out += ["    ]",
            "",
            "    /// Per book: (rows, headings, rows a heading stands above).",
            "    static let counts: [String: (rows: Int, headings: Int, anchors: Int)] = ["]
    for slug, (headings, member, anchors, _) in books.items():
        out.append(f'        "{slug}": ({len(member)}, {len(headings)}, {len(anchors)}),')
    out += ["    ]", "}", ""]
    SAMPLES.write_text("\n".join(out), encoding="utf-8")


def main():
    books, shelves, untitled = {}, {}, {}
    for slug in BOOKS:
        shelf = Hadith(slug)
        shelves[slug] = shelf
        headings = load_book(slug)
        untitled[slug] = sum(1 for h in headings if h["untitled"])
        books[slug] = drop_untitled(headings, *place(slug, headings, shelf), shelf)
    total = 0
    for slug, (headings, member, anchors, footers) in books.items():
        placed = sum(1 for m in member if m is not None)
        opens = sum(1 for h in headings if h["introArabic"] or h["introEnglish"])
        english_only = sum(1 for h in headings if not h["arabic"] and h["english"])
        print(f"  {slug:18} {len(headings):5,} headings  {len(anchors):5,} rows with a heading above  "
              f"{placed:6,} of {len(member):6,} rows under one  {opens:5,} with opening words  {len(footers):3} closing notes  "
              f"{untitled[slug]:3} untitled left out  {english_only:3} English only")
        total += len(headings)
    print(f"  {total:,} headings")
    if "--stats" in sys.argv:
        return
    data = pack(books)
    read_back(data, books)
    if "--check" in sys.argv:
        if shipped.read_shipped(OUT) != data:
            sys.exit("HadithChapterHeadings.bin is stale: rebuild with python3 Scripts/build_hadith_chapter_headings.py")
        print(f"HadithChapterHeadings.bin is current ({len(data):,} bytes unpacked)")
        return
    shipped.write_shipped(OUT, data)
    write_samples(books, shelves)
    print(f"{OUT.relative_to(ROOT)}: {len(data):,} bytes unpacked, read back and verified; "
          f"{SAMPLES.relative_to(ROOT)} written")


if __name__ == "__main__":
    main()
