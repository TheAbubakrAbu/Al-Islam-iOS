#!/usr/bin/env python3
"""The Theme Atlas: every label the app already ships, joined so a question can open a subject.

A SHELF is one curated label with the passages filed under it:

    theme     one of the 323 Quran themes (Browse by Theme)            verses
    topic     one of the Quran topics of the Quranic Universal Library verses
    passage   a titled run of verses inside a surah                    verses
    chapter   a chapter heading in a hadith collection                 narrations
    kitab     a whole book of a collection ("Fasting", "Good Manners") narrations
    subject   a topic of the Hadith Encyclopedia                       its narrations

Each shelf's members are ranked here, offline, by signals the app's own data carries (see
`rank_verses` and `rank_narrations`), and the best few are written into the pack as the shelf's key
evidence. A question finds its shelves by the stems of its words against the stems of the shelf
titles (`Resolver`), which is the reference the app's Swift mirrors rule for rule: the pack carries
the stem index, the word families and the aliases, so both sides read one table.

Nothing here is authored: no ruling, no prose, no invented label.
"""

from __future__ import annotations

import json
import math
import re
import sys
import unicodedata
from collections import Counter, defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import askai_packs as packs  # noqa: E402

VERSION = 3
KINDS = ["theme", "topic", "passage", "chapter", "kitab", "subject", "atlas"]
THEME, TOPIC, PASSAGE, CHAPTER, KITAB, SUBJECT, AUTHORED = range(7)
QURAN_KINDS = {THEME, TOPIC, PASSAGE}
AUTHORED_DIR = Path(__file__).resolve().parent / "theme_atlas"

# How many ranked members a shelf keeps as its key evidence.
KEY_VERSES = 16
KEY_NARRATIONS = 10

# The collections a narration is taken from first, soundest first; a shelf's standing follows its
# collection's. (Riyad as-Salihin and the Forties are selections of sound narrations.)
BOOK_STANDING = {
    "bukhari": 1.0, "muslim": 0.97, "riyad_assalihin": 0.93, "nawawi40": 0.93, "qudsi40": 0.8,
    "abudawud": 0.8, "tirmidhi": 0.8, "nasai": 0.78, "ibnmajah": 0.74, "aladab_almufrad": 0.72,
    "bulugh_almaram": 0.78, "mishkat_almasabih": 0.66, "malik": 0.7, "ahmed": 0.55, "darimi": 0.55,
}
BOOK_ORDER = sorted(BOOK_STANDING, key=lambda slug: -BOOK_STANDING[slug])

# A grade that keeps a narration out of the key evidence.
WEAK = re.compile(r"da'?if|daif|mawdu|munkar|weak|fabricat|batil|shadh|no basis|rejected", re.IGNORECASE)

# Words of a question that ask and do not name a subject: they may match a title, and never count
# against a shelf that lacks them.
SOFT_WORDS = """islam islamic muslim muslims prophet prophets messenger allow allowed permissible permitted permit
haram halal forbidden prohibited sin sinful okay ok fine wrong ruling rule rules obligatory required compulsory
mandatory necessary teach teaches teaching view stance position reward virtue important treat act deal handle
feel feeling keep stop start try want need help lately really thing things everything lot going get got go
someone somebody people person others myself yourself today day time still even much many long often always
never ever sometimes back way use used using put take makes make made let come comes became become happen
happens happened quran allah god after before during while since until upon best better worst good bad great
right something anything nothing more most less am im ive got getting""".split()

# Derivational endings: a stem that ends in one is filed with the shorter word when the Atlas knows
# that word ("kindness" with "kind", "merciful" with "mercy", "prohibition" with "prohibit").
ENDINGS = ["fulness", "ness", "ful", "ment", "ation", "ition", "ion", "ity", "er", "or", "ous", "al", "ive", "abl", "ibl"]


# The letters of the app's own spelling as people type them, and the English words that would result.
TYPED = {"\u0101": ("a", "aa"), "\u012b": ("i", "ee"), "\u016b": ("u", "oo", "ou"), "\u1e93": ("z", "dh"), "\u1e0d": ("d", "dh")}
MARKED_WORD = re.compile(r"[A-Za-z\u02be\u02bf\u0101\u012b\u016b\u0100\u012a\u016a\u1e24\u1e25\u1e62\u1e63\u1e0c\u1e0d\u1e6c\u1e6d\u1e92\u1e93]+")
ENGLISH_TOO = set("loot soon noon moon keen teen seed deed need weed feed beer deer peer food good wood wool mood root boot "
                  "foot hoot roof tool cool pool fool book look cook took hook sheet sheep sleep steel feet meet seen been "
                  "green queen free tree three see bee out our hour house loud cloud youth soul four bout route south".split())


EDGE_PUNCTUATION = set("!\"#$%&()*+,-./:;<=>?@[\\]^_{|}~'\u201c\u201d\u2026")
APOSTROPHES = {"\u2019": "'", "\u2018": "'", "`": "'", "\u02bc": "'"}


def unmarked(text: str) -> str:
    """The text without the marks of the app's own spelling: "Isrāʾ" is "Isra", "Muḥammad" is "Muhammad"
    (the app's `foldingLatinDiacritics`)."""
    if text.isascii():
        return text
    kept = []
    for ch in text:
        if ch in "\u02bb\u02bc\u02be\u02bf":
            continue
        base = unicodedata.normalize("NFD", ch)
        kept.append(base[0] if base[0].isascii() and base[0].isalpha() else "" if unicodedata.combining(ch) else ch)
    return "".join(kept)


def clean_token(token: str) -> str:
    """A word of a text as the phrase rows are matched: lower case, without the app's marks, one kind
    of apostrophe, no punctuation at its ends."""
    token = "".join(APOSTROPHES.get(ch, ch) for ch in unmarked(token).lower())
    start, end = 0, len(token)
    while start < end and token[start] in EDGE_PUNCTUATION:
        start += 1
    while end > start and token[end - 1] in EDGE_PUNCTUATION:
        end -= 1
    return token[start:end]


# Words that say nothing about a subject, left out when a question is set beside the themes' names
# by word vectors (the app's `AskAIThemeResolver.shortlist`).
NEAR_STOP = set("""the a an is it to of in on and or i my me do does did what how why when who can should about for with
that this be are was have has not if they there at so we you am from say says islam allah quran""".split())


def near_words(text: str) -> list[str]:
    """A name's words for the word vectors: lower case, letters only, the empty words dropped."""
    out, current = [], []
    for ch in unmarked(text).lower() + " ":
        if ch.isalpha():
            current.append(ch)
        elif current:
            word = "".join(current)
            current = []
            if len(word) > 1 and word not in NEAR_STOP:
                out.append(word)
    return out


def roots_of(stem: str, known) -> str | None:
    """The shorter known word `stem` derives from, or None. `known` is a set of stems."""
    for ending in ENDINGS:
        if len(stem) - len(ending) < 3 or not stem.endswith(ending):
            continue
        base = stem[: -len(ending)]
        for candidate in (base, base + "e", base[:-1] + "y" if base.endswith("i") else None,
                          base[:-1] if len(base) > 3 and base[-1] == base[-2] else None,
                          base + "t" if ending in ("ion", "ive") else None):
            if candidate and candidate != stem and candidate in known:
                return candidate
    # "patience" and "patient", "obedience" and "obedient", "ignorance" and "ignorant".
    if stem.endswith("nc") and stem[:-1] + "t" in known:
        return stem[:-1] + "t"
    return None


class Shelf:
    """`members` are verse codes on a Quran shelf, (slug, row) pairs on a hadith shelf, encyclopedia
    entry ids on a subject, and a mix of the first two on an authored theme (whose `facets` name
    them in groups). `aliases` are the other ways an authored theme is asked for."""
    __slots__ = ("kind", "title", "context", "book", "ref", "total", "members", "canon", "standing", "aliases",
                 "facets", "key", "starts", "alone", "related")

    def __init__(self, kind, title, context="", book=None, ref=0, total=0, members=None, canon=None, standing=1.0,
                 aliases=None, facets=None, key="", starts=None, alone=False, related=None):
        self.kind, self.title, self.context, self.book, self.ref = kind, title, context, book, ref
        self.total, self.members, self.canon, self.standing = total, members or [], canon or [], standing
        self.aliases, self.facets, self.key = aliases or [], facets or [], key
        # An authored theme's `at`: per member (by index), the words its window starts at.
        self.starts = starts or {}
        # An authored theme's `alone`: when it is the best match it is handed over by itself. For
        # the themes a person in distress may be reading (harm in a marriage, wishing to be dead):
        # another shelf merged in would put its texts (the verse of discord, the punishment of the
        # one who kills himself) in front of that reader.
        self.alone = alone
        # An authored theme's `related`: the ids of the themes a reader may want next.
        self.related = related or []


def verse_code(reference: str) -> int:
    surah, ayah = reference.split(":")
    return int(surah) * 1000 + int(ayah)


def verse_reference(code: int) -> str:
    return f"{code // 1000}:{code % 1000}"


class Atlas:
    """The shelves, their ranked members and the stem index, built from the packs."""

    def __init__(self, library: packs.Library | None = None, log=print, authored: bool = True):
        self.with_authored = authored
        self.library = library or packs.Library()
        self.words = packs.Words()
        self.log = log
        self.shelves: list[Shelf] = []
        self._narrations = {}          # (slug, row) -> Narration
        self.phrases = self._phrase_rows()
        self._build()

    # MARK: Build

    def _build(self):
        library = self.library
        self._load_similar()
        self._verse_theme_count = Counter(a for t in library.quran_themes for a in t["ayahs"])
        self._curated = self._curated_set()
        self._add_quran_themes()
        self._add_quran_topics()
        self._add_passages()
        self._add_chapters()
        self._add_subjects()
        self._add_authored()
        self._index()

    def _load_similar(self):
        """For every narration, the best-standing copy of it on the shelf (its canon), and in how
        many other collections it is recorded."""
        import build_isnad_trees as trees
        similar = trees.read_similar()
        scores = trees.SCORES
        by_id = {}
        for slug in packs.THEME_BOOKS:
            book = self.library.book(slug)
            for n in book.narrations:
                by_id[(slug, n.id_in_book)] = n
                self._narrations[(slug, n.row)] = n
        order = {slug: i for i, slug in enumerate(BOOK_ORDER)}
        self.canon = {}
        self.spread = {}
        self.twins = {}
        for (slug, id_in_book), matches in similar.items():
            me = by_id.get((slug, id_in_book))
            if me is None:
                continue
            best = (order.get(slug, 99), me.row, me)
            books = set()
            twins = []
            for other_slug, other_id, tier in matches:
                other = by_id.get((other_slug, other_id))
                if other is None:
                    continue
                tier_score = scores.get((slug, id_in_book, other_slug, other_id), (tier, 0))
                # The same text, or wording close enough to be the same narration.
                if tier <= 1 or tier_score[1] >= 60:
                    twins.append(other)
                    if other_slug != slug:
                        books.add(other_slug)
                    key = (order.get(other_slug, 99), other.row, other)
                    if key[:2] < best[:2] and not self.is_weak(other):
                        best = key
            self.canon[(slug, me.row)] = (best[2].slug, best[2].row)
            self.spread[(slug, me.row)] = books
            self.twins[(slug, me.row)] = twins

    def is_weak(self, narration) -> bool:
        if narration.slug in ("bukhari", "muslim"):
            return False
        if not narration.grade:
            return False
        entries = narration.grade.split("\x1e")
        verdict = next((e for e in entries if e.startswith("Al-Albani")), entries[0]).partition("\x1f")[2]
        return bool(WEAK.search(verdict))

    def _curated_set(self):
        out = {}
        for entry in self.library.hadith_topics["entries"]:
            book = self.library.book(entry["slug"]) if entry["slug"] in packs.THEME_BOOKS else None
            if book is None:
                continue
            n = book.by_number.get(str(entry["citation"]))
            if n is not None:
                out[(n.slug, n.row)] = entry
        return out

    def _stems(self, text: str) -> list[str]:
        return self.words.stems(self.rewrite(text), self.words.question_words)

    def rewrite(self, text: str) -> str:
        """`text` with each phrase of words.txt ("show off => showing off") read as the words it
        stands for. A text with no phrase in it comes back untouched. The app's
        `ThemeAtlas.rewrite` is this, step for step."""
        if not self.phrases:
            return text
        tokens = text.split()
        cleaned = [clean_token(token) for token in tokens]
        out, index, changed = [], 0, False
        while index < len(tokens):
            for words, replacement in self.phrases:
                if cleaned[index:index + len(words)] == words:
                    out.append(replacement)
                    index += len(words)
                    changed = True
                    break
            else:
                out.append(tokens[index])
                index += 1
        return " ".join(out) if changed else text

    def _phrase_rows(self) -> list[tuple[list[str], str]]:
        """The phrase rows of words.txt, longest first (then in the file's order)."""
        rows = []
        path = AUTHORED_DIR / "words.txt"
        if not path.is_file():
            return rows
        for line in path.read_text(encoding="utf-8").splitlines():
            line = line.split("#")[0].strip()
            if "=>" not in line:
                continue
            phrase, _, replacement = line.partition("=>")
            words = [clean_token(word) for word in phrase.split()]
            if words and replacement.strip():
                rows.append((words, replacement.strip()))
        rows.sort(key=lambda row: -len(row[0]))
        return rows

    def rank_verses(self, references, title: str, context: str = "") -> list[str]:
        """Best first: the verse says the shelf's own words, it sits under few themes, and it is of a
        length that can be quoted."""
        title_stems = set(self._stems(title))
        context_stems = set(self._stems(context)) - title_stems
        verses = self.library.verses
        scored = []
        for position, reference in enumerate(references):
            verse = verses.get(reference)
            if verse is None:
                continue
            text = verse["saheeh"]
            stems = self._stems(text)
            bag = set(stems)
            said = len(title_stems & bag) / max(1, len(title_stems))
            echoed = len(context_stems & bag) / max(1, len(context_stems)) if context_stems else 0
            density = sum(1 for s in stems if s in title_stems) / math.sqrt(max(4, len(stems)))
            few = 1 / math.sqrt(1 + self._verse_theme_count.get(reference, 0))
            length = len(text)
            quotable = 1.0 if 60 <= length <= 420 else (0.55 if length < 60 else max(0.35, 420 / length))
            score = (1.6 * said + 0.9 * density + 0.5 * echoed + 0.8 * few) * quotable
            scored.append((-score, position, reference))
        return [reference for _, _, reference in sorted(scored)]

    def narration_standing(self, narration) -> float:
        key = (narration.slug, narration.row)
        standing = BOOK_STANDING.get(narration.slug, 0.5)
        books = self.spread.get(key, set())
        if "riyad_assalihin" in books or narration.slug == "riyad_assalihin":
            standing += 0.25
        if "nawawi40" in books or narration.slug == "nawawi40":
            standing += 0.3
        if "bulugh_almaram" in books:
            standing += 0.12
        if "bukhari" in books and narration.slug != "bukhari":
            standing += 0.1
        if "muslim" in books and narration.slug != "muslim":
            standing += 0.1
        if key in self._curated or any((t.slug, t.row) in self._curated for t in self.twins.get(key, [])):
            standing += 0.3
        standing += 0.04 * min(5, len(books))
        return standing

    def rank_narrations(self, rows, slug: str, title: str) -> list[tuple[str, int]]:
        """Best first, weak narrations left out: the collection's standing, how widely the narration
        is recorded, whether it says the shelf's own words, and a length that can be read."""
        book = self.library.book(slug)
        title_stems = set(self._stems(title))
        scored = []
        for position, row in enumerate(rows):
            n = book.narrations[row]
            if self.is_weak(n):
                continue
            text = n.english or ""
            length = len(text)
            if length < 25:
                continue
            bag = set(self._stems(text))
            said = len(title_stems & bag) / max(1, len(title_stems))
            readable = 1.0 if 60 <= length <= 700 else (0.6 if length < 60 else max(0.4, 700 / length))
            score = (self.narration_standing(n) + 0.8 * said) * readable
            scored.append((-score, position, (slug, row)))
        return [member for _, _, member in sorted(scored)]

    def _add_quran_themes(self):
        for index, topic in enumerate(self.library.quran_themes):
            # The source writes a long dash between a term and its gloss ("Adhaan: Call to Prayer").
            title = re.sub(r"\s*[\u2014\u2013]\s*", ": ", topic["name"])
            ranked = self.rank_verses(topic["ayahs"], title, topic.get("description", ""))
            self.shelves.append(Shelf(THEME, title, context=f"{topic.get('category', '')}. {topic.get('description', '')}",
                                      ref=index, total=len(topic["ayahs"]),
                                      members=[verse_code(r) for r in ranked[:KEY_VERSES]]))

    def _add_quran_topics(self):
        for topic in self.library.quran_topics["topics"]:
            ayahs = topic.get("ay") or []
            name = (topic.get("n") or "").strip()
            if not ayahs or not name:
                continue
            ranked = self.rank_verses(ayahs, name, topic.get("d") or "")
            self.shelves.append(Shelf(TOPIC, name, context=topic.get("d") or "", ref=int(topic["id"]),
                                      total=len(ayahs), members=[verse_code(r) for r in ranked[:KEY_VERSES]],
                                      standing=0.9))

    def _add_passages(self):
        for surah, rows in self.library.ayah_themes["themes"].items():
            for index, row in enumerate(rows):
                first, last, title = int(row[0]), int(row[1]), (row[2] or "").strip()
                if not title:
                    continue
                references = [f"{surah}:{a}" for a in range(first, last + 1)]
                ranked = self.rank_verses(references, title)
                self.shelves.append(Shelf(PASSAGE, title, ref=int(surah) * 1000 + first, total=len(references),
                                          members=[verse_code(r) for r in ranked[:6]], standing=0.8))

    def _add_chapters(self):
        headings = self.library.headings
        for slug in packs.HEADING_BOOKS:
            book = self.library.book(slug)
            entry = headings.books[slug]
            kitabs = {c[0]: c for c in book.chapters}
            standing = BOOK_STANDING[slug]
            for index, title in enumerate(entry["titles"]):
                rows = entry["members"].get(index, [])
                title = (title or "").strip()
                if not rows or not title:
                    continue
                kitab = kitabs.get(book.narrations[rows[0]].chapter)
                context = kitab[3][1] if kitab else ""
                ranked = self.rank_narrations(rows, slug, title)
                if not ranked:
                    continue
                self.shelves.append(Shelf(CHAPTER, title, context=context, book=slug, ref=index, total=len(rows),
                                          members=ranked[:KEY_NARRATIONS],
                                          canon=[self.canon.get(m, m) for m in ranked[:KEY_NARRATIONS]],
                                          standing=standing))
        # The books of each collection ("Fasting", "The Book of Good Manners").
        for slug in packs.HEADING_BOOKS:
            book = self.library.book(slug)
            for chapter_id, first, count, names in book.chapters:
                title = (names[1] or "").strip()
                if not title or count == 0:
                    continue
                rows = [n.row for n in book.narrations if n.chapter == chapter_id]
                ranked = self.rank_narrations(rows, slug, title)
                if not ranked:
                    continue
                self.shelves.append(Shelf(KITAB, title, book=slug, ref=chapter_id, total=len(rows),
                                          members=ranked[:KEY_NARRATIONS],
                                          canon=[self.canon.get(m, m) for m in ranked[:KEY_NARRATIONS]],
                                          standing=BOOK_STANDING[slug] * 0.85))

    def _add_subjects(self):
        encyclopedia = self.library.encyclopedia
        by_topic = defaultdict(list)
        for entry in encyclopedia["entries"]:
            for topic in str(entry[1]).split(",") if isinstance(entry[1], str) else entry[1]:
                by_topic[str(topic).strip()].append(entry)
        parents = {node["id"]: node for node in encyclopedia["tree"]}
        for node in encyclopedia["tree"]:
            entries = by_topic.get(node["id"], [])
            if not entries:
                continue
            def grade_rank(entry):
                grade = (entry[4] or "").lower()
                return 0 if "authentic" in grade or "sahih" in grade else (1 if "good" in grade or "hasan" in grade else 2)
            ranked = sorted((e for e in entries if not WEAK.search(e[4] or "")), key=lambda e: (grade_rank(e), len(e[2] or "")))
            parent = parents.get(node["parent"]) if node.get("parent") else None
            self.shelves.append(Shelf(SUBJECT, node["en"].strip(), context=parent["en"] if parent else "",
                                      ref=int(node["id"]), total=len(entries),
                                      members=[int(e[0]) for e in ranked[:KEY_NARRATIONS]], standing=0.9))

    # MARK: Authored themes (cut B)

    def _add_authored(self):
        """The themes written by hand (Scripts/theme_atlas/*.json): the ways a subject is asked for,
        and its key evidence in labelled groups. Each is checked by Scripts/verify_theme_atlas.py."""
        self.authored_problems = []
        if not self.with_authored or not AUTHORED_DIR.is_dir():
            return
        seen = set()
        for path in sorted(AUTHORED_DIR.glob("*.json")):
            for theme in json.loads(path.read_text(encoding="utf-8")):
                key = theme["id"]
                if key in seen:
                    self.authored_problems.append(f"{key}: the id is used twice")
                    continue
                seen.add(key)
                groups, sames, by_reference = [], {}, {}
                for facet in theme.get("facets", []):
                    group = []
                    for reference in facet.get("key", []):
                        found = self.library.passage(reference)
                        if found is None:
                            self.authored_problems.append(f"{key}: {reference!r} is not in the packs")
                            continue
                        if found[0] == "verse":
                            member = verse_code(reference)
                            sames[member] = member
                        else:
                            member = (found[1].slug, found[1].row)
                            if self.is_weak(found[1]):
                                self.authored_problems.append(f"{key}: {reference!r} is graded weak")
                                continue
                            sames[member] = self.canon.get(member, member)
                        by_reference[reference] = member
                        if member not in group:      # Two sections may rest on one passage: each can be shown alone.
                            group.append(member)
                    groups.append((facet["label"], group))
                # The theme's own order: the first passage of each facet, then the second of each, so
                # its best few span the subject.
                members = []
                for depth in range(max((len(group) for _, group in groups), default=0)):
                    members += [group[depth] for _, group in groups if depth < len(group)]
                members = list(dict.fromkeys(members))
                canon = [sames[m] for m in members]
                facets = [(label, [members.index(m) for m in group]) for label, group in groups]
                # `at`: where a long passage's window starts, when its point lies past the opening.
                starts = {members.index(by_reference[reference]): words for reference, words in theme.get("at", {}).items()
                          if by_reference.get(reference) in members}
                # `scope` is a few words on what the theme covers: read at a description's weight by
                # the word matcher, and shown to the on-device model beside the title when it is
                # asked to pick a theme (never shown to the reader as a statement).
                self.shelves.append(Shelf(AUTHORED, theme["title"], context=theme.get("scope", ""), ref=len(seen) - 1,
                                          total=len(members), members=members, canon=canon, standing=1.25,
                                          aliases=theme.get("aliases", []), facets=facets, key=key, starts=starts,
                                          alone=bool(theme.get("alone")), related=theme.get("related", [])))

    # MARK: The stem index

    def _index(self):
        """An ENTRY is one name a shelf answers to: its title, and for an authored theme each alias."""
        self.entries = []            # entry -> shelf
        self.entry_stems = []
        title_terms = defaultdict(list)
        context_terms = defaultdict(list)
        for index, shelf in enumerate(self.shelves):
            for position, name in enumerate([shelf.title] + list(shelf.aliases)):
                stems = self._stems(name)
                if not stems:
                    continue
                entry = len(self.entries)
                self.entries.append(index)
                self.entry_stems.append(stems)
                for stem in set(stems):
                    title_terms[stem].append(entry)
                if position == 0:
                    for stem in set(self._stems(shelf.context)) - set(stems):
                        context_terms[stem].append(entry)
        known = set(title_terms) | set(context_terms)
        self.roots = {}
        for stem in sorted(known):
            root = roots_of(stem, known)
            if root:
                self.roots[stem] = self.roots.get(root, root)
        everyday = 0
        for words, library_word in self._word_rows():
            target = self.words.stems(library_word)
            if len(target) != 1:
                continue
            for word in words:
                stems = self.words.stems(word)
                if len(stems) == 1 and stems[0] != target[0]:
                    self.roots[stems[0]] = target[0]
                    everyday += 1
        typed = self._typed_spellings(known)
        # A chain of families ends at one word.
        for stem in list(self.roots):
            root, steps = self.roots[stem], 0
            while root in self.roots and self.roots[root] != root and steps < 8:
                root, steps = self.roots[root], steps + 1
            self.roots[stem] = root
        self.title_terms = self._fold(title_terms)
        self.context_terms = self._fold(context_terms)
        self.known = set(self.title_terms) | set(self.context_terms)
        self.soft = sorted({self.root(self.words.stem(w)) for w in SOFT_WORDS})
        self.log(f"{len(self.shelves):,} shelves under {len(self.entries):,} names; {len(self.title_terms):,} title stems, "
                 f"{len(self.context_terms):,} context stems, {len(self.roots):,} word families, "
                 f"{everyday:,} everyday words, {typed:,} typed spellings")

    def _typed_spellings(self, known) -> int:
        """The other ways people type a word the app writes with marks, each filed with that word:
        "Moosa" with Musa, "tafseer" with tafsir, "dhulm" with zulm. Only for a word the names here
        hold, and never for an English word (the app's own list, LatinSpelling's `englishWords`)."""
        source = (packs.ROOT / "iPhone" / "Helpers" / "System" / "MarkedWords.swift").read_text(encoding="utf-8")
        marked, english = (set(block.split()) for block in re.findall(r'= """(.*?)"""', source, re.S)[:2])
        for shelf in self.shelves:
            for text in [shelf.title, shelf.context]:
                marked.update(word.lower() for word in MARKED_WORD.findall(text or ""))
        added = 0
        for word in sorted(marked):
            plain = self.words.stems(word)
            if len(plain) != 1 or (plain[0] not in known and plain[0] not in self.roots):
                continue
            spelled = {""}
            for letter in word:
                spelled = {start + piece for start in spelled for piece in TYPED.get(letter, (letter,))}
                if len(spelled) > 64:
                    break
            # "Qira'at": an apostrophe ends a word, so what is typed for \u02bf or \u02be leaves its opening.
            opening = re.match(r"([^\u02be\u02bf]{4,})[\u02be\u02bf].", word)
            if opening:
                spelled = (spelled if len(spelled) <= 64 else set()) | {opening[1]}
            for other in sorted(spelled if len(spelled) <= 65 else ()):
                stems = self.words.stems(other)
                if len(stems) == 1 and stems[0] not in known and stems[0] not in self.roots and stems[0] != plain[0] \
                        and unmarked(other) not in english and stems[0] not in ENGLISH_TOO:
                    self.roots[stems[0]] = plain[0]
                    added += 1
        return added

    def root(self, stem: str) -> str:
        return self.roots.get(stem, stem)

    def _self_check(self, book_index) -> list:
        """Per check question: [the question, 1 when sure, its terms, the first shelves, the first
        verse codes, the first narration codes], as this resolver answers."""
        resolver = Resolver(self)
        rows = []
        for question in CHECK_QUESTIONS:
            shelves, confident, terms = resolver.resolve(question)
            verses, narrations = resolver.passages(shelves, 8, 8)
            rows.append([question, 1 if confident else 0, terms, [shelf for shelf, _, _ in shelves[:6]],
                         [code for code, _, _ in verses],
                         [book_index[slug] * 100000 + row for (slug, row), _, _ in narrations]])
        return rows

    def known_form(self, stem: str) -> str:
        """A question's stem as the Atlas files it: its family's word, and for a word the Atlas has
        never seen, the longer word of the same family that it has ("music" for "musical"). An
        asking word stays itself ("since" is not "sincere")."""
        stem = self.root(stem)
        if stem in self.known or stem in self.soft:
            return stem
        root = roots_of(stem, self.known)
        if root:
            return self.root(root)
        for ending in ENDINGS:
            if stem + ending in self.roots or stem + ending in self.known:
                return self.root(stem + ending)
        return stem

    def _fold(self, table):
        folded = defaultdict(set)
        for stem, entries in table.items():
            folded[self.root(stem)].update(entries)
        return {stem: sorted(entries) for stem, entries in folded.items()}

    def _word_rows(self) -> list[tuple[list[str], str]]:
        """Everyday words and the library's word for the same thing (Scripts/theme_atlas/words.txt:
        "mom mum mommy = mother"). They become one word family, so a title and a question meet
        whichever of the words each uses."""
        rows = []
        path = AUTHORED_DIR / "words.txt"
        if not path.is_file():
            return rows
        for line in path.read_text(encoding="utf-8").splitlines():
            line = line.split("#")[0].strip()
            if "=" not in line or "=>" in line:
                continue
            everyday, _, library_word = line.partition("=")
            rows.append((everyday.split(), library_word.strip()))
        return rows

    # MARK: The pack

    def pack(self) -> dict:
        books = list(packs.THEME_BOOKS)
        book_index = {slug: i for i, slug in enumerate(books)}

        def narration_code(member):
            return book_index[member[0]] * 100000 + member[1]

        # A theme that stands alone is never offered beside another subject.
        place = {shelf.key: at for at, shelf in enumerate(self.shelves) if shelf.kind == AUTHORED and not shelf.alone}
        shelves = []
        for shelf in self.shelves:
            if shelf.kind in (CHAPTER, KITAB):
                members = []
                for member, canon in zip(shelf.members, shelf.canon):
                    members += [narration_code(member), narration_code(canon)]
                # A chapter's title is read from the headings pack the app already ships.
                title = "" if shelf.kind == CHAPTER else shelf.title
                shelves.append([shelf.kind, title, book_index[shelf.book], shelf.ref, shelf.total, members])
            elif shelf.kind == AUTHORED:
                # A verse is a positive code; a narration is its code and its canon's, both negative
                # (minus one, so that code 0 has a sign).
                members = []
                for member, canon in zip(shelf.members, shelf.canon):
                    if isinstance(member, tuple):
                        members.append([-narration_code(member) - 1, -narration_code(canon) - 1])
                    else:
                        members.append([member])
                # Then what the model pick needs: the scope note, and every name of the theme (its
                # title, each alias, each part of the scope) as plain words for the word vectors.
                names = [shelf.title] + list(shelf.aliases) + [part for part in shelf.context.split(";")]
                near = [words for words in (near_words(name) for name in names) if words]
                shelves.append([shelf.kind, shelf.title, -1, shelf.ref, shelf.total, members,
                                [[label, group] for label, group in shelf.facets], shelf.key, shelf.context, near,
                                [[index, words] for index, words in sorted(shelf.starts.items())],
                                1 if shelf.alone else 0, [place[key] for key in shelf.related if key in place]])
            else:
                shelves.append([shelf.kind, shelf.title, -1, shelf.ref, shelf.total, shelf.members])
        return {
            "version": VERSION,
            "check": self._self_check(book_index),
            "books": books,
            "standing": [round(s.standing, 2) for s in self.shelves],
            "shelves": shelves,
            "entries": self.entries,
            "terms": self.title_terms,
            "context": self.context_terms,
            "roots": self.roots,
            "soft": self.soft,
            "phrases": [[words, replacement] for words, replacement in self.phrases],
            "nearStop": sorted(NEAR_STOP),
            "plain": self.plain_names(),
        }

    def plain_names(self) -> dict:
        """What a name means when it is all a question asks about (Scripts/theme_atlas/names.txt):
        the name to its theme's id. The app reads it (`ThemeAtlas.plainShelf`); the resolver here
        does not, so what it measures is the words alone."""
        if not self.with_authored:
            return {}
        names, problems = plain_names()
        known = {shelf.key for shelf in self.shelves if shelf.kind == AUTHORED}
        problems += [f"names.txt: no theme {key!r}" for key in sorted(set(names.values()) - known)]
        if problems:
            raise SystemExit("\n".join(problems))
        return names


def plain_names() -> tuple[dict, list]:
    """The rows of names.txt, and what is wrong with them."""
    names, problems = {}, []
    path = AUTHORED_DIR / "names.txt"
    for line in path.read_text(encoding="utf-8").splitlines() if path.is_file() else []:
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        key, _, rest = line.partition(":")
        for name in (part.strip() for part in rest.split(",")):
            if name != name.lower() or not name.isascii() or name.startswith("the ") or not name:
                problems.append(f"names.txt: write {name!r} in lower case, without accents or a leading 'the'")
            elif name in names:
                problems.append(f"names.txt: {name!r} stands twice ({names[name]}, {key})")
            names[name] = key.strip()
    return names, problems


# Questions the pack carries with this resolver's own answers, so the app's resolver can be held to
# them (UnitTests/ThemeAtlasTests.swift): plain, reworded, practical, unsure and off-subject.
CHECK_QUESTIONS = [
    "What does Islam say about mercy?", "What does the Quran say about patience?",
    "I have been sad since my mother died", "How many years since the hijrah?",
    "What does the Quran say about being kind to parents?", "What did the Prophet say about kindness to parents?",
    "What does the Quran say about backbiting?", "Can I combine prayers when traveling?",
    "Can I wipe over my socks in wudu?", "Who has to pay the mahr?", "How do I pray Istikhara?",
    "Is music haram?", "What is the nisab for zakat?", "What breaks the fast?", "What is tawakkul?",
    "How should I treat my mom and dad?", "I keep losing my temper with my kids",
    "Why do bad things happen to good people?", "What happens after we die?",
    "Is it wrong to talk about someone when they are not there?", "How do I stop worrying about the future?",
    "What invalidates wudu?", "What is the sunnah way to eat?", "What does Islam say about orphans?",
    "What does the Quran say about the hypocrites?", "Is alcohol haram?", "Why is pork forbidden?",
    "What is the reward for praying in congregation?", "What does Islam say about cats?",
    "How long is the waiting period after divorce?", "What is the virtue of fasting Ashura?",
    "What does Islam say about seeking knowledge?", "Tell me about gratitude in Islam",
    "What is the punishment for zina?", "What does the Quran say about Jews and Christians?",
    "Who was Abu Bakr?", "How do I change the reciter?", "hello", "2:255", "kindness", "the", "",
    # Phrases (words.txt), with straight and curly apostrophes, and punctuation at a word's end.
    "Is it okay to show off my good deeds?", "What is I'tikaf?", "Is wine haram?",
    "What does the Qur\u2019an say about du\u2019a?", "My father passed away. What should I do?",
    "I am scared of dying", "What is the best way to do it?", "Tell me something good",
    # Themes that stand alone when they are the best match.
    "My husband hits me", "Is it wrong to wish for death?", "Can I leave my abusive husband?",
]


class Resolver:
    """A question's shelves, best first. The app's `ThemeAtlas.resolve` is this, rule for rule."""

    CONTEXT_WEIGHT = 0.45
    KEEP_SHARE = 0.5          # a shelf stays when it scores this share of the best one
    MIN_COVERAGE = 0.34
    CONFIDENT = 0.6
    SURE_COVERAGE = 0.7       # one matched word must carry this much of the question to be a subject
    WHOLE_NAME = 0.999        # ... and be the whole of the name it matched (its share of the name's weight)
    AUTHORED_DECAY = 0.15     # how fast a member's worth falls with its place on a hand-written theme
    LABEL_DECAY = 0.45        # ... and on a source label

    def __init__(self, atlas: Atlas):
        self.atlas = atlas
        self.entry_count = len(atlas.entries)
        self.soft = set(atlas.soft)
        self.idf = {stem: math.log(1 + self.entry_count / len(entries)) for stem, entries in atlas.title_terms.items()}
        self.default_idf = math.log(1 + self.entry_count)
        # What a name's stems weigh together (how much of a name a question accounts for).
        self.title_weight = [0.0] * self.entry_count
        for stem in sorted(atlas.title_terms):
            for entry in atlas.title_terms[stem]:
                self.title_weight[entry] += self.idf[stem]

    def query_terms(self, question: str) -> list[str]:
        """The question's stems as the Atlas files them, each once."""
        atlas = self.atlas
        seen, out = set(), []
        for stem in atlas._stems(question):
            stem = atlas.known_form(stem)
            if stem not in seen:
                seen.add(stem)
                out.append(stem)
        return out

    def resolve(self, question: str, limit: int = 40):
        """([(shelf, score, coverage)] best first, whether the best is a confident match, the terms)."""
        atlas = self.atlas
        terms = self.query_terms(question)
        hard = [t for t in terms if t not in self.soft]
        if not hard:
            return [], False, terms
        weights = {t: self.idf.get(t, self.default_idf) for t in terms}
        hard_mass = sum(weights[t] for t in hard)
        matched = defaultdict(dict)      # entry -> {term: (strength, in the title)}
        for term in terms:
            for entry in atlas.title_terms.get(term, ()):
                matched[entry][term] = (1.0, True)
            for entry in atlas.context_terms.get(term, ()):
                matched[entry].setdefault(term, (self.CONTEXT_WEIGHT, False))
        best_of = {}                     # shelf -> (score, coverage, share, subject words in the name, entry)
        for entry, slot in matched.items():
            # A shelf must carry one of the question's own subject words in its NAME.
            if not any(term in slot and slot[term][1] for term in hard):
                continue
            # Every sum runs in the question's word order, so the app's arithmetic is this one's.
            mass = soft_bonus = titled = 0.0
            named = 0
            for term in terms:
                hit = slot.get(term)
                if hit is None:
                    continue
                if term in self.soft:
                    soft_bonus += weights[term] * hit[0]
                else:
                    mass += weights[term] * hit[0]
                    named += 1 if hit[1] else 0
                if hit[1]:
                    titled += weights[term]
            coverage = mass / hard_mass
            if coverage < self.MIN_COVERAGE:
                continue
            share = min(1.0, titled / self.title_weight[entry]) if self.title_weight[entry] else 0
            shelf = atlas.entries[entry]
            # Rounded, so two shelves that score the same to the eye are a tie the shelf order settles.
            score = round((mass + 0.15 * soft_bonus) * coverage * (0.55 + 0.45 * share) * atlas.shelves[shelf].standing, 6)
            # A shelf answers by its best name; of two equally good names, the earlier one.
            held = best_of.get(shelf)
            if held is None or score > held[0] or (score == held[0] and entry < held[4]):
                best_of[shelf] = (score, coverage, share, named, entry)
        scored = sorted(((score, coverage, share, shelf, named) for shelf, (score, coverage, share, named, _) in best_of.items()),
                        key=lambda row: (-row[0], row[3]))
        if not scored:
            return [], False, terms
        best = scored[0][0]
        kept = [(shelf, score, coverage) for score, coverage, share, shelf, named in scored if score >= best * self.KEEP_SHARE][:limit]
        # A theme marked `alone` is handed over by itself when it is the best match.
        if atlas.shelves[kept[0][0]].alone:
            kept = kept[:1]
        # Sure of the subject when the question and a shelf's name account for each other: most of
        # the question's subject words are in the name, and most of the name is in the question.
        # One word of a two-word question is not its subject ("change" in "change the reciter"),
        # unless that word carries most of the question AND is the whole of the name: one word out
        # of a longer name ("hungry" out of "hungry while praying") is not that name's subject, and
        # being sure on it sent "hungry while fasting" to the prayer.
        sure = any(coverage * (0.3 + 0.7 * share) >= self.CONFIDENT
                   and (named >= 2 or (coverage >= self.SURE_COVERAGE and share >= self.WHOLE_NAME))
                   for score, coverage, share, shelf, named in scored[:3])
        return kept, sure, terms

    def passages(self, shelves, verses: int = 12, narrations: int = 12):
        """The theme lanes' candidates: the best shelves' key evidence, as ([(verse code, shelf,
        worth)], [((slug, row), shelf, worth)]). A passage is worth what its best shelf gives it plus
        half of the next and a quarter of the one after (the labels agreeing is the strongest sign
        there is); a narration recorded in several collections is told once: in the copy a hand-written
        theme lists (chosen for its wording), else by its best-standing copy."""
        atlas = self.atlas
        worths, home, shown = {}, {}, {}
        best = shelves[0][1] if shelves else 1.0
        for shelf_index, score, coverage in shelves:
            shelf = atlas.shelves[shelf_index]
            if shelf.kind == SUBJECT:
                continue
            # A shelf speaks as loudly as it is close to the best match, and a hand-written theme's
            # list is all key evidence, so it falls away slowly; a source label's own order is a
            # mechanical ranking, trusted for its first few.
            ratio = score / best
            weight = score * ratio * ratio
            decay = self.AUTHORED_DECAY if shelf.kind == AUTHORED else self.LABEL_DECAY
            for rank, member in enumerate(shelf.members):
                key = shelf.canon[rank] if isinstance(member, tuple) else member
                worths.setdefault(key, []).append(weight / (1 + decay * rank))
                home.setdefault(key, shelf_index)
                if shelf.kind == AUTHORED:
                    shown.setdefault(key, member)

        def total(values):
            out, share = 0.0, 1.0
            for value in sorted(values, reverse=True):
                out += value * share
                share *= 0.5
            return round(out, 6)

        # In the order found; the sort is stable, so equal worths keep it.
        found = [(shown.get(key, key), home[key], total(values)) for key, values in worths.items()]
        quran = sorted((row for row in found if not isinstance(row[0], tuple)), key=lambda row: -row[2])
        hadith = sorted((row for row in found if isinstance(row[0], tuple)), key=lambda row: -row[2])
        return quran[:verses], hadith[:narrations]

    def candidates(self, question: str, verses: int = 12, narrations: int = 12):
        """`passages` for a question, as references the way the app prints them."""
        atlas = self.atlas
        shelves, confident, terms = self.resolve(question)
        quran, hadith = self.passages(shelves, verses, narrations)
        out_verses = [(verse_reference(code), shelf, worth) for code, shelf, worth in quran]
        out_narrations = []
        for key, shelf, worth in hadith:
            narration = atlas._narrations[key]
            out_narrations.append((atlas.library.book(narration.slug).reference(narration), shelf, worth))
        return out_verses, out_narrations, shelves, confident, terms


def describe(atlas: Atlas, index: int) -> str:
    shelf = atlas.shelves[index]
    where = f" [{shelf.book}]" if shelf.book else ""
    return f"{KINDS[shelf.kind]}{where}: {shelf.title[:90]} ({shelf.total})"


def cached(rebuild: bool = False, authored: bool = True) -> Atlas:
    """The Atlas, built once per change of this file or of the authored themes (a build reads every
    pack and takes a quarter of a minute). `authored: false` is the source labels alone."""
    import hashlib
    import pickle
    import tempfile
    stamp = hashlib.sha1(b"authored" if authored else b"labels")
    extra = sorted(AUTHORED_DIR.glob("*")) if authored and AUTHORED_DIR.is_dir() else [AUTHORED_DIR / "words.txt"]
    for path in [Path(__file__)] + [p for p in extra if p.is_file()]:
        stamp.update(path.read_bytes())
    cache = Path(tempfile.gettempdir()) / f"askai-atlas-{stamp.hexdigest()[:16]}.pickle"
    if cache.is_file() and not rebuild:
        try:
            with cache.open("rb") as handle:
                return pickle.load(handle)
        except Exception:
            pass
    atlas = Atlas(authored=authored)
    atlas.log = None
    with cache.open("wb") as handle:
        pickle.dump(atlas, handle)
    return atlas


if __name__ == "__main__":
    # Run as the module, so a cached Atlas is the same class in every script that loads it.
    import askai_atlas as module
    atlas = module.cached()
    resolver = module.Resolver(atlas)
    for question in sys.argv[1:]:
        verses, narrations, shelves, confident, terms = resolver.candidates(question)
        print(f"\n== {question}\n   terms {terms}  confident={confident}")
        for index, score, coverage in shelves[:10]:
            print(f"   {score:6.2f} {coverage:.2f}  {module.describe(atlas, index)}")
        print("   verses:", ", ".join(r for r, _, _ in verses))
        print("   narrations:", ", ".join(r for r, _, _ in narrations))
