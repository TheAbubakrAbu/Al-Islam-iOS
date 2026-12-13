#!/usr/bin/env python3
"""The grading of every graded hadith in Arabic, beside the English grading the packs carry. Writes
Resources/Data/Hadith/HadithArabicGrades.bin and UnitTests/HadithArabicGradeSamples.swift.

    python3 Scripts/build_hadith_arabic_grades.py [path/to/Hadith-JSON-Engine]   # default: ../Hadith-JSON-Engine
    python3 Scripts/build_hadith_arabic_grades.py --stats                        # counts only, writes nothing

WHY (Abu, 2026-12-13: "I don't see Arabic grading anywhere"). A row printed its verdicts in English only
("Grade: Sahih (Al-Albani)"), under the Arabic text as under the English. The engine has carried each
verdict as sunnah.com writes it in Arabic since 2026-12-01 (`arabicGrades`, engine docs/14), and the app
never read it.

WHERE THE ARABIC OF A VERDICT COMES FROM, in this order, and nothing else:

1. sunnah.com's own Arabic for that grader on that hadith (the engine's `arabicGrades`): Abu Dawud,
   al-Adab al-Mufrad and Mishkat al-Masabih, 9,900 hadiths, al-Albani's words and Zubair Ali Za'i's. Kept
   as written but for three mechanical things: the harakat come off (so "صَحِيح" and "صحيح" print the
   same on every row), the Urdu letter forms are read as their Arabic ones ("إسنادہ" is "إسناده"), and a
   verdict sunnah.com gives twice in a row for one hadith ("صحيح، صحيح") is said once.
2. For a verdict the source gives in English only, the term itself in Arabic, and only when the English
   is one of the terms in `TERMS`: the technical words the English transliterates ("Sahih" is "صحيح",
   "Isnaad Hasan" is "إسناده حسن"). The table is HELD TO THE SOURCE: every entry whose English also
   stands on a row that has sunnah.com's Arabic must be the Arabic those rows give it most, or what that
   Arabic opens with (`check_terms` stops the build otherwise). A reference to the Sahihs by number ("Sahih Muslim (537)") is read by
   `numbered`.
3. Anything else (a sentence: "Da'if because of the weakness of al-Harith al-A'war") has no Arabic and
   the Arabic line leaves that verdict out. The English line under the hadith still prints every verdict.

A grader's name is `GRADERS`'; a grader not listed there gets no Arabic.

THE FILE (little endian), read by HadithArabicGrades.swift:
  "HAG1"
  u16 graders, each u8 length + UTF-8
  u16 verdicts, each u16 length + UTF-8
  u32 lines, then u32 offsets (lines + 1) into the lines' bytes, then the lines' bytes: a line is
      u8 count, then count x (u8 which English verdict of the row it is, 255 for a verdict the row has in
      Arabic only; u8 grader; u16 verdict)
  u8 books, each u8 slug length + slug, u32 rows, u32 where its rows start in the file
  the rows: u16 a row, its line (65535: no Arabic), in the pack's row order (`HadithBookData.Hadith.row`)

Rerun after any .hpk rebuild or any change to the engine's gradings: a row's line is aligned to the
English verdicts of the pack's own row.
"""
import json
import re
import struct
import sys
import unicodedata
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "Scripts"))
from islam_packs import Hadith  # noqa: E402

ARGS = [a for a in sys.argv[1:] if not a.startswith("-")]
ENGINE = Path(ARGS[0]).resolve() if ARGS else ROOT.parent / "Hadith-JSON-Engine"
OUT = ROOT / "Resources/Data/Hadith/HadithArabicGrades.bin"
SAMPLES = ROOT / "UnitTests/HadithArabicGradeSamples.swift"

# The graders, as the packs write them and as Arabic writes them. sunnah.com's Arabic names the first two
# (the second in Urdu letters, read here as Arabic).
GRADERS = {
    "Al-Albani": "الألباني",
    "Zubair Ali Zai": "زبير علي زئي",
    "Darussalam": "دار السلام",
    "Shuaib Al Arnaut": "شعيب الأرناؤوط",
    "Abu Ghuddah": "أبو غدة",
    "Muhammad Fouad Abd al-Baqi": "محمد فؤاد عبد الباقي",
    "Muhammad Muhyi Al-Din Abdul Hamid": "محمد محيي الدين عبد الحميد",
    "Ahmad Muhammad Shakir": "أحمد محمد شاكر",
    "Bashar Awad Maarouf": "بشار عواد معروف",
    "Salim al-Hilali": "سليم الهلالي",
    "At-Tirmidhi": "الترمذي",
    "Ibn Khuzaymah": "ابن خزيمة",
    "Ahmad ibn Hanbal": "أحمد بن حنبل",
}
SOURCE_GRADERS = {"الألباني": "Al-Albani", "زبير علي زئي": "Zubair Ali Zai"}

# A verdict's technical term in Arabic, by the English the packs carry. Every entry that also stands on a
# row with sunnah.com's own Arabic is checked against it (`check_terms`).
TERMS = {
    "Sahih": "صحيح",
    "Hasan": "حسن",
    "Da'if": "ضعيف",
    "Hasan Sahih": "حسن صحيح",
    "Agreed upon": "متفق عليه",
    "Muttafaqun 'alayh": "متفق عليه",
    "Sahih - Agreed Upon": "صحيح - متفق عليه",
    "Sahih, Agreed upon": "صحيح، متفق عليه",
    "Agreed upon, Sahih": "متفق عليه، صحيح",
    "Sahih, Muttafaqun 'alayh": "صحيح، متفق عليه",
    "Muttafaqun 'alayh, Sahih": "متفق عليه، صحيح",
    "Sahih Muslim": "صحيح مسلم",
    "Sahih Bukhari": "صحيح البخاري",
    "Sahih - Bukhari And Muslim": "صحيح - البخاري ومسلم",
    "Isnaad Sahih": "إسناده صحيح",
    "Isnaad Hasan": "إسناده حسن",
    "Isnaad Da'if": "إسناده ضعيف",
    "Isnaad Da'if Jiddan": "إسناده ضعيف جدا",
    "Its isnad is Sahih": "إسناده صحيح",
    "Its isnad is Hasan": "إسناده حسن",
    "Its Isnaad is Hasan": "إسناده حسن",
    "Its isnad is Da'if": "إسناده ضعيف",
    "Its isnad is Qawi": "إسناده قوي",
    "Sanad Da'if": "سنده ضعيف",
    "Sahih Isnaad": "صحيح الإسناد",
    "Hasan Isnaad": "حسن الإسناد",
    "Da'if Isnaad": "ضعيف الإسناد",
    "Hasan Sahih Isnaad": "حسن صحيح الإسناد",
    "Sahih in chain": "صحيح الإسناد",
    "Hasan in chain": "حسن الإسناد",
    "Da'if in chain": "ضعيف الإسناد",
    "Sahih in chain as mauquf": "صحيح الإسناد موقوفا",
    "Hasan in chain as mauquf": "حسن الإسناد موقوفا",
    "Da'if in chain as mauquf": "ضعيف الإسناد موقوفا",
    "Sahih Isnaad Mauquf": "صحيح الإسناد موقوف",
    "Sahih Isnaad Maqtu": "صحيح الإسناد مقطوع",
    "Da'if Isnaad Mauquf": "ضعيف الإسناد موقوف",
    "Da'if Isnaad Maqtu": "ضعيف الإسناد مقطوع",
    "Sahih Lighairihi": "صحيح لغيره",
    "Sahih lighairihi": "صحيح لغيره",
    "Sahih li ghairih": "صحيح لغيره",
    "Sahih (li ghairih)": "صحيح لغيره",
    "Hasan Lighairihi": "حسن لغيره",
    "Hasan lighairihi": "حسن لغيره",
    "Hasan li ghairih": "حسن لغيره",
    "Hasan (li ghairih)": "حسن لغيره",
    "Sahih because of corroborating evidence": "صحيح لغيره",
    "Hasan because of corroborating evidence": "حسن لغيره",
    "Sahih because of corroborating evidences": "صحيح لغيره",
    "Hasan because of corroborating evidences": "حسن لغيره",
    # Shu'ayb al-Arna'ut's formula in his edition of the Musnad, which these English lines translate.
    "Sahih because of corroborating evidence; this is a Da'if isnad": "صحيح لغيره، وهذا إسناد ضعيف",
    "Sahih because of corroborating evidence, this is a Da'if isnad": "صحيح لغيره، وهذا إسناد ضعيف",
    "Hasan because of corroborating evidence; this is a Da'if isnad": "حسن لغيره، وهذا إسناد ضعيف",
    "Hasan because of corroborating evidence, this is a Da'if isnad": "حسن لغيره، وهذا إسناد ضعيف",
    "Mauquf Sahih Lighairihi": "موقوف صحيح لغيره",
    "Maqtu Sahih Lighairihi": "مقطوع صحيح لغيره",
    "Sahih Isnaad Mursal": "صحيح الإسناد مرسل",
    "Very Da'if Isnaad": "إسناده ضعيف جدا",
    "Sanad Da'if Jiddan": "سنده ضعيف جدا",
    "Jayyid in chain": "إسناده جيد",
    "Munkar Da'if": "منكر ضعيف",
    "A Hasan hadeeth": "حديث حسن",
    "A Hasan Hadeeth": "حديث حسن",
    "Da'if (Weak)": "ضعيف",
    "Sahih by its supporting reports": "صحيح لشواهده",
    "Sahih Mauquf": "صحيح موقوف",
    "Hasan Mauquf": "حسن موقوف",
    "Da'if Mauquf": "ضعيف موقوف",
    "Mauquf Sahih": "موقوف صحيح",
    "Mauquf Hasan": "موقوف حسن",
    "Mauquf Da'if": "موقوف ضعيف",
    "Mauquf": "موقوف",
    "Sahih Maqtu'": "صحيح مقطوع",
    "Sahih Maqtu": "صحيح مقطوع",
    "Hasan Maqtu'": "حسن مقطوع",
    "Da'if Maqtu'": "ضعيف مقطوع",
    "Da'if Maqtu": "ضعيف مقطوع",
    "Maqtu Sahih": "مقطوع صحيح",
    "Maqtu Hasan": "مقطوع حسن",
    "Maqtu Da'if": "مقطوع ضعيف",
    "Maqtu": "مقطوع",
    "Sahih Marfu'": "صحيح مرفوع",
    "Sahih Mutawatir": "صحيح متواتر",
    "Very Da'if": "ضعيف جدا",
    "Da'if Jiddan": "ضعيف جدا",
    "Da'if Munkar": "ضعيف منكر",
    "Da'if mursal": "ضعيف مرسل",
    "Munkar": "منكر",
    "Shadh": "شاذ",
    "Mawdu": "موضوع",
    "Mawdu (Fabricated)": "موضوع",
    "Mawdu (fabricated)": "موضوع",
    "Batil": "باطل",
    "Mursal": "مرسل",
    "Qawi": "قوي",
    "Jayyid": "جيد",
    "Sahih Hadith": "حديث صحيح",
    "Sahih Hadeeth": "حديث صحيح",
    "Sahih hadeeth": "حديث صحيح",
    "Sahih, Da'if": "صحيح، ضعيف",
    "Da'if, Sahih": "ضعيف، صحيح",
    "Hasan, Da'if": "حسن، ضعيف",
    "Isnaad Da'if, Isnaad Hasan": "إسناده ضعيف، إسناده حسن",
}

# "Sahih Muslim (537)", "Sahih Bukhari (1023) Sahih Muslim (894)", "Sahih, al-Bukhari (2614) and Muslim
# (2071)", "Sahih [ Muslim (1204)]": Zubair Ali Za'i's and Darussalam's references to the two Sahihs.
BOOK_NUMBER = r"\(?\s*\d[\d،, ]*\)?"
BUKHARI = r"(?:al[- ])?Bukhari"
# The verdict a reference follows, and how the reference is set off: "Sahih Muslim (537)" (nothing),
# "Sahih, Muslim (627)" (a comma), "Sahih [ Muslim (1204)]" (brackets).
HEADS = {"Sahih": "صحيح", "Hasan": "حسن", "Qawi": "قوي", "Its isnad is Sahih": "إسناده صحيح",
         "Its isnad is Hasan": "إسناده حسن", "Isnaad Sahih": "إسناده صحيح"}
REFERENCE = re.compile(
    rf"^\[?(?P<head>{'|'.join(map(re.escape, HEADS))})(?P<sep>, | \[,? ?| )"
    rf"(?:(?P<b>{BUKHARI} (?P<bn>{BOOK_NUMBER}))(?: and Muslim (?P<bm>{BOOK_NUMBER}))?|Muslim (?P<m>{BOOK_NUMBER}))\]{{0,2}}$")
BOTH_SAHIHS = re.compile(rf"^Sahih Bukhari (?P<bn>{BOOK_NUMBER}) Sahih Muslim (?P<bm>{BOOK_NUMBER})$")

URDU_LETTERS = str.maketrans({"ی": "ي", "ہ": "ه", "ک": "ك", "ھ": "ه", "ے": "ي"})


def as_printed(arabic):
    """sunnah.com's Arabic verdict as the row prints it: harakat and tatweel off, Urdu letter forms as
    Arabic ones, spaces single, and a verdict given twice in a row said once."""
    text = "".join(c for c in unicodedata.normalize("NFC", arabic) if not unicodedata.combining(c))
    text = " ".join(text.replace("ـ", "").translate(URDU_LETTERS).split())
    parts = [p.strip() for p in text.split("،")]
    if len(parts) > 1 and len(set(parts)) == 1:
        text = parts[0]
    return text


def numbered(english):
    """A verdict with its reference to the two Sahihs by number, in Arabic: the verdict's term, the
    book's name, and the number exactly as the English gives it."""
    def number(text):
        return " ".join(text.replace(",", "،").split())
    found = BOTH_SAHIHS.match(english)
    if found:
        return f"صحيح البخاري {number(found['bn'])} صحيح مسلم {number(found['bm'])}"
    found = REFERENCE.match(english)
    if not found:
        return None
    if found["b"]:
        books = f"البخاري {number(found['bn'])}" + (f" ومسلم {number(found['bm'])}" if found["bm"] else "")
    else:
        books = f"مسلم {number(found['m'])}"
    head, sep = HEADS[found["head"]], found["sep"]
    if "[" in sep:
        return f"{head} [{books}]"
    return f"{head}، {books}" if "," in sep else f"{head} {books}"


def term(english):
    english = english.strip().rstrip(".")
    # "[Sahih lighairihi]", "[Hasan ]": the editor's brackets around the whole verdict.
    if english.startswith("[") and english.endswith("]") and "[" not in english[1:]:
        english = english[1:-1].strip()
    arabic = TERMS.get(english) or numbered(english)
    # Nothing of a number may be lost on the way.
    assert arabic is None or re.findall(r"\d+", arabic) == re.findall(r"\d+", english), (english, arabic)
    return arabic


def engine_books():
    """{slug: {idInBook: [(Arabic grader, Arabic verdict as printed)]}} from the engine's `arabicGrades`."""
    out = {}
    for path in sorted((ENGINE / "db/by_book").glob("*/*.json")):
        rows = {}
        for record in json.loads(path.read_text(encoding="utf-8"))["hadiths"]:
            given = [(as_printed(g.get("name") or ""), as_printed(g.get("grade") or ""))
                     for g in record.get("arabicGrades") or []]
            given = [(n, g) for n, g in given if g]
            if given:
                rows[record["idInBook"]] = given
        out[path.stem] = rows
    return out


def lines_of(slugs, engine):
    """({slug: [the row's line or None]}, tallies). A line is [(English index or 255, Arabic grader,
    Arabic verdict)], in the order the row's English verdicts stand."""
    books, tally, pairs, unread = {}, Counter(), defaultdict(Counter), Counter()
    for slug in slugs:
        shelf = Hadith(slug)
        given_by_row = engine.get(slug, {})
        rows = []
        for index, row in enumerate(shelf.rows):
            grades = shelf.item(index).grades
            given = list(given_by_row.get(row.idInBook, ()))
            line = []
            for at, (name, verdict) in enumerate(grades):
                arabic_name = GRADERS.get(name)
                # The source's own Arabic for this grader, when the row has exactly one verdict of his in
                # each language (two rows of Abu Dawud give al-Albani twice in English).
                mine = [g for g in given if SOURCE_GRADERS.get(g[0]) == name]
                alone = sum(1 for n, _ in grades if n == name) == 1
                if arabic_name and len(mine) == 1 and alone:
                    line.append((at, arabic_name, mine[0][1]))
                    given.remove(mine[0])
                    pairs[verdict.strip().rstrip(".")][mine[0][1]] += 1
                    tally["verdicts in sunnah.com's own Arabic"] += 1
                    continue
                arabic = term(verdict) if arabic_name else None
                if arabic:
                    line.append((at, arabic_name, arabic))
                    tally["verdicts by the term"] += 1
                else:
                    tally["verdicts with no Arabic"] += 1
                    unread[verdict if arabic_name else f"(grader) {name}"] += 1
            # A verdict the row has in Arabic only (five rows: no English grading at all).
            if not grades:
                for arabic_name, verdict in given:
                    if arabic_name in SOURCE_GRADERS:
                        line.append((255, arabic_name, verdict))
                        tally["verdicts in Arabic only"] += 1
            if grades or line:
                tally["graded rows"] += 1
                tally["rows with an Arabic line" if line else "graded rows with no Arabic"] += 1
                if line and len([1 for at, _, _ in line if at != 255]) < len(grades):
                    tally["rows whose Arabic line leaves a verdict out"] += 1
            rows.append(line or None)
        books[slug] = rows
    return books, tally, pairs, unread


def check_terms(pairs):
    """Every term of the table that the source also gives in Arabic must be the Arabic it gives most, or
    what that Arabic opens with (the source's "صحيح الإسناد عن عثمان" under an English that says only
    "Sahih Isnaad": two rows, each with a remark the English left out)."""
    wrong = []
    for english, arabic in TERMS.items():
        seen = pairs.get(english)
        most = seen.most_common(1)[0][0] if seen else None
        if seen and most != arabic and not most.startswith(arabic + " "):
            wrong.append(f'  "{english}": the table says {arabic}, the source says {seen.most_common(3)}')
    if wrong:
        raise SystemExit("TERMS disagrees with sunnah.com's own Arabic:\n" + "\n".join(wrong))
    return sum(1 for english in TERMS if english in pairs)


def pack(books):
    graders, verdicts, lines = {}, {}, {}

    def number(table, value):
        return table.setdefault(value, len(table))
    row_lines = {}
    for slug, rows in books.items():
        indices = []
        for line in rows:
            if line is None:
                indices.append(0xFFFF)
                continue
            key = tuple((at, number(graders, name), number(verdicts, verdict)) for at, name, verdict in line)
            indices.append(number(lines, key))
        row_lines[slug] = indices
    assert len(graders) < 256 and len(verdicts) < 0xFFFF and len(lines) < 0xFFFF, (len(graders), len(verdicts), len(lines))
    data = bytearray(b"HAG1")
    data += struct.pack("<H", len(graders))
    for name in graders:
        raw = name.encode("utf-8")
        data += struct.pack("<B", len(raw)) + raw
    data += struct.pack("<H", len(verdicts))
    for verdict in verdicts:
        raw = verdict.encode("utf-8")
        data += struct.pack("<H", len(raw)) + raw
    blob, offsets = bytearray(), []
    for key in lines:
        offsets.append(len(blob))
        blob += struct.pack("<B", len(key))
        for at, grader, verdict in key:
            blob += struct.pack("<BBH", at, grader, verdict)
    offsets.append(len(blob))
    data += struct.pack("<I", len(lines)) + struct.pack(f"<{len(offsets)}I", *offsets) + blob
    data += struct.pack("<B", len(books))
    table_size = sum(1 + len(slug.encode()) + 8 for slug in books)
    start = len(data) + table_size
    table, body = bytearray(), bytearray()
    for slug, indices in row_lines.items():
        table += struct.pack("<B", len(slug.encode())) + slug.encode() + struct.pack("<II", len(indices), start + len(body))
        body += struct.pack(f"<{len(indices)}H", *indices)
    return bytes(data + table + body), list(graders), list(verdicts), list(lines)


def read_back(data, books):
    """The file as the app reads it, held to what was packed."""
    assert data[:4] == b"HAG1"
    at = 4
    count, = struct.unpack_from("<H", data, at); at += 2
    graders = []
    for _ in range(count):
        n = data[at]; graders.append(data[at + 1:at + 1 + n].decode("utf-8")); at += 1 + n
    count, = struct.unpack_from("<H", data, at); at += 2
    verdicts = []
    for _ in range(count):
        n, = struct.unpack_from("<H", data, at); verdicts.append(data[at + 2:at + 2 + n].decode("utf-8")); at += 2 + n
    count, = struct.unpack_from("<I", data, at); at += 4
    offsets = struct.unpack_from(f"<{count + 1}I", data, at); at += 4 * (count + 1)
    blob = at
    at += offsets[-1]
    assert data[at] == len(books)
    at += 1
    for slug, rows in books.items():
        assert data[at] == len(slug.encode()) and data[at + 1:at + 1 + data[at]].decode() == slug
        at += 1 + len(slug.encode())
        n, start = struct.unpack_from("<II", data, at); at += 8
        assert n == len(rows)
        for index, line in enumerate(rows):
            which, = struct.unpack_from("<H", data, start + 2 * index)
            if line is None:
                assert which == 0xFFFF
                continue
            here = blob + offsets[which]
            got = [struct.unpack_from("<BBH", data, here + 1 + 4 * i) for i in range(data[here])]
            assert [(a, graders[g], verdicts[v]) for a, g, v in got] == line, (slug, index)


def joined(line):
    return " · ".join(f"{verdict} ({name})" for _, name, verdict in line)


# Rows the tests read back: sunnah.com's own Arabic, a row with four graders, the term alone, a
# reference by number, a row with no grading (the Sahihs), and a row whose line leaves a sentence out.
SAMPLE_ROWS = [("abudawud", 1), ("abudawud", 54), ("aladab_almufrad", 2), ("mishkat_almasabih", 5),
               ("tirmidhi", 1), ("nasai", 1), ("ibnmajah", 1), ("malik", 3), ("ahmed", 1), ("bukhari", 1), ("muslim", 1)]


def write_samples(books, shelves):
    out = ["// Generated by Scripts/build_hadith_arabic_grades.py. Do not edit: rerun the script.",
           "// The Arabic grading line of a few rows, as HadithArabicGrades.bin must read back.",
           "",
           "enum HadithArabicGradeSamples {",
           "    /// (book, idInBook, the row's place in its book, the line; \"\" for a row with no Arabic grading)",
           "    static let rows: [(slug: String, idInBook: Int, row: Int, line: String)] = ["]
    for slug, id_in_book in SAMPLE_ROWS:
        shelf = shelves[slug]
        index = next(i for i, r in enumerate(shelf.rows) if r.idInBook == id_in_book)
        line = books[slug][index]
        out.append(f'        ("{slug}", {id_in_book}, {index}, "{joined(line) if line else ""}"),')
    out += ["    ]",
            "",
            "    /// How many rows of each book carry an Arabic line.",
            "    static let counts: [String: Int] = ["]
    for slug, rows in books.items():
        out.append(f'        "{slug}": {sum(1 for line in rows if line)},')
    out += ["    ]", "}", ""]
    SAMPLES.write_text("\n".join(out), encoding="utf-8")


def main():
    slugs = [b["slug"] for b in json.loads((ROOT / "Resources/Data/Hadith/manifest.json").read_text())["books"]]
    engine = engine_books()
    books, tally, pairs, unread = lines_of(slugs, engine)
    held = check_terms(pairs)
    for what, count in tally.most_common():
        print(f"  {count:7,}  {what}")
    print(f"  {held} of the table's {len(TERMS)} terms also stand on rows with sunnah.com's own Arabic, and agree with it")
    for slug in slugs:
        with_line = sum(1 for line in books[slug] if line)
        if with_line:
            print(f"    {slug:22} {with_line:6,} of {len(books[slug]):6,} rows")
    if "--stats" in sys.argv:
        print("  the commonest verdicts with no Arabic:")
        for verdict, count in unread.most_common(40):
            print(f"    {count:5,}  {verdict}")
        return
    data, graders, verdicts, lines = pack(books)
    read_back(data, books)
    OUT.write_bytes(data)
    write_samples(books, {slug: Hadith(slug) for slug in {s for s, _ in SAMPLE_ROWS}})
    print(f"{OUT.relative_to(ROOT)}: {len(graders)} graders, {len(verdicts):,} verdicts, {len(lines):,} lines, "
          f"{len(data):,} bytes, read back and verified; {SAMPLES.relative_to(ROOT)} written")


if __name__ == "__main__":
    main()
