"""Build the two packs behind "All Roots and Words" (QuranRoots.swift) and every root the app shows:

    Resources/Data/Quran/QuranRoots.json.xz      what each of the 1,642 roots means, and how the meaning
                                                 runs through its words; and what the names and nouns
                                                 without a root are
    Resources/Data/Quran/QuranWordList.json.xz   every dictionary word of the Quran, the most used first

SOURCES
-------
- Scripts/quran_root_meanings.tsv: root, meaning, words. Written for this app in its own words (Abu approved
  the wording on a sample of twenty, 2026-12-31), each line checked against Ibn Faris (Maqayis al-Lughah) and
  ar-Raghib (al-Mufradat), then compared with Lane's Lexicon and Wiktionary (2026-12-31); none of them is
  copied. A root's letters are spelled as Morphology.json.xz spells
  them (a hamza is a bare alif: ا م ن).
- Scripts/quran_vocabulary_words.tsv (the 500 of Quran Words) and Scripts/quran_words_all.tsv (all the
  others): each word's Arabic and meaning, reviewed by hand.
- Scripts/quran_rootless_words.tsv: the names and nouns no root is recorded for: foreign or not, where from, and
  why their endings are what they are. Its header has the rules.
- Morphology.json.xz: the roots, their order (the pack's root ids) and which words carry them.
- The corpus and the counting of build_quran_vocabulary.py, so a word has one count in the whole app. The
  build stops unless the 500 of the shipped QuranVocabulary.json.xz lead it, in order and count for count.

THE GATES (a root or a word without its line never ships)
---------
Every root has a meaning, and a second line: how the meaning runs through its words, or how the Quran uses
its one word. No line is long, has a dash, or has Arabic letters; an ayah a line names carries that root; an
Arabic word a line names is one of that root's words in the Quran.

RUN
---
    python3 Scripts/build_quran_roots.py            build both packs
    python3 Scripts/build_quran_roots.py --check    the gates, and fail if a pack is stale
"""

from __future__ import annotations

import json
import lzma
import re
import sys
import unicodedata
from collections import Counter, defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.dont_write_bytecode = True
import build_quran_vocabulary as vocabulary  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
QURAN = ROOT / "Resources" / "Data" / "Quran"
MEANINGS_TSV = ROOT / "Scripts" / "quran_root_meanings.tsv"
WORDS_TSV = ROOT / "Scripts" / "quran_words_all.tsv"
ROOTLESS_TSV = ROOT / "Scripts" / "quran_rootless_words.tsv"
ROOTS_OUT = QURAN / "QuranRoots.json.xz"
WORDS_OUT = QURAN / "QuranWordList.json.xz"

LONGEST_MEANING, LONGEST_WORDS, LONGEST_GLOSS = 95, 125, 46
DASH = re.compile("[\u2012-\u2015]| - |--")
ARABIC = re.compile("[\u0600-\u06ff]")
MARKED = re.compile("[āīūṣḍṭẓḥʿʾĀĪŪṢḌṬẒḤ]")
# What a words line may name beside the root's own words: the two words for "not", and names.
BESIDE = {"lā", "mā", "Kaʿbah", "Tasnīm", "Zaqqūm", "ʿĀd", "ʿArafah", "Uḥud"}
LETTERS = "\u0621-\u063A\u0641-\u064A\u0671\u0670\u06E5\u06E6"
VOWELS = "\u064B-\u0650\u0652\u0653\u06E1"
LETTER = re.compile(f"[{LETTERS}]")
SHADDAH = "\u0651"


def pack(name: str) -> dict:
    return json.loads(lzma.open(QURAN / name).read())


def names_marked(text: str) -> str:
    """A root's line with the app's marks on its names (Musa: Mūsā). Its Arabic words were marked by hand, and the marks would take
    one word for another there (qatala, he killed: qātala, he fought)."""
    plain, shown = text.split(" "), vocabulary.marked(text).split(" ")
    if len(plain) != len(shown): raise SystemExit(f"the marks change the words of {text!r}")
    return " ".join(b if a.lstrip("(\"'")[:1].isupper() or a.strip(".,;:()") in ("surah", "zakah", "arak") else a
                    for a, b in zip(plain, shown))


def letter_count(arabic: str) -> int:
    """How many letters a word has as a reader spells it out. A doubled letter is two (رَبّ has three) and a small
    letter is a letter (كِتَٰب has four), but a small alif on a yaa or a waw is how that one is read (عَلَىٰ has three,
    صَلَوٰة four), and the doubling after a written lam is that lam (ٱللَّه has four). A hamza is one letter on any seat
    or on none (مَسۡـُٔول has five)."""
    text = unicodedata.normalize("NFC", arabic)
    text = re.sub("([\u0649\u0648])\u0670", r"\1", text)
    text = re.sub(f"^(\u0671\u0644[{LETTERS}][{VOWELS}]*)\u0651", r"\1", text)
    on_nothing = len(re.findall(f"\u0640[{VOWELS}]*\u0654", text))
    return len(LETTER.findall(text)) + text.count(SHADDAH) + on_nothing


# MARK: - The roots

class Roots:
    def __init__(self) -> None:
        morphology = pack("Morphology.json.xz")
        self.letters = [row[0] for row in morphology["roots"]]
        latin = pack("WordByWord.json.xz")["tr"]
        self.forms: dict[int, set[int]] = defaultdict(set)
        self.ayahs: dict[int, set[tuple[int, int]]] = defaultdict(set)
        self.heard: dict[int, set[str]] = defaultdict(set)
        self.uses: Counter = Counter()
        for surah, ayahs in morphology["r"].items():
            for index, tokens in enumerate(ayahs):
                for token, root in enumerate(tokens):
                    if not root:
                        continue
                    self.uses[root] += 1
                    self.ayahs[root].add((int(surah), index + 1))
                    self.heard[root].add(latin[surah][index][token].lower().replace("-", ""))
                    if lemma := morphology["l"][surah][index][token]:
                        self.forms[root].add(lemma)

    def says(self, root: int, word: str) -> bool:
        """The Quran has this word of the root: its reading holds the word, whatever is joined to it."""
        word = re.sub(r"^a(\w{1,2})-(?=\1)", "", word.lower())  # aṣ-ṣamad: the article takes the letter after it
        plain = word.replace("-", "").strip("ʾ'")
        for bare in (plain[2:] if plain.startswith("al") else plain, plain):
            spellings = {bare}
            if bare.endswith("ah"): spellings |= {bare[:-2] + "at", bare[:-2] + "āt"}
            if bare.endswith("āh"): spellings.add(bare[:-2] + "āt")
            if bare.endswith("ī"): spellings |= {bare[:-1] + "iy", bare[:-1] + "i", bare[:-1]}
            if bare.endswith("ā"): spellings |= {bare[:-1] + "a", bare[:-1]}
            if bare.endswith(("iyy", "uww")): spellings.add(bare[:-1])
            if any(spelling in reading for spelling in spellings for reading in self.heard[root]):
                return True
        return False


def root_rows(roots: Roots) -> list[list[str]]:
    lines: dict[str, tuple[str, str]] = {}
    faults: list[str] = []
    for number, line in enumerate(MEANINGS_TSV.read_text(encoding="utf-8").splitlines(), 1):
        if not line.strip() or line.startswith("#"):
            continue
        columns = [column.strip() for column in line.split("\t")] + ["", ""]
        letters, meaning, words = columns[:3]
        if letters in lines: faults.append(f"line {number}: {letters} twice")
        lines[letters] = (meaning, words)
    faults += [f"{letters}: not a root of the Quran" for letters in lines if letters not in set(roots.letters)]
    for index, letters in enumerate(roots.letters, 1):
        meaning, words = lines.get(letters, ("", ""))
        if not meaning: faults.append(f"{letters}: no meaning"); continue
        if not words: faults.append(f"{letters}: no words line")
        if len(meaning) > LONGEST_MEANING: faults.append(f"{letters}: a meaning of {len(meaning)} characters")
        if len(words) > LONGEST_WORDS: faults.append(f"{letters}: a words line of {len(words)} characters")
        for text in filter(None, (meaning, words)):
            if DASH.search(text) or ARABIC.search(text): faults.append(f"{letters}: a dash or Arabic letters in {text!r}")
            if text[-1] not in ".?\"": faults.append(f"{letters}: no full stop in {text!r}")
            for surah, ayah in re.findall(r"\b(\d{1,3}):(\d{1,3})", text):
                if (int(surah), int(ayah)) not in roots.ayahs[index]: faults.append(f"{letters}: {surah}:{ayah} does not carry it")
        for word in re.findall(r"[\w\u0300-\u036fʿʾ'-]+", words):
            if MARKED.search(word) and word not in BESIDE and not roots.says(index, word): faults.append(f"{letters}: {word} is not one of its words")
    if faults:
        raise SystemExit("quran_root_meanings.tsv:\n  " + "\n  ".join(faults[:60]) + f"\n  {len(faults)} in all")
    return [[letters, *map(names_marked, lines[letters])] for letters in roots.letters]


# MARK: - The words

def reviewed_words() -> tuple[dict[str, tuple[str, str]], dict[str, str]]:
    """Each headword's Arabic and meaning, and the headwords that are another one's word written twice."""
    rows, same = vocabulary.load_tsv(), {}
    for number, line in enumerate(WORDS_TSV.read_text(encoding="utf-8").splitlines(), 1):
        if not line.strip() or line.startswith("#"):
            continue
        columns = [column.strip() for column in line.split("\t")]
        if len(columns) == 2 and columns[1].startswith("= "):
            same[columns[0]] = columns[1][2:]
            continue
        if len(columns) != 3 or not all(columns): raise SystemExit(f"{WORDS_TSV.name}:{number}: expected key<TAB>arabic<TAB>meaning")
        key, arabic, meaning = columns
        if key in rows: raise SystemExit(f"{WORDS_TSV.name}:{number}: {key} is listed already")
        if DASH.search(meaning) or ARABIC.search(meaning) or len(meaning) > LONGEST_GLOSS:
            raise SystemExit(f"{WORDS_TSV.name}:{number}: {meaning!r}")
        rows[key] = (arabic, meaning)
    if lost := [key for key, other in same.items() if key in rows or other not in rows]:
        raise SystemExit(f"{WORDS_TSV.name}: these name no word of the list: {lost}")
    return rows, same


def word_rows(roots: Roots) -> list[list]:
    corpus = vocabulary.load_corpus()
    tokens, *_ = vocabulary.load_quran()
    latin = pack("WordByWord.json.xz")["tr"]
    database = vocabulary.open_sqlite(vocabulary.QUL / "word-lemma.db.zip")
    names = dict(database.execute("select id, text from lemmas"))
    qul_at = {tuple(map(int, place.split(":"))): names[i]
              for i, place in database.execute("select lemma_id, word_location from lemma_words")}
    reviewed, same_word = reviewed_words()
    morphology = pack("Morphology.json.xz")["r"]

    # The corpus's words as tokens of this app's text, in the ayahs whose words line up one to one.
    per_ayah = Counter((surah, ayah) for surah, ayah, _ in corpus)
    token_of: dict[tuple[int, int, int], int] = {}
    for key, raw in tokens.items():
        words = [i for i, token in enumerate(raw) if vocabulary.LETTER.search(token)]
        if len(words) == per_ayah[key]:
            token_of.update({(*key, number): i for number, i in enumerate(words, 1)})

    mixed = vocabulary.mixed_lemmas(corpus)
    count, uses, root_of = Counter(), Counter(), defaultdict(Counter)
    first, alone, same, where = {}, {}, {}, {}
    for location in sorted(corpus):
        segments = corpus[location]
        key, root = vocabulary.headword(segments, qul_at.get(location), mixed)
        key = same_word.get(key, key)
        for lemma in {same_word.get(s.lemma, s.lemma) for s in segments if not s.affix and s.lemma}:
            if lemma not in vocabulary.SPLIT_BY_QUL and lemma not in mixed and lemma != (key or ""):
                uses[lemma] += 1
        if key is None:
            continue
        count[key] += 1
        uses[key] += 1
        where.setdefault(key, location)
        if location not in token_of:
            continue
        here = (*location[:2], token_of[location])
        # The root as the word card gives it: the app's own table, not the corpus file's.
        if root: root_of[key][morphology[str(here[0])][here[1] - 1][here[2]]] += 1
        first.setdefault(key, here)
        if key in reviewed and vocabulary.skeleton(tokens[here[:2]][here[2]]) == vocabulary.skeleton(reviewed[key][0]):
            same.setdefault(key, here)
        elif len(segments) == 1:
            alone.setdefault(key, here)

    ranked = sorted(count, key=lambda k: (-uses[k], -count[k], k))
    if missing := [key for key in ranked if key not in reviewed]:
        raise SystemExit(f"{len(missing)} words have no reviewed row (first: {missing[:8]})")
    if unknown := [key for key in reviewed if key not in count]:
        raise SystemExit(f"{WORDS_TSV.name}: no such word in the corpus: {unknown[:8]}")

    rows = []
    for key in ranked:
        arabic, meaning = reviewed[key]
        place = same.get(key) or alone.get(key) or first.get(key)
        if place is None:
            place = (*where[key][:2], vocabulary.ONCE_BY_HAND[key])
        surah, ayah, token = place
        root = next((r for r, _ in root_of[key].most_common() if r), 0)
        rows.append([key, arabic, vocabulary.marked(meaning), root, uses[key], surah, ayah, token, letter_count(arabic),
                     latin[str(surah)][ayah - 1][token]])

    shipped = pack("QuranVocabulary.json.xz")["words"]
    listed = [[row[0], row[1], row[2], row[5], row[6], row[7], row[8]] for row in shipped]
    # In their own order, with their own counts. A word the corpus had split in two can come in among them.
    known = {row[0] for row in shipped}
    here = [[row[0], row[1], row[2], row[4], row[5], row[6], row[7]] for row in rows if row[0] in known]
    if listed != here:
        wrong = next(((a, b) for a, b in zip(listed, here) if a != b), (len(listed), len(here)))
        raise SystemExit(f"the {len(listed)} words of Quran Words are not here as they are there: {wrong}")
    if extra := [row[0] for row in rows[:len(listed)] if row[0] not in known and row[0] not in same_word.values()]:
        raise SystemExit(f"among the first {len(listed)} and not in Quran Words: {extra}")
    return rows


# MARK: - The names and nouns without a root

KINDS = {"name", "word", "debated", "proper", "arabic"}
NO_TANWEEN = {"foreign", "either", "feminine", "verb", "aan", "plural", "long"}
ENDINGS = NO_TANWEEN | {"alif", "short", "al", "full"}
JOBS = {"subject", "predicate", "object", "inna", "except", "preposition", "owner", "joined", "same"}
LONGEST_NOTE = 150
PAUSE = re.compile("[\u06D6-\u06DC\u06DE\u06E2\u06E9 ]+$")
MARKS = {"\u064F": "damma", "\u064E": "fatha", "\u0650": "kasra", "\u064C": "dammatayn", "\u065E": "dammatayn", "\u064B": "fathatayn",
         "\u0657": "fathatayn", "\u064D": "kasratayn", "\u0656": "kasratayn"}


def last_mark(word: str) -> str:
    """The mark a written word ends on: "none" on an alif that carries nothing, but the tanween before a silent alif (نُوحٗا)."""
    silent = False
    for character in reversed(unicodedata.normalize("NFC", word)):
        if character in MARKS: return "none" if silent and MARKS[character] in ("damma", "fatha", "kasra") else MARKS[character]
        if character in "\u0627\u0649\u0670\u0653": silent = silent or character in "\u0627\u0649"; continue
        if LETTER.match(character): return "none"
    return "none"


def rootless_rows(words: list[list]) -> list[list]:
    """[key, lemma ids, places, kind, ending, note, [[job, mark, phrase, surah, ayah, token]]] for the names and nouns with no root.
    The places are the few words the morphology table gives no dictionary form."""
    tokens, *_ = vocabulary.load_quran()
    lemmas = pack("Morphology.json.xz")["l"]
    tags = vocabulary.load_corpus()
    per_ayah = Counter((surah, ayah) for surah, ayah, _ in tags)
    listed = {row[0]: row for row in words if not row[3]}
    faults, rows = [], []
    for number, line in enumerate(ROOTLESS_TSV.read_text(encoding="utf-8").splitlines(), 1):
        if not line.strip() or line.startswith("#"):
            continue
        key, kind, ending, note, examples = (column.strip() for column in line.split("\t"))
        ending, where = "" if ending == "-" else ending, f"line {number} ({key})"
        if key not in listed: faults.append(f"{where}: no such word without a root"); continue
        if kind not in KINDS or (ending and ending not in ENDINGS): faults.append(f"{where}: {kind}, {ending}?")
        if DASH.search(note) or ARABIC.search(note) or len(note) > LONGEST_NOTE or note[-1] not in ".?": faults.append(f"{where}: {note!r}")
        ids: Counter = Counter()
        shown = []
        for example in filter(lambda text: text != "-", examples.split(" | ")):
            job, place, phrase = example.split(" ", 2)
            surah, ayah = map(int, place.split(":"))
            raw = [PAUSE.sub("", token) for token in tokens[surah, ayah]]
            parts = phrase.split(" ")
            at = next((i + len(parts) - 1 for i in range(len(raw)) if raw[i:i + len(parts)] == parts), None)
            if at is None or job not in JOBS: faults.append(f"{where}: {example!r} is not in the ayah"); continue
            ids[lemmas[str(surah)][ayah - 1][at]] += 1
            mark = last_mark(parts[-1])
            genitive = job in ("preposition", "owner")
            due = {"alif": {"none"}}.get(ending) or {
                "subject": {"damma", "dammatayn"}, "predicate": {"damma", "dammatayn"}, "joined": set(MARKS.values()), "same": set(MARKS.values()),
            }.get(job) or ({"kasra", "kasratayn"} if genitive and ending not in NO_TANWEEN else {"fatha", "fathatayn"})
            if ending in NO_TANWEEN: due = due - {"dammatayn", "fathatayn", "kasratayn", "kasra"}
            if mark not in due: faults.append(f"{where}: {example!r} ends on {mark}")
            shown.append([job, mark, phrase, surah, ayah, at])
        surah, ayah, token = listed[key][5:8]
        ids[lemmas[str(surah)][ayah - 1][token]] += 1
        places = []
        for (surah, ayah, number), segments in sorted(tags.items()):
            if not any(segment.lemma == key and not segment.affix for segment in segments): continue
            written = [i for i, token in enumerate(tokens[surah, ayah]) if vocabulary.LETTER.search(token)]
            if len(written) == per_ayah[surah, ayah] and not lemmas[str(surah)][ayah - 1][written[number - 1]]:
                places.append([surah, ayah, written[number - 1]])
        rows.append([key, sorted(i for i in ids if i), places, kind, ending, vocabulary.marked(note), shown])
    # A noun or a name of the corpus with no root and no row would be a card with nothing to say.
    nouns = {segment.lemma for segments in tags.values() for segment in segments if not segment.affix and segment.tag in ("N", "PN", "ADJ")}
    if left := sorted(key for key in listed if key in nouns and key not in {row[0] for row in rows}): faults.append(f"no row for {left}")
    if faults: raise SystemExit("quran_rootless_words.tsv:\n  " + "\n  ".join(faults[:40]))
    return rows


# MARK: - The packs

def packed(content: dict) -> bytes:
    return lzma.compress(json.dumps(content, ensure_ascii=False, separators=(",", ":")).encode("utf-8"),
                         preset=9 | lzma.PRESET_EXTREME)


def main() -> None:
    roots = Roots()
    words = word_rows(roots)
    fresh = {
        ROOTS_OUT: {"v": 1, "roots": root_rows(roots), "rootless": rootless_rows(words)},
        # rank order: [key, arabic, meaning, root id (0 = none), uses, surah, ayah, token, letters, reading]
        WORDS_OUT: {"v": 1, "words": words},
    }
    for path, content in fresh.items():
        if "--check" in sys.argv:
            if not path.exists() or json.loads(lzma.open(path).read()) != content:
                raise SystemExit(f"{path.name} is stale: rebuild it")
            print(f"  {path.name} matches a fresh build")
        else:
            data = packed(content)
            path.write_bytes(data)
            print(f"  wrote {path.relative_to(ROOT)} ({len(data):,} bytes): {len(next(v for k, v in content.items() if k != 'v')):,} rows")


if __name__ == "__main__":
    main()
