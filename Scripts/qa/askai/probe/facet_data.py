#!/usr/bin/env python3
"""The input of the Mac probe facet.swift: one hand-written theme as the app would hand it to the
on-device model, facet by facet.

    facet_data.py <theme id> "<the reader's question>" [passages per facet, default 4] > theme.json

Each passage is clipped as the app clips it (420 characters for a facet pass; a narration with its
narrator line; from the theme's `at` words when it has them).
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[2]))
import askai_packs as packs  # noqa: E402
import theme_atlas_review as review  # noqa: E402

WINDOW = 420


def main(argv) -> int:
    if len(argv) < 2:
        print(__doc__)
        return 1
    wanted, question = argv[0], argv[1]
    limit = int(argv[2]) if len(argv) > 2 else 4
    library = packs.Library()
    for path in sorted(review.AUTHORED_DIR.glob("*.json")):
        for theme in review.themes_of(path):
            if theme["id"] != wanted:
                continue
            at = theme.get("at") or {}
            facets = []
            for facet in theme["facets"]:
                passages = []
                for reference in facet["key"][:limit]:
                    found = library.passage(reference)
                    if found is None:
                        continue
                    text = review.prompt_text(found)
                    words = at.get(reference)
                    window = review.clip_from(text, WINDOW, words) if words else None
                    passages.append({"ref": reference, "kind": found[0], "text": window or review.clip(text, WINDOW),
                                     "full": text})
                facets.append({"label": facet["label"], "passages": passages})
            json.dump({"id": theme["id"], "title": theme["title"], "scope": theme.get("scope", ""), "question": question,
                       "related": theme.get("related", []), "facets": facets}, sys.stdout, ensure_ascii=False, indent=1)
            return 0
    print(f"no theme with the id {wanted!r}", file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
