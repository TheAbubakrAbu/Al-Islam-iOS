#!/usr/bin/env python3
"""Look things up in the app's packs, for writing and checking the Ask AI answer key.

    find.py verse   word [word ...]        verses (Saheeh International) holding every word
    find.py hadith  word [word ...]        narrations holding every word, soundest collections first
            [--book slug]                  in one collection only
    find.py heading word [word ...]        chapter headings holding every word, with how many narrations
    find.py under   "heading words"        the narrations under the headings that hold the words
    find.py theme   word                   Quran themes (Browse by Theme) whose name or description holds it
    find.py topic   "Theme Name"           that Quran theme's verses
    find.py show    REFERENCE [...]        the passage a reference names ("7:156", "Sahih al-Bukhari 3194")

A word may be a regular expression ("merc(y|iful)"). Matching ignores case. --limit N (default 12).
References print the way the app prints them, which is the way the answer key writes them.
"""

import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
import askai_packs as packs  # noqa: E402

ORDER = ["bukhari", "muslim", "riyad_assalihin", "nawawi40", "abudawud", "tirmidhi", "nasai", "ibnmajah",
         "aladab_almufrad", "mishkat_almasabih", "bulugh_almaram", "malik", "qudsi40"]


def clip(text: str, limit: int = 230) -> str:
    text = " ".join(text.split())
    return text if len(text) <= limit else text[:limit].rsplit(" ", 1)[0] + "..."


def patterns(words):
    return [re.compile(w, re.IGNORECASE) for w in words]


def main(argv):
    if len(argv) < 2 or argv[0] in ("-h", "--help"):
        print(__doc__)
        return 0
    limit, book = 12, None
    args = []
    it = iter(argv[1:])
    for a in it:
        if a == "--limit":
            limit = int(next(it))
        elif a == "--book":
            book = next(it)
        else:
            args.append(a)
    command = argv[0]
    library = packs.Library()

    if command == "show":
        for reference in args:
            found = library.passage(reference)
            if found is None:
                print(f"{reference}: NOT IN THE PACKS")
            elif found[0] == "verse":
                print(f"{reference}: {found[2]}")
            else:
                n = found[1]
                heading = heading_of(library, n)
                print(f"{reference} [{n.narrator}] (chapter: {heading}; {grade_of(n)}): {clip(found[2], 1200)}")
        return 0

    if command == "verse":
        ps = patterns(args)
        hits = [(ref, v["saheeh"]) for ref, v in library.verses.items() if all(p.search(v["saheeh"]) for p in ps)]
        print(f"{len(hits)} verses")
        for ref, text in hits[:limit]:
            print(f"  {ref}: {clip(text)}")
        return 0

    if command == "hadith":
        ps = patterns(args)
        total = 0
        shown = 0
        for slug in ([book] if book else ORDER):
            b = library.book(slug)
            hits = [n for n in b.narrations if all(p.search(n.english) for p in ps)]
            total += len(hits)
            for n in hits:
                if shown >= limit:
                    break
                shown += 1
                print(f"  {b.reference(n)} (chapter: {heading_of(library, n)}; {grade_of(n)}): {clip(n.english)}")
        print(f"{total} narrations in all")
        return 0

    if command in ("heading", "under"):
        ps = patterns(args if command == "heading" else args[0].split())
        shown = 0
        total_headings = total_narrations = 0
        for slug in packs.HEADING_BOOKS:
            if book and slug != book:
                continue
            entry = library.headings.books[slug]
            b = library.book(slug)
            for index, title in enumerate(entry["titles"]):
                rows = entry["members"].get(index, [])
                if not rows or not all(p.search(title) for p in ps):
                    continue
                total_headings += 1
                total_narrations += len(rows)
                if shown >= limit:
                    continue
                shown += 1
                first = b.reference(b.narrations[rows[0]])
                print(f"  {slug}: {clip(title, 140)} ({len(rows)} narrations, from {first})")
                if command == "under":
                    for row in rows[:6]:
                        n = b.narrations[row]
                        print(f"      {b.reference(n)}: {clip(n.english, 200)}")
        print(f"{total_headings} headings, {total_narrations} narrations")
        return 0

    if command == "theme":
        ps = patterns(args)
        for topic in library.quran_themes:
            text = topic["name"] + " " + topic.get("description", "")
            if all(p.search(text) for p in ps):
                print(f"  {topic['name']} ({len(topic['ayahs'])} verses): {topic.get('description', '')}")
        return 0

    if command == "topic":
        name = " ".join(args).lower()
        for topic in library.quran_themes:
            if topic["name"].lower() == name:
                print(f"{topic['name']}: {len(topic['ayahs'])} verses")
                for ref in topic["ayahs"][:limit]:
                    print(f"  {ref}: {clip(library.verses[ref]['saheeh'])}")
                return 0
        print("no such theme")
        return 1

    print(__doc__)
    return 1


SOUND_BOOKS = {"bukhari": "Sahih al-Bukhari, sound", "muslim": "Sahih Muslim, sound"}


def grade_of(narration) -> str:
    """The grade as one short phrase: the first grader's verdict, or the collection's standing."""
    if narration.slug in SOUND_BOOKS:
        return SOUND_BOOKS[narration.slug]
    if not narration.grade:
        return "no grade in the pack"
    first = narration.grade.split("\x1e")
    albani = next((g for g in first if g.startswith("Al-Albani")), first[0])
    name, _, verdict = albani.partition("\x1f")
    return f"{name}: {verdict}"


def heading_of(library, narration) -> str:
    entry = library.headings.books.get(narration.slug)
    if not entry:
        return "-"
    index = entry["row_heads"][narration.row]
    return clip(entry["titles"][index], 90) if index != 65535 else "-"


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
