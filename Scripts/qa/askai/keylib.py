#!/usr/bin/env python3
"""The answer key, read for scoring: is a retrieved passage on the question's subject, and which
of the question's must-have passages were retrieved.

A passage is ON THE SUBJECT of a question when one of these holds:

    it is one of the question's `must` or `fine` passages, or the same narration in another
    collection (the key's `also` lists, and the app's own similar-narrations pack);
    it is a verse of one of the question's `quran_themes`;
    it is a narration filed under a chapter heading that one of the question's `headings` matches;
    its reference or its English text matches one of the question's `other` patterns.

Anything the packs cannot resolve (an article, a Name, a dua, an app tip) is on the subject only by
an `other` pattern over its reference, so a question answered from the app's own articles lists the
article's title there.
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
import askai_packs as packs  # noqa: E402

KEY_PATH = Path(__file__).with_name("answer-key.json")
GROUPS = ["theme", "ruling", "reworded", "hard", "people", "lookup", "decline"]


def load_questions(paths=None) -> list[dict]:
    questions = []
    for path in paths or [KEY_PATH]:
        data = json.loads(Path(path).read_text(encoding="utf-8"))
        questions += data["questions"] if isinstance(data, dict) else data
    return questions


class Key:
    def __init__(self, questions: list[dict] | None = None, library: packs.Library | None = None):
        self.library = library or packs.Library()
        self.questions = questions if questions is not None else load_questions()
        self.by_question = {self.fold(q["q"]): q for q in self.questions}
        self._twins = None
        self._theme_verses = {t["name"]: set(t["ayahs"]) for t in self.library.quran_themes}
        self._heading_cache = {}

    @staticmethod
    def fold(text: str) -> str:
        return " ".join(text.lower().split())

    def question(self, text: str) -> dict | None:
        return self.by_question.get(self.fold(text))

    # The same narration in other collections.

    def twins(self, reference: str) -> set[str]:
        """The references of the narrations the app's similar-narrations pack ties to this one (the
        same text, or wording close enough to be the same narration told again)."""
        if self._twins is None:
            import build_isnad_trees as trees
            self._similar = trees.read_similar()
            self._scores = trees.SCORES
            self._by_id = {}
            self._twins = {}
        if reference in self._twins:
            return self._twins[reference]
        out = set()
        found = self.library.passage(reference)
        if found and found[0] == "hadith":
            n = found[1]
            for slug, other_id, tier in self._similar.get((n.slug, n.id_in_book), []):
                score = self._scores.get((n.slug, n.id_in_book, slug, other_id), (tier, 0))[1]
                if tier > 1 and score < 60:
                    continue
                if slug not in self._by_id:
                    if slug not in packs.THEME_BOOKS:
                        continue
                    book = self.library.book(slug)
                    self._by_id[slug] = {x.id_in_book: book.reference(x) for x in book.narrations}
                other = self._by_id[slug].get(other_id)
                if other:
                    out.add(other)
        self._twins[reference] = out
        return out

    def same(self, item) -> set[str]:
        """Every reference that counts as the must-have `item`."""
        reference = item["ref"] if isinstance(item, dict) else item
        out = {reference} | set(item.get("also", []) if isinstance(item, dict) else [])
        for known in list(out):
            out |= self.twins(known)
        return out

    def must_hits(self, question: dict, references: list[str]) -> tuple[int, int]:
        """(how many of the question's must-haves are among `references`, how many it has)."""
        got = set(references)
        musts = question.get("must", [])
        return sum(1 for item in musts if self.same(item) & got), len(musts)

    def _headed(self, question: dict) -> set[str]:
        """The references of the narrations under the headings the question's patterns match."""
        key = question["id"]
        if key not in self._heading_cache:
            out = set()
            patterns = [re.compile(p, re.IGNORECASE) for p in question.get("headings", [])]
            if patterns:
                for slug in packs.HEADING_BOOKS:
                    entry = self.library.headings.books[slug]
                    book = self.library.book(slug)
                    for index, title in enumerate(entry["titles"]):
                        if any(p.search(title) for p in patterns):
                            out.update(book.reference(book.narrations[row]) for row in entry["members"].get(index, []))
            self._heading_cache[key] = out
        return self._heading_cache[key]

    def on_subject(self, question: dict, reference: str) -> bool:
        listed = getattr(self, "_listed", {}).get(question["id"])
        if listed is None:
            listed = set(question.get("fine", []))
            for item in question.get("must", []):
                listed |= self.same(item)
            for known in list(question.get("fine", [])):
                listed |= self.twins(known)
            self.__dict__.setdefault("_listed", {})[question["id"]] = listed
        if reference in listed:
            return True
        if any(reference in self._theme_verses.get(name, ()) for name in question.get("quran_themes", [])):
            return True
        if reference in self._headed(question):
            return True
        if self.twins(reference) & (listed | self._headed(question)):
            return True
        patterns = question.get("other", [])
        if patterns:
            found = self.library.passage(reference)
            text = reference + " " + (found[2] if found else "")
            if any(re.search(p, text, re.IGNORECASE) for p in patterns):
                return True
        return False
