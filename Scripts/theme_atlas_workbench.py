#!/usr/bin/env python3
"""A subject on one screen, for writing an authored theme (Scripts/theme_atlas/*.json).

    theme_atlas_workbench.py "wiping over socks" [--shelves 14] [--members 8]

Prints the shelves the app's own labels file the words under (Quran themes and topics, titled
passages, hadith chapters, Encyclopedia subjects), best first, each with its best members: the
reference as the app prints it, the grade, and the opening of the text. A narration recorded in a
sounder collection too says which ("same as Sahih al-Bukhari 5971"). Only the source labels are shown,
never the authored themes, so a theme is written from the library and not from another theme.
"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import askai_atlas as atlas_module  # noqa: E402


def clip(text: str, limit: int) -> str:
    text = " ".join((text or "").split())
    return text if len(text) <= limit else text[:limit].rsplit(" ", 1)[0] + "..."


def grade(atlas, narration) -> str:
    if narration.slug in ("bukhari", "muslim"):
        return "sound"
    if not narration.grade:
        return "no grade"
    entries = narration.grade.split("\x1e")
    return next((e for e in entries if e.startswith("Al-Albani")), entries[0]).replace("\x1f", ": ")


def main(argv):
    shelves_shown, members_shown = 14, 8
    words = []
    it = iter(argv)
    for arg in it:
        if arg == "--shelves":
            shelves_shown = int(next(it))
        elif arg == "--members":
            members_shown = int(next(it))
        else:
            words.append(arg)
    if not words:
        print(__doc__)
        return 1
    atlas = atlas_module.cached(authored=False)
    resolver = atlas_module.Resolver(atlas)
    resolver.KEEP_SHARE = 0.25
    library = atlas.library
    for subject in words:
        shelves, confident, terms = resolver.resolve(subject, limit=80)
        print(f"\n===== {subject}   (search words: {', '.join(terms)}; {len(shelves)} shelves)")
        for index, score, coverage in shelves[:shelves_shown]:
            shelf = atlas.shelves[index]
            print(f"\n  {atlas_module.describe(atlas, index)}")
            if shelf.kind == atlas_module.SUBJECT:
                print("      (an Encyclopedia subject: its narrations are in the app's Hadith Encyclopedia)")
                continue
            for rank, member in enumerate(shelf.members[:members_shown]):
                if isinstance(member, tuple):
                    n = atlas._narrations[member]
                    reference = library.book(n.slug).reference(n)
                    canon = shelf.canon[rank]
                    same = ""
                    if canon != member:
                        c = atlas._narrations[canon]
                        same = f"; same as {library.book(c.slug).reference(c)}"
                    print(f"      {reference} [{grade(atlas, n)}{same}] {clip(n.english, 170)}")
                else:
                    reference = atlas_module.verse_reference(member)
                    print(f"      {reference} {clip(library.verses[reference]['saheeh'], 170)}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
