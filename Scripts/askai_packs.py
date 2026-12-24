#!/usr/bin/env python3
"""The app's own packs, read for the Ask AI tooling (the answer key, the Theme Atlas, the scorers).

One loader, so every script names a passage the way the app does:

    a verse       "7:156"
    a narration   "Sahih al-Bukhari 3194"  (the collection's English title in the app's catalog and
                  the number the app prints: the sunnah.com citation with its letter, "8a")

`Library()` loads lazily and caches per process. Nothing here writes.
"""

from __future__ import annotations

import json
import lzma
import re
import struct
import sys
from collections import Counter
from functools import cached_property
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "Resources" / "Data"
sys.path.insert(0, str(ROOT / "Scripts"))
import reblock_packs as rp  # noqa: E402

# The collections that carry chapter headings (Scripts/build_hadith_chapter_headings.py).
HEADING_BOOKS = ["bukhari", "muslim", "nasai", "abudawud", "tirmidhi", "ibnmajah",
                 "riyad_assalihin", "mishkat_almasabih", "aladab_almufrad"]
# Every collection a theme may draw a narration from.
THEME_BOOKS = HEADING_BOOKS + ["nawawi40", "qudsi40", "bulugh_almaram", "malik", "ahmed", "darimi"]


# Ayahs per surah (the Kufan count the app's Hafs text uses: 6,236).
AYAH_COUNTS = [7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128, 111, 110, 98, 135,
               112, 78, 118, 64, 77, 227, 93, 88, 69, 60, 34, 30, 73, 54, 45, 83, 182, 88, 75, 85,
               54, 53, 89, 59, 37, 35, 38, 29, 18, 45, 60, 49, 62, 55, 78, 96, 29, 22, 24, 13,
               14, 11, 11, 18, 12, 12, 30, 52, 52, 44, 28, 28, 20, 56, 40, 31, 50, 40, 46, 42,
               29, 19, 36, 25, 22, 17, 19, 26, 30, 20, 15, 21, 11, 8, 8, 19, 5, 8, 8, 11,
               11, 8, 3, 9, 5, 4, 7, 3, 6, 3, 5, 4, 5, 6]


def catalog_titles() -> dict[str, str]:
    """slug -> the English title the app prints in a reference (HadithCatalogBook.englishTitle)."""
    source = (ROOT / "iPhone" / "Hadith" / "Models" / "HadithModels.swift").read_text(encoding="utf-8")
    out = {}
    for match in re.finditer(r'slug:\s*"([a-z0-9_]+)",\s*\n\s*englishTitle:\s*"([^"]+)"', source):
        out[match.group(1)] = match.group(2)
    return out


def suffix_letters(code: int) -> str:
    """HadithPack.citation's letters: 1...26 is a...z, 27...52 is aa...az."""
    if 1 <= code <= 26:
        return chr(96 + code)
    if 27 <= code <= 52:
        return "a" + chr(96 + code - 26)
    return ""


class Narration:
    __slots__ = ("slug", "row", "id_in_book", "chapter", "number", "narrator", "english", "grade", "flags")

    def __init__(self, slug, row, id_in_book, chapter, number, narrator, english, grade, flags):
        self.slug, self.row, self.id_in_book, self.chapter = slug, row, id_in_book, chapter
        self.number, self.narrator, self.english, self.grade, self.flags = number, narrator, english, grade, flags


class Book:
    def __init__(self, slug: str, title: str):
        self.slug, self.title = slug, title
        pack = rp.load(DATA / "Hadith" / f"{slug}.hpk")
        texts = pack.text_rows()
        self.narrations: list[Narration] = []
        self.by_number: dict[str, Narration] = {}
        # The app prints a narration its book gives no number by its place ("Bulugh al-Maram 1682").
        self.by_place: dict[str, Narration] = {}
        for row, (record, text) in enumerate(zip(pack.rows, texts)):
            _hid, id_in_book, chapter, citation, suffix, _block, flags = record
            number = (str(citation) + suffix_letters(suffix)) if citation > 0 else ""
            narration = Narration(slug, row, id_in_book, chapter, number,
                                  text[1].decode("utf-8", "replace"), text[2].decode("utf-8", "replace"),
                                  text[3].decode("utf-8", "replace") if len(text) > 3 else "", flags)
            self.narrations.append(narration)
            if number:
                # The first row of a number is the one the app opens for it (sunnah.com's order).
                self.by_number.setdefault(number, narration)
                self.by_number.setdefault(str(citation), narration)
            else:
                self.by_place.setdefault(str(id_in_book), narration)
        self.chapters = [(cid, first, count, [s.decode("utf-8", "replace") for s in strings])
                         for cid, first, count, strings in pack.chapters]

    def reference(self, narration: Narration) -> str:
        number = narration.number or str(narration.id_in_book)
        if self.slug == "muslim" and narration.chapter == 0 and narration.number:
            number = "Introduction " + number
        return f"{self.title} {number}"


class Headings:
    """HadithChapterHeadings.bin.lzfse: per book, the heading over each row and the headings' words."""

    def __init__(self):
        import subprocess
        import tempfile
        packed = DATA / "Hadith" / "HadithChapterHeadings.bin.lzfse"
        with tempfile.NamedTemporaryFile(suffix=".bin") as tmp:
            subprocess.run(["compression_tool", "-decode", "-a", "lzfse", "-i", str(packed), "-o", tmp.name], check=True)
            raw = Path(tmp.name).read_bytes()
        self.books: dict[str, dict] = {}
        pos = 5
        count = raw[4]
        table = []
        for _ in range(count):
            n = raw[pos]
            pos += 1
            slug = raw[pos:pos + n].decode()
            pos += n
            rows, heads, anchors, footers, start = struct.unpack_from("<5I", raw, pos)
            pos += 20
            table.append((slug, rows, heads, anchors, footers, start))
        for slug, rows, heads, anchors, footers, start in table:
            p = start
            row_heads = struct.unpack_from(f"<{rows}H", raw, p)
            p += 2 * rows + anchors * 8 + footers * 8
            offsets = struct.unpack_from(f"<{heads + 1}I", raw, p)
            p += 4 * (heads + 1)
            titles = []
            for h in range(heads):
                q = p + offsets[h]
                values = []
                for _ in range(6):
                    (length,) = struct.unpack_from("<H", raw, q)
                    q += 2
                    values.append(raw[q:q + length].decode("utf-8", "replace"))
                    q += length
                titles.append(values[1])
            members: dict[int, list[int]] = {}
            for row, h in enumerate(row_heads):
                if h != 65535:
                    members.setdefault(h, []).append(row)
            self.books[slug] = {"titles": titles, "row_heads": row_heads, "members": members}


class Library:
    @cached_property
    def titles(self) -> dict[str, str]:
        return catalog_titles()

    @cached_property
    def slug_by_title(self) -> dict[str, str]:
        return {title: slug for slug, title in self.titles.items()}

    @cached_property
    def verses(self) -> dict[str, dict]:
        """ "s:a" -> {"saheeh": ..., "clear": ...} in mushaf order."""
        pack = rp.load(DATA / "Quran" / "quran.qpk")
        records = pack.records()
        out, index = {}, 0
        for number, count in enumerate(AYAH_COUNTS, 1):
            for ayah in range(1, count + 1):
                record = records[index]
                index += 1
                out[f"{number}:{ayah}"] = {"saheeh": _text(record[2]), "clear": _text(record[3])}
        if index != len(records):
            raise ValueError(f"quran.qpk holds {len(records)} records, the metadata counts {index}")
        return out

    _books: dict[str, Book] = {}

    def book(self, slug: str) -> Book:
        if slug not in self._books:
            self._books[slug] = Book(slug, self.titles.get(slug, slug))
        return self._books[slug]

    @cached_property
    def headings(self) -> Headings:
        return Headings()

    @cached_property
    def quran_themes(self) -> list[dict]:
        return json.loads(lzma.open(DATA / "Quran" / "ThematicTopics.json.xz").read())["topics"]

    @cached_property
    def quran_topics(self):
        return json.loads(lzma.open(DATA / "Quran" / "QuranTopics.json.xz").read())

    @cached_property
    def ayah_themes(self):
        return json.loads(lzma.open(DATA / "Quran" / "AyahThemes.json.xz").read())

    @cached_property
    def hadith_topics(self):
        return json.loads(lzma.open(DATA / "Hadith" / "HadithTopics.json.xz").read())

    @cached_property
    def encyclopedia(self) -> dict:
        import build_hadeethenc_pack as enc
        return enc.read_pack()

    # A reference as the app prints it -> the passage.

    def passage(self, reference: str):
        """("verse", "7:156", text) or ("hadith", Narration, text); None when the packs have no such passage."""
        reference = reference.strip()
        if re.fullmatch(r"\d{1,3}:\d{1,3}", reference):
            verse = self.verses.get(reference)
            return ("verse", reference, verse["saheeh"]) if verse else None
        match = re.fullmatch(r"(.+?) (Introduction )?(\d+[a-z]{0,2})", reference)
        if not match:
            return None
        slug = self.slug_by_title.get(match.group(1))
        if not slug:
            return None
        book = self.book(slug)
        narration = book.by_number.get(match.group(3)) or book.by_place.get(match.group(3))
        if narration is None:
            return None
        return ("hadith", narration, narration.english)


def _text(value) -> str:
    return value.decode("utf-8", "replace") if isinstance(value, (bytes, bytearray)) else str(value)


if __name__ == "__main__":
    library = Library()
    for reference in sys.argv[1:] or ["7:156", "Sahih al-Bukhari 3194", "Sahih Muslim 2752a", "Jami` at-Tirmidhi 1924"]:
        found = library.passage(reference)
        print(reference, "->", "MISSING" if found is None else found[2][:160].replace("\n", " "))


# MARK: - Words (AskAIWords in iPhone/Helpers/AskAI/AskAIPassageSearch.swift, mirrored)

class Words:
    """The app's own reading of English, for anything that must match on both sides: the tables
    are read out of the Swift source, and `words` and `stem` follow `AskAIWords` rule for rule, so
    a stem written into a pack here is the stem the app computes for the same word."""

    _UNACCENTED_ROWS = [("āáàâäãĀÁÀÂ", "a"), ("ēéèêëĒÉ", "e"), ("īíìîïĪÍ", "i"), ("ōóòôöõŌÓ", "o"), ("ūúùûüŪÚ", "u"),
                        ("ḥḤ", "h"), ("ṣṢšŠ", "s"), ("ḍḌ", "d"), ("ṭṬ", "t"), ("ẓẒžŽ", "z"), ("ñ", "n"), ("çč", "c"),
                        ("ğġ", "g")]

    def __init__(self):
        source = (ROOT / "iPhone" / "Helpers" / "AskAI" / "AskAIPassageSearch.swift").read_text(encoding="utf-8")
        self.stop_words = set(self._strings(self._block(source, "static let stopWords: Set<String> = [")))
        self.question_words = set(self._strings(self._block(source, "static let questionWords: Set<String> = [")))
        pairs = re.findall(r'"([a-z]+)":\s*"([a-z]+)"', self._block(source, "private static let irregular: [String: String] = ["))
        self.irregular = dict(pairs)
        assert len(self.stop_words) > 100 and len(self.irregular) > 60, "AskAIWords tables not found"
        self.unaccented = {ord(ch): plain for letters, plain in self._UNACCENTED_ROWS for ch in letters}

    @staticmethod
    def _block(source: str, opening: str) -> str:
        start = source.index(opening) + len(opening)
        return source[start:source.index("\n    ]", start)]

    @staticmethod
    def _strings(block: str) -> list[str]:
        return re.findall(r'"([^"]*)"', block)

    def words(self, text: str) -> list[str]:
        import unicodedata
        out, current, skipping = [], [], False

        def close():
            nonlocal current, skipping
            if current:
                out.append("".join(current))
            current, skipping = [], False

        for ch in text:
            value = ord(ch)
            if value < 128:
                if "a" <= ch <= "z":
                    if not skipping:
                        current.append(ch)
                elif "A" <= ch <= "Z":
                    if not skipping:
                        current.append(ch.lower())
                elif ch == "'":
                    skipping = bool(current)
                else:
                    close()
            elif value in (0x2019, 0x02BC):
                skipping = bool(current)
            elif value in (0x02BF, 0x02BE, 0x02BB) or unicodedata.category(ch) == "Mn":
                continue                                # the app's own ʿ and ʾ: "Kaʿbah" is one word
            elif value in self.unaccented:
                if not skipping:
                    current.append(self.unaccented[value])
            else:
                close()
        close()
        return out

    def _suffixless(self, word: str) -> str:
        known = self.irregular.get(word)
        if known:
            return known
        count = len(word)

        def undoubled(base: str) -> str:
            if len(base) > 2 and base[-1] == base[-2] and base[-1] not in "ls":
                return base[:-1]
            return base

        if count > 4 and word.endswith("ies"):
            return word[:-3] + "y"
        if count > 5 and word.endswith("ing"):
            return undoubled(word[:-3])
        if count > 4 and word.endswith("ed"):
            return undoubled(word[:-2])
        if count > 4 and word.endswith("ly"):
            return word[:-2]
        if count > 3 and word.endswith("es") and word[-3] in "sxz":
            return word[:-2]
        if count > 3 and word.endswith("s") and not word.endswith("ss"):
            return word[:-1]
        return word

    def stem(self, word: str) -> str:
        stem = self._suffixless(word)
        return stem[:-1] if len(stem) > 3 and stem.endswith("e") and not stem.endswith("ee") else stem

    def stems(self, text: str, dropping=frozenset()) -> list[str]:
        """The stems of a text's meaning-carrying words, in order (`AskAIWords.stems`)."""
        return [self.stem(w) for w in self.words(text) if len(w) > 1 and w not in self.stop_words and w not in dropping]
